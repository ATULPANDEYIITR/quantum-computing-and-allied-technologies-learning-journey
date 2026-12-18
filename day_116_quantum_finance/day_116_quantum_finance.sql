CREATE SCHEMA IF NOT EXISTS quantum_day_116;
DROP TABLE IF EXISTS quantum_day_116.assets;
CREATE TABLE quantum_day_116.assets(asset_id INTEGER PRIMARY KEY,name TEXT NOT NULL,capital_cost NUMERIC NOT NULL CHECK(capital_cost>=0),expected_return NUMERIC NOT NULL);
INSERT INTO quantum_day_116.assets VALUES(1,'QTech',40,.14),(2,'Photonics',30,.12),(3,'Cryo',20,.10),(4,'Sensors',25,.11);
-- The matrix is symmetric; values are illustrative covariance proxies.
DROP TABLE IF EXISTS quantum_day_116.covariance;
CREATE TABLE quantum_day_116.covariance(asset_i INTEGER REFERENCES quantum_day_116.assets,asset_j INTEGER REFERENCES quantum_day_116.assets,covariance NUMERIC NOT NULL,PRIMARY KEY(asset_i,asset_j));
INSERT INTO quantum_day_116.covariance VALUES
(1,1,.040),(1,2,.012),(1,3,.010),(1,4,.008),
(2,1,.012),(2,2,.035),(2,3,.009),(2,4,.007),
(3,1,.010),(3,2,.009),(3,3,.025),(3,4,.006),
(4,1,.008),(4,2,.007),(4,3,.006),(4,4,.030);
WITH selections AS (
 SELECT mask,ARRAY(SELECT asset_id FROM quantum_day_116.assets WHERE (mask & (1 << (asset_id-1)))<>0) AS chosen
 FROM generate_series(1,15) mask
), metrics AS (
 SELECT s.mask,s.chosen,
  (SELECT SUM(a.capital_cost) FROM quantum_day_116.assets a WHERE (s.mask & (1 << (a.asset_id-1)))<>0) AS spend,
  (SELECT SUM(a.expected_return) FROM quantum_day_116.assets a WHERE (s.mask & (1 << (a.asset_id-1)))<>0) AS expected_return,
  (SELECT SUM(c.covariance) FROM quantum_day_116.covariance c
   WHERE (s.mask & (1 << (c.asset_i-1)))<>0 AND (s.mask & (1 << (c.asset_j-1)))<>0) AS variance
 FROM selections s
)
SELECT chosen,spend,expected_return,variance,expected_return-1.5*variance AS risk_adjusted_objective
FROM metrics WHERE spend<=70 ORDER BY risk_adjusted_objective DESC LIMIT 1;
-- Exhaustive classical baseline for a small binary optimization problem; synthetic data, not investment advice.