CREATE SCHEMA IF NOT EXISTS quantum_day_110;
DROP TABLE IF EXISTS quantum_day_110.repeater_segments;
CREATE TABLE quantum_day_110.repeater_segments(
  segment_no INTEGER PRIMARY KEY, link_success NUMERIC NOT NULL CHECK(link_success>0 AND link_success<=1),
  swap_success NUMERIC NOT NULL CHECK(swap_success>0 AND swap_success<=1)
);
INSERT INTO quantum_day_110.repeater_segments VALUES
(1,.75,.85),(2,.75,.85),(3,.75,.85),(4,.75,.85);
SELECT COUNT(*) AS segments,
       EXP(SUM(LN(link_success))) *
       EXP(SUM(LN(swap_success)) FILTER (WHERE segment_no < (SELECT MAX(segment_no) FROM quantum_day_110.repeater_segments)))
         AS estimated_end_to_end_success,
       ROUND(AVG(1/link_success),3) AS mean_attempts_per_link
FROM quantum_day_110.repeater_segments;
-- Assumes independent events, equal-duration operations, and no memory decoherence.