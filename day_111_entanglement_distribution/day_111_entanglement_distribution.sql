CREATE SCHEMA IF NOT EXISTS quantum_day_111;
DROP TABLE IF EXISTS quantum_day_111.bell_links;
CREATE TABLE quantum_day_111.bell_links(
  link_id INTEGER PRIMARY KEY, bell_fidelity NUMERIC NOT NULL CHECK(bell_fidelity BETWEEN .25 AND 1)
);
INSERT INTO quantum_day_111.bell_links VALUES (1,.96),(2,.94),(3,.97);
WITH visibility AS (
 SELECT link_id,(4*bell_fidelity-1)/3 AS v FROM quantum_day_111.bell_links
), combined AS (
 SELECT EXP(SUM(LN(v))) AS total_visibility FROM visibility
)
SELECT ROUND(((1+3*total_visibility)/4)::numeric,5) AS end_to_end_fidelity,
       ((1+3*total_visibility)/4) > .5 AS entangled_by_werner_test
FROM combined;
-- Idealized swapping; real networks must model gate, memory, and measurement errors.