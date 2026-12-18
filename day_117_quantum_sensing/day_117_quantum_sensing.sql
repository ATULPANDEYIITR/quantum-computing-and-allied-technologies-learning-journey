CREATE SCHEMA IF NOT EXISTS quantum_day_117;
DROP TABLE IF EXISTS quantum_day_117.phase_measurements;
CREATE TABLE quantum_day_117.phase_measurements(
 run_id INTEGER PRIMARY KEY, true_phase NUMERIC NOT NULL,
 total_shots INTEGER NOT NULL CHECK(total_shots>0),
 measured_ones INTEGER NOT NULL CHECK(measured_ones BETWEEN 0 AND total_shots)
);
INSERT INTO quantum_day_117.phase_measurements VALUES (1,.20,5000,2998),(2,.20,10000,5985),(3,.20,20000,11918);
SELECT run_id,total_shots,measured_ones,
 measured_ones::numeric/total_shots AS observed_probability,
 ASIN(GREATEST(-1.0,LEAST(1.0,2.0*measured_ones/total_shots-1.0))) AS estimated_phase,
 1/SQRT(total_shots::numeric) AS quadrature_shot_noise_scale
FROM quantum_day_117.phase_measurements ORDER BY total_shots;
-- Example measurement counts are illustrative; a real experiment needs calibration and noise characterization.