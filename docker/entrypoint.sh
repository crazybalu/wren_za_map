#!/bin/sh
# Wren 镜像入口脚本
# 职责：确保 target/mdl.json 存在且为最新；按环境变量生成连接配置 profiles.yml；
#       启动 nginx 反向代理（8082 -> 127.0.0.1:8083，改写 Host 头解决 421）；
#       随后把命令交给 wren CLI 执行（非 wren 命令则原样透传）。
set -e

PROJECT_DIR="${WREN_PROJECT_DIR:-/app}"
WREN_HOME="${WREN_HOME:-/root/.wren}"
export WREN_HOME
mkdir -p "$WREN_HOME"

# 1) 缺少编译产物，或模型 YAML 比产物新时，重新编译 MDL
need_build=0
if [ ! -f "$PROJECT_DIR/target/mdl.json" ]; then
    need_build=1
elif [ -n "$(find "$PROJECT_DIR/models" "$PROJECT_DIR/views" \
        "$PROJECT_DIR/relationships.yml" -newer "$PROJECT_DIR/target/mdl.json" \
        2>/dev/null | head -n 1)" ]; then
    need_build=1
fi
if [ "$need_build" -eq 1 ]; then
    echo "[wren-entrypoint] building MDL -> target/mdl.json" >&2
    (cd "$PROJECT_DIR" && wren context build)
fi

# 2) 没有 profiles.yml 时，用环境变量生成连接配置（挂载已有 profiles.yml 则跳过）。
#    profiles.yml 中只写 ${VAR} 引用，密码等敏感值不落盘；
#    未提供的变量给安全默认值，保证无数据库时 context/dry-plan 等命令仍可用。
if [ ! -f "$WREN_HOME/profiles.yml" ]; then
    profile_name=$(awk -F': *' '/^profile:/{print $2; exit}' "$PROJECT_DIR/wren_project.yml" 2>/dev/null | tr -d "'\" \r")
    profile_name="${WREN_PROFILE:-${profile_name:-default}}"
    datasource=$(awk -F': *' '/^data_source:/{print $2; exit}' "$PROJECT_DIR/wren_project.yml" 2>/dev/null | tr -d "'\" \r")
    datasource="${WREN_DATASOURCE:-${datasource:-postgres}}"
    : "${PGHOST:=localhost}"
    : "${PGPORT:=5432}"
    : "${PGDATABASE:=postgres}"
    : "${PGUSER:=postgres}"
    : "${PGPASSWORD:=}"
    export PGHOST PGPORT PGDATABASE PGUSER PGPASSWORD
    cat > "$WREN_HOME/profiles.yml" <<EOF
active: ${profile_name}
profiles:
  ${profile_name}:
    datasource: ${datasource}
    host: \${PGHOST}
    port: '${PGPORT:-5432}'
    database: \${PGDATABASE}
    user: \${PGUSER}
    password: \${PGPASSWORD}
EOF
    chmod 600 "$WREN_HOME/profiles.yml"
    echo "[wren-entrypoint] generated $WREN_HOME/profiles.yml (profile: ${profile_name})" >&2
fi

# 3) 启动 nginx 反向代理（daemon 模式后台运行，主进程仍是后续 exec 的 wren）。
#    对外监听 0.0.0.0:8082，转发到 127.0.0.1:8083 的 MCP 服务；转发时把 Host
#    头改写为 localhost:8083，命中 MCP SDK DNS 重绑定防护的回环白名单，
#    局域网客户端直连才不会收到 421 Misdirected Request（配置见 nginx-mcp.conf）。
if command -v nginx >/dev/null 2>&1; then
    nginx -t && nginx
fi

# 4) 进入项目目录执行命令：无参数时默认启动 MCP HTTP 服务，wren 选项/子命令交给 wren，
#    其他命令原样执行。MCP 监听地址/端口可用 WREN_MCP_HOST / WREN_MCP_PORT 覆盖
#    （镜像内默认 127.0.0.1:8083，仅容器内部可达，统一由 nginx 在 8082 对外暴露）。
MCP_HOST="${WREN_MCP_HOST:-0.0.0.0}"
MCP_PORT="${WREN_MCP_PORT:-8082}"
cd "$PROJECT_DIR"
case "${1:-}" in
    '')
        echo "[wren-entrypoint] starting MCP server on http://${MCP_HOST}:${MCP_PORT}" >&2
        exec wren serve mcp --transport http --host "$MCP_HOST" --port "$MCP_PORT" --allow-write
        ;;
    -*)
        exec wren "$@"
        ;;
    query|dry-plan|dry-run|version|ask|docs|context|cube|utils|skills|memory|genbi|profile|serve|cloud)
        exec wren "$@"
        ;;
    *)
        exec "$@"
        ;;
esac
