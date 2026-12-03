-- ============================================================
-- THREE-QUBIT PHASE-FLIP QUANTUM ERROR-CORRECTION WORKFLOW
-- PostgreSQL 15+
--
-- Models:
--   Quantum experiments
--   Three-qubit code configurations
--   Logical quantum states
--   Physical phase errors
--   Stabilizer measurements
--   Syndrome decoding
--   Recovery operations
--   Experiment evaluation
--   Logical fidelity reporting
--
-- The database stores experiment records and measurement
-- outcomes. It does not execute quantum gates or replace
-- a physical quantum processor.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS quantum_qec;

SET search_path TO quantum_qec, public;

-- ------------------------------------------------------------
-- ENUMERATED DOMAIN TYPES
-- ------------------------------------------------------------

CREATE TYPE experiment_status AS ENUM (
    'CREATED',
    'ENCODED',
    'NOISE_APPLIED',
    'MEASURED',
    'RECOVERED',
    'COMPLETED',
    'FAILED'
);

CREATE TYPE physical_error_type AS ENUM (
    'NONE',
    'PHASE_FLIP'
);

CREATE TYPE measurement_result AS ENUM (
    'POSITIVE',
    'NEGATIVE'
);

CREATE TYPE recovery_status AS ENUM (
    'NOT_REQUIRED',
    'CORRECTED',
    'UNCORRECTABLE',
    'FAILED'
);

CREATE TYPE experiment_mode AS ENUM (
    'NO_ERROR',
    'SINGLE_ERROR',
    'MULTIPLE_ERRORS',
    'STOCHASTIC_NOISE'
);

-- ------------------------------------------------------------
-- REPOSITORY OF QUANTUM CODE CONFIGURATIONS
-- ------------------------------------------------------------

CREATE TABLE code_configurations (
    configuration_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    code_name VARCHAR(120) NOT NULL UNIQUE,

    physical_qubits SMALLINT NOT NULL DEFAULT 3,

    logical_qubits SMALLINT NOT NULL DEFAULT 1,

    distance SMALLINT NOT NULL DEFAULT 3,

    error_model VARCHAR(50) NOT NULL
        DEFAULT 'PHASE_FLIP',

    stabilizers JSONB NOT NULL,

    logical_zero_description TEXT NOT NULL,

    logical_one_description TEXT NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_qubit_count
        CHECK (physical_qubits = 3),

    CONSTRAINT valid_logical_count
        CHECK (logical_qubits = 1),

    CONSTRAINT valid_distance
        CHECK (distance = 3),

    CONSTRAINT valid_error_model
        CHECK (error_model = 'PHASE_FLIP'),

    CONSTRAINT valid_stabilizers
        CHECK (jsonb_typeof(stabilizers) = 'array')
);

INSERT INTO code_configurations (
    code_name,
    stabilizers,
    logical_zero_description,
    logical_one_description
)
VALUES (
    'THREE_QUBIT_PHASE_FLIP',
    '[
        {"name":"S1","operator":"X0X1"},
        {"name":"S2","operator":"X1X2"}
    ]'::jsonb,
    '|+++>',
    '|--->'
);

-- ------------------------------------------------------------
-- QUANTUM EXPERIMENTS
-- ------------------------------------------------------------

CREATE TABLE experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    configuration_id BIGINT NOT NULL
        REFERENCES code_configurations(configuration_id),

    experiment_name VARCHAR(150) NOT NULL,

    mode experiment_mode NOT NULL,

    status experiment_status NOT NULL DEFAULT 'CREATED',

    alpha_real DOUBLE PRECISION NOT NULL DEFAULT 1.0,

    alpha_imag DOUBLE PRECISION NOT NULL DEFAULT 0.0,

    beta_real DOUBLE PRECISION NOT NULL DEFAULT 0.0,

    beta_imag DOUBLE PRECISION NOT NULL DEFAULT 0.0,

    physical_error_probability DOUBLE PRECISION NOT NULL DEFAULT 0.0,

    random_seed BIGINT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    completed_at TIMESTAMPTZ,

    failure_reason TEXT,

    CONSTRAINT valid_noise_probability
        CHECK (
            physical_error_probability >= 0
            AND physical_error_probability <= 1
        ),

    CONSTRAINT finite_logical_amplitudes
        CHECK (
            alpha_real NOT IN (
                'Infinity'::float8,
                '-Infinity'::float8,
                'NaN'::float8
            )
            AND alpha_imag NOT IN (
                'Infinity'::float8,
                '-Infinity'::float8,
                'NaN'::float8
            )
            AND beta_real NOT IN (
                'Infinity'::float8,
                '-Infinity'::float8,
                'NaN'::float8
            )
            AND beta_imag NOT IN (
                'Infinity'::float8,
                '-Infinity'::float8,
                'NaN'::float8
            )
        ),

    CONSTRAINT valid_logical_state
        CHECK (
            abs(
                alpha_real * alpha_real +
                alpha_imag * alpha_imag +
                beta_real * beta_real +
                beta_imag * beta_imag - 1.0
            ) < 0.000001
        ),

    CONSTRAINT valid_completion_time
        CHECK (
            completed_at IS NULL
            OR completed_at >= created_at
        )
);

CREATE INDEX idx_experiments_configuration
    ON experiments(configuration_id, created_at DESC);

CREATE INDEX idx_experiments_status
    ON experiments(status, created_at DESC);

CREATE INDEX idx_experiments_mode
    ON experiments(mode);

-- ------------------------------------------------------------
-- PHYSICAL QUBITS
-- ------------------------------------------------------------

CREATE TABLE physical_qubits (
    qubit_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    qubit_index SMALLINT NOT NULL,

    error_type physical_error_type NOT NULL DEFAULT 'NONE',

    error_detected BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (experiment_id, qubit_index),

    CONSTRAINT valid_qubit_index
        CHECK (qubit_index BETWEEN 0 AND 2)
);

-- ------------------------------------------------------------
-- PHYSICAL ERROR EVENTS
-- ------------------------------------------------------------

CREATE TABLE error_events (
    error_event_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    qubit_index SMALLINT NOT NULL,

    error_type physical_error_type NOT NULL,

    probability DOUBLE PRECISION NOT NULL,

    injected_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (experiment_id, qubit_index),

    CONSTRAINT valid_error_qubit
        CHECK (qubit_index BETWEEN 0 AND 2),

    CONSTRAINT valid_event_probability
        CHECK (probability BETWEEN 0 AND 1),

    CONSTRAINT phase_error_required
        CHECK (error_type = 'PHASE_FLIP')
);

CREATE INDEX idx_error_events_experiment
    ON error_events(experiment_id, qubit_index);

-- ------------------------------------------------------------
-- STABILIZER MEASUREMENTS
-- ------------------------------------------------------------

CREATE TABLE stabilizer_measurements (
    measurement_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    stabilizer_name VARCHAR(10) NOT NULL,

    operator_expression VARCHAR(20) NOT NULL,

    outcome measurement_result NOT NULL,

    measurement_round INTEGER NOT NULL DEFAULT 1,

    measured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (
        experiment_id,
        measurement_round,
        stabilizer_name
    ),

    CONSTRAINT valid_stabilizer_name
        CHECK (stabilizer_name IN ('S1', 'S2')),

    CONSTRAINT valid_operator
        CHECK (
            (stabilizer_name = 'S1' AND operator_expression = 'X0X1')
            OR
            (stabilizer_name = 'S2' AND operator_expression = 'X1X2')
        ),

    CONSTRAINT valid_measurement_round
        CHECK (measurement_round > 0)
);

CREATE INDEX idx_measurements_experiment
    ON stabilizer_measurements(
        experiment_id,
        measurement_round
    );

-- ------------------------------------------------------------
-- SYNDROME DECODING
-- ------------------------------------------------------------

CREATE TABLE syndrome_decisions (
    decision_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    measurement_round INTEGER NOT NULL,

    syndrome VARCHAR(2) NOT NULL,

    decoded_qubit SMALLINT,

    decoded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (experiment_id, measurement_round),

    CONSTRAINT valid_syndrome
        CHECK (syndrome IN ('00', '01', '10', '11')),

    CONSTRAINT valid_decoded_qubit
        CHECK (
            (syndrome = '00' AND decoded_qubit IS NULL)
            OR
            (syndrome = '10' AND decoded_qubit = 0)
            OR
            (syndrome = '11' AND decoded_qubit = 1)
            OR
            (syndrome = '01' AND decoded_qubit = 2)
        ),

    CONSTRAINT valid_decision_round
        CHECK (measurement_round > 0)
);

-- ------------------------------------------------------------
-- RECOVERY OPERATIONS
-- ------------------------------------------------------------

CREATE TABLE recovery_operations (
    recovery_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    decision_id BIGINT NOT NULL
        REFERENCES syndrome_decisions(decision_id),

    recovery_type physical_error_type NOT NULL,

    target_qubit SMALLINT,

    status recovery_status NOT NULL,

    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_recovery_target
        CHECK (
            target_qubit IS NULL
            OR target_qubit BETWEEN 0 AND 2
        ),

    CONSTRAINT valid_recovery_operation
        CHECK (
            (status = 'NOT_REQUIRED' AND target_qubit IS NULL)
            OR
            (status = 'CORRECTED'
                AND target_qubit IS NOT NULL
                AND recovery_type = 'PHASE_FLIP')
            OR
            (status IN ('UNCORRECTABLE', 'FAILED'))
        )
);

CREATE INDEX idx_recovery_experiment
    ON recovery_operations(experiment_id, executed_at DESC);

-- ------------------------------------------------------------
-- FINAL EXPERIMENT EVALUATION
-- ------------------------------------------------------------

CREATE TABLE experiment_evaluations (
    evaluation_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    experiment_id BIGINT NOT NULL UNIQUE
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    logical_fidelity DOUBLE PRECISION NOT NULL,

    theoretical_correctable_probability DOUBLE PRECISION,

    physical_error_count INTEGER NOT NULL,

    evaluation_passed BOOLEAN NOT NULL,

    evaluated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_fidelity
        CHECK (logical_fidelity BETWEEN 0 AND 1),

    CONSTRAINT valid_theoretical_probability
        CHECK (
            theoretical_correctable_probability IS NULL
            OR theoretical_correctable_probability BETWEEN 0 AND 1
        ),

    CONSTRAINT valid_error_count
        CHECK (physical_error_count BETWEEN 0 AND 3)
);

-- ------------------------------------------------------------
-- AUTOMATIC QUANTUM BIT REGISTRATION
-- ------------------------------------------------------------

CREATE FUNCTION register_physical_qubits()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO physical_qubits (
        experiment_id,
        qubit_index
    )
    VALUES
        (NEW.experiment_id, 0),
        (NEW.experiment_id, 1),
        (NEW.experiment_id, 2);

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_register_physical_qubits
AFTER INSERT ON experiments
FOR EACH ROW
EXECUTE FUNCTION register_physical_qubits();

-- ------------------------------------------------------------
-- VALIDATE EXPERIMENT STATE TRANSITIONS
-- ------------------------------------------------------------

CREATE FUNCTION validate_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status = 'COMPLETED'
       AND NEW.status <> 'COMPLETED' THEN
        RAISE EXCEPTION
            'Completed experiments cannot be reopened.';
    END IF;

    IF OLD.status = 'FAILED'
       AND NEW.status <> 'FAILED' THEN
        RAISE EXCEPTION
            'Failed experiments are immutable.';
    END IF;

    IF NEW.status = 'NOISE_APPLIED'
       AND NOT EXISTS (
           SELECT 1
           FROM physical_qubits q
           WHERE q.experiment_id = NEW.experiment_id
       ) THEN
        RAISE EXCEPTION
            'Physical qubits must be registered first.';
    END IF;

    IF NEW.status = 'MEASURED'
       AND (
           SELECT COUNT(*)
           FROM stabilizer_measurements m
           WHERE m.experiment_id = NEW.experiment_id
             AND m.measurement_round = 1
       ) <> 2 THEN
        RAISE EXCEPTION
            'Both stabilizers must be measured.';
    END IF;

    IF NEW.status = 'RECOVERED'
       AND NOT EXISTS (
           SELECT 1
           FROM recovery_operations r
           WHERE r.experiment_id = NEW.experiment_id
       ) THEN
        RAISE EXCEPTION
            'A recovery decision is required.';
    END IF;

    IF NEW.status = 'COMPLETED'
       AND NOT EXISTS (
           SELECT 1
           FROM experiment_evaluations e
           WHERE e.experiment_id = NEW.experiment_id
       ) THEN
        RAISE EXCEPTION
            'An evaluation is required before completion.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_experiment_transition
BEFORE UPDATE OF status ON experiments
FOR EACH ROW
WHEN (OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION validate_experiment_transition();

-- ------------------------------------------------------------
-- REGISTER A NEW EXPERIMENT
-- ------------------------------------------------------------

CREATE PROCEDURE create_experiment(
    p_name VARCHAR(150),
    p_mode experiment_mode,
    p_probability DOUBLE PRECISION,
    p_alpha_real DOUBLE PRECISION,
    p_alpha_imag DOUBLE PRECISION,
    p_beta_real DOUBLE PRECISION,
    p_beta_imag DOUBLE PRECISION
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_configuration BIGINT;
BEGIN
    SELECT configuration_id
    INTO v_configuration
    FROM code_configurations
    WHERE code_name = 'THREE_QUBIT_PHASE_FLIP'
      AND active = TRUE;

    IF v_configuration IS NULL THEN
        RAISE EXCEPTION 'No active phase-flip configuration.';
    END IF;

    INSERT INTO experiments (
        configuration_id,
        experiment_name,
        mode,
        physical_error_probability,
        alpha_real,
        alpha_imag,
        beta_real,
        beta_imag
    )
    VALUES (
        v_configuration,
        p_name,
        p_mode,
        p_probability,
        p_alpha_real,
        p_alpha_imag,
        p_beta_real,
        p_beta_imag
    );
END;
$$;

-- ------------------------------------------------------------
-- SYNDROME DECODER
-- ------------------------------------------------------------

CREATE FUNCTION decode_syndrome(p_syndrome VARCHAR(2))
RETURNS SMALLINT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    RETURN CASE p_syndrome
        WHEN '00' THEN NULL
        WHEN '10' THEN 0
        WHEN '11' THEN 1
        WHEN '01' THEN 2
        ELSE
            RAISE EXCEPTION 'Invalid syndrome: %', p_syndrome;
    END;
END;
$$;

-- ------------------------------------------------------------
-- DETERMINE MERGE-LIKE RECOVERY ELIGIBILITY
-- ------------------------------------------------------------

CREATE FUNCTION recovery_eligibility(p_experiment_id BIGINT)
RETURNS TABLE (
    experiment_id BIGINT,
    syndrome VARCHAR(2),
    error_count BIGINT,
    recoverable BOOLEAN,
    recommended_qubit SMALLINT,
    reason TEXT
)
LANGUAGE sql
STABLE
AS $$
    WITH error_summary AS (
        SELECT
            e.experiment_id,
            COUNT(ev.error_event_id) AS error_count
        FROM experiments e
        LEFT JOIN error_events ev
            ON ev.experiment_id = e.experiment_id
        WHERE e.experiment_id = p_experiment_id
        GROUP BY e.experiment_id
    ),
    syndrome_summary AS (
        SELECT
            d.experiment_id,
            d.syndrome,
            d.decoded_qubit
        FROM syndrome_decisions d
        WHERE d.experiment_id = p_experiment_id
          AND d.measurement_round = 1
    )
    SELECT
        es.experiment_id,
        ss.syndrome,
        es.error_count,
        es.error_count <= 1,
        ss.decoded_qubit,
        CASE
            WHEN ss.syndrome IS NULL
                THEN 'Stabilizer measurement missing'
            WHEN es.error_count <= 1
                THEN 'Within single-error correction capability'
            ELSE
                'Multiple phase errors exceed guaranteed correction capability'
        END
    FROM error_summary es
    LEFT JOIN syndrome_summary ss
        ON ss.experiment_id = es.experiment_id;
$$;

-- ------------------------------------------------------------
-- SAMPLE EXPERIMENTS
-- ------------------------------------------------------------

CALL create_experiment(
    'Baseline experiment',
    'NO_ERROR',
    0.0,
    0.7071067811865476,
    0.0,
    0.0,
    0.7071067811865476
);

CALL create_experiment(
    'Single error on qubit zero',
    'SINGLE_ERROR',
    0.05,
    0.7071067811865476,
    0.0,
    0.0,
    0.7071067811865476
);

CALL create_experiment(
    'Double phase error',
    'MULTIPLE_ERRORS',
    0.10,
    0.7071067811865476,
    0.0,
    0.7071067811865476,
    0.0
);

CALL create_experiment(
    'Stochastic phase-noise experiment',
    'STOCHASTIC_NOISE',
    0.10,
    0.6,
    0.2,
    0.4,
    0.66332495807108
);

-- ------------------------------------------------------------
-- BASELINE: NO ERROR
-- ------------------------------------------------------------

INSERT INTO stabilizer_measurements (
    experiment_id,
    stabilizer_name,
    operator_expression,
    outcome
)
VALUES
    (1, 'S1', 'X0X1', 'POSITIVE'),
    (1, 'S2', 'X1X2', 'POSITIVE');

INSERT INTO syndrome_decisions (
    experiment_id,
    measurement_round,
    syndrome,
    decoded_qubit
)
VALUES (1, 1, '00', NULL);

INSERT INTO recovery_operations (
    experiment_id,
    decision_id,
    recovery_type,
    target_qubit,
    status
)
VALUES (
    1,
    1,
    'NONE',
    NULL,
    'NOT_REQUIRED'
);

INSERT INTO experiment_evaluations (
    experiment_id,
    logical_fidelity,
    theoretical_correctable_probability,
    physical_error_count,
    evaluation_passed
)
VALUES (1, 1.0, 1.0, 0, TRUE);

-- ------------------------------------------------------------
-- SINGLE PHASE ERROR ON QUBIT ZERO
-- ------------------------------------------------------------

INSERT INTO error_events (
    experiment_id,
    qubit_index,
    error_type,
    probability
)
VALUES (2, 0, 'PHASE_FLIP', 0.05);

UPDATE physical_qubits
SET error_type = 'PHASE_FLIP'
WHERE experiment_id = 2
  AND qubit_index = 0;

INSERT INTO stabilizer_measurements (
    experiment_id,
    stabilizer_name,
    operator_expression,
    outcome
)
VALUES
    (2, 'S1', 'X0X1', 'NEGATIVE'),
    (2, 'S2', 'X1X2', 'POSITIVE');

INSERT INTO syndrome_decisions (
    experiment_id,
    measurement_round,
    syndrome,
    decoded_qubit
)
VALUES (2, 1, '10', 0);

INSERT INTO recovery_operations (
    experiment_id,
    decision_id,
    recovery_type,
    target_qubit,
    status
)
VALUES (
    2,
    2,
    'PHASE_FLIP',
    0,
    'CORRECTED'
);

INSERT INTO experiment_evaluations (
    experiment_id,
    logical_fidelity,
    theoretical_correctable_probability,
    physical_error_count,
    evaluation_passed
)
VALUES (2, 1.0, 1.0, 1, TRUE);

-- ------------------------------------------------------------
-- DOUBLE PHASE ERROR
-- ------------------------------------------------------------

INSERT INTO error_events (
    experiment_id,
    qubit_index,
    error_type,
    probability
)
VALUES
    (3, 0, 'PHASE_FLIP', 0.10),
    (3, 1, 'PHASE_FLIP', 0.10);

UPDATE physical_qubits
SET error_type = 'PHASE_FLIP'
WHERE experiment_id = 3
  AND qubit_index IN (0, 1);

INSERT INTO stabilizer_measurements (
    experiment_id,
    stabilizer_name,
    operator_expression,
    outcome
)
VALUES
    (3, 'S1', 'X0X1', 'POSITIVE'),
    (3, 'S2', 'X1X2', 'NEGATIVE');

INSERT INTO syndrome_decisions (
    experiment_id,
    measurement_round,
    syndrome,
    decoded_qubit
)
VALUES (3, 1, '01', 2);

INSERT INTO recovery_operations (
    experiment_id,
    decision_id,
    recovery_type,
    target_qubit,
    status
)
VALUES (
    3,
    3,
    'PHASE_FLIP',
    2,
    'UNCORRECTABLE'
);

INSERT INTO experiment_evaluations (
    experiment_id,
    logical_fidelity,
    theoretical_correctable_probability,
    physical_error_count,
    evaluation_passed
)
VALUES (3, 0.0, 0.972, 2, FALSE);

-- ------------------------------------------------------------
-- STOCHASTIC EXPERIMENT SAMPLE
-- ------------------------------------------------------------

INSERT INTO stabilizer_measurements (
    experiment_id,
    stabilizer_name,
    operator_expression,
    outcome
)
VALUES
    (4, 'S1', 'X0X1', 'POSITIVE'),
    (4, 'S2', 'X1X2', 'POSITIVE');

INSERT INTO syndrome_decisions (
    experiment_id,
    measurement_round,
    syndrome,
    decoded_qubit
)
VALUES (4, 1, '00', NULL);

INSERT INTO recovery_operations (
    experiment_id,
    decision_id,
    recovery_type,
    target_qubit,
    status
)
VALUES (
    4,
    4,
    'NONE',
    NULL,
    'NOT_REQUIRED'
);

INSERT INTO experiment_evaluations (
    experiment_id,
    logical_fidelity,
    theoretical_correctable_probability,
    physical_error_count,
    evaluation_passed
)
VALUES (4, 1.0, 0.972, 0, TRUE);

-- ------------------------------------------------------------
-- MOVE EXPERIMENTS THROUGH THE WORKFLOW
-- ------------------------------------------------------------

UPDATE experiments
SET status = 'ENCODED'
WHERE experiment_id BETWEEN 1 AND 4;

UPDATE experiments
SET status = 'NOISE_APPLIED'
WHERE experiment_id BETWEEN 1 AND 4;

UPDATE experiments
SET status = 'MEASURED'
WHERE experiment_id BETWEEN 1 AND 4;

UPDATE experiments
SET status = 'RECOVERED'
WHERE experiment_id BETWEEN 1 AND 4;

UPDATE experiments
SET status = 'COMPLETED',
    completed_at = CURRENT_TIMESTAMP
WHERE experiment_id BETWEEN 1 AND 4;

-- ------------------------------------------------------------
-- RETRIEVAL: EXPERIMENT DETAILS
-- ------------------------------------------------------------

SELECT
    e.experiment_id,
    e.experiment_name,
    e.mode,
    e.status,
    e.physical_error_probability,
    c.code_name,
    c.distance
FROM experiments e
JOIN code_configurations c
    ON c.configuration_id = e.configuration_id
ORDER BY e.experiment_id;

-- ------------------------------------------------------------
-- RETRIEVAL: MEASURED SYNDROMES
-- ------------------------------------------------------------

SELECT
    e.experiment_name,
    m.stabilizer_name,
    m.operator_expression,
    m.outcome,
    CASE m.outcome
        WHEN 'POSITIVE' THEN 0
        WHEN 'NEGATIVE' THEN 1
    END AS syndrome_bit
FROM experiments e
JOIN stabilizer_measurements m
    ON m.experiment_id = e.experiment_id
ORDER BY e.experiment_id, m.stabilizer_name;

-- ------------------------------------------------------------
-- VALIDATION: SYNDROME DECODER
-- ------------------------------------------------------------

SELECT
    syndrome,
    decode_syndrome(syndrome) AS decoded_qubit
FROM (
    VALUES ('00'), ('10'), ('11'), ('01')
) AS input(syndrome);

-- ------------------------------------------------------------
-- VALIDATION: PHYSICAL ERROR COUNT
-- ------------------------------------------------------------

SELECT
    e.experiment_name,
    COUNT(ev.error_event_id) AS physical_errors,
    COUNT(ev.error_event_id) <= 1 AS within_correction_limit
FROM experiments e
LEFT JOIN error_events ev
    ON ev.experiment_id = e.experiment_id
GROUP BY e.experiment_id, e.experiment_name
ORDER BY e.experiment_id;

-- ------------------------------------------------------------
-- EVALUATION: RECOVERY ELIGIBILITY
-- ------------------------------------------------------------

SELECT *
FROM recovery_eligibility(1);

SELECT *
FROM recovery_eligibility(2);

SELECT *
FROM recovery_eligibility(3);

-- ------------------------------------------------------------
-- AGGREGATION: EXPERIMENT RESULTS
-- ------------------------------------------------------------

SELECT
    e.mode,
    COUNT(*) AS total_experiments,
    COUNT(*) FILTER (
        WHERE evaluation_passed
    ) AS successful_experiments,
    ROUND(AVG(logical_fidelity)::NUMERIC, 6)
        AS average_logical_fidelity
FROM experiments e
JOIN experiment_evaluations ev
    ON ev.experiment_id = e.experiment_id
GROUP BY e.mode
ORDER BY e.mode;

-- ------------------------------------------------------------
-- REPORT: PHYSICAL AND LOGICAL ERROR PERFORMANCE
-- ------------------------------------------------------------

CREATE VIEW experiment_performance AS
SELECT
    e.experiment_id,
    e.experiment_name,
    e.mode,
    COUNT(DISTINCT ev.error_event_id) AS physical_error_count,
    MAX(d.syndrome) AS measured_syndrome,
    MAX(d.decoded_qubit) AS suggested_correction_qubit,
    MAX(r.status::TEXT) AS recovery_status,
    MAX(v.logical_fidelity) AS logical_fidelity,
    MAX(v.evaluation_passed) AS evaluation_passed
FROM experiments e
LEFT JOIN error_events ev
    ON ev.experiment_id = e.experiment_id
LEFT JOIN syndrome_decisions d
    ON d.experiment_id = e.experiment_id
LEFT JOIN recovery_operations r
    ON r.experiment_id = e.experiment_id
LEFT JOIN experiment_evaluations v
    ON v.experiment_id = e.experiment_id
GROUP BY e.experiment_id, e.experiment_name, e.mode;

SELECT *
FROM experiment_performance
ORDER BY experiment_id;

-- ------------------------------------------------------------
-- THEORETICAL SUCCESS PROBABILITY
--
-- For independent identical phase errors:
--
-- P(correctable) =
-- P(0 errors) + P(exactly 1 error)
--
-- = (1-p)^3 + 3p(1-p)^2
-- ------------------------------------------------------------

SELECT
    probability,
    POWER(1 - probability, 3)
        + 3 * probability * POWER(1 - probability, 2)
        AS correctable_probability,
    1 - (
        POWER(1 - probability, 3)
        + 3 * probability * POWER(1 - probability, 2)
    ) AS probability_of_two_or_more_errors
FROM (
    VALUES
        (0.01::DOUBLE PRECISION),
        (0.05::DOUBLE PRECISION),
        (0.10::DOUBLE PRECISION),
        (0.20::DOUBLE PRECISION),
        (0.30::DOUBLE PRECISION)
) AS probabilities(probability);

-- ------------------------------------------------------------
-- FAILURE CASE: INVALID SYNDROME
--
-- Uncomment to verify constraint enforcement.
--
-- SELECT decode_syndrome('22');
--
-- FAILURE CASE: INVALID PHYSICAL QUBIT
--
-- INSERT INTO physical_qubits(experiment_id, qubit_index)
-- VALUES (1, 3);
--
-- FAILURE CASE: INVALID ERROR PROBABILITY
--
-- UPDATE experiments
-- SET physical_error_probability = 1.5
-- WHERE experiment_id = 1;
-- ------------------------------------------------------------

COMMIT;
