/*
============================================================
QUANTUM ERROR CORRECTION (QEC) SIMULATION
PostgreSQL 15+

Model: Three-Qubit Bit-Flip Repetition Code

Logical states:
|0_L> = |000>
|1_L> = |111>

Stabilizers:
Z0Z1
Z1Z2

Syndrome mapping:
00 -> No error
10 -> Qubit 0
11 -> Qubit 1
01 -> Qubit 2

Logical failure occurs when two or more physical
qubits experience bit-flip errors.

This implementation includes:
- Relational data modeling
- Experiment management
- Physical noise simulation
- Stabilizer measurements
- Syndrome decoding
- Error correction
- Automated event recording
- Logical error evaluation
- Experiment reporting
- Transaction handling
============================================================
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS qec;

-- =========================================================
-- 1. EXPERIMENT MANAGEMENT
-- =========================================================

CREATE TABLE IF NOT EXISTS qec.experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_name VARCHAR(150) NOT NULL,
    logical_input SMALLINT NOT NULL CHECK (logical_input IN (0, 1)),
    physical_error_rate NUMERIC(12,10) NOT NULL
        CHECK (physical_error_rate BETWEEN 0 AND 1),
    requested_trials BIGINT NOT NULL CHECK (requested_trials > 0),
    random_seed BIGINT NOT NULL,
    experiment_status VARCHAR(20) NOT NULL DEFAULT 'CREATED'
        CHECK (experiment_status IN (
            'CREATED', 'RUNNING', 'COMPLETED', 'FAILED'
        )),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    CHECK (
        (experiment_status = 'COMPLETED')
        = (completed_at IS NOT NULL)
    )
);

-- =========================================================
-- 2. PHYSICAL QUBIT TRIALS
-- =========================================================

CREATE TABLE IF NOT EXISTS qec.trials (
    trial_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_id BIGINT NOT NULL
        REFERENCES qec.experiments(experiment_id)
        ON DELETE CASCADE,
    trial_number BIGINT NOT NULL CHECK (trial_number > 0),

    encoded_register VARCHAR(3) NOT NULL
        CHECK (encoded_register ~ '^[01]{3}$'),

    noisy_register VARCHAR(3) NOT NULL
        CHECK (noisy_register ~ '^[01]{3}$'),

    corrected_register VARCHAR(3) NOT NULL
        CHECK (corrected_register ~ '^[01]{3}$'),

    actual_error_count SMALLINT NOT NULL
        CHECK (actual_error_count BETWEEN 0 AND 3),

    syndrome_first SMALLINT NOT NULL
        CHECK (syndrome_first IN (0,1)),

    syndrome_second SMALLINT NOT NULL
        CHECK (syndrome_second IN (0,1)),

    correction_position SMALLINT
        CHECK (correction_position BETWEEN 0 AND 2),

    decoded_output SMALLINT NOT NULL
        CHECK (decoded_output IN (0,1)),

    successful BOOLEAN NOT NULL,

    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (experiment_id, trial_number)
);

-- =========================================================
-- 3. STABILIZER MEASUREMENTS
-- =========================================================

CREATE TABLE IF NOT EXISTS qec.stabilizer_measurements (
    measurement_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trial_id BIGINT NOT NULL
        REFERENCES qec.trials(trial_id) ON DELETE CASCADE,
    stabilizer_name VARCHAR(20) NOT NULL
        CHECK (stabilizer_name IN ('Z0Z1', 'Z1Z2')),
    measurement_value SMALLINT NOT NULL
        CHECK (measurement_value IN (0,1)),
    UNIQUE (trial_id, stabilizer_name)
);

-- =========================================================
-- 4. PHYSICAL ERROR EVENTS
-- =========================================================

CREATE TABLE IF NOT EXISTS qec.error_events (
    error_event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trial_id BIGINT NOT NULL
        REFERENCES qec.trials(trial_id) ON DELETE CASCADE,
    qubit_position SMALLINT NOT NULL
        CHECK (qubit_position BETWEEN 0 AND 2),
    error_operator VARCHAR(10) NOT NULL DEFAULT 'X'
        CHECK (error_operator = 'X'),
    UNIQUE (trial_id, qubit_position)
);

-- =========================================================
-- 5. CORRECTION EVENTS
-- =========================================================

CREATE TABLE IF NOT EXISTS qec.corrections (
    correction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trial_id BIGINT NOT NULL
        REFERENCES qec.trials(trial_id) ON DELETE CASCADE,
    qubit_position SMALLINT NOT NULL
        CHECK (qubit_position BETWEEN 0 AND 2),
    correction_operator VARCHAR(10) NOT NULL DEFAULT 'X'
        CHECK (correction_operator = 'X'),
    applied_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (trial_id)
);

-- =========================================================
-- 6. PERFORMANCE INDEXES
-- =========================================================

CREATE INDEX IF NOT EXISTS idx_trials_experiment
ON qec.trials(experiment_id, trial_number);

CREATE INDEX IF NOT EXISTS idx_trials_failures
ON qec.trials(experiment_id, successful)
WHERE successful = FALSE;

CREATE INDEX IF NOT EXISTS idx_experiments_status
ON qec.experiments(experiment_status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_error_events_trial
ON qec.error_events(trial_id);

-- =========================================================
-- 7. SYNDROME DECODER
-- =========================================================

CREATE OR REPLACE FUNCTION qec.decode_syndrome(
    p_first SMALLINT,
    p_second SMALLINT
)
RETURNS SMALLINT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF p_first NOT IN (0,1)
       OR p_second NOT IN (0,1) THEN
        RAISE EXCEPTION 'Invalid syndrome';
    END IF;

    RETURN CASE
        WHEN p_first = 0 AND p_second = 0 THEN NULL
        WHEN p_first = 1 AND p_second = 0 THEN 0
        WHEN p_first = 1 AND p_second = 1 THEN 1
        WHEN p_first = 0 AND p_second = 1 THEN 2
    END;
END;
$$;

-- =========================================================
-- 8. THEORETICAL LOGICAL ERROR PROBABILITY
-- =========================================================

CREATE OR REPLACE FUNCTION qec.logical_error_probability(
    p_error NUMERIC
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF p_error < 0 OR p_error > 1 THEN
        RAISE EXCEPTION 'Probability must be between 0 and 1';
    END IF;

    RETURN 3 * POWER(p_error, 2)
        - 2 * POWER(p_error, 3);
END;
$$;

-- =========================================================
-- 9. LOGICAL DECODER
-- =========================================================

CREATE OR REPLACE FUNCTION qec.decode_register(
    p_register VARCHAR
)
RETURNS SMALLINT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF p_register !~ '^[01]{3}$' THEN
        RAISE EXCEPTION 'Invalid three-qubit register';
    END IF;

    RETURN CASE
        WHEN (
            SUBSTRING(p_register,1,1)::INTEGER
            + SUBSTRING(p_register,2,1)::INTEGER
            + SUBSTRING(p_register,3,1)::INTEGER
        ) >= 2 THEN 1
        ELSE 0
    END;
END;
$$;

-- =========================================================
-- 10. TRIAL VALIDATION
-- =========================================================

CREATE OR REPLACE FUNCTION qec.validate_trial()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_input SMALLINT;
    v_first SMALLINT;
    v_second SMALLINT;
    v_correction SMALLINT;
    v_errors INTEGER;
    v_decoded SMALLINT;
    v_encoded VARCHAR(3);
BEGIN
    SELECT logical_input
    INTO v_input
    FROM qec.experiments
    WHERE experiment_id = NEW.experiment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment does not exist';
    END IF;

    v_encoded := CASE
        WHEN v_input = 0 THEN '000'
        ELSE '111'
    END;

    IF NEW.encoded_register <> v_encoded THEN
        RAISE EXCEPTION 'Incorrect logical encoding';
    END IF;

    v_first :=
        SUBSTRING(NEW.noisy_register,1,1)::INTEGER
        # SUBSTRING(NEW.noisy_register,2,1)::INTEGER;

    v_second :=
        SUBSTRING(NEW.noisy_register,2,1)::INTEGER
        # SUBSTRING(NEW.noisy_register,3,1)::INTEGER;

    IF NEW.syndrome_first <> v_first
       OR NEW.syndrome_second <> v_second THEN
        RAISE EXCEPTION 'Syndrome does not match register';
    END IF;

    v_correction := qec.decode_syndrome(v_first, v_second);

    IF NEW.correction_position IS DISTINCT FROM v_correction THEN
        RAISE EXCEPTION 'Invalid correction position';
    END IF;

    v_errors :=
        (SUBSTRING(NEW.encoded_register,1,1)
         <> SUBSTRING(NEW.noisy_register,1,1))::INTEGER
        +
        (SUBSTRING(NEW.encoded_register,2,1)
         <> SUBSTRING(NEW.noisy_register,2,1))::INTEGER
        +
        (SUBSTRING(NEW.encoded_register,3,1)
         <> SUBSTRING(NEW.noisy_register,3,1))::INTEGER;

    IF NEW.actual_error_count <> v_errors THEN
        RAISE EXCEPTION 'Incorrect actual error count';
    END IF;

    IF v_correction IS NOT NULL THEN
        IF SUBSTRING(
            NEW.noisy_register,
            v_correction + 1,
            1
        ) = SUBSTRING(
            NEW.corrected_register,
            v_correction + 1,
            1
        ) THEN
            RAISE EXCEPTION 'Correction was not applied';
        END IF;
    ELSIF NEW.noisy_register <> NEW.corrected_register THEN
        RAISE EXCEPTION 'Unexpected correction';
    END IF;

    v_decoded := qec.decode_register(NEW.corrected_register);

    IF NEW.decoded_output <> v_decoded THEN
        RAISE EXCEPTION 'Incorrect decoded output';
    END IF;

    IF NEW.successful <> (v_decoded = v_input) THEN
        RAISE EXCEPTION 'Incorrect success status';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_trial ON qec.trials;

CREATE TRIGGER trg_validate_trial
BEFORE INSERT OR UPDATE ON qec.trials
FOR EACH ROW
EXECUTE FUNCTION qec.validate_trial();

-- =========================================================
-- 11. EXPERIMENT STATE VALIDATION
-- =========================================================

CREATE OR REPLACE FUNCTION qec.validate_experiment_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.experiment_status = 'COMPLETED'
       AND NEW.experiment_status <> 'COMPLETED' THEN
        RAISE EXCEPTION 'Completed experiment cannot be reopened';
    END IF;

    IF OLD.experiment_status = 'FAILED'
       AND NEW.experiment_status <> 'FAILED' THEN
        RAISE EXCEPTION 'Failed experiment cannot be restarted';
    END IF;

    IF NEW.experiment_status = 'COMPLETED'
       AND NEW.completed_at IS NULL THEN
        RAISE EXCEPTION 'Completion timestamp required';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_experiment_transition
ON qec.experiments;

CREATE TRIGGER trg_experiment_transition
BEFORE UPDATE ON qec.experiments
FOR EACH ROW
EXECUTE FUNCTION qec.validate_experiment_transition();

-- =========================================================
-- 12. AUTOMATIC STABILIZER RECORDING
-- =========================================================

CREATE OR REPLACE FUNCTION qec.record_stabilizers()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO qec.stabilizer_measurements (
        trial_id,
        stabilizer_name,
        measurement_value
    )
    VALUES
        (NEW.trial_id, 'Z0Z1', NEW.syndrome_first),
        (NEW.trial_id, 'Z1Z2', NEW.syndrome_second);

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_record_stabilizers
ON qec.trials;

CREATE TRIGGER trg_record_stabilizers
AFTER INSERT ON qec.trials
FOR EACH ROW
EXECUTE FUNCTION qec.record_stabilizers();

-- =========================================================
-- 13. AUTOMATIC ERROR EVENT RECORDING
-- =========================================================

CREATE OR REPLACE FUNCTION qec.record_errors()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    i INTEGER;
BEGIN
    FOR i IN 1..3 LOOP
        IF SUBSTRING(NEW.encoded_register,i,1)
           <> SUBSTRING(NEW.noisy_register,i,1) THEN

            INSERT INTO qec.error_events (
                trial_id,
                qubit_position
            )
            VALUES (
                NEW.trial_id,
                i - 1
            );
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_record_errors
ON qec.trials;

CREATE TRIGGER trg_record_errors
AFTER INSERT ON qec.trials
FOR EACH ROW
EXECUTE FUNCTION qec.record_errors();

-- =========================================================
-- 14. AUTOMATIC CORRECTION RECORDING
-- =========================================================

CREATE OR REPLACE FUNCTION qec.record_correction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.correction_position IS NOT NULL THEN
        INSERT INTO qec.corrections (
            trial_id,
            qubit_position
        )
        VALUES (
            NEW.trial_id,
            NEW.correction_position
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_record_correction
ON qec.trials;

CREATE TRIGGER trg_record_correction
AFTER INSERT ON qec.trials
FOR EACH ROW
EXECUTE FUNCTION qec.record_correction();

-- =========================================================
-- 15. SINGLE TRIAL SIMULATION
-- =========================================================

CREATE OR REPLACE FUNCTION qec.run_trial(
    p_experiment_id BIGINT,
    p_trial_number BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_input SMALLINT;
    v_probability NUMERIC;
    v_encoded VARCHAR(3);
    v_noisy VARCHAR(3) := '';
    v_corrected VARCHAR(3);
    v_first SMALLINT;
    v_second SMALLINT;
    v_correction SMALLINT;
    v_errors SMALLINT := 0;
    v_decoded SMALLINT;
    v_success BOOLEAN;
    v_position INTEGER;
    v_trial_id BIGINT;
BEGIN
    IF p_trial_number <= 0 THEN
        RAISE EXCEPTION 'Trial number must be positive';
    END IF;

    SELECT logical_input, physical_error_rate
    INTO v_input, v_probability
    FROM qec.experiments
    WHERE experiment_id = p_experiment_id
      AND experiment_status IN ('CREATED','RUNNING')
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment unavailable for execution';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM qec.trials
        WHERE experiment_id = p_experiment_id
          AND trial_number = p_trial_number
    ) THEN
        RAISE EXCEPTION 'Duplicate trial number';
    END IF;

    v_encoded := CASE
        WHEN v_input = 0 THEN '000'
        ELSE '111'
    END;

    FOR v_position IN 1..3 LOOP
        IF random() < v_probability THEN
            v_noisy := v_noisy ||
                (1 - SUBSTRING(
                    v_encoded,
                    v_position,
                    1
                )::INTEGER)::TEXT;

            v_errors := v_errors + 1;
        ELSE
            v_noisy := v_noisy ||
                SUBSTRING(v_encoded,v_position,1);
        END IF;
    END LOOP;

    v_first :=
        SUBSTRING(v_noisy,1,1)::INTEGER
        # SUBSTRING(v_noisy,2,1)::INTEGER;

    v_second :=
        SUBSTRING(v_noisy,2,1)::INTEGER
        # SUBSTRING(v_noisy,3,1)::INTEGER;

    v_correction := qec.decode_syndrome(
        v_first,
        v_second
    );

    v_corrected := v_noisy;

    IF v_correction IS NOT NULL THEN
        v_position := v_correction + 1;

        v_corrected := OVERLAY(
            v_corrected
            PLACING (
                1 - SUBSTRING(
                    v_corrected,
                    v_position,
                    1
                )::INTEGER
            )::TEXT
            FROM v_position
            FOR 1
        );
    END IF;

    v_decoded := qec.decode_register(v_corrected);

    v_success := v_decoded = v_input;

    INSERT INTO qec.trials (
        experiment_id,
        trial_number,
        encoded_register,
        noisy_register,
        corrected_register,
        actual_error_count,
        syndrome_first,
        syndrome_second,
        correction_position,
        decoded_output,
        successful
    )
    VALUES (
        p_experiment_id,
        p_trial_number,
        v_encoded,
        v_noisy,
        v_corrected,
        v_errors,
        v_first,
        v_second,
        v_correction,
        v_decoded,
        v_success
    )
    RETURNING trial_id INTO v_trial_id;

    RETURN v_trial_id;
END;
$$;

-- =========================================================
-- 16. COMPLETE EXPERIMENT EXECUTION
-- =========================================================

CREATE OR REPLACE PROCEDURE qec.run_experiment(
    p_experiment_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_trials BIGINT;
    v_trial BIGINT;
BEGIN
    UPDATE qec.experiments
    SET experiment_status = 'RUNNING'
    WHERE experiment_id = p_experiment_id
      AND experiment_status = 'CREATED';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Experiment must be in CREATED state';
    END IF;

    SELECT requested_trials
    INTO v_trials
    FROM qec.experiments
    WHERE experiment_id = p_experiment_id;

    FOR v_trial IN 1..v_trials LOOP
        PERFORM qec.run_trial(
            p_experiment_id,
            v_trial
        );
    END LOOP;

    UPDATE qec.experiments
    SET
        experiment_status = 'COMPLETED',
        completed_at = CURRENT_TIMESTAMP
    WHERE experiment_id = p_experiment_id;
END;
$$;

-- =========================================================
-- 17. EXPERIMENT REPORTING VIEW
-- =========================================================

CREATE OR REPLACE VIEW qec.experiment_summary AS
SELECT
    e.experiment_id,
    e.experiment_name,
    e.logical_input,
    e.physical_error_rate,
    e.requested_trials,

    COUNT(t.trial_id) AS completed_trials,

    COUNT(t.trial_id) FILTER (
        WHERE t.successful = FALSE
    ) AS logical_failures,

    COUNT(t.trial_id) FILTER (
        WHERE t.correction_position IS NOT NULL
    ) AS corrections_applied,

    ROUND(
        COUNT(t.trial_id) FILTER (
            WHERE t.successful = FALSE
        )::NUMERIC
        / NULLIF(COUNT(t.trial_id),0),
        8
    ) AS observed_logical_error_rate,

    ROUND(
        qec.logical_error_probability(
            e.physical_error_rate
        ),
        8
    ) AS theoretical_logical_error_rate,

    e.experiment_status

FROM qec.experiments e
LEFT JOIN qec.trials t
    ON t.experiment_id = e.experiment_id

GROUP BY
    e.experiment_id,
    e.experiment_name,
    e.logical_input,
    e.physical_error_rate,
    e.requested_trials,
    e.experiment_status;


-- =========================================================
-- 18. SYNDROME DISTRIBUTION VIEW
-- =========================================================

CREATE OR REPLACE VIEW qec.syndrome_distribution AS
SELECT
    experiment_id,
    syndrome_first,
    syndrome_second,
    COUNT(*) AS occurrences,
    COUNT(*) FILTER (
        WHERE successful = FALSE
    ) AS logical_failures
FROM qec.trials
GROUP BY
    experiment_id,
    syndrome_first,
    syndrome_second;


-- =========================================================
-- 19. CORRECTION EFFECTIVENESS VIEW
-- =========================================================

CREATE OR REPLACE VIEW qec.correction_effectiveness AS
SELECT
    e.experiment_id,
    e.experiment_name,
    COUNT(c.correction_id) AS correction_count,

    COUNT(c.correction_id) FILTER (
        WHERE t.successful = TRUE
    ) AS successful_corrections,

    COUNT(c.correction_id) FILTER (
        WHERE t.successful = FALSE
    ) AS unsuccessful_corrections

FROM qec.experiments e
LEFT JOIN qec.trials t
    ON t.experiment_id = e.experiment_id
LEFT JOIN qec.corrections c
    ON c.trial_id = t.trial_id

GROUP BY
    e.experiment_id,
    e.experiment_name;


-- =========================================================
-- 20. SAMPLE EXPERIMENT CONFIGURATIONS
-- =========================================================

INSERT INTO qec.experiments (
    experiment_name,
    logical_input,
    physical_error_rate,
    requested_trials,
    random_seed
)
VALUES
    ('QEC_ZERO_NOISE', 0, 0.0000000000, 100, 42),
    ('QEC_LOW_NOISE', 0, 0.0100000000, 1000, 43),
    ('QEC_MEDIUM_NOISE', 0, 0.1000000000, 1000, 44),
    ('QEC_HIGH_NOISE', 1, 0.2000000000, 1000, 45),
    ('QEC_MAXIMUM_NOISE', 0, 1.0000000000, 100, 46);


-- =========================================================
-- 21. EXECUTE SAMPLE EXPERIMENTS
-- =========================================================

DO $$
DECLARE
    v_id BIGINT;
BEGIN
    FOR v_id IN
        SELECT experiment_id
        FROM qec.experiments
        WHERE experiment_status = 'CREATED'
        ORDER BY experiment_id
    LOOP
        CALL qec.run_experiment(v_id);
    END LOOP;
END;
$$;

COMMIT;


-- =========================================================
-- 22. RETRIEVE EXPERIMENT RESULTS
-- =========================================================

SELECT *
FROM qec.experiment_summary
ORDER BY experiment_id;


-- =========================================================
-- 23. INSPECT INDIVIDUAL TRIALS
-- =========================================================

SELECT
    trial_id,
    experiment_id,
    trial_number,
    encoded_register,
    noisy_register,
    syndrome_first,
    syndrome_second,
    correction_position,
    corrected_register,
    decoded_output,
    actual_error_count,
    successful
FROM qec.trials
ORDER BY experiment_id, trial_number
LIMIT 30;


-- =========================================================
-- 24. SYNDROME DISTRIBUTION ANALYSIS
-- =========================================================

SELECT
    e.experiment_name,
    s.syndrome_first,
    s.syndrome_second,
    s.occurrences,
    s.logical_failures
FROM qec.syndrome_distribution s
JOIN qec.experiments e
    ON e.experiment_id = s.experiment_id
ORDER BY
    e.experiment_id,
    s.syndrome_first,
    s.syndrome_second;


-- =========================================================
-- 25. PHYSICAL ERROR ANALYSIS
-- =========================================================

SELECT
    e.experiment_name,
    ev.qubit_position,
    COUNT(*) AS physical_error_count
FROM qec.error_events ev
JOIN qec.trials t
    ON t.trial_id = ev.trial_id
JOIN qec.experiments e
    ON e.experiment_id = t.experiment_id
GROUP BY
    e.experiment_name,
    ev.qubit_position
ORDER BY
    e.experiment_name,
    ev.qubit_position;


-- =========================================================
-- 26. CORRECTION EFFECTIVENESS
-- =========================================================

SELECT *
FROM qec.correction_effectiveness
ORDER BY experiment_id;


-- =========================================================
-- 27. THEORETICAL ERROR-RATE COMPARISON
-- =========================================================

WITH rates AS (
    SELECT probability
    FROM (
        VALUES
            (0.001::NUMERIC),
            (0.01::NUMERIC),
            (0.05::NUMERIC),
            (0.10::NUMERIC),
            (0.15::NUMERIC),
            (0.20::NUMERIC),
            (0.30::NUMERIC)
    ) AS input_rates(probability)
)
SELECT
    probability AS physical_error_rate,

    ROUND(
        qec.logical_error_probability(probability),
        8
    ) AS logical_error_rate,

    ROUND(
        qec.logical_error_probability(probability)
        / NULLIF(probability,0),
        8
    ) AS logical_to_physical_ratio

FROM rates
ORDER BY probability;


-- =========================================================
-- 28. FAILURE ANALYSIS
-- =========================================================

SELECT
    e.experiment_name,
    t.actual_error_count,
    COUNT(*) AS occurrences,

    COUNT(*) FILTER (
        WHERE NOT t.successful
    ) AS logical_failures

FROM qec.trials t
JOIN qec.experiments e
    ON e.experiment_id = t.experiment_id

GROUP BY
    e.experiment_name,
    t.actual_error_count

ORDER BY
    e.experiment_name,
    t.actual_error_count;


-- =========================================================
-- 29. VALIDATION EXAMPLES
-- =========================================================

-- Expected syndrome for a single error on qubit 0:
SELECT qec.decode_syndrome(1, 0);

-- Expected syndrome for a single error on qubit 1:
SELECT qec.decode_syndrome(1, 1);

-- Expected syndrome for a single error on qubit 2:
SELECT qec.decode_syndrome(0, 1);

-- Expected no-error syndrome:
SELECT qec.decode_syndrome(0, 0);

-- Expected logical error rate at p = 0.1:
SELECT qec.logical_error_probability(0.1);

-- Expected decoded logical bit:
SELECT qec.decode_register('111');

-- Expected decoded logical bit:
SELECT qec.decode_register('000');


-- =========================================================
-- 30. TRANSACTIONAL FAILURE HANDLING
-- =========================================================

-- Demonstrates an invalid trial being rejected.
-- The transaction is rolled back without changing stored data.

BEGIN;

DO $$
BEGIN
    BEGIN
        PERFORM qec.decode_syndrome(2, 0);
    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE 'Invalid syndrome rejected: %', SQLERRM;
    END;
END;
$$;

ROLLBACK;


/*
============================================================
DATABASE DESIGN LIMITATIONS

1. This implementation models computational-basis bit flips.
2. It does not simulate quantum amplitudes or entanglement.
3. PostgreSQL random() is not a cryptographic random generator.
4. random_seed is retained as experiment metadata but is not
   used to initialize PostgreSQL's random generator.
5. The trial procedure executes sequentially.
6. Large experiments should use batch processing.
7. A two-error pattern can produce a misleading syndrome.
8. The three-qubit repetition code does not correct phase flips.

Theoretical logical error probability:

P_L = 3p^2(1-p) + p^3
    = 3p^2 - 2p^3

For independent physical bit-flip probability p < 0.5,
the code reduces the logical bit-flip error probability.
============================================================
*/
