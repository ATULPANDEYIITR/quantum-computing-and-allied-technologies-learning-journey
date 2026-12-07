/*
 * PostgreSQL 15+
 * Physical Qubit and Logical Qubit Resource Management Database
 *
 * Covers:
 * - Physical qubit inventory and calibration.
 * - Logical qubit encoding.
 * - Code distances and correction capabilities.
 * - Error events and syndrome measurements.
 * - Error-correction operations.
 * - Benchmark experiments.
 * - Resource allocation and logical reliability.
 *
 * Execute as a database owner with schema creation privileges.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS quantum_lab;

SET search_path TO quantum_lab, public;

-- ============================================================
-- 1. DOMAIN TYPES
-- ============================================================

CREATE TYPE physical_qubit_status AS ENUM (
    'available',
    'allocated',
    'calibrating',
    'offline',
    'faulty'
);

CREATE TYPE logical_qubit_status AS ENUM (
    'encoding',
    'active',
    'noisy',
    'corrected',
    'failed',
    'retired'
);

CREATE TYPE quantum_error_type AS ENUM (
    'bit_flip',
    'phase_flip',
    'depolarizing',
    'measurement'
);

CREATE TYPE correction_status AS ENUM (
    'detected',
    'corrected',
    'uncorrectable',
    'unresolved'
);

-- ============================================================
-- 2. PHYSICAL QUBIT INVENTORY
-- ============================================================

CREATE TABLE physical_qubits (
    physical_qubit_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    hardware_identifier VARCHAR(100) NOT NULL UNIQUE,

    device_name VARCHAR(100) NOT NULL,

    calibration_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    physical_error_rate NUMERIC(12, 10) NOT NULL,

    coherence_time_us NUMERIC(14, 4) NOT NULL,

    status physical_qubit_status NOT NULL DEFAULT 'available',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_error_rate CHECK (
        physical_error_rate BETWEEN 0 AND 1
    ),

    CONSTRAINT valid_coherence_time CHECK (
        coherence_time_us > 0
    )
);

CREATE INDEX idx_physical_qubits_status
    ON physical_qubits(status);

CREATE INDEX idx_physical_qubits_device
    ON physical_qubits(device_name);

-- ============================================================
-- 3. LOGICAL QUBIT ENCODING POLICIES
-- ============================================================

CREATE TABLE encoding_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    policy_name VARCHAR(100) NOT NULL UNIQUE,

    code_family VARCHAR(100) NOT NULL,

    code_distance INTEGER NOT NULL,

    physical_qubits_required INTEGER NOT NULL,

    correctable_errors INTEGER GENERATED ALWAYS AS (
        (code_distance - 1) / 2
    ) STORED,

    description TEXT NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT odd_code_distance CHECK (
        code_distance >= 3 AND code_distance % 2 = 1
    ),

    CONSTRAINT valid_encoding_overhead CHECK (
        physical_qubits_required >= code_distance
    )
);

-- ============================================================
-- 4. LOGICAL QUBITS
-- ============================================================

CREATE TABLE logical_qubits (
    logical_qubit_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    logical_identifier VARCHAR(100) NOT NULL UNIQUE,

    policy_id BIGINT NOT NULL REFERENCES encoding_policies(policy_id),

    logical_state SMALLINT NOT NULL DEFAULT 0,

    status logical_qubit_status NOT NULL DEFAULT 'encoding',

    allocated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    retired_at TIMESTAMPTZ,

    CONSTRAINT valid_logical_state CHECK (
        logical_state IN (0, 1)
    ),

    CONSTRAINT valid_retirement CHECK (
        retired_at IS NULL OR retired_at >= allocated_at
    )
);

CREATE INDEX idx_logical_qubits_status
    ON logical_qubits(status);

CREATE INDEX idx_logical_qubits_policy
    ON logical_qubits(policy_id);

-- ============================================================
-- 5. LOGICAL-TO-PHYSICAL QUBIT MAPPING
-- ============================================================

CREATE TABLE logical_physical_mapping (
    mapping_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    logical_qubit_id BIGINT NOT NULL
        REFERENCES logical_qubits(logical_qubit_id),

    physical_qubit_id BIGINT NOT NULL
        REFERENCES physical_qubits(physical_qubit_id),

    position_in_code INTEGER NOT NULL,

    mapped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    unmapped_at TIMESTAMPTZ,

    CONSTRAINT unique_logical_position
        UNIQUE (logical_qubit_id, position_in_code),

    CONSTRAINT unique_active_physical_mapping
        UNIQUE (physical_qubit_id, unmapped_at),

    CONSTRAINT valid_position CHECK (
        position_in_code >= 0
    ),

    CONSTRAINT valid_mapping_dates CHECK (
        unmapped_at IS NULL OR unmapped_at >= mapped_at
    )
);

CREATE INDEX idx_mapping_logical
    ON logical_physical_mapping(logical_qubit_id);

CREATE INDEX idx_mapping_active
    ON logical_physical_mapping(physical_qubit_id)
    WHERE unmapped_at IS NULL;

-- ============================================================
-- 6. ERROR EVENTS
-- ============================================================

CREATE TABLE error_events (
    error_event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    physical_qubit_id BIGINT NOT NULL
        REFERENCES physical_qubits(physical_qubit_id),

    logical_qubit_id BIGINT
        REFERENCES logical_qubits(logical_qubit_id),

    error_type quantum_error_type NOT NULL,

    error_probability NUMERIC(12, 10) NOT NULL,

    observed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    cycle_number BIGINT NOT NULL,

    CONSTRAINT valid_observed_error_probability CHECK (
        error_probability BETWEEN 0 AND 1
    ),

    CONSTRAINT valid_cycle CHECK (
        cycle_number > 0
    )
);

CREATE INDEX idx_errors_logical_time
    ON error_events(logical_qubit_id, observed_at DESC);

CREATE INDEX idx_errors_physical_time
    ON error_events(physical_qubit_id, observed_at DESC);

-- ============================================================
-- 7. SYNDROME MEASUREMENTS
-- ============================================================

CREATE TABLE syndrome_measurements (
    syndrome_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    logical_qubit_id BIGINT NOT NULL
        REFERENCES logical_qubits(logical_qubit_id),

    cycle_number BIGINT NOT NULL,

    syndrome_bits VARCHAR(255) NOT NULL,

    error_detected BOOLEAN NOT NULL,

    measured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_logical_cycle
        UNIQUE (logical_qubit_id, cycle_number),

    CONSTRAINT valid_syndrome_bits CHECK (
        syndrome_bits ~ '^[01]*$'
    ),

    CONSTRAINT valid_syndrome_cycle CHECK (
        cycle_number > 0
    )
);

CREATE INDEX idx_syndrome_logical_time
    ON syndrome_measurements(logical_qubit_id, measured_at DESC);

-- ============================================================
-- 8. ERROR CORRECTION OPERATIONS
-- ============================================================

CREATE TABLE correction_operations (
    correction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    syndrome_id BIGINT NOT NULL UNIQUE
        REFERENCES syndrome_measurements(syndrome_id),

    logical_qubit_id BIGINT NOT NULL
        REFERENCES logical_qubits(logical_qubit_id),

    correction_status correction_status NOT NULL,

    corrected_physical_qubit_id BIGINT
        REFERENCES physical_qubits(physical_qubit_id),

    corrections_applied INTEGER NOT NULL DEFAULT 0,

    execution_time_ms NUMERIC(12, 4) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_correction_count CHECK (
        corrections_applied >= 0
    ),

    CONSTRAINT valid_execution_time CHECK (
        execution_time_ms >= 0
    )
);

CREATE INDEX idx_corrections_logical
    ON correction_operations(logical_qubit_id, created_at DESC);

-- ============================================================
-- 9. BENCHMARK EXPERIMENTS
-- ============================================================

CREATE TABLE benchmark_experiments (
    benchmark_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_name VARCHAR(150) NOT NULL,

    code_distance INTEGER NOT NULL,

    physical_error_rate NUMERIC(12, 10) NOT NULL,

    trial_count BIGINT NOT NULL,

    logical_failures BIGINT NOT NULL,

    measured_logical_error_rate NUMERIC(14, 12),

    theoretical_logical_error_rate NUMERIC(14, 12),

    executed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT valid_benchmark_distance CHECK (
        code_distance >= 1 AND code_distance % 2 = 1
    ),

    CONSTRAINT valid_benchmark_error_rate CHECK (
        physical_error_rate BETWEEN 0 AND 1
    ),

    CONSTRAINT valid_trials CHECK (
        trial_count > 0
    ),

    CONSTRAINT valid_failures CHECK (
        logical_failures BETWEEN 0 AND trial_count
    ),

    CONSTRAINT valid_measured_rate CHECK (
        measured_logical_error_rate IS NULL OR
        measured_logical_error_rate BETWEEN 0 AND 1
    ),

    CONSTRAINT valid_theoretical_rate CHECK (
        theoretical_logical_error_rate IS NULL OR
        theoretical_logical_error_rate BETWEEN 0 AND 1
    )
);

CREATE INDEX idx_benchmarks_distance
    ON benchmark_experiments(code_distance, executed_at DESC);

-- ============================================================
-- 10. ALLOCATION INTEGRITY TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION validate_qubit_mapping()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_physical_status physical_qubit_status;
    v_logical_status logical_qubit_status;
    v_distance INTEGER;
    v_active_count INTEGER;
BEGIN
    IF NEW.unmapped_at IS NOT NULL THEN
        RETURN NEW;
    END IF;

    SELECT status
    INTO v_physical_status
    FROM physical_qubits
    WHERE physical_qubit_id = NEW.physical_qubit_id
    FOR UPDATE;

    IF v_physical_status IS DISTINCT FROM 'available' THEN
        RAISE EXCEPTION
            'Physical qubit % is not available',
            NEW.physical_qubit_id;
    END IF;

    SELECT l.status, p.code_distance
    INTO v_logical_status, v_distance
    FROM logical_qubits l
    JOIN encoding_policies p USING (policy_id)
    WHERE l.logical_qubit_id = NEW.logical_qubit_id;

    IF v_logical_status NOT IN ('encoding', 'active') THEN
        RAISE EXCEPTION
            'Logical qubit cannot accept additional mappings';
    END IF;

    SELECT COUNT(*)
    INTO v_active_count
    FROM logical_physical_mapping
    WHERE logical_qubit_id = NEW.logical_qubit_id
      AND unmapped_at IS NULL;

    IF v_active_count >= v_distance THEN
        RAISE EXCEPTION
            'Encoding distance capacity exceeded';
    END IF;

    UPDATE physical_qubits
    SET status = 'allocated'
    WHERE physical_qubit_id = NEW.physical_qubit_id;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_qubit_mapping
BEFORE INSERT ON logical_physical_mapping
FOR EACH ROW
EXECUTE FUNCTION validate_qubit_mapping();

-- ============================================================
-- 11. MAPPING RELEASE TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION release_physical_qubit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.unmapped_at IS NULL AND NEW.unmapped_at IS NOT NULL THEN
        UPDATE physical_qubits
        SET status = 'available'
        WHERE physical_qubit_id = OLD.physical_qubit_id
          AND status = 'allocated';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_release_physical_qubit
AFTER UPDATE OF unmapped_at ON logical_physical_mapping
FOR EACH ROW
EXECUTE FUNCTION release_physical_qubit();

-- ============================================================
-- 12. LOGICAL ENCODING COMPLETION
-- ============================================================

CREATE OR REPLACE FUNCTION validate_logical_encoding(
    p_logical_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    v_required INTEGER;
    v_actual INTEGER;
BEGIN
    SELECT p.code_distance
    INTO v_required
    FROM logical_qubits l
    JOIN encoding_policies p USING (policy_id)
    WHERE l.logical_qubit_id = p_logical_id
      AND p.active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Logical qubit or active encoding policy not found';
    END IF;

    SELECT COUNT(*)
    INTO v_actual
    FROM logical_physical_mapping
    WHERE logical_qubit_id = p_logical_id
      AND unmapped_at IS NULL;

    RETURN v_actual = v_required;
END;
$$;

CREATE OR REPLACE PROCEDURE activate_logical_qubit(
    p_logical_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT validate_logical_encoding(p_logical_id) THEN
        RAISE EXCEPTION
            'Logical qubit encoding is incomplete';
    END IF;

    UPDATE logical_qubits
    SET status = 'active'
    WHERE logical_qubit_id = p_logical_id
      AND status = 'encoding';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Logical qubit is not in encoding state';
    END IF;
END;
$$;

-- ============================================================
-- 13. THEORETICAL ERROR PROBABILITY FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION logical_error_probability(
    p_physical NUMERIC,
    p_distance INTEGER
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    k INTEGER;
    threshold INTEGER;
    coefficient NUMERIC := 1;
    result NUMERIC := 0;
    term NUMERIC;
    i INTEGER;
BEGIN
    IF p_physical < 0 OR p_physical > 1 THEN
        RAISE EXCEPTION 'Physical error probability must be in [0,1]';
    END IF;

    IF p_distance < 1 OR p_distance % 2 = 0 THEN
        RAISE EXCEPTION 'Code distance must be positive and odd';
    END IF;

    threshold := p_distance / 2 + 1;

    FOR k IN threshold..p_distance LOOP
        coefficient := 1;

        FOR i IN 1..k LOOP
            coefficient := coefficient *
                (p_distance - i + 1)::NUMERIC / i;
        END LOOP;

        term := coefficient *
            power(p_physical, k) *
            power(1 - p_physical, p_distance - k);

        result := result + term;
    END LOOP;

    RETURN result;
END;
$$;

-- ============================================================
-- 14. LOGICAL RELIABILITY VIEW
-- ============================================================

CREATE OR REPLACE VIEW logical_qubit_reliability AS
SELECT
    l.logical_qubit_id,
    l.logical_identifier,
    l.status,
    p.policy_name,
    p.code_family,
    p.code_distance,
    p.correctable_errors,

    COUNT(m.mapping_id) FILTER (
        WHERE m.unmapped_at IS NULL
    ) AS allocated_physical_qubits,

    COUNT(e.error_event_id) AS observed_error_events,

    COUNT(s.syndrome_id) AS syndrome_cycles,

    COUNT(c.correction_id) FILTER (
        WHERE c.correction_status = 'corrected'
    ) AS successful_correction_cycles

FROM logical_qubits l

JOIN encoding_policies p
    ON p.policy_id = l.policy_id

LEFT JOIN logical_physical_mapping m
    ON m.logical_qubit_id = l.logical_qubit_id

LEFT JOIN error_events e
    ON e.logical_qubit_id = l.logical_qubit_id

LEFT JOIN syndrome_measurements s
    ON s.logical_qubit_id = l.logical_qubit_id

LEFT JOIN correction_operations c
    ON c.logical_qubit_id = l.logical_qubit_id

GROUP BY
    l.logical_qubit_id,
    l.logical_identifier,
    l.status,
    p.policy_name,
    p.code_family,
    p.code_distance,
    p.correctable_errors;

-- ============================================================
-- 15. SAMPLE ENCODING POLICIES
-- ============================================================

INSERT INTO encoding_policies (
    policy_name,
    code_family,
    code_distance,
    physical_qubits_required,
    description
)
VALUES
(
    'Repetition-3',
    'Bit-flip repetition code',
    3,
    3,
    'Three physical qubits with one-error correction.'
),
(
    'Repetition-5',
    'Bit-flip repetition code',
    5,
    5,
    'Five physical qubits with two-error correction.'
),
(
    'Repetition-7',
    'Bit-flip repetition code',
    7,
    7,
    'Seven physical qubits with three-error correction.'
);

-- ============================================================
-- 16. SAMPLE PHYSICAL QUBITS
-- ============================================================

INSERT INTO physical_qubits (
    hardware_identifier,
    device_name,
    physical_error_rate,
    coherence_time_us
)
VALUES
('QPU-A-001', 'QPU-A', 0.0100000000, 100.50),
('QPU-A-002', 'QPU-A', 0.0120000000, 98.20),
('QPU-A-003', 'QPU-A', 0.0090000000, 105.30),
('QPU-A-004', 'QPU-A', 0.0110000000, 102.40),
('QPU-A-005', 'QPU-A', 0.0080000000, 110.60),
('QPU-A-006', 'QPU-A', 0.0150000000, 95.20),
('QPU-A-007', 'QPU-A', 0.0100000000, 101.70),
('QPU-A-008', 'QPU-A', 0.0130000000, 99.40),
('QPU-A-009', 'QPU-A', 0.0090000000, 107.80),
('QPU-A-010', 'QPU-A', 0.0110000000, 103.20),
('QPU-A-011', 'QPU-A', 0.0200000000, 90.00),
('QPU-A-012', 'QPU-A', 0.0050000000, 120.00);

-- ============================================================
-- 17. SAMPLE LOGICAL QUBITS
-- ============================================================

INSERT INTO logical_qubits (
    logical_identifier,
    policy_id,
    logical_state,
    status
)
SELECT
    'LOGICAL-001',
    policy_id,
    0,
    'encoding'
FROM encoding_policies
WHERE policy_name = 'Repetition-3';

INSERT INTO logical_qubits (
    logical_identifier,
    policy_id,
    logical_state,
    status
)
SELECT
    'LOGICAL-002',
    policy_id,
    1,
    'encoding'
FROM encoding_policies
WHERE policy_name = 'Repetition-5';

-- ============================================================
-- 18. SAMPLE PHYSICAL MAPPINGS
-- ============================================================

INSERT INTO logical_physical_mapping (
    logical_qubit_id,
    physical_qubit_id,
    position_in_code
)
SELECT
    l.logical_qubit_id,
    q.physical_qubit_id,
    ROW_NUMBER() OVER (
        ORDER BY q.hardware_identifier
    ) - 1
FROM logical_qubits l
JOIN physical_qubits q
    ON q.hardware_identifier IN (
        'QPU-A-001',
        'QPU-A-002',
        'QPU-A-003'
    )
WHERE l.logical_identifier = 'LOGICAL-001';

INSERT INTO logical_physical_mapping (
    logical_qubit_id,
    physical_qubit_id,
    position_in_code
)
SELECT
    l.logical_qubit_id,
    q.physical_qubit_id,
    ROW_NUMBER() OVER (
        ORDER BY q.hardware_identifier
    ) - 1
FROM logical_qubits l
JOIN physical_qubits q
    ON q.hardware_identifier IN (
        'QPU-A-004',
        'QPU-A-005',
        'QPU-A-006',
        'QPU-A-007',
        'QPU-A-008'
    )
WHERE l.logical_identifier = 'LOGICAL-002';

-- ============================================================
-- 19. ACTIVATE ENCODED LOGICAL QUBITS
-- ============================================================

CALL activate_logical_qubit(
    (SELECT logical_qubit_id
     FROM logical_qubits
     WHERE logical_identifier = 'LOGICAL-001')
);

CALL activate_logical_qubit(
    (SELECT logical_qubit_id
     FROM logical_qubits
     WHERE logical_identifier = 'LOGICAL-002')
);

-- ============================================================
-- 20. SAMPLE ERROR EVENTS
-- ============================================================

INSERT INTO error_events (
    physical_qubit_id,
    logical_qubit_id,
    error_type,
    error_probability,
    cycle_number
)
SELECT
    q.physical_qubit_id,
    l.logical_qubit_id,
    'bit_flip',
    q.physical_error_rate,
    1
FROM logical_qubits l
JOIN logical_physical_mapping m
    ON m.logical_qubit_id = l.logical_qubit_id
JOIN physical_qubits q
    ON q.physical_qubit_id = m.physical_qubit_id
WHERE l.logical_identifier = 'LOGICAL-001'
  AND q.hardware_identifier = 'QPU-A-002';

-- ============================================================
-- 21. SAMPLE SYNDROME MEASUREMENTS
-- ============================================================

INSERT INTO syndrome_measurements (
    logical_qubit_id,
    cycle_number,
    syndrome_bits,
    error_detected
)
SELECT
    logical_qubit_id,
    1,
    '11',
    TRUE
FROM logical_qubits
WHERE logical_identifier = 'LOGICAL-001';

INSERT INTO syndrome_measurements (
    logical_qubit_id,
    cycle_number,
    syndrome_bits,
    error_detected
)
SELECT
    logical_qubit_id,
    1,
    '0000',
    FALSE
FROM logical_qubits
WHERE logical_identifier = 'LOGICAL-002';

-- ============================================================
-- 22. SAMPLE CORRECTION OPERATIONS
-- ============================================================

INSERT INTO correction_operations (
    syndrome_id,
    logical_qubit_id,
    correction_status,
    corrected_physical_qubit_id,
    corrections_applied,
    execution_time_ms
)
SELECT
    s.syndrome_id,
    s.logical_qubit_id,
    'corrected',
    q.physical_qubit_id,
    1,
    0.4500
FROM syndrome_measurements s
JOIN logical_qubits l
    ON l.logical_qubit_id = s.logical_qubit_id
JOIN physical_qubits q
    ON q.hardware_identifier = 'QPU-A-002'
WHERE l.logical_identifier = 'LOGICAL-001';

INSERT INTO correction_operations (
    syndrome_id,
    logical_qubit_id,
    correction_status,
    corrections_applied,
    execution_time_ms
)
SELECT
    s.syndrome_id,
    s.logical_qubit_id,
    'detected',
    0,
    0.2100
FROM syndrome_measurements s
JOIN logical_qubits l
    ON l.logical_qubit_id = s.logical_qubit_id
WHERE l.logical_identifier = 'LOGICAL-002';

-- ============================================================
-- 23. BENCHMARK SAMPLE DATA
-- ============================================================

INSERT INTO benchmark_experiments (
    experiment_name,
    code_distance,
    physical_error_rate,
    trial_count,
    logical_failures,
    measured_logical_error_rate,
    theoretical_logical_error_rate
)
VALUES
(
    'Repetition-3 Benchmark',
    3,
    0.01,
    100000,
    28,
    0.000280000000,
    logical_error_probability(0.01, 3)
),
(
    'Repetition-5 Benchmark',
    5,
    0.01,
    100000,
    1,
    0.000010000000,
    logical_error_probability(0.01, 5)
),
(
    'Repetition-7 Benchmark',
    7,
    0.01,
    100000,
    0,
    0.000000000000,
    logical_error_probability(0.01, 7)
);

-- ============================================================
-- 24. RETRIEVAL: PHYSICAL AND LOGICAL RESOURCES
-- ============================================================

SELECT
    l.logical_identifier,
    p.policy_name,
    p.code_distance,
    p.correctable_errors,
    l.status,
    COUNT(m.mapping_id) AS mapped_physical_qubits
FROM logical_qubits l
JOIN encoding_policies p USING (policy_id)
LEFT JOIN logical_physical_mapping m
    ON m.logical_qubit_id = l.logical_qubit_id
   AND m.unmapped_at IS NULL
GROUP BY
    l.logical_identifier,
    p.policy_name,
    p.code_distance,
    p.correctable_errors,
    l.status
ORDER BY l.logical_identifier;

-- ============================================================
-- 25. VALIDATION: INCOMPLETE ENCODINGS
-- ============================================================

SELECT
    l.logical_identifier,
    p.code_distance AS required_qubits,
    COUNT(m.mapping_id) AS allocated_qubits,
    p.code_distance - COUNT(m.mapping_id) AS missing_qubits
FROM logical_qubits l
JOIN encoding_policies p USING (policy_id)
LEFT JOIN logical_physical_mapping m
    ON m.logical_qubit_id = l.logical_qubit_id
   AND m.unmapped_at IS NULL
GROUP BY
    l.logical_identifier,
    p.code_distance
HAVING COUNT(m.mapping_id) <> p.code_distance;

-- ============================================================
-- 26. AGGREGATION: PHYSICAL HARDWARE HEALTH
-- ============================================================

SELECT
    device_name,
    COUNT(*) AS total_physical_qubits,
    COUNT(*) FILTER (
        WHERE status = 'available'
    ) AS available_qubits,
    COUNT(*) FILTER (
        WHERE status = 'allocated'
    ) AS allocated_qubits,
    COUNT(*) FILTER (
        WHERE status = 'faulty'
    ) AS faulty_qubits,
    ROUND(AVG(physical_error_rate), 8) AS average_error_rate,
    ROUND(AVG(coherence_time_us), 3) AS average_coherence_us
FROM physical_qubits
GROUP BY device_name;

-- ============================================================
-- 27. EVALUATION: THEORETICAL ERROR RATES
-- ============================================================

SELECT
    distance,
    logical_error_probability(0.01, distance)
        AS logical_error_probability
FROM generate_series(3, 11, 2) AS distance;

-- ============================================================
-- 28. REPORTING: BENCHMARK COMPARISON
-- ============================================================

SELECT
    experiment_name,
    code_distance,
    physical_error_rate,
    measured_logical_error_rate,
    theoretical_logical_error_rate,
    measured_logical_error_rate -
        theoretical_logical_error_rate AS rate_difference
FROM benchmark_experiments
ORDER BY code_distance;

-- ============================================================
-- 29. WORKFLOW: ERROR AND CORRECTION HISTORY
-- ============================================================

SELECT
    l.logical_identifier,
    s.cycle_number,
    s.syndrome_bits,
    s.error_detected,
    c.correction_status,
    c.corrections_applied,
    c.execution_time_ms
FROM syndrome_measurements s
JOIN logical_qubits l USING (logical_qubit_id)
LEFT JOIN correction_operations c USING (syndrome_id)
ORDER BY l.logical_identifier, s.cycle_number;

-- ============================================================
-- 30. RESOURCE UTILIZATION REPORT
-- ============================================================

WITH physical_totals AS (
    SELECT
        COUNT(*) AS total_physical,
        COUNT(*) FILTER (
            WHERE status = 'allocated'
        ) AS allocated_physical
    FROM physical_qubits
),
logical_totals AS (
    SELECT COUNT(*) AS total_logical
    FROM logical_qubits
    WHERE status <> 'retired'
)
SELECT
    p.total_physical,
    p.allocated_physical,
    l.total_logical,
    ROUND(
        p.allocated_physical::NUMERIC /
        NULLIF(l.total_logical, 0),
        2
    ) AS physical_per_logical,
    ROUND(
        100.0 * p.allocated_physical /
        NULLIF(p.total_physical, 0),
        2
    ) AS physical_utilization_percentage
FROM physical_totals p
CROSS JOIN logical_totals l;

-- ============================================================
-- 31. FAILURE CASE: INVALID ENCODING DISTANCE
-- ============================================================

DO $$
BEGIN
    BEGIN
        INSERT INTO encoding_policies (
            policy_name,
            code_family,
            code_distance,
            physical_qubits_required,
            description
        )
        VALUES (
            'Invalid-Even-Distance',
            'Repetition code',
            4,
            4,
            'Invalid demonstration record'
        );

    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'Expected validation failure: even distance rejected';
    END;
END;
$$;

-- ============================================================
-- 32. TRANSACTIONAL RESOURCE RELEASE
-- ============================================================

SAVEPOINT before_resource_release;

UPDATE logical_physical_mapping
SET unmapped_at = NOW()
WHERE logical_qubit_id = (
    SELECT logical_qubit_id
    FROM logical_qubits
    WHERE logical_identifier = 'LOGICAL-002'
)
AND unmapped_at IS NULL;

UPDATE logical_qubits
SET status = 'retired',
    retired_at = NOW()
WHERE logical_identifier = 'LOGICAL-002';

-- Demonstrate the ability to reverse the release operation.
ROLLBACK TO SAVEPOINT before_resource_release;

RELEASE SAVEPOINT before_resource_release;

COMMIT;
