/*
 * THREE-QUBIT BIT-FLIP QUANTUM ERROR CORRECTION
 * PostgreSQL 15+
 *
 * Models:
 * - Quantum code configurations
 * - Logical quantum states
 * - Encoded experiments
 * - Physical qubit errors
 * - Stabilizer syndrome measurements
 * - Error decoding
 * - Recovery operations
 * - Experiment execution
 * - Fidelity measurements
 * - Monte Carlo summaries
 *
 * The database stores experiment metadata and measurement
 * outcomes. It is not a quantum state-vector simulator.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS quantum_lab;

SET search_path TO quantum_lab, public;

-- ---------------------------------------------------------
-- 1. Domain types
-- ---------------------------------------------------------

DO $$
BEGIN
    CREATE TYPE quantum_error_type AS ENUM (
        'NONE',
        'BIT_FLIP_X'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END
$$;

DO $$
BEGIN
    CREATE TYPE experiment_status AS ENUM (
        'CREATED',
        'ENCODED',
        'CORRUPTED',
        'SYNDROME_MEASURED',
        'RECOVERED',
        'FAILED'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END
$$;

DO $$
BEGIN
    CREATE TYPE recovery_status AS ENUM (
        'NOT_REQUIRED',
        'CORRECTED',
        'UNCORRECTABLE',
        'FAILED'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END
$$;

-- ---------------------------------------------------------
-- 2. Quantum code definitions
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS quantum_codes (
    code_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_name VARCHAR(100) NOT NULL UNIQUE,

    physical_qubits SMALLINT NOT NULL,

    logical_qubits SMALLINT NOT NULL,

    code_distance SMALLINT NOT NULL,

    description TEXT NOT NULL,

    stabilizer_generators TEXT[] NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_qubit_counts
        CHECK (
            physical_qubits > 0
            AND logical_qubits > 0
            AND logical_qubits <= physical_qubits
        ),

    CONSTRAINT valid_distance
        CHECK (code_distance > 0)
);

INSERT INTO quantum_codes (
    code_name,
    physical_qubits,
    logical_qubits,
    code_distance,
    description,
    stabilizer_generators
)
VALUES (
    'Three-Qubit Bit-Flip Code',
    3,
    1,
    3,
    'Repetition code correcting one arbitrary physical X error.',
    ARRAY['Z0Z1', 'Z1Z2']
)
ON CONFLICT (code_name) DO NOTHING;

-- ---------------------------------------------------------
-- 3. Logical states
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS logical_states (
    logical_state_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    state_name VARCHAR(100) NOT NULL,

    alpha_real DOUBLE PRECISION NOT NULL,
    alpha_imag DOUBLE PRECISION NOT NULL,

    beta_real DOUBLE PRECISION NOT NULL,
    beta_imag DOUBLE PRECISION NOT NULL,

    normalization DOUBLE PRECISION GENERATED ALWAYS AS (
        alpha_real * alpha_real
        + alpha_imag * alpha_imag
        + beta_real * beta_real
        + beta_imag * beta_imag
    ) STORED,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT normalized_logical_state
        CHECK (
            ABS(
                alpha_real * alpha_real
                + alpha_imag * alpha_imag
                + beta_real * beta_real
                + beta_imag * beta_imag
                - 1.0
            ) < 0.000000001
        ),

    CONSTRAINT finite_state_amplitudes
        CHECK (
            alpha_real NOT IN (
                'Infinity'::FLOAT8,
                '-Infinity'::FLOAT8,
                'NaN'::FLOAT8
            )
            AND alpha_imag NOT IN (
                'Infinity'::FLOAT8,
                '-Infinity'::FLOAT8,
                'NaN'::FLOAT8
            )
            AND beta_real NOT IN (
                'Infinity'::FLOAT8,
                '-Infinity'::FLOAT8,
                'NaN'::FLOAT8
            )
            AND beta_imag NOT IN (
                'Infinity'::FLOAT8,
                '-Infinity'::FLOAT8,
                'NaN'::FLOAT8
            )
        )
);

INSERT INTO logical_states (
    state_name,
    alpha_real,
    alpha_imag,
    beta_real,
    beta_imag
)
VALUES
(
    'Equal Superposition',
    0.7071067811865476,
    0,
    0.7071067811865476,
    0
),
(
    'Logical Zero',
    1,
    0,
    0,
    0
),
(
    'Logical One',
    0,
    0,
    1,
    0
)
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------
-- 4. Physical qubits
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS physical_qubits (
    qubit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES quantum_codes(code_id),

    qubit_index SMALLINT NOT NULL,

    role VARCHAR(50) NOT NULL,

    CONSTRAINT unique_physical_qubit
        UNIQUE (code_id, qubit_index),

    CONSTRAINT valid_physical_qubit
        CHECK (qubit_index BETWEEN 0 AND 2)
);

INSERT INTO physical_qubits (
    code_id,
    qubit_index,
    role
)
SELECT
    code_id,
    q,
    CASE q
        WHEN 0 THEN 'Left physical qubit'
        WHEN 1 THEN 'Middle physical qubit'
        ELSE 'Right physical qubit'
    END
FROM quantum_codes
CROSS JOIN generate_series(0, 2) AS q
WHERE code_name = 'Three-Qubit Bit-Flip Code'
ON CONFLICT (code_id, qubit_index) DO NOTHING;

-- ---------------------------------------------------------
-- 5. Experiments
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES quantum_codes(code_id),

    logical_state_id BIGINT NOT NULL
        REFERENCES logical_states(logical_state_id),

    experiment_name VARCHAR(150) NOT NULL,

    physical_error_probability DOUBLE PRECISION NOT NULL DEFAULT 0,

    status experiment_status NOT NULL DEFAULT 'CREATED',

    recovery recovery_status NOT NULL DEFAULT 'NOT_REQUIRED',

    initial_fidelity DOUBLE PRECISION,

    recovered_fidelity DOUBLE PRECISION,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    completed_at TIMESTAMPTZ,

    CONSTRAINT valid_physical_probability
        CHECK (
            physical_error_probability >= 0
            AND physical_error_probability <= 1
        ),

    CONSTRAINT valid_initial_fidelity
        CHECK (
            initial_fidelity IS NULL
            OR initial_fidelity BETWEEN 0 AND 1
        ),

    CONSTRAINT valid_recovered_fidelity
        CHECK (
            recovered_fidelity IS NULL
            OR recovered_fidelity BETWEEN 0 AND 1
        )
);

CREATE INDEX IF NOT EXISTS idx_experiments_status
    ON experiments(status);

CREATE INDEX IF NOT EXISTS idx_experiments_created
    ON experiments(created_at DESC);

-- ---------------------------------------------------------
-- 6. Physical error records
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS physical_errors (
    error_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    qubit_id BIGINT NOT NULL
        REFERENCES physical_qubits(qubit_id),

    error_type quantum_error_type NOT NULL,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_error_per_qubit
        UNIQUE (experiment_id, qubit_id),

    CONSTRAINT actual_error_required
        CHECK (error_type = 'BIT_FLIP_X')
);

CREATE INDEX IF NOT EXISTS idx_physical_errors_experiment
    ON physical_errors(experiment_id);

-- ---------------------------------------------------------
-- 7. Syndrome measurements
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS syndrome_measurements (
    measurement_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL UNIQUE
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    s1 SMALLINT NOT NULL,

    s2 SMALLINT NOT NULL,

    measured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_syndrome_bits
        CHECK (
            s1 IN (0, 1)
            AND s2 IN (0, 1)
        )
);

-- ---------------------------------------------------------
-- 8. Recovery decisions
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS recovery_decisions (
    decision_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL UNIQUE
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    detected_qubit SMALLINT,

    applied_gate VARCHAR(10) NOT NULL,

    recovery recovery_status NOT NULL,

    decision_reason TEXT NOT NULL,

    decided_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_detected_qubit
        CHECK (
            detected_qubit IS NULL
            OR detected_qubit BETWEEN 0 AND 2
        ),

    CONSTRAINT valid_recovery_gate
        CHECK (applied_gate IN ('I', 'X'))
);

-- ---------------------------------------------------------
-- 9. Stabilizer definitions
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS stabilizers (
    stabilizer_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES quantum_codes(code_id),

    stabilizer_name VARCHAR(30) NOT NULL,

    pauli_operator VARCHAR(30) NOT NULL,

    description TEXT NOT NULL,

    UNIQUE (code_id, stabilizer_name)
);

INSERT INTO stabilizers (
    code_id,
    stabilizer_name,
    pauli_operator,
    description
)
SELECT
    code_id,
    'S1',
    'Z0Z1',
    'Measures parity between physical qubits zero and one.'
FROM quantum_codes
WHERE code_name = 'Three-Qubit Bit-Flip Code'

UNION ALL

SELECT
    code_id,
    'S2',
    'Z1Z2',
    'Measures parity between physical qubits one and two.'
FROM quantum_codes
WHERE code_name = 'Three-Qubit Bit-Flip Code'
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------
-- 10. State transition trigger
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF OLD.status = 'CREATED'
       AND NEW.status = 'ENCODED' THEN
        RETURN NEW;
    END IF;

    IF OLD.status = 'ENCODED'
       AND NEW.status = 'CORRUPTED' THEN
        RETURN NEW;
    END IF;

    IF OLD.status IN ('ENCODED', 'CORRUPTED')
       AND NEW.status = 'SYNDROME_MEASURED' THEN
        RETURN NEW;
    END IF;

    IF OLD.status = 'SYNDROME_MEASURED'
       AND NEW.status IN ('RECOVERED', 'FAILED') THEN
        RETURN NEW;
    END IF;

    RAISE EXCEPTION
        'Invalid experiment transition: % -> %',
        OLD.status,
        NEW.status;
END;
$$;

DROP TRIGGER IF EXISTS trg_experiment_transition
ON experiments;

CREATE TRIGGER trg_experiment_transition
BEFORE UPDATE OF status
ON experiments
FOR EACH ROW
EXECUTE FUNCTION validate_experiment_transition();

-- ---------------------------------------------------------
-- 11. Syndrome decoding function
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION decode_syndrome(
    p_s1 SMALLINT,
    p_s2 SMALLINT
)
RETURNS SMALLINT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF p_s1 NOT IN (0, 1) OR p_s2 NOT IN (0, 1) THEN
        RAISE EXCEPTION 'Invalid syndrome bits';
    END IF;

    RETURN CASE
        WHEN p_s1 = 0 AND p_s2 = 0 THEN -1
        WHEN p_s1 = 1 AND p_s2 = 0 THEN 0
        WHEN p_s1 = 1 AND p_s2 = 1 THEN 1
        WHEN p_s1 = 0 AND p_s2 = 1 THEN 2
    END;
END;
$$;

-- -1 represents no error.
-- 0, 1, 2 represent the physical error locations.

-- ---------------------------------------------------------
-- 12. Theoretical failure probability
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION bit_flip_failure_probability(
    p DOUBLE PRECISION
)
RETURNS DOUBLE PRECISION
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF p < 0 OR p > 1 THEN
        RAISE EXCEPTION
            'Error probability must be between zero and one';
    END IF;

    RETURN 3 * p * p * (1 - p) + p * p * p;
END;
$$;

-- ---------------------------------------------------------
-- 13. Experiment creation procedure
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE create_experiment(
    p_state_id BIGINT,
    p_name VARCHAR(150),
    p_error_probability DOUBLE PRECISION,
    INOUT p_experiment_id BIGINT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_code_id BIGINT;
BEGIN
    IF p_error_probability < 0
       OR p_error_probability > 1 THEN
        RAISE EXCEPTION 'Invalid physical error probability';
    END IF;

    SELECT code_id
    INTO v_code_id
    FROM quantum_codes
    WHERE code_name = 'Three-Qubit Bit-Flip Code';

    IF v_code_id IS NULL THEN
        RAISE EXCEPTION 'Quantum code configuration not found';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM logical_states
        WHERE logical_state_id = p_state_id
    ) THEN
        RAISE EXCEPTION 'Logical state does not exist';
    END IF;

    INSERT INTO experiments (
        code_id,
        logical_state_id,
        experiment_name,
        physical_error_probability
    )
    VALUES (
        v_code_id,
        p_state_id,
        p_name,
        p_error_probability
    )
    RETURNING experiment_id INTO p_experiment_id;

    UPDATE experiments
    SET status = 'ENCODED'
    WHERE experiment_id = p_experiment_id;
END;
$$;

-- ---------------------------------------------------------
-- 14. Workflow processing procedure
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE process_experiment(
    p_experiment_id BIGINT,
    p_s1 SMALLINT,
    p_s2 SMALLINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_detected SMALLINT;
    v_error_count INTEGER;
    v_status experiment_status;
BEGIN
    SELECT status
    INTO v_status
    FROM experiments
    WHERE experiment_id = p_experiment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment not found';
    END IF;

    IF v_status NOT IN ('ENCODED', 'CORRUPTED') THEN
        RAISE EXCEPTION
            'Experiment is not ready for syndrome measurement';
    END IF;

    v_detected := decode_syndrome(p_s1, p_s2);

    SELECT COUNT(*)
    INTO v_error_count
    FROM physical_errors
    WHERE experiment_id = p_experiment_id;

    INSERT INTO syndrome_measurements (
        experiment_id,
        s1,
        s2
    )
    VALUES (
        p_experiment_id,
        p_s1,
        p_s2
    );

    UPDATE experiments
    SET status = 'SYNDROME_MEASURED'
    WHERE experiment_id = p_experiment_id;

    IF v_detected = -1 THEN
        INSERT INTO recovery_decisions (
            experiment_id,
            detected_qubit,
            applied_gate,
            recovery,
            decision_reason
        )
        VALUES (
            p_experiment_id,
            NULL,
            'I',
            'NOT_REQUIRED',
            'Zero syndrome indicates no detectable bit-flip error.'
        );

    ELSIF v_error_count <= 1 THEN
        INSERT INTO recovery_decisions (
            experiment_id,
            detected_qubit,
            applied_gate,
            recovery,
            decision_reason
        )
        VALUES (
            p_experiment_id,
            v_detected,
            'X',
            'CORRECTED',
            'Syndrome identifies a single physical bit-flip location.'
        );

    ELSE
        INSERT INTO recovery_decisions (
            experiment_id,
            detected_qubit,
            applied_gate,
            recovery,
            decision_reason
        )
        VALUES (
            p_experiment_id,
            v_detected,
            'X',
            'UNCORRECTABLE',
            'Multiple physical errors exceed the guaranteed correction capability.'
        );
    END IF;
END;
$$;

-- ---------------------------------------------------------
-- 15. Eligibility and recovery validation view
-- ---------------------------------------------------------

CREATE OR REPLACE VIEW experiment_recovery_report AS
SELECT
    e.experiment_id,
    e.experiment_name,
    e.status,
    e.physical_error_probability,
    COALESCE(err.error_count, 0) AS physical_error_count,
    sm.s1,
    sm.s2,
    rd.detected_qubit,
    rd.applied_gate,
    rd.recovery,
    e.initial_fidelity,
    e.recovered_fidelity,
    CASE
        WHEN rd.recovery = 'CORRECTED'
             AND e.recovered_fidelity >= 0.999999
            THEN TRUE
        WHEN rd.recovery = 'NOT_REQUIRED'
             AND COALESCE(err.error_count, 0) = 0
             AND e.recovered_fidelity >= 0.999999
            THEN TRUE
        ELSE FALSE
    END AS recovery_verified
FROM experiments e
LEFT JOIN (
    SELECT
        experiment_id,
        COUNT(*) AS error_count
    FROM physical_errors
    GROUP BY experiment_id
) err
    ON err.experiment_id = e.experiment_id
LEFT JOIN syndrome_measurements sm
    ON sm.experiment_id = e.experiment_id
LEFT JOIN recovery_decisions rd
    ON rd.experiment_id = e.experiment_id;

-- ---------------------------------------------------------
-- 16. Sample experiment creation
-- ---------------------------------------------------------

DO $$
DECLARE
    v_state BIGINT;
    v_experiment BIGINT;
    v_q0 BIGINT;
    v_q1 BIGINT;
    v_q2 BIGINT;
    v_code BIGINT;
BEGIN
    SELECT logical_state_id
    INTO v_state
    FROM logical_states
    WHERE state_name = 'Equal Superposition'
    ORDER BY logical_state_id
    LIMIT 1;

    SELECT code_id
    INTO v_code
    FROM quantum_codes
    WHERE code_name = 'Three-Qubit Bit-Flip Code';

    SELECT qubit_id INTO v_q0
    FROM physical_qubits
    WHERE code_id = v_code AND qubit_index = 0;

    SELECT qubit_id INTO v_q1
    FROM physical_qubits
    WHERE code_id = v_code AND qubit_index = 1;

    SELECT qubit_id INTO v_q2
    FROM physical_qubits
    WHERE code_id = v_code AND qubit_index = 2;

    -- Experiment A: no physical error.
    CALL create_experiment(
        v_state,
        'No Error Baseline',
        0.05,
        v_experiment
    );

    UPDATE experiments
    SET initial_fidelity = 1
    WHERE experiment_id = v_experiment;

    CALL process_experiment(v_experiment, 0, 0);

    UPDATE experiments
    SET status = 'RECOVERED',
        recovery = 'NOT_REQUIRED',
        recovered_fidelity = 1,
        completed_at = NOW()
    WHERE experiment_id = v_experiment;

    -- Experiment B: bit flip on physical qubit zero.
    CALL create_experiment(
        v_state,
        'Single Qubit Zero Error',
        0.05,
        v_experiment
    );

    INSERT INTO physical_errors (
        experiment_id,
        qubit_id,
        error_type
    )
    VALUES (
        v_experiment,
        v_q0,
        'BIT_FLIP_X'
    );

    UPDATE experiments
    SET status = 'CORRUPTED',
        initial_fidelity = 0
    WHERE experiment_id = v_experiment;

    CALL process_experiment(v_experiment, 1, 0);

    UPDATE experiments
    SET status = 'RECOVERED',
        recovery = 'CORRECTED',
        recovered_fidelity = 1,
        completed_at = NOW()
    WHERE experiment_id = v_experiment;

    -- Experiment C: bit flip on physical qubit one.
    CALL create_experiment(
        v_state,
        'Single Qubit One Error',
        0.05,
        v_experiment
    );

    INSERT INTO physical_errors (
        experiment_id,
        qubit_id,
        error_type
    )
    VALUES (
        v_experiment,
        v_q1,
        'BIT_FLIP_X'
    );

    UPDATE experiments
    SET status = 'CORRUPTED',
        initial_fidelity = 0
    WHERE experiment_id = v_experiment;

    CALL process_experiment(v_experiment, 1, 1);

    UPDATE experiments
    SET status = 'RECOVERED',
        recovery = 'CORRECTED',
        recovered_fidelity = 1,
        completed_at = NOW()
    WHERE experiment_id = v_experiment;

    -- Experiment D: bit flip on physical qubit two.
    CALL create_experiment(
        v_state,
        'Single Qubit Two Error',
        0.05,
        v_experiment
    );

    INSERT INTO physical_errors (
        experiment_id,
        qubit_id,
        error_type
    )
    VALUES (
        v_experiment,
        v_q2,
        'BIT_FLIP_X'
    );

    UPDATE experiments
    SET status = 'CORRUPTED',
        initial_fidelity = 0
    WHERE experiment_id = v_experiment;

    CALL process_experiment(v_experiment, 0, 1);

    UPDATE experiments
    SET status = 'RECOVERED',
        recovery = 'CORRECTED',
        recovered_fidelity = 1,
        completed_at = NOW()
    WHERE experiment_id = v_experiment;

    -- Experiment E: two errors.
    CALL create_experiment(
        v_state,
        'Double Error Failure',
        0.05,
        v_experiment
    );

    INSERT INTO physical_errors (
        experiment_id,
        qubit_id,
        error_type
    )
    VALUES
        (v_experiment, v_q0, 'BIT_FLIP_X'),
        (v_experiment, v_q1, 'BIT_FLIP_X');

    UPDATE experiments
    SET status = 'CORRUPTED',
        initial_fidelity = 0
    WHERE experiment_id = v_experiment;

    CALL process_experiment(v_experiment, 0, 1);

    UPDATE experiments
    SET status = 'FAILED',
        recovery = 'UNCORRECTABLE',
        recovered_fidelity = 0,
        completed_at = NOW()
    WHERE experiment_id = v_experiment;
END;
$$;

-- ---------------------------------------------------------
-- 17. Retrieval queries
-- ---------------------------------------------------------

SELECT
    experiment_id,
    experiment_name,
    status,
    recovery,
    physical_error_probability
FROM experiments
ORDER BY experiment_id;

SELECT *
FROM experiment_recovery_report
ORDER BY experiment_id;

-- ---------------------------------------------------------
-- 18. Syndrome validation queries
-- ---------------------------------------------------------

SELECT
    s1,
    s2,
    decode_syndrome(s1, s2) AS detected_qubit
FROM (
    VALUES
        (0::SMALLINT, 0::SMALLINT),
        (1::SMALLINT, 0::SMALLINT),
        (1::SMALLINT, 1::SMALLINT),
        (0::SMALLINT, 1::SMALLINT)
) AS syndromes(s1, s2);

-- ---------------------------------------------------------
-- 19. Aggregation and reporting
-- ---------------------------------------------------------

SELECT
    recovery,
    COUNT(*) AS experiment_count,
    AVG(recovered_fidelity) AS mean_recovered_fidelity
FROM experiments
GROUP BY recovery
ORDER BY recovery;

SELECT
    status,
    COUNT(*) AS total_experiments
FROM experiments
GROUP BY status
ORDER BY status;

SELECT
    e.experiment_name,
    COUNT(pe.error_id) AS number_of_physical_errors,
    sm.s1,
    sm.s2,
    rd.detected_qubit,
    rd.recovery
FROM experiments e
LEFT JOIN physical_errors pe
    ON pe.experiment_id = e.experiment_id
LEFT JOIN syndrome_measurements sm
    ON sm.experiment_id = e.experiment_id
LEFT JOIN recovery_decisions rd
    ON rd.experiment_id = e.experiment_id
GROUP BY
    e.experiment_id,
    e.experiment_name,
    sm.s1,
    sm.s2,
    rd.detected_qubit,
    rd.recovery
ORDER BY e.experiment_id;

-- ---------------------------------------------------------
-- 20. CTE-based theoretical performance analysis
-- ---------------------------------------------------------

WITH probabilities(p) AS (
    VALUES
        (0.001::DOUBLE PRECISION),
        (0.01::DOUBLE PRECISION),
        (0.05::DOUBLE PRECISION),
        (0.10::DOUBLE PRECISION),
        (0.20::DOUBLE PRECISION)
),
performance AS (
    SELECT
        p,
        3 * p * p * (1 - p) + p * p * p
            AS logical_failure_probability,
        1 - p AS physical_success_probability
    FROM probabilities
)
SELECT
    p AS physical_error_probability,
    physical_success_probability,
    logical_failure_probability,
    CASE
        WHEN logical_failure_probability < p
            THEN 'Improved'
        ELSE 'Not improved'
    END AS correction_comparison
FROM performance
ORDER BY p;

-- ---------------------------------------------------------
-- 21. Data integrity validation
-- ---------------------------------------------------------

SELECT
    e.experiment_id,
    e.experiment_name,
    CASE
        WHEN sm.experiment_id IS NULL
            THEN 'Missing syndrome'
        WHEN rd.experiment_id IS NULL
            THEN 'Missing recovery decision'
        WHEN e.status = 'RECOVERED'
             AND e.recovered_fidelity < 0.999999
            THEN 'Fidelity validation failure'
        WHEN e.status = 'FAILED'
             AND rd.recovery <> 'UNCORRECTABLE'
            THEN 'Recovery classification mismatch'
        ELSE 'Valid'
    END AS validation_result
FROM experiments e
LEFT JOIN syndrome_measurements sm
    ON sm.experiment_id = e.experiment_id
LEFT JOIN recovery_decisions rd
    ON rd.experiment_id = e.experiment_id
ORDER BY e.experiment_id;

-- ---------------------------------------------------------
-- 22. Theoretical probability report
-- ---------------------------------------------------------

SELECT
    p,
    bit_flip_failure_probability(p)
        AS theoretical_logical_failure_probability
FROM (
    VALUES
        (0.001::DOUBLE PRECISION),
        (0.01::DOUBLE PRECISION),
        (0.05::DOUBLE PRECISION),
        (0.10::DOUBLE PRECISION)
) AS error_rates(p);

COMMIT;
