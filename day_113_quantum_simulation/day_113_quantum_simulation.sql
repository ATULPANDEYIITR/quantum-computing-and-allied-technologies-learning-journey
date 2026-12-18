CREATE SCHEMA IF NOT EXISTS quantum_day_113;
DROP TABLE IF EXISTS quantum_day_113.simulation_runs;
CREATE TABLE quantum_day_113.simulation_runs(
 run_id INTEGER PRIMARY KEY, coefficient_x NUMERIC NOT NULL, coefficient_z NUMERIC NOT NULL,
 evolution_time NUMERIC NOT NULL CHECK(evolution_time>=0), trotter_steps INTEGER NOT NULL CHECK(trotter_steps>0),
 state_fidelity NUMERIC NOT NULL CHECK(state_fidelity BETWEEN 0 AND 1)
);
INSERT INTO quantum_day_113.simulation_runs VALUES
 (1,.7,1.2,1,10,.9991),(2,.7,1.2,1,20,.9998),(3,.7,1.2,1,40,.99995),(4,.7,1.2,1,80,.99999);
SELECT trotter_steps,state_fidelity,1-state_fidelity AS infidelity
FROM quantum_day_113.simulation_runs ORDER BY trotter_steps;
-- Illustrative records. Recompute fidelity from the statevectors for experimental data.