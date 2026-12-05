/*
===============================================================================
SURFACE CODE QUANTUM ERROR CORRECTION DATABASE
PostgreSQL 14+

Domain:
- Quantum processors
- Surface-code lattice configurations
- Physical data qubits
- X and Z stabilizers
- Logical operators
- Experimental runs
- Noise models
- Syndrome measurement rounds
- Syndrome defects
- Decoding results
- Correction operations
- Logical error events
- Performance reporting

The schema uses a periodic square toric-code model.

A toric code is a surface-code architecture with periodic boundaries
and two encoded logical qubits.
===============================================================================
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS surface_qec;

SET search_path TO surface_qec, public;

-- ============================================================================
-- DOMAIN TYPES
-- ============================================================================

CREATE TYPE pauli_type AS ENUM ('X', 'Z');

CREATE TYPE stabilizer_type AS ENUM ('STAR_X', 'PLAQUETTE_Z');

CREATE TYPE experiment_status AS ENUM (
    'CREATED',
    'RUNNING',
    'COMPLETED',
    'FAILED'
);

CREATE TYPE decoder_type AS ENUM (
    'EXACT_MATCHING',
    'MINIMUM_WEIGHT_MATCHING',
    'UNION_FIND',
    'BELIEF_PROPAGATION'
);

CREATE TYPE measurement_status AS ENUM (
    'VALID',
    'INVALID',
    'MISSING'
);

-- ============================================================================
-- QUANTUM PROCESSORS
-- ============================================================================

CREATE TABLE processors (
    processor_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    processor_name VARCHAR(120) NOT NULL UNIQUE,
    manufacturer VARCHAR(120) NOT NULL,
    architecture VARCHAR(80) NOT NULL,
    physical_qubit_capacity INTEGER NOT NULL CHECK (
        physical_qubit_capacity > 0
    ),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- CODE CONFIGURATIONS
-- ============================================================================

CREATE TABLE code_configurations (
    code_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    processor_id BIGINT REFERENCES processors(processor_id),

    code_name VARCHAR(120) NOT NULL,

    code_family VARCHAR(50) NOT NULL
        CHECK (code_family = 'TORIC_SURFACE_CODE'),

    distance INTEGER NOT NULL CHECK (distance >= 3),

    lattice_boundary VARCHAR(20) NOT NULL DEFAULT 'PERIODIC'
        CHECK (lattice_boundary = 'PERIODIC'),

    data_qubit_count INTEGER GENERATED ALWAYS AS (
        2 * distance * distance
    ) STORED,

    stabilizer_count INTEGER GENERATED ALWAYS AS (
        2 * distance * distance
    ) STORED,

    encoded_logical_qubits INTEGER NOT NULL DEFAULT 2
        CHECK (encoded_logical_qubits = 2),

    UNIQUE (processor_id, code_name),

    CHECK (
        data_qubit_count <= 100000
    )
);

-- ============================================================================
-- DATA QUBITS
-- ============================================================================

CREATE TABLE data_qubits (
    qubit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES code_configurations(code_id)
        ON DELETE CASCADE,

    local_index INTEGER NOT NULL CHECK (local_index >= 0),

    orientation CHAR(1) NOT NULL CHECK (
        orientation IN ('H', 'V')
    ),

    lattice_x INTEGER NOT NULL CHECK (lattice_x >= 0),

    lattice_y INTEGER NOT NULL CHECK (lattice_y >= 0),

    UNIQUE (code_id, local_index),

    UNIQUE (
        code_id,
        orientation,
        lattice_x,
        lattice_y
    )
);

CREATE INDEX idx_data_qubits_code
    ON data_qubits(code_id);

-- ============================================================================
-- STABILIZERS
-- ============================================================================

CREATE TABLE stabilizers (
    stabilizer_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES code_configurations(code_id)
        ON DELETE CASCADE,

    local_index INTEGER NOT NULL CHECK (local_index >= 0),

    stabilizer_kind stabilizer_type NOT NULL,

    lattice_x INTEGER NOT NULL CHECK (lattice_x >= 0),

    lattice_y INTEGER NOT NULL CHECK (lattice_y >= 0),

    UNIQUE (code_id, local_index),

    UNIQUE (
        code_id,
        stabilizer_kind,
        lattice_x,
        lattice_y
    )
);

CREATE INDEX idx_stabilizers_code_type
    ON stabilizers(code_id, stabilizer_kind);

-- ============================================================================
-- STABILIZER-TO-QUBIT CONNECTIVITY
-- ============================================================================

CREATE TABLE stabilizer_support (
    stabilizer_id BIGINT NOT NULL
        REFERENCES stabilizers(stabilizer_id)
        ON DELETE CASCADE,

    qubit_id BIGINT NOT NULL
        REFERENCES data_qubits(qubit_id)
        ON DELETE CASCADE,

    PRIMARY KEY (stabilizer_id, qubit_id)
);

CREATE INDEX idx_support_qubit
    ON stabilizer_support(qubit_id);

-- ============================================================================
-- LOGICAL OPERATORS
-- ============================================================================

CREATE TABLE logical_operators (
    logical_operator_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES code_configurations(code_id)
        ON DELETE CASCADE,

    operator_name VARCHAR(80) NOT NULL,

    pauli pauli_type NOT NULL,

    logical_index INTEGER NOT NULL CHECK (
        logical_index >= 0
    ),

    UNIQUE (code_id, operator_name),

    UNIQUE (code_id, pauli, logical_index)
);

CREATE TABLE logical_operator_support (
    logical_operator_id BIGINT NOT NULL
        REFERENCES logical_operators(logical_operator_id)
        ON DELETE CASCADE,

    qubit_id BIGINT NOT NULL
        REFERENCES data_qubits(qubit_id)
        ON DELETE CASCADE,

    PRIMARY KEY (logical_operator_id, qubit_id)
);

-- ============================================================================
-- NOISE MODELS
-- ============================================================================

CREATE TABLE noise_models (
    noise_model_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    model_name VARCHAR(120) NOT NULL UNIQUE,

    x_error_probability DOUBLE PRECISION NOT NULL CHECK (
        x_error_probability BETWEEN 0 AND 1
    ),

    z_error_probability DOUBLE PRECISION NOT NULL CHECK (
        z_error_probability BETWEEN 0 AND 1
    ),

    measurement_error_probability DOUBLE PRECISION NOT NULL CHECK (
        measurement_error_probability BETWEEN 0 AND 1
    ),

    description TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- DECODER CONFIGURATION
-- ============================================================================

CREATE TABLE decoder_configurations (
    decoder_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    decoder_name VARCHAR(120) NOT NULL UNIQUE,

    algorithm decoder_type NOT NULL,

    maximum_defects INTEGER NOT NULL CHECK (
        maximum_defects > 0
    ),

    deterministic BOOLEAN NOT NULL DEFAULT TRUE,

    configuration JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (jsonb_typeof(configuration) = 'object')
);

-- ============================================================================
-- EXPERIMENTS
-- ============================================================================

CREATE TABLE experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES code_configurations(code_id),

    noise_model_id BIGINT NOT NULL
        REFERENCES noise_models(noise_model_id),

    decoder_id BIGINT NOT NULL
        REFERENCES decoder_configurations(decoder_id),

    experiment_name VARCHAR(160) NOT NULL,

    status experiment_status NOT NULL DEFAULT 'CREATED',

    requested_rounds INTEGER NOT NULL CHECK (
        requested_rounds > 0
    ),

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
    )
);

CREATE INDEX idx_experiments_status
    ON experiments(status, created_at DESC);

CREATE INDEX idx_experiments_code
    ON experiments(code_id, created_at DESC);

-- ============================================================================
-- MEASUREMENT ROUNDS
-- ============================================================================

CREATE TABLE measurement_rounds (
    round_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    round_number INTEGER NOT NULL CHECK (
        round_number > 0
    ),

    measurement_state measurement_status NOT NULL DEFAULT 'VALID',

    x_defect_count INTEGER NOT NULL DEFAULT 0 CHECK (
        x_defect_count >= 0
    ),

    z_defect_count INTEGER NOT NULL DEFAULT 0 CHECK (
        z_defect_count >= 0
    ),

    measurement_duration_us BIGINT CHECK (
        measurement_duration_us IS NULL
        OR measurement_duration_us >= 0
    ),

    measured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (experiment_id, round_number)
);

CREATE INDEX idx_rounds_experiment
    ON measurement_rounds(experiment_id, round_number);

-- ============================================================================
-- SYNDROME DEFECTS
-- ============================================================================

CREATE TABLE syndrome_defects (
    defect_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    round_id BIGINT NOT NULL
        REFERENCES measurement_rounds(round_id)
        ON DELETE CASCADE,

    stabilizer_id BIGINT NOT NULL
        REFERENCES stabilizers(stabilizer_id),

    observed_eigenvalue SMALLINT NOT NULL CHECK (
        observed_eigenvalue IN (-1, 1)
    ),

    UNIQUE (round_id, stabilizer_id)
);

CREATE INDEX idx_defects_round
    ON syndrome_defects(round_id);

CREATE INDEX idx_defects_stabilizer
    ON syndrome_defects(stabilizer_id);

-- ============================================================================
-- DECODING RESULTS
-- ============================================================================

CREATE TABLE decoding_results (
    decoding_result_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    round_id BIGINT NOT NULL UNIQUE
        REFERENCES measurement_rounds(round_id)
        ON DELETE CASCADE,

    decoder_id BIGINT NOT NULL
        REFERENCES decoder_configurations(decoder_id),

    estimated_error_weight INTEGER NOT NULL CHECK (
        estimated_error_weight >= 0
    ),

    decoding_duration_us BIGINT NOT NULL CHECK (
        decoding_duration_us >= 0
    ),

    matching_cost INTEGER CHECK (
        matching_cost IS NULL OR matching_cost >= 0
    ),

    successful BOOLEAN NOT NULL,

    decoded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- CORRECTION OPERATIONS
-- ============================================================================

CREATE TABLE correction_operations (
    correction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    decoding_result_id BIGINT NOT NULL
        REFERENCES decoding_results(decoding_result_id)
        ON DELETE CASCADE,

    qubit_id BIGINT NOT NULL
        REFERENCES data_qubits(qubit_id),

    correction_pauli pauli_type NOT NULL,

    applied BOOLEAN NOT NULL DEFAULT FALSE,

    applied_at TIMESTAMPTZ,

    UNIQUE (
        decoding_result_id,
        qubit_id,
        correction_pauli
    ),

    CHECK (
        applied = FALSE OR applied_at IS NOT NULL
    )
);

CREATE INDEX idx_corrections_result
    ON correction_operations(decoding_result_id);

-- ============================================================================
-- LOGICAL ERROR EVENTS
-- ============================================================================

CREATE TABLE logical_error_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    round_id BIGINT NOT NULL
        REFERENCES measurement_rounds(round_id)
        ON DELETE CASCADE,

    logical_operator_id BIGINT NOT NULL
        REFERENCES logical_operators(logical_operator_id),

    observed BOOLEAN NOT NULL,

    residual_weight INTEGER NOT NULL CHECK (
        residual_weight >= 0
    ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (round_id, logical_operator_id)
);

CREATE INDEX idx_logical_events_experiment
    ON logical_error_events(experiment_id);

-- ============================================================================
-- INTEGRITY FUNCTIONS
-- ============================================================================

CREATE OR REPLACE FUNCTION validate_qubit_position()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    code_distance INTEGER;
BEGIN
    SELECT distance
    INTO code_distance
    FROM code_configurations
    WHERE code_id = NEW.code_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Code configuration does not exist';
    END IF;

    IF NEW.lattice_x >= code_distance
       OR NEW.lattice_y >= code_distance THEN
        RAISE EXCEPTION 'Qubit position exceeds lattice boundaries';
    END IF;

    IF NEW.local_index >= 2 * code_distance * code_distance THEN
        RAISE EXCEPTION 'Qubit index exceeds lattice capacity';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_qubit_position
BEFORE INSERT OR UPDATE ON data_qubits
FOR EACH ROW
EXECUTE FUNCTION validate_qubit_position();

CREATE OR REPLACE FUNCTION validate_stabilizer_position()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    code_distance INTEGER;
BEGIN
    SELECT distance
    INTO code_distance
    FROM code_configurations
    WHERE code_id = NEW.code_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Unknown code configuration';
    END IF;

    IF NEW.lattice_x >= code_distance
       OR NEW.lattice_y >= code_distance THEN
        RAISE EXCEPTION 'Stabilizer exceeds lattice boundaries';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_stabilizer_position
BEFORE INSERT OR UPDATE ON stabilizers
FOR EACH ROW
EXECUTE FUNCTION validate_stabilizer_position();

-- Prevent linking a stabilizer to a qubit from another code.
CREATE OR REPLACE FUNCTION validate_stabilizer_support()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    stabilizer_code BIGINT;
    qubit_code BIGINT;
BEGIN
    SELECT code_id
    INTO stabilizer_code
    FROM stabilizers
    WHERE stabilizer_id = NEW.stabilizer_id;

    SELECT code_id
    INTO qubit_code
    FROM data_qubits
    WHERE qubit_id = NEW.qubit_id;

    IF stabilizer_code IS DISTINCT FROM qubit_code THEN
        RAISE EXCEPTION
            'Stabilizer and qubit must belong to the same code';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_stabilizer_support
BEFORE INSERT OR UPDATE ON stabilizer_support
FOR EACH ROW
EXECUTE FUNCTION validate_stabilizer_support();

-- ============================================================================
-- EXPERIMENT STATE MANAGEMENT
-- ============================================================================

CREATE OR REPLACE FUNCTION enforce_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status = 'COMPLETED' OR OLD.status = 'FAILED' THEN
        IF NEW.status <> OLD.status THEN
            RAISE EXCEPTION
                'Terminal experiment state cannot be changed';
        END IF;
    END IF;

    IF OLD.status = 'CREATED'
       AND NEW.status NOT IN ('CREATED', 'RUNNING', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid CREATED transition';
    END IF;

    IF OLD.status = 'RUNNING'
       AND NEW.status NOT IN ('RUNNING', 'COMPLETED', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid RUNNING transition';
    END IF;

    IF NEW.status = 'RUNNING'
       AND NEW.started_at IS NULL THEN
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
BEFORE UPDATE OF status ON experiments
FOR EACH ROW
EXECUTE FUNCTION enforce_experiment_transition();

-- ============================================================================
-- VALIDATION VIEWS
-- ============================================================================

CREATE OR REPLACE VIEW code_integrity_report AS
SELECT
    c.code_id,
    c.code_name,
    c.distance,
    c.data_qubit_count,
    COUNT(DISTINCT q.qubit_id) AS registered_qubits,
    COUNT(DISTINCT s.stabilizer_id) AS registered_stabilizers,
    COUNT(DISTINCT s.stabilizer_id)
        FILTER (WHERE s.stabilizer_kind = 'STAR_X')
        AS x_stabilizers,
    COUNT(DISTINCT s.stabilizer_id)
        FILTER (WHERE s.stabilizer_kind = 'PLAQUETTE_Z')
        AS z_stabilizers,
    (
        COUNT(DISTINCT q.qubit_id) = c.data_qubit_count
    ) AS qubit_capacity_valid,
    (
        COUNT(DISTINCT s.stabilizer_id) = c.stabilizer_count
    ) AS stabilizer_capacity_valid
FROM code_configurations c
LEFT JOIN data_qubits q ON q.code_id = c.code_id
LEFT JOIN stabilizers s ON s.code_id = c.code_id
GROUP BY c.code_id;

CREATE OR REPLACE VIEW experiment_performance AS
SELECT
    e.experiment_id,
    e.experiment_name,
    c.distance,
    e.status,
    COUNT(DISTINCT r.round_id) AS completed_measurement_rounds,
    COALESCE(SUM(r.x_defect_count), 0) AS total_x_defects,
    COALESCE(SUM(r.z_defect_count), 0) AS total_z_defects,
    COUNT(DISTINCT le.event_id) FILTER (
        WHERE le.observed = TRUE
    ) AS logical_error_events,
    AVG(r.measurement_duration_us) AS average_measurement_time_us
FROM experiments e
JOIN code_configurations c
    ON c.code_id = e.code_id
LEFT JOIN measurement_rounds r
    ON r.experiment_id = e.experiment_id
LEFT JOIN logical_error_events le
    ON le.experiment_id = e.experiment_id
GROUP BY e.experiment_id, e.experiment_name, c.distance, e.status;

-- ============================================================================
-- DEFECT AGGREGATION
-- ============================================================================

CREATE OR REPLACE FUNCTION get_syndrome_summary(
    requested_round BIGINT
)
RETURNS TABLE (
    stabilizer_kind stabilizer_type,
    defect_count BIGINT
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        s.stabilizer_kind,
        COUNT(sd.defect_id)
    FROM measurement_rounds mr
    JOIN experiments e
        ON e.experiment_id = mr.experiment_id
    JOIN code_configurations c
        ON c.code_id = e.code_id
    JOIN stabilizers s
        ON s.code_id = c.code_id
    LEFT JOIN syndrome_defects sd
        ON sd.stabilizer_id = s.stabilizer_id
        AND sd.round_id = mr.round_id
    WHERE mr.round_id = requested_round
    GROUP BY s.stabilizer_kind;
$$;

-- ============================================================================
-- WORKFLOW PROCESSING PROCEDURE
-- ============================================================================

CREATE OR REPLACE PROCEDURE start_experiment(
    requested_experiment BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE experiments
    SET status = 'RUNNING',
        started_at = CURRENT_TIMESTAMP
    WHERE experiment_id = requested_experiment
      AND status = 'CREATED';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Experiment is missing or cannot be started';
    END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE complete_experiment(
    requested_experiment BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    expected_rounds INTEGER;
    actual_rounds INTEGER;
BEGIN
    SELECT requested_rounds
    INTO expected_rounds
    FROM experiments
    WHERE experiment_id = requested_experiment
      AND status = 'RUNNING'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment is not running';
    END IF;

    SELECT COUNT(*)
    INTO actual_rounds
    FROM measurement_rounds
    WHERE experiment_id = requested_experiment
      AND measurement_state = 'VALID';

    IF actual_rounds <> expected_rounds THEN
        RAISE EXCEPTION
            'Expected % valid rounds, found %',
            expected_rounds,
            actual_rounds;
    END IF;

    UPDATE experiments
    SET status = 'COMPLETED',
        completed_at = CURRENT_TIMESTAMP
    WHERE experiment_id = requested_experiment;
END;
$$;

-- ============================================================================
-- ELIGIBILITY EVALUATION
-- ============================================================================

CREATE OR REPLACE VIEW decoding_eligibility AS
SELECT
    e.experiment_id,
    e.experiment_name,
    e.status,
    e.requested_rounds,
    COUNT(DISTINCT mr.round_id) AS valid_rounds,
    COUNT(DISTINCT dr.decoding_result_id) AS decoded_rounds,
    (
        e.status = 'RUNNING'
        AND COUNT(DISTINCT mr.round_id) = e.requested_rounds
        AND COUNT(DISTINCT dr.decoding_result_id) =
            e.requested_rounds
    ) AS eligible_for_completion
FROM experiments e
LEFT JOIN measurement_rounds mr
    ON mr.experiment_id = e.experiment_id
    AND mr.measurement_state = 'VALID'
LEFT JOIN decoding_results dr
    ON dr.round_id = mr.round_id
GROUP BY
    e.experiment_id,
    e.experiment_name,
    e.status,
    e.requested_rounds;

-- ============================================================================
-- SAMPLE DATA
-- ============================================================================

INSERT INTO processors (
    processor_name,
    manufacturer,
    architecture,
    physical_qubit_capacity
)
VALUES
(
    'QEC-Research-Processor-01',
    'Quantum Research Systems',
    'Superconducting',
    1000
),
(
    'QEC-Experimental-Processor-02',
    'Quantum Research Systems',
    'Superconducting',
    2000
);

INSERT INTO code_configurations (
    processor_id,
    code_name,
    code_family,
    distance
)
VALUES
(1, 'Toric-D3', 'TORIC_SURFACE_CODE', 3),
(2, 'Toric-D5', 'TORIC_SURFACE_CODE', 5);

-- Generate data-qubit coordinates.
INSERT INTO data_qubits (
    code_id,
    local_index,
    orientation,
    lattice_x,
    lattice_y
)
SELECT
    c.code_id,
    g.local_index,
    CASE
        WHEN g.local_index < c.distance * c.distance
            THEN 'H'
        ELSE 'V'
    END,
    CASE
        WHEN g.local_index < c.distance * c.distance
            THEN g.local_index % c.distance
        ELSE (g.local_index - c.distance * c.distance)
            % c.distance
    END,
    CASE
        WHEN g.local_index < c.distance * c.distance
            THEN g.local_index / c.distance
        ELSE (g.local_index - c.distance * c.distance)
            / c.distance
    END
FROM code_configurations c
CROSS JOIN LATERAL generate_series(
    0,
    c.data_qubit_count - 1
) AS g(local_index);

-- Generate vertex and plaquette stabilizers.
INSERT INTO stabilizers (
    code_id,
    local_index,
    stabilizer_kind,
    lattice_x,
    lattice_y
)
SELECT
    c.code_id,
    g.local_index,
    CASE
        WHEN g.local_index < c.distance * c.distance
            THEN 'STAR_X'::stabilizer_type
        ELSE 'PLAQUETTE_Z'::stabilizer_type
    END,
    g.local_index % c.distance,
    g.local_index / c.distance
FROM code_configurations c
CROSS JOIN LATERAL generate_series(
    0,
    2 * c.distance * c.distance - 1
) AS g(local_index);

INSERT INTO logical_operators (
    code_id,
    operator_name,
    pauli,
    logical_index
)
VALUES
(1, 'Logical-X-0', 'X', 0),
(1, 'Logical-Z-0', 'Z', 0),
(1, 'Logical-X-1', 'X', 1),
(1, 'Logical-Z-1', 'Z', 1),
(2, 'Logical-X-0', 'X', 0),
(2, 'Logical-Z-0', 'Z', 0),
(2, 'Logical-X-1', 'X', 1),
(2, 'Logical-Z-1', 'Z', 1);

INSERT INTO noise_models (
    model_name,
    x_error_probability,
    z_error_probability,
    measurement_error_probability,
    description
)
VALUES
(
    'Independent-Pauli-Low',
    0.01,
    0.01,
    0.005,
    'Independent phenomenological Pauli noise.'
),
(
    'Independent-Pauli-Moderate',
    0.05,
    0.05,
    0.02,
    'Moderate independent Pauli and measurement noise.'
);

INSERT INTO decoder_configurations (
    decoder_name,
    algorithm,
    maximum_defects,
    deterministic,
    configuration
)
VALUES
(
    'Exact-Matching-Demo',
    'EXACT_MATCHING',
    20,
    TRUE,
    '{"metric":"unweighted_shortest_path","boundary":"periodic"}'
),
(
    'MWPM-Production-Profile',
    'MINIMUM_WEIGHT_MATCHING',
    100000,
    TRUE,
    '{"metric":"negative_log_likelihood","boundary":"periodic"}'
);

INSERT INTO experiments (
    code_id,
    noise_model_id,
    decoder_id,
    experiment_name,
    requested_rounds,
    random_seed
)
VALUES
(1, 1, 1, 'Distance-3-Baseline', 3, 42),
(2, 2, 2, 'Distance-5-Noise-Test', 5, 99);

-- ============================================================================
-- SAMPLE MEASUREMENT RECORDS
-- ============================================================================

CALL start_experiment(1);

INSERT INTO measurement_rounds (
    experiment_id,
    round_number,
    x_defect_count,
    z_defect_count,
    measurement_duration_us
)
VALUES
(1, 1, 2, 2, 120),
(1, 2, 0, 2, 115),
(1, 3, 2, 0, 118);

-- Record defects using existing stabilizers.
INSERT INTO syndrome_defects (
    round_id,
    stabilizer_id,
    observed_eigenvalue
)
SELECT
    mr.round_id,
    s.stabilizer_id,
    -1
FROM measurement_rounds mr
JOIN experiments e
    ON e.experiment_id = mr.experiment_id
JOIN stabilizers s
    ON s.code_id = e.code_id
WHERE mr.experiment_id = 1
  AND (
      (mr.round_number = 1 AND s.local_index IN (0, 1))
      OR
      (mr.round_number = 2 AND s.local_index = 0)
      OR
      (mr.round_number = 3 AND s.local_index = 1)
  )
LIMIT 5;

-- Successful and failed decoding examples.
INSERT INTO decoding_results (
    round_id,
    decoder_id,
    estimated_error_weight,
    decoding_duration_us,
    matching_cost,
    successful
)
SELECT
    mr.round_id,
    1,
    1,
    35,
    1,
    mr.round_number <> 3
FROM measurement_rounds mr
WHERE mr.experiment_id = 1;

-- An example correction operation.
INSERT INTO correction_operations (
    decoding_result_id,
    qubit_id,
    correction_pauli,
    applied,
    applied_at
)
SELECT
    dr.decoding_result_id,
    dq.qubit_id,
    'X',
    TRUE,
    CURRENT_TIMESTAMP
FROM decoding_results dr
JOIN measurement_rounds mr
    ON mr.round_id = dr.round_id
JOIN data_qubits dq
    ON dq.code_id = 1
WHERE mr.experiment_id = 1
  AND mr.round_number = 1
  AND dq.local_index = 0;

-- Logical error record.
INSERT INTO logical_error_events (
    experiment_id,
    round_id,
    logical_operator_id,
    observed,
    residual_weight
)
SELECT
    1,
    mr.round_id,
    lo.logical_operator_id,
    TRUE,
    3
FROM measurement_rounds mr
JOIN logical_operators lo
    ON lo.code_id = 1
WHERE mr.experiment_id = 1
  AND mr.round_number = 3
  AND lo.logical_index = 0
  AND lo.pauli = 'Z';

CALL complete_experiment(1);

-- The second experiment remains CREATED to represent an unstarted run.

COMMIT;

-- ============================================================================
-- RETRIEVAL QUERIES
-- ============================================================================

-- Registered surface-code architectures.
SELECT
    code_name,
    distance,
    data_qubit_count,
    stabilizer_count,
    encoded_logical_qubits
FROM code_configurations
ORDER BY distance;

-- Physical qubit inventory.
SELECT
    c.code_name,
    q.orientation,
    COUNT(*) AS physical_qubits
FROM data_qubits q
JOIN code_configurations c
    ON c.code_id = q.code_id
GROUP BY c.code_name, q.orientation
ORDER BY c.code_name, q.orientation;

-- Stabilizer support sizes.
SELECT
    s.stabilizer_id,
    s.stabilizer_kind,
    COUNT(ss.qubit_id) AS support_weight
FROM stabilizers s
LEFT JOIN stabilizer_support ss
    ON ss.stabilizer_id = s.stabilizer_id
GROUP BY s.stabilizer_id, s.stabilizer_kind;

-- ============================================================================
-- VALIDATION QUERIES
-- ============================================================================

SELECT *
FROM code_integrity_report
ORDER BY distance;

-- Detect incomplete stabilizers.
SELECT
    s.stabilizer_id,
    s.stabilizer_kind,
    COUNT(ss.qubit_id) AS support_size
FROM stabilizers s
LEFT JOIN stabilizer_support ss
    ON ss.stabilizer_id = s.stabilizer_id
GROUP BY s.stabilizer_id, s.stabilizer_kind
HAVING COUNT(ss.qubit_id) NOT IN (2, 4);

-- Find invalid measurement rounds.
SELECT *
FROM measurement_rounds
WHERE measurement_state <> 'VALID';

-- ============================================================================
-- SYNDROME EVALUATION
-- ============================================================================

SELECT
    mr.round_id,
    mr.round_number,
    mr.x_defect_count,
    mr.z_defect_count,
    COUNT(sd.defect_id) AS recorded_defects
FROM measurement_rounds mr
LEFT JOIN syndrome_defects sd
    ON sd.round_id = mr.round_id
GROUP BY
    mr.round_id,
    mr.round_number,
    mr.x_defect_count,
    mr.z_defect_count
ORDER BY mr.round_number;

-- ============================================================================
-- DECODING AND LOGICAL ERROR REPORTING
-- ============================================================================

SELECT
    e.experiment_name,
    c.distance,
    COUNT(DISTINCT dr.decoding_result_id) AS decoded_rounds,
    AVG(dr.decoding_duration_us) AS average_decode_time_us,
    SUM(dr.estimated_error_weight) AS estimated_error_weight
FROM experiments e
JOIN code_configurations c
    ON c.code_id = e.code_id
LEFT JOIN measurement_rounds mr
    ON mr.experiment_id = e.experiment_id
LEFT JOIN decoding_results dr
    ON dr.round_id = mr.round_id
GROUP BY e.experiment_name, c.distance;

SELECT *
FROM experiment_performance
ORDER BY experiment_id;

-- ============================================================================
-- ELIGIBILITY AND WORKFLOW REPORTING
-- ============================================================================

SELECT *
FROM decoding_eligibility
ORDER BY experiment_id;

-- Identify completed experiments with logical error events.
SELECT
    e.experiment_name,
    COUNT(le.event_id) AS logical_error_events,
    COUNT(DISTINCT mr.round_id) AS measured_rounds
FROM experiments e
LEFT JOIN measurement_rounds mr
    ON mr.experiment_id = e.experiment_id
LEFT JOIN logical_error_events le
    ON le.round_id = mr.round_id
    AND le.observed = TRUE
WHERE e.status = 'COMPLETED'
GROUP BY e.experiment_name;

-- ============================================================================
-- AGGREGATION: LOGICAL ERROR RATE
-- ============================================================================

SELECT
    c.distance,
    e.experiment_name,
    COUNT(DISTINCT mr.round_id) AS total_rounds,
    COUNT(DISTINCT le.round_id) FILTER (
        WHERE le.observed = TRUE
    ) AS failed_rounds,
    ROUND(
        COUNT(DISTINCT le.round_id) FILTER (
            WHERE le.observed = TRUE
        )::NUMERIC
        /
        NULLIF(COUNT(DISTINCT mr.round_id), 0),
        6
    ) AS logical_error_rate
FROM experiments e
JOIN code_configurations c
    ON c.code_id = e.code_id
LEFT JOIN measurement_rounds mr
    ON mr.experiment_id = e.experiment_id
LEFT JOIN logical_error_events le
    ON le.round_id = mr.round_id
GROUP BY c.distance, e.experiment_name
ORDER BY c.distance;

-- ============================================================================
-- TRANSACTIONAL FAILURE HANDLING EXAMPLE
-- ============================================================================
--
-- A failed experiment can be marked as FAILED without deleting the
-- measurement history.
--
-- Example:
--
-- BEGIN;
-- UPDATE experiments
-- SET status = 'FAILED',
--     failure_reason = 'Decoder execution failure'
-- WHERE experiment_id = 2
--   AND status = 'CREATED';
-- COMMIT;
--
-- Terminal experiment states are protected by the transition trigger.
-- ============================================================================
