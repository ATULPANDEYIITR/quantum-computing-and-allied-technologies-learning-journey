CREATE SCHEMA IF NOT EXISTS quantum_day_115;
DROP TABLE IF EXISTS quantum_day_115.graph_edges;
CREATE TABLE quantum_day_115.graph_edges(u INTEGER NOT NULL,v INTEGER NOT NULL,weight NUMERIC NOT NULL CHECK(weight>0),PRIMARY KEY(u,v),CHECK(u<v));
INSERT INTO quantum_day_115.graph_edges VALUES (0,1,1),(1,2,1),(0,2,1);
WITH RECURSIVE bitstrings(mask,bit_count) AS (
 SELECT 0,3 UNION ALL SELECT mask+1,3 FROM bitstrings WHERE mask<7
), cuts AS (
 SELECT mask,COALESCE(SUM(e.weight) FILTER(WHERE ((mask>>e.u)&1)<>((mask>>e.v)&1)),0) AS cut_weight
 FROM bitstrings CROSS JOIN quantum_day_115.graph_edges e GROUP BY mask
)
SELECT mask,cut_weight FROM cuts ORDER BY cut_weight DESC,mask LIMIT 1;
-- SQL computes the classical objective and optimum; the p=1 statevector circuit is implemented in the language files.