CREATE SCHEMA IF NOT EXISTS quantum_day_112;
DROP TABLE IF EXISTS quantum_day_112.network_links;
CREATE TABLE quantum_day_112.network_links(
  source_node TEXT NOT NULL, target_node TEXT NOT NULL, latency_ms NUMERIC NOT NULL CHECK(latency_ms>0),
  fidelity NUMERIC NOT NULL CHECK(fidelity>0 AND fidelity<=1),
  PRIMARY KEY(source_node,target_node)
);
INSERT INTO quantum_day_112.network_links VALUES
('A','B',12,.98),('B','A',12,.98),('A','C',20,.995),('C','A',20,.995),
('B','D',15,.97),('D','B',15,.97),('C','D',9,.96),('D','C',9,.96);
WITH RECURSIVE routes(node,path,latency,fidelity,cost) AS (
 SELECT 'A'::text, ARRAY['A']::text[], 0::numeric, 1::numeric, 0::numeric
 UNION ALL
 SELECT e.target_node, r.path||e.target_node, r.latency+e.latency_ms,
        r.fidelity*e.fidelity, r.cost+.03*e.latency_ms-LN(e.fidelity)
 FROM routes r JOIN quantum_day_112.network_links e ON e.source_node=r.node
 WHERE NOT e.target_node=ANY(r.path) AND CARDINALITY(r.path)<8
)
SELECT path,latency AS latency_ms,fidelity,cost FROM routes WHERE node='D'
ORDER BY cost LIMIT 1;