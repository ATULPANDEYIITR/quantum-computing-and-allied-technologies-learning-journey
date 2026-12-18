CREATE SCHEMA IF NOT EXISTS quantum_day_118;
DROP TABLE IF EXISTS quantum_day_118.rb_observations;
CREATE TABLE quantum_day_118.rb_observations(sequence_length INTEGER PRIMARY KEY CHECK(sequence_length>0),
 survival_probability NUMERIC NOT NULL CHECK(survival_probability BETWEEN .5 AND 1));
INSERT INTO quantum_day_118.rb_observations VALUES (2,.9657),(4,.9373),(8,.8922),(16,.8165),(32,.7110);
WITH transformed AS (
 SELECT sequence_length::numeric AS m,LN(survival_probability-.5) AS log_decay FROM quantum_day_118.rb_observations
), means AS (SELECT AVG(m) mx,AVG(log_decay) my FROM transformed),
fit AS (SELECT SUM((m-mx)*(log_decay-my))/NULLIF(SUM((m-mx)*(m-mx)),0) AS slope FROM transformed CROSS JOIN means)
SELECT EXP(slope) AS decay_parameter_p,(1-EXP(slope))/2 AS single_qubit_infidelity_proxy FROM fit;
-- Demonstration fit only. A real randomized-benchmarking study requires repeated samples and uncertainty analysis.