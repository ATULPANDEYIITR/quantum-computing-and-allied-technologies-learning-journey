/*
 * THRESHOLD THEOREM: QUANTUM ERROR THRESHOLDS
 *
 * PostgreSQL 14+
 *
 * Implements a relational workflow for:
 * - Quantum error-correcting code configurations
 * - Noise models
 * - Physical error measurements
 * - Theoretical error thresholds
 * - Concatenation levels
 * - Logical error estimates
 * - Monte Carlo experiments
 * - Resource budgets
 * - Threshold eligibility decisions
 * - Experiment audit history
 *
 * Recursive illustrative model:
 *
 *     p_(k+1) = A * p_k^2
 *
 *     p_threshold = 1 / A
 *
 * The model is an abstract recursive error bound.
 * It does not establish a hardware-specific threshold.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS quantum_threshold;

SET search_path TO quantum_threshold, public;

-- ---------------------------------------------------------
-- ENUMERATIONS
-- ---------------------------------------------------------

CREATE TYPE noise_model AS ENUM (
    'INDEPENDENT',
    'CORRELATED',
    'ERASURE',
    'DEPOLARIZING'
);

CREATE TYPE experiment_status AS ENUM (
    'CREATED',
    'VALIDATED',
    'RUNNING',
    'COMPLETED',
    'REJECTED',
    'FAILED'
);

CREATE TYPE governance_decision AS ENUM (
    'APPROVED',
    'REJECTED',
    'CONDITIONAL'
);

-- ---------------------------------------------------------
-- QUANTUM CODE CONFIGURATIONS
-- ---------------------------------------------------------

CREATE TABLE quantum_codes (
    code_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_name VARCHAR(150) NOT NULL UNIQUE,

    amplification_factor NUMERIC(18, 8) NOT NULL,

    code_distance INTEGER NOT NULL,

    physical_qubits BIGINT NOT NULL,

    overhead_factor NUMERIC(18, 8) NOT NULL,

    supported_noise_model noise_model NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_amplification
        CHECK (
            amplification_factor > 0
            AND amplification_factor <> 'NaN'::NUMERIC
            AND amplification_factor <> 'Infinity'::NUMERIC
        ),

    CONSTRAINT valid_code_distance
        CHECK (
            code_distance >= 3
            AND code_distance % 2 = 1
        ),

    CONSTRAINT valid_physical_qubits
        CHECK (physical_qubits > 0),

    CONSTRAINT valid_overhead
        CHECK (
            overhead_factor >= 1
            AND overhead_factor <> 'NaN'::NUMERIC
            AND overhead_factor <> 'Infinity'::NUMERIC
        )
);

CREATE INDEX idx_quantum_codes_noise
    ON quantum_codes(supported_noise_model);

-- ---------------------------------------------------------
-- ERROR MEASUREMENTS
-- ---------------------------------------------------------

CREATE TABLE physical_error_measurements (
    measurement_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES quantum_codes(code_id),

    physical_error_rate NUMERIC(24, 18) NOT NULL,

    measurement_source VARCHAR(150) NOT NULL,

    sample_count BIGINT NOT NULL,

    measured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_physical_probability
        CHECK (
            physical_error_rate BETWEEN 0 AND 1
            AND physical_error_rate <> 'NaN'::NUMERIC
            AND physical_error_rate <> 'Infinity'::NUMERIC
        ),

    CONSTRAINT valid_sample_count
        CHECK (sample_count > 0),

    CONSTRAINT valid_measurement_source
        CHECK (length(trim(measurement_source)) > 0)
);

CREATE INDEX idx_measurements_code_date
    ON physical_error_measurements(
        code_id,
        measured_at DESC
    );

-- ---------------------------------------------------------
-- EXPERIMENT DEFINITIONS
-- ---------------------------------------------------------

CREATE TABLE experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_name VARCHAR(180) NOT NULL,

    code_id BIGINT NOT NULL
        REFERENCES quantum_codes(code_id),

    measurement_id BIGINT NOT NULL
        REFERENCES physical_error_measurements(measurement_id),

    target_logical_error_rate NUMERIC(24, 18) NOT NULL,

    maximum_physical_qubits BIGINT NOT NULL,

    concatenation_levels INTEGER NOT NULL,

    noise_assumption noise_model NOT NULL,

    status experiment_status NOT NULL DEFAULT 'CREATED',

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_target_probability
        CHECK (
            target_logical_error_rate BETWEEN 0 AND 1
            AND target_logical_error_rate <> 'NaN'::NUMERIC
            AND target_logical_error_rate <> 'Infinity'::NUMERIC
        ),

    CONSTRAINT valid_resource_budget
        CHECK (maximum_physical_qubits > 0),

    CONSTRAINT valid_levels
        CHECK (concatenation_levels BETWEEN 0 AND 30),

    CONSTRAINT valid_experiment_name
        CHECK (length(trim(experiment_name)) > 0)
);

CREATE INDEX idx_experiments_status
    ON experiments(status, created_at DESC);

CREATE INDEX idx_experiments_code
    ON experiments(code_id);

-- ---------------------------------------------------------
-- LEVEL-BY-LEVEL ERROR MEASUREMENTS
-- ---------------------------------------------------------

CREATE TABLE logical_error_measurements (
    result_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    concatenation_level INTEGER NOT NULL,

    logical_error_rate NUMERIC(30, 24) NOT NULL,

    estimated_physical_qubits BIGINT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_experiment_level
        UNIQUE (
            experiment_id,
            concatenation_level
        ),

    CONSTRAINT valid_result_level
        CHECK (concatenation_level BETWEEN 0 AND 30),

    CONSTRAINT valid_logical_probability
        CHECK (
            logical_error_rate BETWEEN 0 AND 1
            AND logical_error_rate <> 'NaN'::NUMERIC
            AND logical_error_rate <> 'Infinity'::NUMERIC
        ),

    CONSTRAINT valid_estimated_qubits
        CHECK (estimated_physical_qubits > 0)
);

CREATE INDEX idx_logical_results_experiment
    ON logical_error_measurements(
        experiment_id,
        concatenation_level
    );

-- ---------------------------------------------------------
-- MONTE CARLO RESULTS
-- ---------------------------------------------------------

CREATE TABLE simulation_results (
    simulation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    trials BIGINT NOT NULL,

    failures BIGINT NOT NULL,

    observed_error_rate NUMERIC(24, 18) NOT NULL,

    theoretical_error_rate NUMERIC(24, 18) NOT NULL,

    random_seed BIGINT NOT NULL,

    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_trials
        CHECK (trials > 0),

    CONSTRAINT valid_failures
        CHECK (failures BETWEEN 0 AND trials),

    CONSTRAINT valid_observed_rate
        CHECK (
            observed_error_rate BETWEEN 0 AND 1
            AND observed_error_rate <> 'NaN'::NUMERIC
        ),

    CONSTRAINT valid_theoretical_rate
        CHECK (
            theoretical_error_rate BETWEEN 0 AND 1
            AND theoretical_error_rate <> 'NaN'::NUMERIC
        ),

    CONSTRAINT observed_rate_matches_counts
        CHECK (
            abs(
                observed_error_rate -
                failures::NUMERIC / trials
            ) < 0.000000000000000002
        )
);

CREATE INDEX idx_simulation_experiment
    ON simulation_results(experiment_id, executed_at DESC);

-- ---------------------------------------------------------
-- GOVERNANCE DECISIONS
-- ---------------------------------------------------------

CREATE TABLE threshold_decisions (
    decision_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id),

    decision governance_decision NOT NULL,

    below_threshold BOOLEAN NOT NULL,

    logical_error_within_budget BOOLEAN NOT NULL,

    resources_within_budget BOOLEAN NOT NULL,

    reason TEXT NOT NULL,

    decided_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_decision_reason
        CHECK (length(trim(reason)) > 0)
);

CREATE INDEX idx_decisions_experiment
    ON threshold_decisions(experiment_id, decided_at DESC);

-- ---------------------------------------------------------
-- THRESHOLD CALCULATION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION calculate_threshold(
    p_code_id BIGINT
)
RETURNS NUMERIC
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_factor NUMERIC;
BEGIN
    SELECT amplification_factor
    INTO v_factor
    FROM quantum_codes
    WHERE code_id = p_code_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Quantum code % does not exist',
            p_code_id;
    END IF;

    RETURN 1.0 / v_factor;
END;
$$;

-- ---------------------------------------------------------
-- RECURSIVE LOGICAL ERROR FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION calculate_logical_error(
    p_code_id BIGINT,
    p_physical_error NUMERIC,
    p_levels INTEGER
)
RETURNS NUMERIC
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_factor NUMERIC;
    v_probability NUMERIC;
    v_level INTEGER;
BEGIN
    IF p_physical_error IS NULL
       OR p_physical_error < 0
       OR p_physical_error > 1
       OR p_physical_error = 'NaN'::NUMERIC
       OR p_physical_error = 'Infinity'::NUMERIC
    THEN
        RAISE EXCEPTION
            'Invalid physical error probability';
    END IF;

    IF p_levels IS NULL OR p_levels < 0 OR p_levels > 30 THEN
        RAISE EXCEPTION
            'Concatenation levels must be between 0 and 30';
    END IF;

    SELECT amplification_factor
    INTO v_factor
    FROM quantum_codes
    WHERE code_id = p_code_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Quantum code % does not exist',
            p_code_id;
    END IF;

    v_probability := p_physical_error;

    FOR v_level IN 1..p_levels LOOP
        v_probability :=
            LEAST(
                1::NUMERIC,
                v_factor *
                v_probability *
                v_probability
            );

        IF v_probability = 0 THEN
            EXIT;
        END IF;
    END LOOP;

    RETURN v_probability;
END;
$$;

-- ---------------------------------------------------------
-- RESOURCE ESTIMATION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION estimate_physical_qubits(
    p_code_id BIGINT,
    p_levels INTEGER
)
RETURNS BIGINT
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_base BIGINT;
    v_factor NUMERIC;
    v_estimate NUMERIC;
BEGIN
    IF p_levels IS NULL OR p_levels < 0 OR p_levels > 30 THEN
        RAISE EXCEPTION 'Invalid concatenation level';
    END IF;

    SELECT physical_qubits, overhead_factor
    INTO v_base, v_factor
    FROM quantum_codes
    WHERE code_id = p_code_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Quantum code not found';
    END IF;

    v_estimate :=
        v_base * power(v_factor, p_levels);

    IF v_estimate > 9223372036854775807::NUMERIC THEN
        RAISE EXCEPTION
            'Physical resource estimate exceeds BIGINT range';
    END IF;

    RETURN CEIL(v_estimate)::BIGINT;
END;
$$;

-- ---------------------------------------------------------
-- EXPERIMENT VALIDATION TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_experiment_configuration()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_measurement_code BIGINT;
    v_experiment_code BIGINT;
BEGIN
    SELECT code_id
    INTO v_measurement_code
    FROM physical_error_measurements
    WHERE measurement_id = NEW.measurement_id;

    SELECT code_id
    INTO v_experiment_code
    FROM quantum_codes
    WHERE code_id = NEW.code_id;

    IF v_measurement_code IS DISTINCT FROM v_experiment_code THEN
        RAISE EXCEPTION
            'Measurement and experiment must reference the same quantum code';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_experiment
BEFORE INSERT OR UPDATE OF code_id, measurement_id
ON experiments
FOR EACH ROW
EXECUTE FUNCTION validate_experiment_configuration();

-- ---------------------------------------------------------
-- WORKFLOW STATE TRANSITION TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION enforce_experiment_transitions()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'CREATED'
            AND NEW.status IN ('VALIDATED', 'REJECTED', 'FAILED'))
        OR
        (OLD.status = 'VALIDATED'
            AND NEW.status IN ('RUNNING', 'REJECTED', 'FAILED'))
        OR
        (OLD.status = 'RUNNING'
            AND NEW.status IN ('COMPLETED', 'REJECTED', 'FAILED'))
    ) THEN
        RAISE EXCEPTION
            'Invalid experiment state transition: % -> %',
            OLD.status,
            NEW.status;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_experiment_transitions
BEFORE UPDATE OF status
ON experiments
FOR EACH ROW
EXECUTE FUNCTION enforce_experiment_transitions();

-- ---------------------------------------------------------
-- LEVEL MEASUREMENT GENERATION
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE generate_level_measurements(
    p_experiment_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_experiment experiments%ROWTYPE;
    v_measurement physical_error_measurements%ROWTYPE;
    v_probability NUMERIC;
    v_qubits BIGINT;
    v_level INTEGER;
    v_threshold NUMERIC;
BEGIN
    SELECT *
    INTO v_experiment
    FROM experiments
    WHERE experiment_id = p_experiment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment not found';
    END IF;

    IF v_experiment.status <> 'VALIDATED' THEN
        RAISE EXCEPTION
            'Experiment must be VALIDATED before processing';
    END IF;

    SELECT *
    INTO v_measurement
    FROM physical_error_measurements
    WHERE measurement_id = v_experiment.measurement_id;

    v_threshold := calculate_threshold(
        v_experiment.code_id
    );

    v_probability := v_measurement.physical_error_rate;

    v_qubits := estimate_physical_qubits(
        v_experiment.code_id,
        0
    );

    UPDATE experiments
    SET status = 'RUNNING'
    WHERE experiment_id = p_experiment_id;

    FOR v_level IN 0..v_experiment.concatenation_levels LOOP

        IF v_level > 0 THEN
            v_probability := calculate_logical_error(
                v_experiment.code_id,
                v_measurement.physical_error_rate,
                v_level
            );

            v_qubits := estimate_physical_qubits(
                v_experiment.code_id,
                v_level
            );
        END IF;

        INSERT INTO logical_error_measurements (
            experiment_id,
            concatenation_level,
            logical_error_rate,
            estimated_physical_qubits
        )
        VALUES (
            p_experiment_id,
            v_level,
            v_probability,
            v_qubits
        )
        ON CONFLICT (
            experiment_id,
            concatenation_level
        )
        DO UPDATE SET
            logical_error_rate = EXCLUDED.logical_error_rate,
            estimated_physical_qubits =
                EXCLUDED.estimated_physical_qubits,
            created_at = CURRENT_TIMESTAMP;

    END LOOP;

    UPDATE experiments
    SET status = 'COMPLETED'
    WHERE experiment_id = p_experiment_id;

END;
$$;

-- ---------------------------------------------------------
-- GOVERNANCE EVALUATION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_experiment(
    p_experiment_id BIGINT
)
RETURNS TABLE (
    decision governance_decision,
    reason TEXT,
    threshold NUMERIC,
    physical_error NUMERIC,
    logical_error NUMERIC,
    estimated_qubits BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_experiment experiments%ROWTYPE;
    v_code quantum_codes%ROWTYPE;
    v_measurement physical_error_measurements%ROWTYPE;
    v_logical NUMERIC;
    v_qubits BIGINT;
    v_threshold NUMERIC;
    v_below BOOLEAN;
    v_error_ok BOOLEAN;
    v_resource_ok BOOLEAN;
    v_decision governance_decision;
    v_reason TEXT;
BEGIN
    SELECT *
    INTO v_experiment
    FROM experiments
    WHERE experiment_id = p_experiment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment not found';
    END IF;

    SELECT *
    INTO v_code
    FROM quantum_codes
    WHERE code_id = v_experiment.code_id;

    SELECT *
    INTO v_measurement
    FROM physical_error_measurements
    WHERE measurement_id = v_experiment.measurement_id;

    SELECT logical_error_rate, estimated_physical_qubits
    INTO v_logical, v_qubits
    FROM logical_error_measurements
    WHERE experiment_id = p_experiment_id
      AND concatenation_level =
          v_experiment.concatenation_levels;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Logical error measurements have not been generated';
    END IF;

    v_threshold := 1.0 / v_code.amplification_factor;

    v_below :=
        v_measurement.physical_error_rate < v_threshold;

    v_error_ok :=
        v_logical <= v_experiment.target_logical_error_rate;

    v_resource_ok :=
        v_qubits <= v_experiment.maximum_physical_qubits;

    IF NOT v_below THEN
        v_decision := 'REJECTED';
        v_reason := 'Physical error rate does not satisfy threshold';

    ELSIF NOT v_error_ok THEN
        v_decision := 'REJECTED';
        v_reason := 'Logical error rate exceeds error budget';

    ELSIF NOT v_resource_ok THEN
        v_decision := 'REJECTED';
        v_reason := 'Physical qubit resource budget exceeded';

    ELSIF v_experiment.noise_assumption = 'CORRELATED' THEN
        v_decision := 'CONDITIONAL';
        v_reason :=
            'Correlated noise requires independent model validation';

    ELSIF v_code.supported_noise_model <>
          v_experiment.noise_assumption THEN
        v_decision := 'REJECTED';
        v_reason := 'Configured noise model mismatch';

    ELSE
        v_decision := 'APPROVED';
        v_reason :=
            'Threshold, logical error, and resource requirements satisfied';
    END IF;

    INSERT INTO threshold_decisions (
        experiment_id,
        decision,
        below_threshold,
        logical_error_within_budget,
        resources_within_budget,
        reason
    )
    VALUES (
        p_experiment_id,
        v_decision,
        v_below,
        v_error_ok,
        v_resource_ok,
        v_reason
    );

    RETURN QUERY
    SELECT
        v_decision,
        v_reason,
        v_threshold,
        v_measurement.physical_error_rate,
        v_logical,
        v_qubits;
END;
$$;

-- ---------------------------------------------------------
-- REPORTING VIEW
-- ---------------------------------------------------------

CREATE OR REPLACE VIEW threshold_experiment_report AS
SELECT
    e.experiment_id,
    e.experiment_name,
    q.code_name,
    q.supported_noise_model,
    e.noise_assumption,
    m.physical_error_rate,
    1.0 / q.amplification_factor AS theoretical_threshold,
    m.physical_error_rate <
        1.0 / q.amplification_factor AS below_threshold,
    e.concatenation_levels,
    l.logical_error_rate,
    l.estimated_physical_qubits,
    e.target_logical_error_rate,
    e.status,
    d.decision,
    d.reason,
    e.created_at

FROM experiments e

JOIN quantum_codes q
    ON q.code_id = e.code_id

JOIN physical_error_measurements m
    ON m.measurement_id = e.measurement_id

LEFT JOIN logical_error_measurements l
    ON l.experiment_id = e.experiment_id
   AND l.concatenation_level = e.concatenation_levels

LEFT JOIN LATERAL (
    SELECT decision, reason
    FROM threshold_decisions td
    WHERE td.experiment_id = e.experiment_id
    ORDER BY decided_at DESC
    LIMIT 1
) d ON TRUE;

-- ---------------------------------------------------------
-- SAMPLE QUANTUM CODE CONFIGURATIONS
-- ---------------------------------------------------------

INSERT INTO quantum_codes (
    code_name,
    amplification_factor,
    code_distance,
    physical_qubits,
    overhead_factor,
    supported_noise_model
)
VALUES
(
    'Illustrative Concatenated Code A',
    100,
    3,
    5,
    5,
    'INDEPENDENT'
),
(
    'Illustrative Concatenated Code B',
    150,
    5,
    25,
    7,
    'INDEPENDENT'
),
(
    'Correlated Noise Research Configuration',
    80,
    5,
    25,
    8,
    'CORRELATED'
);

-- ---------------------------------------------------------
-- SAMPLE PHYSICAL ERROR MEASUREMENTS
-- ---------------------------------------------------------

INSERT INTO physical_error_measurements (
    code_id,
    physical_error_rate,
    measurement_source,
    sample_count
)
SELECT
    code_id,
    0.001,
    'Laboratory Calibration Dataset',
    1000000
FROM quantum_codes
WHERE code_name = 'Illustrative Concatenated Code A';

INSERT INTO physical_error_measurements (
    code_id,
    physical_error_rate,
    measurement_source,
    sample_count
)
SELECT
    code_id,
    0.01,
    'High Noise Stress Test',
    500000
FROM quantum_codes
WHERE code_name = 'Illustrative Concatenated Code A';

INSERT INTO physical_error_measurements (
    code_id,
    physical_error_rate,
    measurement_source,
    sample_count
)
SELECT
    code_id,
    0.002,
    'Independent Noise Benchmark',
    750000
FROM quantum_codes
WHERE code_name = 'Illustrative Concatenated Code B';

-- ---------------------------------------------------------
-- SAMPLE EXPERIMENTS
-- ---------------------------------------------------------

INSERT INTO experiments (
    experiment_name,
    code_id,
    measurement_id,
    target_logical_error_rate,
    maximum_physical_qubits,
    concatenation_levels,
    noise_assumption
)
SELECT
    'Low Error Rate Threshold Experiment',
    q.code_id,
    m.measurement_id,
    0.000000000001,
    100000,
    3,
    'INDEPENDENT'
FROM quantum_codes q
JOIN physical_error_measurements m
    ON m.code_id = q.code_id
WHERE q.code_name = 'Illustrative Concatenated Code A'
  AND m.measurement_source = 'Laboratory Calibration Dataset';

INSERT INTO experiments (
    experiment_name,
    code_id,
    measurement_id,
    target_logical_error_rate,
    maximum_physical_qubits,
    concatenation_levels,
    noise_assumption
)
SELECT
    'Above Threshold Stress Experiment',
    q.code_id,
    m.measurement_id,
    0.000000000001,
    100000,
    3,
    'INDEPENDENT'
FROM quantum_codes q
JOIN physical_error_measurements m
    ON m.code_id = q.code_id
WHERE q.code_name = 'Illustrative Concatenated Code A'
  AND m.measurement_source = 'High Noise Stress Test';

-- ---------------------------------------------------------
-- TRANSACTIONAL EXPERIMENT EXECUTION
-- ---------------------------------------------------------

DO $$
DECLARE
    v_experiment_id BIGINT;
BEGIN
    FOR v_experiment_id IN
        SELECT experiment_id
        FROM experiments
        ORDER BY experiment_id
    LOOP
        UPDATE experiments
        SET status = 'VALIDATED'
        WHERE experiment_id = v_experiment_id
          AND status = 'CREATED';

        CALL generate_level_measurements(
            v_experiment_id
        );

        PERFORM *
        FROM evaluate_experiment(
            v_experiment_id
        );

    END LOOP;
END;
$$;

COMMIT;

-- ---------------------------------------------------------
-- RETRIEVAL: COMPLETE THRESHOLD REPORT
-- ---------------------------------------------------------

SELECT *
FROM threshold_experiment_report
ORDER BY experiment_id;

-- ---------------------------------------------------------
-- RETRIEVAL: THRESHOLD VALUES FOR ALL CODES
-- ---------------------------------------------------------

SELECT
    code_name,
    amplification_factor,
    1.0 / amplification_factor AS theoretical_threshold,
    supported_noise_model
FROM quantum_codes
ORDER BY theoretical_threshold DESC;

-- ---------------------------------------------------------
-- VALIDATION: PHYSICAL ERROR RATE AGAINST THRESHOLD
-- ---------------------------------------------------------

SELECT
    q.code_name,
    m.measurement_source,
    m.physical_error_rate,
    calculate_threshold(q.code_id) AS threshold,
    CASE
        WHEN m.physical_error_rate <
             calculate_threshold(q.code_id)
        THEN 'BELOW THRESHOLD'
        WHEN m.physical_error_rate =
             calculate_threshold(q.code_id)
        THEN 'AT THRESHOLD'
        ELSE 'ABOVE THRESHOLD'
    END AS classification
FROM physical_error_measurements m
JOIN quantum_codes q
    ON q.code_id = m.code_id
ORDER BY q.code_name, m.measured_at;

-- ---------------------------------------------------------
-- EVALUATION: LOGICAL ERROR SUPPRESSION
-- ---------------------------------------------------------

SELECT
    e.experiment_name,
    l.concatenation_level,
    l.logical_error_rate,
    LAG(l.logical_error_rate) OVER (
        PARTITION BY e.experiment_id
        ORDER BY l.concatenation_level
    ) AS previous_level_error,
    l.estimated_physical_qubits
FROM logical_error_measurements l
JOIN experiments e
    ON e.experiment_id = l.experiment_id
ORDER BY e.experiment_id, l.concatenation_level;

-- ---------------------------------------------------------
-- AGGREGATION: AVERAGE LOGICAL ERROR BY CODE
-- ---------------------------------------------------------

SELECT
    q.code_name,
    COUNT(DISTINCT e.experiment_id) AS experiment_count,
    AVG(l.logical_error_rate) AS average_logical_error,
    MIN(l.logical_error_rate) AS minimum_logical_error,
    MAX(l.logical_error_rate) AS maximum_logical_error
FROM quantum_codes q
JOIN experiments e
    ON e.code_id = q.code_id
JOIN logical_error_measurements l
    ON l.experiment_id = e.experiment_id
GROUP BY q.code_id, q.code_name
ORDER BY average_logical_error;

-- ---------------------------------------------------------
-- REPORTING: GOVERNANCE DECISIONS
-- ---------------------------------------------------------

SELECT
    decision,
    COUNT(*) AS decision_count
FROM threshold_decisions
GROUP BY decision
ORDER BY decision;

-- ---------------------------------------------------------
-- CTE: BEST RESOURCE-ELIGIBLE CONFIGURATIONS
-- ---------------------------------------------------------

WITH eligible AS (
    SELECT
        experiment_id,
        experiment_name,
        code_name,
        physical_error_rate,
        theoretical_threshold,
        logical_error_rate,
        estimated_physical_qubits,
        target_logical_error_rate,
        decision
    FROM threshold_experiment_report
    WHERE below_threshold = TRUE
      AND logical_error_rate <= target_logical_error_rate
      AND decision = 'APPROVED'
)
SELECT *
FROM eligible
ORDER BY
    estimated_physical_qubits,
    logical_error_rate;

-- ---------------------------------------------------------
-- WORKFLOW: ERROR PROGRESSION FOR A SPECIFIC CODE
-- ---------------------------------------------------------

SELECT
    l.experiment_id,
    l.concatenation_level,
    l.logical_error_rate,
    l.estimated_physical_qubits
FROM logical_error_measurements l
WHERE l.experiment_id = (
    SELECT MIN(experiment_id)
    FROM experiments
)
ORDER BY l.concatenation_level;

-- ---------------------------------------------------------
-- FAILURE CASE: INVALID PHYSICAL ERROR RATE
--
-- The following statement intentionally violates a CHECK
-- constraint and is therefore not executed automatically.
--
-- INSERT INTO physical_error_measurements (
--     code_id, physical_error_rate, measurement_source, sample_count
-- ) VALUES (1, 1.5, 'Invalid Test', 100);
--
-- FAILURE CASE: INVALID WORKFLOW TRANSITION
--
-- UPDATE experiments
-- SET status = 'COMPLETED'
-- WHERE experiment_id = 1
--   AND status = 'CREATED';
--
-- The transition trigger rejects this operation.
-- ---------------------------------------------------------

RESET search_path;
