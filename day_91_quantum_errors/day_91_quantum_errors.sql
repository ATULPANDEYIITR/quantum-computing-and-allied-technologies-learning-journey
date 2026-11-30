-- ============================================================
-- QUANTUM ERRORS: BIT-FLIP AND PHASE-FLIP
-- PostgreSQL 14+
--
-- Relational quantum error experiment and correction system.
--
-- Models:
--   Quantum experiments
--   Physical qubits
--   Pauli errors
--   Noise channels
--   Stabilizer syndromes
--   Correction policies
--   Recovery operations
--   Logical failures
--   Benchmarking and reporting
--
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS quantum_lab;

SET search_path TO quantum_lab, public;

-- ============================================================
-- 1. DOMAIN TYPES
-- ============================================================

CREATE TYPE pauli_operator AS ENUM ('I', 'X', 'Y', 'Z');

CREATE TYPE error_type AS ENUM (
    'BIT_FLIP',
    'PHASE_FLIP',
    'COMBINED'
);

CREATE TYPE code_type AS ENUM (
    'BIT_FLIP_REPETITION',
    'PHASE_FLIP_REPETITION'
);

CREATE TYPE experiment_status AS ENUM (
    'CREATED',
    'RUNNING',
    'COMPLETED',
    'FAILED'
);

CREATE TYPE correction_status AS ENUM (
    'NOT_REQUIRED',
    'CORRECTED',
    'UNCORRECTABLE',
    'FAILED'
);

-- ============================================================
-- 2. QUANTUM SYSTEMS
-- ============================================================

CREATE TABLE quantum_systems (
    system_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    system_name VARCHAR(120) NOT NULL UNIQUE,
    description TEXT NOT NULL,
    qubit_count INTEGER NOT NULL DEFAULT 3
        CHECK (qubit_count = 3),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE noise_channels (
    channel_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    channel_name VARCHAR(120) NOT NULL UNIQUE,

    bit_flip_probability NUMERIC(12, 10) NOT NULL
        CHECK (
            bit_flip_probability >= 0
            AND bit_flip_probability <= 1
        ),

    phase_flip_probability NUMERIC(12, 10) NOT NULL
        CHECK (
            phase_flip_probability >= 0
            AND phase_flip_probability <= 1
        ),

    enabled BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE correction_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    policy_name VARCHAR(120) NOT NULL UNIQUE,

    code code_type NOT NULL,

    maximum_physical_qubits INTEGER NOT NULL DEFAULT 3
        CHECK (maximum_physical_qubits = 3),

    correctable_error_weight INTEGER NOT NULL DEFAULT 1
        CHECK (correctable_error_weight = 1),

    enabled BOOLEAN NOT NULL DEFAULT TRUE
);

-- ============================================================
-- 3. EXPERIMENT MANAGEMENT
-- ============================================================

CREATE TABLE experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_reference UUID NOT NULL UNIQUE,

    system_id BIGINT NOT NULL
        REFERENCES quantum_systems(system_id),

    channel_id BIGINT NOT NULL
        REFERENCES noise_channels(channel_id),

    policy_id BIGINT NOT NULL
        REFERENCES correction_policies(policy_id),

    status experiment_status NOT NULL DEFAULT 'CREATED',

    random_seed BIGINT NOT NULL,

    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    failure_reason TEXT,

    CHECK (
        completed_at IS NULL
        OR started_at IS NOT NULL
    ),

    CHECK (
        completed_at IS NULL
        OR completed_at >= started_at
    ),

    CHECK (
        (status = 'FAILED' AND failure_reason IS NOT NULL)
        OR
        (status <> 'FAILED' AND failure_reason IS NULL)
    )
);

CREATE INDEX idx_experiments_system
    ON experiments(system_id, created_at DESC);

CREATE INDEX idx_experiments_status
    ON experiments(status, created_at DESC);

-- ============================================================
-- 4. PHYSICAL QUBITS AND PAULI ERRORS
-- ============================================================

CREATE TABLE experiment_qubits (
    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id) ON DELETE CASCADE,

    qubit_index SMALLINT NOT NULL
        CHECK (qubit_index BETWEEN 0 AND 2),

    x_error BOOLEAN NOT NULL DEFAULT FALSE,
    z_error BOOLEAN NOT NULL DEFAULT FALSE,

    PRIMARY KEY (experiment_id, qubit_index)
);

CREATE TABLE pauli_error_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL,

    qubit_index SMALLINT NOT NULL,

    operator pauli_operator NOT NULL
        CHECK (operator <> 'I'),

    event_sequence INTEGER NOT NULL
        CHECK (event_sequence > 0),

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (experiment_id, qubit_index)
        REFERENCES experiment_qubits(experiment_id, qubit_index)
        ON DELETE CASCADE,

    UNIQUE (experiment_id, event_sequence)
);

CREATE INDEX idx_error_events_experiment
    ON pauli_error_events(experiment_id, event_sequence);

-- ============================================================
-- 5. SYNDROME MEASUREMENTS
-- ============================================================

CREATE TABLE syndrome_measurements (
    syndrome_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id) ON DELETE CASCADE,

    measurement_sequence INTEGER NOT NULL
        CHECK (measurement_sequence > 0),

    first_syndrome SMALLINT NOT NULL
        CHECK (first_syndrome IN (0, 1)),

    second_syndrome SMALLINT NOT NULL
        CHECK (second_syndrome IN (0, 1)),

    detected_error BOOLEAN GENERATED ALWAYS AS (
        first_syndrome = 1 OR second_syndrome = 1
    ) STORED,

    measured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (experiment_id, measurement_sequence)
);

CREATE INDEX idx_syndrome_detected
    ON syndrome_measurements(experiment_id, detected_error);

-- ============================================================
-- 6. CORRECTION RECORDS
-- ============================================================

CREATE TABLE correction_records (
    correction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id) ON DELETE CASCADE,

    syndrome_id BIGINT NOT NULL
        REFERENCES syndrome_measurements(syndrome_id),

    correction_code code_type NOT NULL,

    corrected_qubit SMALLINT
        CHECK (
            corrected_qubit IS NULL
            OR corrected_qubit BETWEEN 0 AND 2
        ),

    correction_result correction_status NOT NULL,

    logical_failure BOOLEAN NOT NULL DEFAULT FALSE,

    corrected_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (
        (correction_result = 'CORRECTED'
            AND corrected_qubit IS NOT NULL)
        OR
        (correction_result <> 'CORRECTED'
            AND corrected_qubit IS NULL)
    ),

    CHECK (
        NOT logical_failure
        OR correction_result IN ('UNCORRECTABLE', 'FAILED')
    )
);

CREATE INDEX idx_corrections_experiment
    ON correction_records(experiment_id, corrected_at DESC);

-- ============================================================
-- 7. EXPERIMENT LIFECYCLE TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION validate_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IN ('COMPLETED', 'FAILED')
       AND NEW.status <> OLD.status THEN
        RAISE EXCEPTION
            'Terminal experiment states cannot be reopened.';
    END IF;

    IF OLD.status = 'CREATED'
       AND NEW.status NOT IN ('CREATED', 'RUNNING', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid experiment state transition.';
    END IF;

    IF OLD.status = 'RUNNING'
       AND NEW.status NOT IN ('RUNNING', 'COMPLETED', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid experiment state transition.';
    END IF;

    IF NEW.status = 'RUNNING' AND NEW.started_at IS NULL THEN
        NEW.started_at := CURRENT_TIMESTAMP;
    END IF;

    IF NEW.status IN ('COMPLETED', 'FAILED')
       AND NEW.completed_at IS NULL THEN
        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_experiment_transition
BEFORE UPDATE ON experiments
FOR EACH ROW
EXECUTE FUNCTION validate_experiment_transition();

-- ============================================================
-- 8. INITIAL DATA
-- ============================================================

INSERT INTO quantum_systems (
    system_name,
    description
)
VALUES
(
    'QUBIT-LAB-01',
    'Three-qubit quantum error correction test system'
),
(
    'QUBIT-LAB-02',
    'Noise-channel benchmarking environment'
);

INSERT INTO noise_channels (
    channel_name,
    bit_flip_probability,
    phase_flip_probability
)
VALUES
(
    'LOW_NOISE',
    0.01,
    0.01
),
(
    'MODERATE_NOISE',
    0.05,
    0.03
),
(
    'HIGH_BIT_NOISE',
    0.20,
    0.01
),
(
    'HIGH_PHASE_NOISE',
    0.01,
    0.20
);

INSERT INTO correction_policies (
    policy_name,
    code
)
VALUES
(
    'BIT_REPETITION_POLICY',
    'BIT_FLIP_REPETITION'
),
(
    'PHASE_REPETITION_POLICY',
    'PHASE_FLIP_REPETITION'
);

-- ============================================================
-- 9. EXPERIMENT CREATION FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION create_experiment(
    p_system_id BIGINT,
    p_channel_id BIGINT,
    p_policy_id BIGINT,
    p_seed BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_experiment_id BIGINT;
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM quantum_systems
        WHERE system_id = p_system_id
    ) THEN
        RAISE EXCEPTION 'Quantum system does not exist.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM noise_channels
        WHERE channel_id = p_channel_id
          AND enabled = TRUE
    ) THEN
        RAISE EXCEPTION 'Noise channel is unavailable.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM correction_policies
        WHERE policy_id = p_policy_id
          AND enabled = TRUE
    ) THEN
        RAISE EXCEPTION 'Correction policy is unavailable.';
    END IF;

    INSERT INTO experiments (
        experiment_reference,
        system_id,
        channel_id,
        policy_id,
        random_seed
    )
    VALUES (
        gen_random_uuid(),
        p_system_id,
        p_channel_id,
        p_policy_id,
        p_seed
    )
    RETURNING experiment_id INTO v_experiment_id;

    INSERT INTO experiment_qubits (
        experiment_id,
        qubit_index
    )
    SELECT
        v_experiment_id,
        generate_series(0, 2);

    RETURN v_experiment_id;
END;
$$;

-- pgcrypto provides gen_random_uuid() on supported PostgreSQL versions.
-- The function is built into PostgreSQL 13+.

-- ============================================================
-- 10. PAULI ERROR APPLICATION FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION apply_pauli_error(
    p_experiment_id BIGINT,
    p_qubit_index SMALLINT,
    p_operator pauli_operator
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_sequence INTEGER;
    v_event_id BIGINT;
BEGIN
    IF p_operator = 'I' THEN
        RAISE EXCEPTION
            'Identity operator is not a noise event.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM experiments
        WHERE experiment_id = p_experiment_id
          AND status = 'RUNNING'
    ) THEN
        RAISE EXCEPTION
            'Errors can only be applied to running experiments.';
    END IF;

    UPDATE experiment_qubits
    SET
        x_error = x_error OR p_operator IN ('X', 'Y'),
        z_error = z_error OR p_operator IN ('Z', 'Y')
    WHERE experiment_id = p_experiment_id
      AND qubit_index = p_qubit_index;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Physical qubit does not exist.';
    END IF;

    SELECT COALESCE(MAX(event_sequence), 0) + 1
    INTO v_sequence
    FROM pauli_error_events
    WHERE experiment_id = p_experiment_id;

    INSERT INTO pauli_error_events (
        experiment_id,
        qubit_index,
        operator,
        event_sequence
    )
    VALUES (
        p_experiment_id,
        p_qubit_index,
        p_operator,
        v_sequence
    )
    RETURNING event_id INTO v_event_id;

    RETURN v_event_id;
END;
$$;

-- ============================================================
-- 11. SYNDROME CALCULATION
-- ============================================================

CREATE OR REPLACE FUNCTION measure_syndrome(
    p_experiment_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_code code_type;
    v_first INTEGER;
    v_second INTEGER;
    v_sequence INTEGER;
    v_syndrome_id BIGINT;
BEGIN
    SELECT cp.code
    INTO v_code
    FROM experiments e
    JOIN correction_policies cp
      ON cp.policy_id = e.policy_id
    WHERE e.experiment_id = p_experiment_id
      AND e.status = 'RUNNING';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Experiment must be running before syndrome measurement.';
    END IF;

    IF v_code = 'BIT_FLIP_REPETITION' THEN

        SELECT
            (
                (q0.x_error::INTEGER + q1.x_error::INTEGER) % 2
            ),
            (
                (q1.x_error::INTEGER + q2.x_error::INTEGER) % 2
            )
        INTO v_first, v_second
        FROM experiment_qubits q0
        JOIN experiment_qubits q1
          ON q1.experiment_id = q0.experiment_id
        JOIN experiment_qubits q2
          ON q2.experiment_id = q0.experiment_id
        WHERE q0.experiment_id = p_experiment_id
          AND q0.qubit_index = 0
          AND q1.qubit_index = 1
          AND q2.qubit_index = 2;

    ELSE

        SELECT
            (
                (q0.z_error::INTEGER + q1.z_error::INTEGER) % 2
            ),
            (
                (q1.z_error::INTEGER + q2.z_error::INTEGER) % 2
            )
        INTO v_first, v_second
        FROM experiment_qubits q0
        JOIN experiment_qubits q1
          ON q1.experiment_id = q0.experiment_id
        JOIN experiment_qubits q2
          ON q2.experiment_id = q0.experiment_id
        WHERE q0.experiment_id = p_experiment_id
          AND q0.qubit_index = 0
          AND q1.qubit_index = 1
          AND q2.qubit_index = 2;

    END IF;

    SELECT COALESCE(MAX(measurement_sequence), 0) + 1
    INTO v_sequence
    FROM syndrome_measurements
    WHERE experiment_id = p_experiment_id;

    INSERT INTO syndrome_measurements (
        experiment_id,
        measurement_sequence,
        first_syndrome,
        second_syndrome
    )
    VALUES (
        p_experiment_id,
        v_sequence,
        v_first,
        v_second
    )
    RETURNING syndrome_id INTO v_syndrome_id;

    RETURN v_syndrome_id;
END;
$$;

-- ============================================================
-- 12. RECOVERY PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE recover_experiment(
    p_experiment_id BIGINT,
    p_syndrome_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_code code_type;
    v_first INTEGER;
    v_second INTEGER;
    v_qubit INTEGER;
    v_status correction_status;
    v_failure BOOLEAN;
    v_x_parity INTEGER;
    v_z_parity INTEGER;
BEGIN
    SELECT
        cp.code,
        sm.first_syndrome,
        sm.second_syndrome
    INTO
        v_code,
        v_first,
        v_second
    FROM experiments e
    JOIN correction_policies cp
      ON cp.policy_id = e.policy_id
    JOIN syndrome_measurements sm
      ON sm.experiment_id = e.experiment_id
    WHERE e.experiment_id = p_experiment_id
      AND sm.syndrome_id = p_syndrome_id
      AND e.status = 'RUNNING'
    FOR UPDATE OF e;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid experiment or syndrome.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM correction_records
        WHERE syndrome_id = p_syndrome_id
    ) THEN
        RAISE EXCEPTION
            'Syndrome has already been processed.';
    END IF;

    v_qubit := CASE
        WHEN v_first = 0 AND v_second = 0 THEN NULL
        WHEN v_first = 1 AND v_second = 0 THEN 0
        WHEN v_first = 1 AND v_second = 1 THEN 1
        WHEN v_first = 0 AND v_second = 1 THEN 2
    END;

    IF v_qubit IS NOT NULL THEN

        IF v_code = 'BIT_FLIP_REPETITION' THEN
            UPDATE experiment_qubits
            SET x_error = NOT x_error
            WHERE experiment_id = p_experiment_id
              AND qubit_index = v_qubit;
        ELSE
            UPDATE experiment_qubits
            SET z_error = NOT z_error
            WHERE experiment_id = p_experiment_id
              AND qubit_index = v_qubit;
        END IF;

        v_status := 'CORRECTED';

    ELSE
        v_status := 'NOT_REQUIRED';
    END IF;

    SELECT
        SUM(x_error::INTEGER) % 2,
        SUM(z_error::INTEGER) % 2
    INTO v_x_parity, v_z_parity
    FROM experiment_qubits
    WHERE experiment_id = p_experiment_id;

    v_failure := CASE
        WHEN v_code = 'BIT_FLIP_REPETITION'
            THEN v_x_parity = 1
        ELSE v_z_parity = 1
    END;

    IF v_failure THEN
        v_status := 'UNCORRECTABLE';
    END IF;

    INSERT INTO correction_records (
        experiment_id,
        syndrome_id,
        correction_code,
        corrected_qubit,
        correction_result,
        logical_failure
    )
    VALUES (
        p_experiment_id,
        p_syndrome_id,
        v_code,
        CASE WHEN v_status = 'CORRECTED' THEN v_qubit ELSE NULL END,
        v_status,
        v_failure
    );

END;
$$;

-- ============================================================
-- 13. EXPERIMENT COMPLETION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE complete_experiment(
    p_experiment_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM experiments
        WHERE experiment_id = p_experiment_id
          AND status = 'RUNNING'
    ) THEN
        RAISE EXCEPTION
            'Only running experiments can be completed.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM syndrome_measurements
        WHERE experiment_id = p_experiment_id
    ) THEN
        RAISE EXCEPTION
            'An experiment requires syndrome measurement.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM syndrome_measurements sm
        WHERE sm.experiment_id = p_experiment_id
          AND NOT EXISTS (
              SELECT 1
              FROM correction_records cr
              WHERE cr.syndrome_id = sm.syndrome_id
          )
    ) THEN
        RAISE EXCEPTION
            'Every syndrome must be processed before completion.';
    END IF;

    UPDATE experiments
    SET status = 'COMPLETED'
    WHERE experiment_id = p_experiment_id;
END;
$$;

-- ============================================================
-- 14. REPORTING VIEWS
-- ============================================================

CREATE OR REPLACE VIEW experiment_details AS
SELECT
    e.experiment_id,
    e.experiment_reference,
    qs.system_name,
    nc.channel_name,
    nc.bit_flip_probability,
    nc.phase_flip_probability,
    cp.policy_name,
    cp.code,
    e.status,
    e.created_at,
    e.started_at,
    e.completed_at
FROM experiments e
JOIN quantum_systems qs
    ON qs.system_id = e.system_id
JOIN noise_channels nc
    ON nc.channel_id = e.channel_id
JOIN correction_policies cp
    ON cp.policy_id = e.policy_id;

CREATE OR REPLACE VIEW correction_report AS
SELECT
    e.experiment_id,
    cp.code,
    COUNT(cr.correction_id) AS correction_operations,

    COUNT(*) FILTER (
        WHERE cr.correction_result = 'CORRECTED'
    ) AS successful_corrections,

    COUNT(*) FILTER (
        WHERE cr.logical_failure = TRUE
    ) AS logical_failures,

    COUNT(*) FILTER (
        WHERE cr.correction_result = 'NOT_REQUIRED'
    ) AS no_error_cases

FROM experiments e
JOIN correction_policies cp
    ON cp.policy_id = e.policy_id
LEFT JOIN correction_records cr
    ON cr.experiment_id = e.experiment_id
GROUP BY e.experiment_id, cp.code;

-- ============================================================
-- 15. ELIGIBILITY AND EXPERIMENT QUALITY
-- ============================================================

CREATE OR REPLACE VIEW experiment_eligibility AS
SELECT
    e.experiment_id,
    e.status,
    cp.code,

    CASE
        WHEN e.status <> 'RUNNING'
            THEN 'NOT_ELIGIBLE'
        WHEN NOT EXISTS (
            SELECT 1
            FROM experiment_qubits q
            WHERE q.experiment_id = e.experiment_id
            GROUP BY q.experiment_id
            HAVING COUNT(*) = 3
        )
            THEN 'INVALID_REGISTER'
        WHEN NOT EXISTS (
            SELECT 1
            FROM syndrome_measurements sm
            WHERE sm.experiment_id = e.experiment_id
        )
            THEN 'SYNDROME_REQUIRED'
        ELSE 'ELIGIBLE_FOR_RECOVERY'
    END AS eligibility_status

FROM experiments e
JOIN correction_policies cp
    ON cp.policy_id = e.policy_id;

-- ============================================================
-- 16. SAMPLE WORKFLOW: BIT-FLIP EXPERIMENT
-- ============================================================

DO $$
DECLARE
    v_experiment BIGINT;
    v_syndrome BIGINT;
BEGIN
    v_experiment := create_experiment(
        1,
        2,
        1,
        20261130
    );

    UPDATE experiments
    SET status = 'RUNNING'
    WHERE experiment_id = v_experiment;

    -- Inject one X error into physical qubit 1.
    PERFORM apply_pauli_error(
        v_experiment,
        1,
        'X'
    );

    v_syndrome := measure_syndrome(v_experiment);

    CALL recover_experiment(
        v_experiment,
        v_syndrome
    );

    CALL complete_experiment(v_experiment);

    RAISE NOTICE
        'Bit-flip experiment % completed.',
        v_experiment;
END;
$$;

-- ============================================================
-- 17. SAMPLE WORKFLOW: PHASE-FLIP EXPERIMENT
-- ============================================================

DO $$
DECLARE
    v_experiment BIGINT;
    v_syndrome BIGINT;
BEGIN
    v_experiment := create_experiment(
        1,
        1,
        2,
        20261131
    );

    UPDATE experiments
    SET status = 'RUNNING'
    WHERE experiment_id = v_experiment;

    -- Inject one Z error into physical qubit 2.
    PERFORM apply_pauli_error(
        v_experiment,
        2,
        'Z'
    );

    v_syndrome := measure_syndrome(v_experiment);

    CALL recover_experiment(
        v_experiment,
        v_syndrome
    );

    CALL complete_experiment(v_experiment);

    RAISE NOTICE
        'Phase-flip experiment % completed.',
        v_experiment;
END;
$$;

-- ============================================================
-- 18. SAMPLE FAILURE: TWO BIT-FLIP ERRORS
-- ============================================================

DO $$
DECLARE
    v_experiment BIGINT;
    v_syndrome BIGINT;
BEGIN
    v_experiment := create_experiment(
        2,
        3,
        1,
        20261132
    );

    UPDATE experiments
    SET status = 'RUNNING'
    WHERE experiment_id = v_experiment;

    PERFORM apply_pauli_error(v_experiment, 0, 'X');
    PERFORM apply_pauli_error(v_experiment, 1, 'X');

    v_syndrome := measure_syndrome(v_experiment);

    CALL recover_experiment(
        v_experiment,
        v_syndrome
    );

    CALL complete_experiment(v_experiment);

    RAISE NOTICE
        'Two-error experiment % completed for failure analysis.',
        v_experiment;
END;
$$;

-- ============================================================
-- 19. RETRIEVAL AND VALIDATION QUERIES
-- ============================================================

-- Experiment inventory.
SELECT *
FROM experiment_details
ORDER BY experiment_id;

-- Individual physical-qubit error states.
SELECT
    experiment_id,
    qubit_index,
    x_error,
    z_error,
    CASE
        WHEN x_error AND z_error THEN 'Y'
        WHEN x_error THEN 'X'
        WHEN z_error THEN 'Z'
        ELSE 'I'
    END AS pauli_state
FROM experiment_qubits
ORDER BY experiment_id, qubit_index;

-- Error event history.
SELECT
    experiment_id,
    event_sequence,
    qubit_index,
    operator,
    occurred_at
FROM pauli_error_events
ORDER BY experiment_id, event_sequence;

-- Syndrome measurements.
SELECT *
FROM syndrome_measurements
ORDER BY experiment_id, measurement_sequence;

-- Recovery decisions.
SELECT *
FROM correction_records
ORDER BY experiment_id, correction_id;

-- Logical failure analysis.
SELECT
    experiment_id,
    code,
    correction_operations,
    successful_corrections,
    logical_failures,
    no_error_cases
FROM correction_report
ORDER BY experiment_id;

-- ============================================================
-- 20. AGGREGATION AND BENCHMARK REPORTING
-- ============================================================

SELECT
    nc.channel_name,
    cp.code,
    COUNT(DISTINCT e.experiment_id) AS experiments,

    COUNT(cr.correction_id) AS correction_operations,

    COUNT(*) FILTER (
        WHERE cr.logical_failure
    ) AS logical_failures,

    ROUND(
        COUNT(*) FILTER (
            WHERE cr.logical_failure
        )::NUMERIC
        /
        NULLIF(COUNT(cr.correction_id), 0),
        4
    ) AS observed_failure_rate

FROM experiments e
JOIN noise_channels nc
    ON nc.channel_id = e.channel_id
JOIN correction_policies cp
    ON cp.policy_id = e.policy_id
LEFT JOIN correction_records cr
    ON cr.experiment_id = e.experiment_id

GROUP BY nc.channel_name, cp.code
ORDER BY nc.channel_name, cp.code;

-- ============================================================
-- 21. STABILIZER ELIGIBILITY REPORT
-- ============================================================

SELECT *
FROM experiment_eligibility
ORDER BY experiment_id;

-- ============================================================
-- 22. TRANSACTIONAL FAILURE HANDLING EXAMPLE
-- ============================================================

-- This block deliberately demonstrates rollback when an
-- invalid physical qubit is referenced.

DO $$
DECLARE
    v_experiment BIGINT;
BEGIN
    SELECT experiment_id
    INTO v_experiment
    FROM experiments
    WHERE status = 'COMPLETED'
    ORDER BY experiment_id
    LIMIT 1;

    IF v_experiment IS NOT NULL THEN
        BEGIN
            INSERT INTO experiment_qubits (
                experiment_id,
                qubit_index
            )
            VALUES (
                v_experiment,
                5
            );

        EXCEPTION
            WHEN check_violation THEN
                RAISE NOTICE
                    'Invalid qubit rejected by database constraint.';
        END;
    END IF;
END;
$$;

-- ============================================================
-- 23. DATABASE GOVERNANCE NOTES
-- ============================================================

-- Production deployments should restrict execution permissions.
-- Application users should not directly modify error states.
-- Grant execution of approved workflow functions instead.
--
-- Example permission boundary:
--
-- REVOKE INSERT, UPDATE, DELETE
-- ON ALL TABLES IN SCHEMA quantum_lab
-- FROM PUBLIC;
--
-- Grant table and function permissions to dedicated roles.
-- Use controlled transactions for concurrent experiment updates.
-- Randomized noise generation should be performed by a trusted
-- simulation service rather than inferred from database timestamps.
--
-- ============================================================

COMMIT;
