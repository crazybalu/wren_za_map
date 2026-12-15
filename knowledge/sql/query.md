---
nl: 各派出所有多少重点人员数据
sql: "SELECT \n    T.pcsdm AS 派出所代码,\n    T.pcsmc AS 派出所名称,\n    COUNT(*) AS 重点人员数量\n\
  FROM mv_zy_sqzs_zdry T\nWHERE T.sjgsdwdm LIKE '4401%'\nGROUP BY T.pcsdm, T.pcsmc\n\
  ORDER BY 重点人员数量 DESC"
source: user
tags:
- 重点人员统计
- 派出所
- 数据归属单位过滤
---
