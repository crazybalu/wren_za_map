# Wren 语义层项目镜像：内置 wren CLI、项目模型与编译后的 MDL
FROM python:3.11-slim

ARG WREN_VERSION=0.17.1
# 默认安装 postgres 连接器与 MCP 服务依赖（默认启动即提供 MCP HTTP 服务）。
# 需要向量语义记忆检索时追加 memory（会引入 lancedb/torch，镜像显著变大）：
#   docker build --build-arg WREN_EXTRAS="postgres,mcp,memory" -t wren-za-map .
ARG WREN_EXTRAS=postgres,mcp

# MCP 服务只绑定容器内回环地址（8083），由 nginx 在 8082 对外转发，
# 转发时改写 Host 头解决局域网客户端直连导致的 421 Misdirected Request
ENV PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_DEFAULT_TIMEOUT=120 \
    PIP_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple \
    WREN_PROJECT_DIR=/app \
    WREN_HOME=/data/wren \
    WREN_MCP_HOST=127.0.0.1 \
    WREN_MCP_PORT=8083

    # 第一步：安装numpy源码编译所需的系统依赖
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc g++ python3-dev pkg-config meson ninja-build \
    && rm -rf /var/lib/apt/lists/*

# 单独安装libopenblas-dev与nginx：复用上面已缓存的构建依赖层，避免缓存失效。
# nginx 作为 MCP 服务的对外反向代理（见 docker/nginx-mcp.conf）
RUN apt-get update && apt-get install -y --no-install-recommends \
    libopenblas-dev nginx \
    && rm -rf /var/lib/apt/lists/*

# 第二步：源码编译 numpy，把 CPU 基线降到最低，兼容所有 x86_64 CPU。
# 注意：numpy 2.x 的 meson 默认 cpu-baseline=min，在 x86-64 上映射为 X86_V2
# （SSE4.2/POPCNT，需 2009 年后的 CPU），会导致老 CPU 的 k8s 节点报错：
#   "RuntimeError: NumPy was built with baseline optimizations: (X86_V2)"
# 因此必须显式传 meson 选项：
#   -Dcpu-baseline=none            不设基线指令集要求（仅 x86-64 架构自带 SSE2），优化路径全走运行时分发
#   -Dcpu-baseline-detect=disabled 防止构建环境 CFLAGS 中的 -march 自动抬高基线
# 注意：--no-binary 只收窄到 numpy 本身；:all: 会传播到构建依赖（meson/patchelf/cmake），
# 导致 cmake 也被迫源码编译并在无 make 的 slim 镜像中失败。
RUN pip install --no-binary numpy numpy \
    -Csetup-args=-Dcpu-baseline=none \
    -Csetup-args=-Dcpu-baseline-detect=disabled
# 安装 wren CLI
RUN pip install "wrenai[${WREN_EXTRAS}]==${WREN_VERSION}"


WORKDIR ${WREN_PROJECT_DIR}
COPY . .

# 将语义模型编译为 target/mdl.json（纯静态编译，无需连接数据库）
RUN wren context build

# 入口脚本：运行时按环境变量准备连接配置，并保持 MDL 最新
COPY docker/entrypoint.sh /usr/local/bin/wren-entrypoint
RUN sed -i 's/\r$//' /usr/local/bin/wren-entrypoint \
    && chmod +x /usr/local/bin/wren-entrypoint

# nginx 反向代理配置：8082 对外 -> 127.0.0.1:8083；转发时把 Host 改写为
# localhost:8083，命中 MCP SDK DNS 重绑定防护的回环白名单（解决 421）
COPY docker/nginx-mcp.conf /etc/nginx/conf.d/mcp.conf
RUN rm -f /etc/nginx/sites-enabled/default

# 连接配置（profiles.yml）与记忆索引的持久化目录
RUN mkdir -p ${WREN_HOME}

# 默认启动 MCP HTTP 服务（nginx 监听 8082 对外，MCP 在容器内 127.0.0.1:8083）
EXPOSE 8082

ENTRYPOINT ["wren-entrypoint"]
