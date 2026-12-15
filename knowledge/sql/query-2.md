---
nl: 每个所分别有多少个居住人员
sql: "SELECT \n    pcsdm AS 派出所代码,\n    pcsmc AS 派出所名称,\n    COUNT(*) AS 居住人员数量\n\
  FROM mv_zy_sqzs_jzry\nWHERE sjgsdwdm LIKE '4401%'\nGROUP BY pcsdm, pcsmc\nORDER\
  \ BY 居住人员数量 DESC"
source: user
tags:
- 居住人员统计
- 派出所
- 数据归属单位过滤
---
