---
nl: 重点人员陈鹏（抢夺/两抢前科，personid MOCKTJ01d9ef284a224ae38128a676fc39c82c）周边2公里视频点位
sql: SELECT s.sbmc, s.sbbh, s.azdz, s.sbzt, round(ST_Distance(p.geom::geography, s.geom::geography)::numeric,
  1) AS dist_m FROM v_zy_qzyx_spdw s JOIN mv_zy_sqzs_zdry p ON ST_DWithin(p.geom::geography,
  s.geom::geography, 2000) WHERE p.id = 'MOCKTJ01d9ef284a224ae38128a676fc39c82c' ORDER
  BY dist_m ASC
source: user
---
