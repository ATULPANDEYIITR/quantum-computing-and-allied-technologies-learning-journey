CREATE SCHEMA IF NOT EXISTS quantum_day_120;
DROP TABLE IF EXISTS quantum_day_120.candidate_links;
CREATE TABLE quantum_day_120.candidate_links(
 node_u INTEGER NOT NULL,node_v INTEGER NOT NULL,link_value NUMERIC NOT NULL CHECK(link_value>0),
 PRIMARY KEY(node_u,node_v),CHECK(node_u<node_v)
);
INSERT INTO quantum_day_120.candidate_links VALUES
(0,1,2),(1,2,1),(2,3,2),(0,3,1),(0,2,1);
WITH RECURSIVE bitstrings(mask) AS (
 SELECT 0 UNION ALL SELECT mask+1 FROM bitstrings WHERE mask<15
), objective AS (
 SELECT b.mask,COALESCE(SUM(e.link_value) FILTER(
   WHERE ((b.mask >> e.node_u)&1)<>((b.mask >> e.node_v)&1)),0) AS cut_value
 FROM bitstrings b CROSS JOIN quantum_day_120.candidate_links e GROUP BY b.mask
)
SELECT mask,LPAD(mask::bit(4)::text,4,'0') AS partition,cut_value
FROM objective ORDER BY cut_value DESC,mask LIMIT 5;
-- Exact classical objective baseline. Compare it with the QAOA distribution in the language implementations.