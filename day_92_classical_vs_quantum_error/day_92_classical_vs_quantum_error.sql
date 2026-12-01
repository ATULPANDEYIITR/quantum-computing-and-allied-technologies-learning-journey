-- ============================================================
-- CLASSICAL VS QUANTUM ERROR CORRECTION
-- POSTGRESQL 15+
--
-- Relational experiment management and recovery evaluation.
--
-- Models:
-- 1. Classical repetition codes.
-- 2. Quantum bit-flip codes.
-- 3. Quantum phase-flip codes.
-- 4. CSS-style error correction.
-- 5. Physical errors and syndrome measurements.
-- 6. Recovery policies and experiment results.
-- 7. Audit records and performance reporting.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS error_correction;

SET search_path TO error_correction, public;

-- ============================================================
-- 1. ENUMERATIONS
-- ============================================================

CREATE TYPE code_family AS ENUM (
    'CLASSICAL',
    'QUANTUM'
);

CREATE TYPE code_type AS ENUM (
    'CLASSICAL_REPETITION',
    'QUANTUM_BIT_FLIP',
    'QUANTUM_PHASE_FLIP',
    'QUANTUM_CSS'
);

CREATE TYPE pauli_error AS ENUM (
    'NONE',
    'X',
    'Y',
    'Z'
);

CREATE TYPE experiment_status AS ENUM (
    'CREATED',
    'RUNNING',
    'COMPLETED',
    'FAILED'
);

CREATE TYPE recovery_status AS ENUM (
    'NO_ERROR',
    'CORRECTED',
    'UNCORRECTABLE'
);

CREATE TYPE correction_operation AS ENUM (
    'NONE',
    'X',
    'Z'
);

-- ============================================================
-- 2. ORGANIZATIONS AND USERS
-- ============================================================

CREATE TABLE research_organizations (
    organization_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_name VARCHAR(160) NOT NULL UNIQUE,
    organization_type VARCHAR(60) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE researchers (
    researcher_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_id BIGINT NOT NULL
        REFERENCES research_organizations(organization_id),
    researcher_name VARCHAR(160) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    role_name VARCHAR(60) NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- 3. ERROR-CORRECTION CODE CATALOG
-- ============================================================

CREATE TABLE correction_codes (
    code_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code_name VARCHAR(120) NOT NULL UNIQUE,
    family code_family NOT NULL,
    code_type code_type NOT NULL,
    physical_units INTEGER NOT NULL,
    logical_units INTEGER NOT NULL,
    minimum_distance INTEGER NOT NULL,
    correctable_bit_errors INTEGER NOT NULL DEFAULT 0,
    correctable_phase_errors INTEGER NOT NULL DEFAULT 0,
    description TEXT NOT NULL,

    CONSTRAINT valid_code_dimensions CHECK (
        physical_units >= logical_units
        AND logical_units > 0
    ),

    CONSTRAINT valid_distance CHECK (
        minimum_distance >= 1
    ),

    CONSTRAINT valid_capabilities CHECK (
        correctable_bit_errors >= 0
        AND correctable_phase_errors >= 0
    ),

    CONSTRAINT code_family_consistency CHECK (
        (family = 'CLASSICAL'
            AND code_type = 'CLASSICAL_REPETITION')
        OR
        (family = 'QUANTUM'
            AND code_type <> 'CLASSICAL_REPETITION')
    )
);

INSERT INTO correction_codes (
    code_name,
    family,
    code_type,
    physical_units,
    logical_units,
    minimum_distance,
    correctable_bit_errors,
    correctable_phase_errors,
    description
)
VALUES
(
    'Three-Bit Classical Repetition',
    'CLASSICAL',
    'CLASSICAL_REPETITION',
    3,
    1,
    3,
    1,
    0,
    'Encodes one classical bit into three identical physical bits.'
),
(
    'Three-Qubit Bit-Flip Code',
    'QUANTUM',
    'QUANTUM_BIT_FLIP',
    3,
    1,
    3,
    1,
    0,
    'Corrects one physical X error using Z-type stabilizers.'
),
(
    'Three-Qubit Phase-Flip Code',
    'QUANTUM',
    'QUANTUM_PHASE_FLIP',
    3,
    1,
    3,
    0,
    1,
    'Corrects one physical Z error using X-type stabilizers.'
),
(
    'CSS Component Demonstration',
    'QUANTUM',
    'QUANTUM_CSS',
    3,
    1,
    3,
    1,
    1,
    'Models independent bit and phase syndrome extraction.'
);

-- ============================================================
-- 4. EXPERIMENT REGISTRY
-- ============================================================

CREATE TABLE experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES correction_codes(code_id),

    researcher_id BIGINT NOT NULL
        REFERENCES researchers(researcher_id),

    experiment_name VARCHAR(180) NOT NULL,

    status experiment_status NOT NULL DEFAULT 'CREATED',

    physical_error_probability NUMERIC(12, 10) NOT NULL,

    bit_error_probability NUMERIC(12, 10) NOT NULL DEFAULT 0,

    phase_error_probability NUMERIC(12, 10) NOT NULL DEFAULT 0,

    measurement_error_probability NUMERIC(12, 10) NOT NULL DEFAULT 0,

    trial_count BIGINT NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    started_at TIMESTAMPTZ,

    completed_at TIMESTAMPTZ,

    CONSTRAINT valid_error_probabilities CHECK (
        physical_error_probability BETWEEN 0 AND 1
        AND bit_error_probability BETWEEN 0 AND 1
        AND phase_error_probability BETWEEN 0 AND 1
        AND measurement_error_probability BETWEEN 0 AND 1
    ),

    CONSTRAINT valid_trial_count CHECK (trial_count >= 0),

    CONSTRAINT valid_experiment_dates CHECK (
        completed_at IS NULL OR
        started_at IS NOT NULL
    )
);

CREATE INDEX idx_experiments_status
    ON experiments(status, created_at DESC);

CREATE INDEX idx_experiments_code
    ON experiments(code_id, created_at DESC);

CREATE INDEX idx_experiments_researcher
    ON experiments(researcher_id, created_at DESC);

-- ============================================================
-- 5. EXPERIMENTAL PHYSICAL ERRORS
-- ============================================================

CREATE TABLE physical_errors (
    error_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    error_type pauli_error NOT NULL,

    physical_position INTEGER NOT NULL,

    event_sequence INTEGER NOT NULL,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_physical_position CHECK (
        physical_position BETWEEN 0 AND 2
    ),

    CONSTRAINT valid_event_sequence CHECK (
        event_sequence > 0
    ),

    CONSTRAINT unique_error_event UNIQUE (
        experiment_id,
        event_sequence
    )
);

CREATE INDEX idx_physical_errors_experiment
    ON physical_errors(experiment_id, event_sequence);

CREATE INDEX idx_physical_errors_type
    ON physical_errors(error_type);

-- ============================================================
-- 6. SYNDROME RECORDS
-- ============================================================

CREATE TABLE syndrome_measurements (
    syndrome_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    error_id BIGINT
        REFERENCES physical_errors(error_id),

    bit_syndrome_first SMALLINT NOT NULL DEFAULT 0,

    bit_syndrome_second SMALLINT NOT NULL DEFAULT 0,

    phase_syndrome_first SMALLINT NOT NULL DEFAULT 0,

    phase_syndrome_second SMALLINT NOT NULL DEFAULT 0,

    measurement_confidence NUMERIC(8, 7) NOT NULL DEFAULT 1,

    measured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_syndrome_bits CHECK (
        bit_syndrome_first IN (0, 1)
        AND bit_syndrome_second IN (0, 1)
        AND phase_syndrome_first IN (0, 1)
        AND phase_syndrome_second IN (0, 1)
    ),

    CONSTRAINT valid_confidence CHECK (
        measurement_confidence BETWEEN 0 AND 1
    )
);

CREATE INDEX idx_syndromes_experiment
    ON syndrome_measurements(experiment_id, measured_at DESC);

-- ============================================================
-- 7. RECOVERY POLICIES
-- ============================================================

CREATE TABLE recovery_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code_id BIGINT NOT NULL
        REFERENCES correction_codes(code_id),

    policy_name VARCHAR(150) NOT NULL,

    supports_bit_errors BOOLEAN NOT NULL DEFAULT FALSE,

    supports_phase_errors BOOLEAN NOT NULL DEFAULT FALSE,

    supports_combined_pauli_errors BOOLEAN NOT NULL DEFAULT FALSE,

    requires_syndrome_measurement BOOLEAN NOT NULL DEFAULT TRUE,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    version_number INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_policy_version UNIQUE (
        code_id,
        policy_name,
        version_number
    ),

    CONSTRAINT valid_policy_version CHECK (version_number > 0)
);

INSERT INTO recovery_policies (
    code_id,
    policy_name,
    supports_bit_errors,
    supports_phase_errors,
    supports_combined_pauli_errors
)
SELECT
    code_id,
    CASE code_type
        WHEN 'CLASSICAL_REPETITION'
            THEN 'Classical Majority Decoder'
        WHEN 'QUANTUM_BIT_FLIP'
            THEN 'Quantum X Error Recovery'
        WHEN 'QUANTUM_PHASE_FLIP'
            THEN 'Quantum Z Error Recovery'
        WHEN 'QUANTUM_CSS'
            THEN 'Quantum CSS Recovery'
    END,
    code_type IN (
        'CLASSICAL_REPETITION',
        'QUANTUM_BIT_FLIP',
        'QUANTUM_CSS'
    ),
    code_type IN (
        'QUANTUM_PHASE_FLIP',
        'QUANTUM_CSS'
    ),
    code_type = 'QUANTUM_CSS'
FROM correction_codes;

-- ============================================================
-- 8. RECOVERY RESULTS
-- ============================================================

CREATE TABLE recovery_results (
    result_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id)
        ON DELETE CASCADE,

    error_id BIGINT
        REFERENCES physical_errors(error_id),

    policy_id BIGINT NOT NULL
        REFERENCES recovery_policies(policy_id),

    status recovery_status NOT NULL,

    applied_bit_operation correction_operation
        NOT NULL DEFAULT 'NONE',

    applied_phase_operation correction_operation
        NOT NULL DEFAULT 'NONE',

    selected_bit_position SMALLINT,

    selected_phase_position SMALLINT,

    logical_success BOOLEAN NOT NULL,

    processing_duration_us BIGINT NOT NULL DEFAULT 0,

    explanation TEXT NOT NULL,

    processed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_operation_positions CHECK (
        (selected_bit_position IS NULL OR
            selected_bit_position BETWEEN 0 AND 2)
        AND
        (selected_phase_position IS NULL OR
            selected_phase_position BETWEEN 0 AND 2)
    ),

    CONSTRAINT valid_processing_duration CHECK (
        processing_duration_us >= 0
    ),

    CONSTRAINT operation_consistency CHECK (
        (applied_bit_operation = 'NONE'
            AND selected_bit_position IS NULL)
        OR
        (applied_bit_operation = 'X'
            AND selected_bit_position IS NOT NULL)
    ),

    CONSTRAINT phase_operation_consistency CHECK (
        (applied_phase_operation = 'NONE'
            AND selected_phase_position IS NULL)
        OR
        (applied_phase_operation = 'Z'
            AND selected_phase_position IS NOT NULL)
    )
);

CREATE INDEX idx_recovery_results_experiment
    ON recovery_results(experiment_id, processed_at DESC);

CREATE INDEX idx_recovery_results_status
    ON recovery_results(status, logical_success);

CREATE INDEX idx_recovery_results_policy
    ON recovery_results(policy_id, status);

-- ============================================================
-- 9. EXPERIMENT AUDIT LOG
-- ============================================================

CREATE TABLE experiment_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id BIGINT NOT NULL
        REFERENCES experiments(experiment_id),

    previous_status experiment_status,

    new_status experiment_status NOT NULL,

    changed_by BIGINT
        REFERENCES researchers(researcher_id),

    change_reason TEXT NOT NULL,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_experiment_audit
    ON experiment_audit(experiment_id, changed_at DESC);

-- ============================================================
-- 10. STATUS TRANSITION VALIDATION
-- ============================================================

CREATE OR REPLACE FUNCTION validate_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF OLD.status = 'CREATED'
       AND NEW.status NOT IN ('RUNNING', 'FAILED') THEN
        RAISE EXCEPTION
            'Invalid transition from CREATED to %', NEW.status;
    END IF;

    IF OLD.status = 'RUNNING'
       AND NEW.status NOT IN ('COMPLETED', 'FAILED') THEN
        RAISE EXCEPTION
            'Invalid transition from RUNNING to %', NEW.status;
    END IF;

    IF OLD.status IN ('COMPLETED', 'FAILED') THEN
        RAISE EXCEPTION
            'Terminal experiment states cannot be changed.';
    END IF;

    IF NEW.status = 'RUNNING'
       AND NEW.started_at IS NULL THEN
        NEW.started_at := CURRENT_TIMESTAMP;
    END IF;

    IF NEW.status IN ('COMPLETED', 'FAILED') THEN
        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_experiment_transition
BEFORE UPDATE OF status
ON experiments
FOR EACH ROW
EXECUTE FUNCTION validate_experiment_transition();

-- ============================================================
-- 11. AUTOMATIC AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION audit_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO experiment_audit (
            experiment_id,
            previous_status,
            new_status,
            change_reason
        )
        VALUES (
            NEW.experiment_id,
            OLD.status,
            NEW.status,
            'Automated experiment status transition'
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_experiment_transition
AFTER UPDATE OF status
ON experiments
FOR EACH ROW
EXECUTE FUNCTION audit_experiment_transition();

-- ============================================================
-- 12. SYNDROME CALCULATION FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION calculate_repetition_syndrome(
    p_first INTEGER,
    p_second INTEGER,
    p_third INTEGER
)
RETURNS TABLE (
    syndrome_first SMALLINT,
    syndrome_second SMALLINT
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    IF p_first NOT IN (0, 1)
       OR p_second NOT IN (0, 1)
       OR p_third NOT IN (0, 1) THEN
        RAISE EXCEPTION 'All input bits must be binary.';
    END IF;

    RETURN QUERY
    SELECT
        (p_first # p_second)::SMALLINT,
        (p_second # p_third)::SMALLINT;
END;
$$;

-- ============================================================
-- 13. CLASSICAL SUCCESS PROBABILITY FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION classical_repetition_success(
    p NUMERIC
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    IF p < 0 OR p > 1 THEN
        RAISE EXCEPTION 'Probability must be between zero and one.';
    END IF;

    RETURN
        POWER(1 - p, 3)
        + 3 * p * POWER(1 - p, 2);
END;
$$;

-- ============================================================
-- 14. QUANTUM POLICY ELIGIBILITY FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION evaluate_quantum_error(
    p_policy_id BIGINT,
    p_error pauli_error
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    policy_record recovery_policies%ROWTYPE;
    needs_bit BOOLEAN;
    needs_phase BOOLEAN;
BEGIN
    SELECT *
    INTO policy_record
    FROM recovery_policies
    WHERE policy_id = p_policy_id
      AND active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Active recovery policy not found.';
    END IF;

    needs_bit := p_error IN ('X', 'Y');
    needs_phase := p_error IN ('Z', 'Y');

    IF p_error = 'NONE' THEN
        RETURN TRUE;
    END IF;

    IF needs_bit AND NOT policy_record.supports_bit_errors THEN
        RETURN FALSE;
    END IF;

    IF needs_phase AND NOT policy_record.supports_phase_errors THEN
        RETURN FALSE;
    END IF;

    IF p_error = 'Y'
       AND NOT policy_record.supports_combined_pauli_errors THEN
        RETURN FALSE;
    END IF;

    RETURN TRUE;
END;
$$;

-- ============================================================
-- 15. EXPERIMENT CREATION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE create_experiment(
    p_code_id BIGINT,
    p_researcher_id BIGINT,
    p_name VARCHAR(180),
    p_probability NUMERIC,
    p_bit_probability NUMERIC,
    p_phase_probability NUMERIC,
    p_measurement_probability NUMERIC,
    p_trials BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_probability NOT BETWEEN 0 AND 1
       OR p_bit_probability NOT BETWEEN 0 AND 1
       OR p_phase_probability NOT BETWEEN 0 AND 1
       OR p_measurement_probability NOT BETWEEN 0 AND 1 THEN
        RAISE EXCEPTION 'Invalid error probability.';
    END IF;

    IF p_trials < 0 THEN
        RAISE EXCEPTION 'Trial count cannot be negative.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM researchers
        WHERE researcher_id = p_researcher_id
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Researcher is inactive or does not exist.';
    END IF;

    INSERT INTO experiments (
        code_id,
        researcher_id,
        experiment_name,
        physical_error_probability,
        bit_error_probability,
        phase_error_probability,
        measurement_error_probability,
        trial_count
    )
    VALUES (
        p_code_id,
        p_researcher_id,
        p_name,
        p_probability,
        p_bit_probability,
        p_phase_probability,
        p_measurement_probability,
        p_trials
    );
END;
$$;

-- ============================================================
-- 16. RESEARCH ORGANIZATIONS AND RESEARCHERS
-- ============================================================

INSERT INTO research_organizations (
    organization_name,
    organization_type
)
VALUES
('Quantum Systems Laboratory', 'RESEARCH'),
('Classical Reliability Laboratory', 'RESEARCH');

INSERT INTO researchers (
    organization_id,
    researcher_name,
    email,
    role_name
)
SELECT
    organization_id,
    CASE organization_name
        WHEN 'Quantum Systems Laboratory'
            THEN 'Quantum Research Engineer'
        ELSE 'Classical Coding Researcher'
    END,
    CASE organization_name
        WHEN 'Quantum Systems Laboratory'
            THEN 'quantum.research@example.org'
        ELSE 'classical.research@example.org'
    END,
    'RESEARCHER'
FROM research_organizations;

-- ============================================================
-- 17. CREATE REALISTIC EXPERIMENTS
-- ============================================================

CALL create_experiment(
    1, 2,
    'Classical repetition baseline',
    0.05, 0.05, 0, 0.001, 10000
);

CALL create_experiment(
    2, 1,
    'Quantum X error experiment',
    0.02, 0.02, 0, 0.001, 5000
);

CALL create_experiment(
    3, 1,
    'Quantum Z error experiment',
    0.02, 0, 0.02, 0.001, 5000
);

CALL create_experiment(
    4, 1,
    'CSS mixed Pauli experiment',
    0.03, 0.02, 0.02, 0.002, 10000
);

-- ============================================================
-- 18. EXPERIMENT STATUS PROCESSING
-- ============================================================

UPDATE experiments
SET status = 'RUNNING'
WHERE status = 'CREATED';

UPDATE experiments
SET status = 'COMPLETED'
WHERE status = 'RUNNING'
  AND experiment_name <> 'CSS mixed Pauli experiment';

UPDATE experiments
SET status = 'FAILED'
WHERE status = 'RUNNING'
  AND experiment_name = 'CSS mixed Pauli experiment';

-- ============================================================
-- 19. SAMPLE PHYSICAL ERROR EVENTS
-- ============================================================

INSERT INTO physical_errors (
    experiment_id,
    error_type,
    physical_position,
    event_sequence
)
VALUES
(1, 'NONE', 0, 1),
(1, 'X', 0, 2),
(1, 'X', 1, 3),
(2, 'X', 0, 1),
(2, 'X', 1, 2),
(3, 'Z', 2, 1),
(4, 'Y', 1, 1),
(4, 'X', 2, 2);

-- ============================================================
-- 20. SYNDROME MEASUREMENTS
-- ============================================================

INSERT INTO syndrome_measurements (
    experiment_id,
    error_id,
    bit_syndrome_first,
    bit_syndrome_second,
    phase_syndrome_first,
    phase_syndrome_second,
    measurement_confidence
)
SELECT
    e.experiment_id,
    e.error_id,

    CASE
        WHEN e.error_type IN ('X', 'Y')
             AND e.physical_position IN (0, 1)
        THEN 1 ELSE 0
    END,

    CASE
        WHEN e.error_type IN ('X', 'Y')
             AND e.physical_position IN (1, 2)
        THEN 1 ELSE 0
    END,

    CASE
        WHEN e.error_type IN ('Z', 'Y')
             AND e.physical_position IN (0, 1)
        THEN 1 ELSE 0
    END,

    CASE
        WHEN e.error_type IN ('Z', 'Y')
             AND e.physical_position IN (1, 2)
        THEN 1 ELSE 0
    END,

    0.999

FROM physical_errors e;

-- ============================================================
-- 21. RECOVERY RESULT GENERATION
-- ============================================================

INSERT INTO recovery_results (
    experiment_id,
    error_id,
    policy_id,
    status,
    applied_bit_operation,
    applied_phase_operation,
    selected_bit_position,
    selected_phase_position,
    logical_success,
    processing_duration_us,
    explanation
)
SELECT
    e.experiment_id,
    e.error_id,
    p.policy_id,

    CASE
        WHEN e.error_type = 'NONE'
            THEN 'NO_ERROR'::recovery_status

        WHEN
            (e.error_type IN ('X', 'Y')
                AND NOT p.supports_bit_errors)
            OR
            (e.error_type IN ('Z', 'Y')
                AND NOT p.supports_phase_errors)
            OR
            (e.error_type = 'Y'
                AND NOT p.supports_combined_pauli_errors)
            THEN 'UNCORRECTABLE'::recovery_status

        ELSE 'CORRECTED'::recovery_status
    END,

    CASE
        WHEN e.error_type IN ('X', 'Y')
             AND p.supports_bit_errors
        THEN 'X'::correction_operation
        ELSE 'NONE'::correction_operation
    END,

    CASE
        WHEN e.error_type IN ('Z', 'Y')
             AND p.supports_phase_errors
        THEN 'Z'::correction_operation
        ELSE 'NONE'::correction_operation
    END,

    CASE
        WHEN e.error_type IN ('X', 'Y')
             AND p.supports_bit_errors
        THEN e.physical_position::SMALLINT
        ELSE NULL
    END,

    CASE
        WHEN e.error_type IN ('Z', 'Y')
             AND p.supports_phase_errors
        THEN e.physical_position::SMALLINT
        ELSE NULL
    END,

    (
        e.error_type = 'NONE'
        OR (
            (e.error_type NOT IN ('X', 'Y')
                OR p.supports_bit_errors)
            AND
            (e.error_type NOT IN ('Z', 'Y')
                OR p.supports_phase_errors)
            AND
            (e.error_type <> 'Y'
                OR p.supports_combined_pauli_errors)
        )
    ),

    100,

    'Automated syndrome-based recovery evaluation'

FROM physical_errors e
JOIN experiments x
    ON x.experiment_id = e.experiment_id
JOIN recovery_policies p
    ON p.code_id = x.code_id
WHERE p.active = TRUE;

-- ============================================================
-- 22. CLASSICAL RETRIEVAL
-- ============================================================

SELECT
    code_name,
    family,
    minimum_distance,
    correctable_bit_errors,
    correctable_phase_errors
FROM correction_codes
ORDER BY family, code_name;

-- ============================================================
-- 23. CLASSICAL PROBABILITY ANALYSIS
-- ============================================================

SELECT
    p AS physical_error_probability,

    classical_repetition_success(p)
        AS logical_success_probability,

    1 - classical_repetition_success(p)
        AS logical_failure_probability

FROM unnest(
    ARRAY[
        0.001,
        0.01,
        0.05,
        0.10,
        0.20,
        0.30,
        0.50
    ]::NUMERIC[]
) AS probabilities(p);

-- ============================================================
-- 24. SYNDROME RETRIEVAL
-- ============================================================

SELECT
    s.syndrome_id,
    s.experiment_id,
    e.error_type,
    e.physical_position,

    s.bit_syndrome_first,
    s.bit_syndrome_second,

    s.phase_syndrome_first,
    s.phase_syndrome_second,

    s.measurement_confidence

FROM syndrome_measurements s

LEFT JOIN physical_errors e
    ON e.error_id = s.error_id

ORDER BY s.experiment_id, s.syndrome_id;

-- ============================================================
-- 25. POLICY ELIGIBILITY TESTS
-- ============================================================

SELECT
    p.policy_name,
    e.error_type,

    evaluate_quantum_error(
        p.policy_id,
        e.error_type
    ) AS policy_accepts_error

FROM recovery_policies p

CROSS JOIN (
    VALUES
        ('NONE'::pauli_error),
        ('X'::pauli_error),
        ('Y'::pauli_error),
        ('Z'::pauli_error)
) AS e(error_type)

ORDER BY p.policy_name, e.error_type;

-- ============================================================
-- 26. RECOVERY PERFORMANCE AGGREGATION
-- ============================================================

SELECT
    c.code_name,
    p.policy_name,

    COUNT(r.result_id) AS total_events,

    COUNT(*) FILTER (
        WHERE r.status = 'CORRECTED'
    ) AS corrected_events,

    COUNT(*) FILTER (
        WHERE r.status = 'NO_ERROR'
    ) AS no_error_events,

    COUNT(*) FILTER (
        WHERE r.status = 'UNCORRECTABLE'
    ) AS uncorrectable_events,

    ROUND(
        AVG(r.processing_duration_us),
        2
    ) AS average_processing_time_us,

    ROUND(
        100.0 * AVG(r.logical_success::INTEGER),
        2
    ) AS logical_success_percentage

FROM recovery_results r

JOIN recovery_policies p
    ON p.policy_id = r.policy_id

JOIN correction_codes c
    ON c.code_id = p.code_id

GROUP BY c.code_name, p.policy_name

ORDER BY c.code_name;

-- ============================================================
-- 27. EXPERIMENT STATUS REPORT
-- ============================================================

SELECT
    e.experiment_id,
    e.experiment_name,
    c.code_name,
    e.status,
    e.physical_error_probability,
    e.trial_count,
    e.created_at,
    e.started_at,
    e.completed_at

FROM experiments e

JOIN correction_codes c
    ON c.code_id = e.code_id

ORDER BY e.created_at;

-- ============================================================
-- 28. CTE: ERROR DISTRIBUTION
-- ============================================================

WITH error_counts AS (
    SELECT
        experiment_id,
        error_type,
        COUNT(*) AS event_count

    FROM physical_errors

    GROUP BY experiment_id, error_type
),

experiment_totals AS (
    SELECT
        experiment_id,
        COUNT(*) AS total_events

    FROM physical_errors

    GROUP BY experiment_id
)

SELECT
    e.experiment_name,
    ec.error_type,
    ec.event_count,
    et.total_events,

    ROUND(
        ec.event_count::NUMERIC /
        NULLIF(et.total_events, 0),
        4
    ) AS event_fraction

FROM error_counts ec

JOIN experiment_totals et
    USING (experiment_id)

JOIN experiments e
    USING (experiment_id)

ORDER BY e.experiment_id, ec.error_type;

-- ============================================================
-- 29. CTE: POLICY FAILURE ANALYSIS
-- ============================================================

WITH policy_performance AS (
    SELECT
        policy_id,
        COUNT(*) AS total_events,

        COUNT(*) FILTER (
            WHERE status = 'UNCORRECTABLE'
        ) AS failures

    FROM recovery_results

    GROUP BY policy_id
)

SELECT
    p.policy_name,
    pp.total_events,
    pp.failures,

    ROUND(
        100.0 * pp.failures /
        NULLIF(pp.total_events, 0),
        2
    ) AS failure_percentage

FROM policy_performance pp

JOIN recovery_policies p
    USING (policy_id)

ORDER BY failure_percentage DESC;

-- ============================================================
-- 30. VIEW: EXPERIMENT PERFORMANCE
-- ============================================================

CREATE OR REPLACE VIEW experiment_performance AS
SELECT
    e.experiment_id,
    e.experiment_name,
    c.code_name,
    c.family,
    e.status,

    COUNT(r.result_id) AS evaluated_events,

    COUNT(*) FILTER (
        WHERE r.logical_success
    ) AS successful_events,

    COUNT(*) FILTER (
        WHERE NOT r.logical_success
    ) AS failed_events,

    ROUND(
        100.0 * AVG(r.logical_success::INTEGER),
        2
    ) AS success_percentage

FROM experiments e

JOIN correction_codes c
    ON c.code_id = e.code_id

LEFT JOIN recovery_results r
    ON r.experiment_id = e.experiment_id

GROUP BY
    e.experiment_id,
    e.experiment_name,
    c.code_name,
    c.family,
    e.status;

-- ============================================================
-- 31. VIEW: QUANTUM ERROR RECOVERY AUDIT
-- ============================================================

CREATE OR REPLACE VIEW quantum_recovery_audit AS
SELECT
    e.experiment_name,
    c.code_name,
    pe.error_type,
    pe.physical_position,

    sm.bit_syndrome_first,
    sm.bit_syndrome_second,

    sm.phase_syndrome_first,
    sm.phase_syndrome_second,

    rp.policy_name,
    rr.status,

    rr.applied_bit_operation,
    rr.applied_phase_operation,

    rr.logical_success,
    rr.processed_at

FROM recovery_results rr

JOIN experiments e
    ON e.experiment_id = rr.experiment_id

JOIN correction_codes c
    ON c.code_id = e.code_id

JOIN recovery_policies rp
    ON rp.policy_id = rr.policy_id

LEFT JOIN physical_errors pe
    ON pe.error_id = rr.error_id

LEFT JOIN syndrome_measurements sm
    ON sm.error_id = rr.error_id;

-- ============================================================
-- 32. FAILURE CASE: INVALID PROBABILITY
-- ============================================================

-- The following statement is intentionally disabled because it
-- must fail the table's CHECK constraint:
--
-- INSERT INTO experiments (
--     code_id, researcher_id, experiment_name,
--     physical_error_probability
-- )
-- VALUES (1, 2, 'Invalid probability test', 1.5);

-- ============================================================
-- 33. FAILURE CASE: UNSUPPORTED ERROR POLICY
-- ============================================================

-- This query demonstrates rejection of a phase error by a
-- bit-flip-only policy:
--
-- SELECT evaluate_quantum_error(2, 'Z'::pauli_error);
--
-- Expected result: FALSE.

-- ============================================================
-- 34. FAILURE CASE: INVALID STATE TRANSITION
-- ============================================================

-- A completed experiment cannot transition back to RUNNING:
--
-- UPDATE experiments
-- SET status = 'RUNNING'
-- WHERE status = 'COMPLETED';
--
-- Expected result: trigger raises an exception.

-- ============================================================
-- 35. TRANSACTIONAL EXPERIMENT PROCESSING EXAMPLE
-- ============================================================

-- This example uses a savepoint so that an individual processing
-- operation can be rolled back without losing earlier work.

SAVEPOINT recovery_processing;

UPDATE experiments
SET trial_count = trial_count + 100
WHERE experiment_id = 1
  AND status = 'COMPLETED';

RELEASE SAVEPOINT recovery_processing;

-- ============================================================
-- 36. QUERY OPTIMIZATION INFORMATION
-- ============================================================

ANALYZE correction_codes;
ANALYZE experiments;
ANALYZE physical_errors;
ANALYZE syndrome_measurements;
ANALYZE recovery_results;

-- The following query can use the composite experiment/status
-- and experiment/sequence indexes.

SELECT
    experiment_id,
    error_type,
    event_sequence,
    occurred_at

FROM physical_errors

WHERE experiment_id = 4

ORDER BY event_sequence;

-- ============================================================
-- 37. FINAL REPORT
-- ============================================================

SELECT
    'CLASSICAL VS QUANTUM ERROR CORRECTION' AS report_name,

    (
        SELECT COUNT(*)
        FROM correction_codes
    ) AS registered_codes,

    (
        SELECT COUNT(*)
        FROM experiments
    ) AS total_experiments,

    (
        SELECT COUNT(*)
        FROM physical_errors
    ) AS physical_error_events,

    (
        SELECT COUNT(*)
        FROM syndrome_measurements
    ) AS syndrome_measurements,

    (
        SELECT COUNT(*)
        FROM recovery_results
    ) AS recovery_evaluations;

COMMIT;
