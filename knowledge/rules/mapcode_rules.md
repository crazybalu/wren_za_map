# 警务要素一张图（mapcode）业务规则

## MDL 范围
- 本 MDL 仅覆盖"警务要素一张图"产品的地图上图资源：由 mapcode.b_common_map_zy 表中 zyywmc 非空且 zxzt='0'（未注销）配置对应的 11 个视图/表/物化视图，全部位于 mapcode schema。
- 资源分类（来自 b_common_map_zy_fz）：智感设备（视频点位 v_zy_qzyx_spdw、门禁设备 v_zy_qzyx_mjsb、安保 v_zy_qzyx_ab、勤务督导 v_zy_qzyx_qwbb、巡组 v_zy_qzyx_mj）、人员（居住人员 mv_zy_sqzs_jzry、重点人员 mv_zy_sqzs_zdry）、场所（楼栋信息 v_zy_qzyx_ldxx、5G停车场信息 v_py_car_tcccrkxx）、预警（预警信息 v_zy_qzyx_yjry）。v_zy_qzyx_tjxx（套间）无分类、不上图，用于详情与关联查询。

## 坐标与空间字段
- lon/lat 为经纬度，多数模型中为 VARCHAR 字符串，数值比较或计算前需 CAST 为数值；v_py_car_tcccrkxx 中为 DECIMAL。
- geom 为 PostGIS 几何字段（SRID=4326）；geom_3857 为 Web 墨卡托投影（SRID=3857），供地图渲染使用。
- sfjp：是否纠偏标记，'1'=已做火星坐标纠偏，'0'=未纠偏。

## 通用代码字段约定
- pcsdm=派出所代码、sqdm=社区代码、wgdm=网格代码、xzjddm=乡镇街道代码、sjgsdwdm=数据归属单位代码；对应的 *mc 字段为名称。
- searchtext 为多字段拼接的模糊搜索串，用于前端关键字检索。
- 人员模型（mv_zy_sqzs_jzry / mv_zy_sqzs_zdry）通过 ldid 关联楼栋（v_zy_qzyx_ldxx.id）、通过 suiteid 关联套间（v_zy_qzyx_tjxx.tjid）。
- mv_zy_sqzs_zdry.zdrybs 为重点人员类型标识，可含多个类型（如：七类重点人、刑事犯罪前科人员）。

## 强制查询规则：数据归属单位代码（sjgsdwdm）
- 以下 9 个模型含 sjgsdwdm 字段：v_zy_qzyx_spdw、v_zy_qzyx_mjsb、v_zy_qzyx_ab、v_zy_qzyx_qwbb、v_zy_qzyx_mj、v_zy_qzyx_yjry、v_zy_qzyx_ldxx、mv_zy_sqzs_jzry、mv_zy_sqzs_zdry。对这些模型的任何查询（含 COUNT、统计、明细、关联查询）都必须强制附加数据归属单位代码过滤条件，不得省略。
- 过滤方式为前缀模糊匹配：`sjgsdwdm LIKE '<前缀>%'`，前缀由用户在提问中提供（如用户说 4401，则写 `sjgsdwdm LIKE '4401%'`）。
- 若查询涉及多个含 sjgsdwdm 的模型（含 JOIN），每个模型都需附加各自的 sjgsdwdm 过滤条件。
- 若用户未提供前缀，必须先询问用户数据归属单位代码前缀，不得生成不带该条件的 SQL。
- 不含 sjgsdwdm 的模型（v_py_car_tcccrkxx、v_zy_qzyx_tjxx）不适用此规则。

## 数据口径
- mv_zy_sqzs_jzry（约 244 万行）与 mv_zy_sqzs_zdry（约 3.5 万行）为物化视图，数据按批次刷新（bs 字段为批次标识）。
