/*
    END-TO-END QUANTUM MACHINE LEARNING DATABASE

    PostgreSQL 15+

    Database workflow:
    Experiment
       -> Dataset
       -> Samples
       -> Quantum Circuit
       -> Trainable Parameters
       -> Training Runs
       -> Optimization Metrics
       -> Predictions
       -> Evaluation

    This database stores experimental records and model metadata.
    Quantum statevector calculations and optimization are executed
    by the application layer.
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS qml;

SET search_path TO qml, public;


-- ============================================================
-- ENUMERATIONS
-- ============================================================

CREATE TYPE experiment_status AS ENUM (
    'CREATED',
    'RUNNING',
    'COMPLETED',
    'FAILED',
    'CANCELLED'
);

CREATE TYPE model_type AS ENUM (
    'VARIATIONAL_CLASSIFIER',
    'QUANTUM_KERNEL',
    'QUANTUM_NEURAL_NETWORK',
    'HYBRID_QUANTUM_CLASSICAL'
);

CREATE TYPE gate_type AS ENUM (
    'RY',
    'RX',
    'RZ',
    'HADAMARD',
    'CNOT',
    'CZ',
    'PAULI_X',
    'PAULI_Z'
);

CREATE TYPE measurement_type AS ENUM (
    'PAULI_Z',
    'PAULI_X',
    'PAULI_Y',
    'PAULI_ZZ',
    'PROBABILITY'
);


-- ============================================================
-- USERS AND PROJECTS
-- ============================================================

CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(80) NOT NULL UNIQUE,
    email VARCHAR(255) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (username ~ '^[a-zA-Z0-9_-]{3,80}$')
);

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_id BIGINT NOT NULL REFERENCES users(user_id),
    project_name VARCHAR(150) NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE(owner_id, project_name)
);


-- ============================================================
-- EXPERIMENTS
-- ============================================================

CREATE TABLE experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    experiment_name VARCHAR(150) NOT NULL,
    algorithm model_type NOT NULL,
    status experiment_status NOT NULL DEFAULT 'CREATED',
    qubit_count INTEGER NOT NULL DEFAULT 2,
    learning_rate DOUBLE PRECISION NOT NULL DEFAULT 0.08,
    epochs INTEGER NOT NULL DEFAULT 150,
    random_seed INTEGER NOT NULL DEFAULT 42,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    failure_reason TEXT,

    CHECK (qubit_count BETWEEN 1 AND 64),
    CHECK (learning_rate > 0 AND learning_rate <= 1),
    CHECK (epochs BETWEEN 1 AND 100000),
    CHECK (completed_at IS NULL OR started_at IS NOT NULL),
    CHECK (
        status <> 'COMPLETED'
        OR completed_at IS NOT NULL
    ),
    CHECK (
        status <> 'FAILED'
        OR failure_reason IS NOT NULL
    ),

    UNIQUE(project_id, experiment_name)
);


-- ============================================================
-- DATASETS
-- ============================================================

CREATE TABLE datasets (
    dataset_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(project_id),
    dataset_name VARCHAR(150) NOT NULL,
    feature_count INTEGER NOT NULL,
    sample_count INTEGER NOT NULL DEFAULT 0,
    label_type VARCHAR(30) NOT NULL DEFAULT 'BINARY',
    normalization_method VARCHAR(50) NOT NULL,
    checksum_sha256 CHAR(64),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (feature_count > 0),
    CHECK (sample_count >= 0),
    CHECK (label_type IN ('BINARY', 'MULTICLASS', 'REGRESSION')),

    UNIQUE(project_id, dataset_name)
);

CREATE TABLE dataset_samples (
    sample_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    dataset_id BIGINT NOT NULL REFERENCES datasets(dataset_id)
        ON DELETE CASCADE,
    sample_index INTEGER NOT NULL,
    features JSONB NOT NULL,
    target DOUBLE PRECISION NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (sample_index >= 0),
    CHECK (jsonb_typeof(features) = 'array'),
    CHECK (target >= 0 AND target <= 1),

    UNIQUE(dataset_id, sample_index)
);


-- ============================================================
-- QUANTUM CIRCUIT MODEL
-- ============================================================

CREATE TABLE quantum_circuits (
    circuit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_id BIGINT NOT NULL REFERENCES experiments(experiment_id),
    circuit_name VARCHAR(150) NOT NULL,
    qubit_count INTEGER NOT NULL,
    encoding_method VARCHAR(80) NOT NULL,
    measurement measurement_type NOT NULL,
    circuit_depth INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (qubit_count > 0),
    CHECK (circuit_depth >= 0),

    UNIQUE(experiment_id, circuit_name)
);

CREATE TABLE circuit_gates (
    gate_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    circuit_id BIGINT NOT NULL REFERENCES quantum_circuits(circuit_id)
        ON DELETE CASCADE,
    sequence_number INTEGER NOT NULL,
    gate gate_type NOT NULL,
    target_qubit INTEGER NOT NULL,
    control_qubit INTEGER,
    parameter_value DOUBLE PRECISION,
    parameter_index INTEGER,

    CHECK (sequence_number >= 0),
    CHECK (target_qubit >= 0),
    CHECK (control_qubit IS NULL OR control_qubit >= 0),
    CHECK (
        gate <> 'CNOT'
        OR (
            control_qubit IS NOT NULL
            AND control_qubit <> target_qubit
        )
    ),
    CHECK (
        parameter_value IS NULL
        OR parameter_value BETWEEN -1000000 AND 1000000
    ),
    CHECK (
        parameter_index IS NULL OR parameter_index >= 0
    ),

    UNIQUE(circuit_id, sequence_number)
);


-- ============================================================
-- TRAINABLE PARAMETERS
-- ============================================================

CREATE TABLE model_parameters (
    parameter_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_id BIGINT NOT NULL REFERENCES experiments(experiment_id),
    parameter_index INTEGER NOT NULL,
    parameter_name VARCHAR(100) NOT NULL,
    parameter_value DOUBLE PRECISION NOT NULL,
    trainable BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (parameter_index >= 0),
    CHECK (
        parameter_value > '-Infinity'::DOUBLE PRECISION
        AND parameter_value < 'Infinity'::DOUBLE PRECISION
    ),

    UNIQUE(experiment_id, parameter_index),
    UNIQUE(experiment_id, parameter_name)
);


-- ============================================================
-- TRAINING RUNS
-- ============================================================

CREATE TABLE training_runs (
    run_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_id BIGINT NOT NULL REFERENCES experiments(experiment_id),
    dataset_id BIGINT NOT NULL REFERENCES datasets(dataset_id),
    run_number INTEGER NOT NULL,
    status experiment_status NOT NULL DEFAULT 'CREATED',
    optimizer VARCHAR(80) NOT NULL DEFAULT 'GRADIENT_DESCENT',
    gradient_method VARCHAR(80) NOT NULL DEFAULT 'PARAMETER_SHIFT',
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    error_message TEXT,

    CHECK (run_number > 0),
    CHECK (completed_at IS NULL OR started_at IS NOT NULL),

    UNIQUE(experiment_id, run_number)
);

CREATE TABLE training_metrics (
    metric_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id BIGINT NOT NULL REFERENCES training_runs(run_id)
        ON DELETE CASCADE,
    epoch INTEGER NOT NULL,
    training_loss DOUBLE PRECISION NOT NULL,
    validation_loss DOUBLE PRECISION,
    accuracy DOUBLE PRECISION,
    gradient_norm DOUBLE PRECISION,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (epoch >= 0),
    CHECK (training_loss >= 0),
    CHECK (validation_loss IS NULL OR validation_loss >= 0),
    CHECK (accuracy IS NULL OR accuracy BETWEEN 0 AND 1),
    CHECK (gradient_norm IS NULL OR gradient_norm >= 0),

    UNIQUE(run_id, epoch)
);


-- ============================================================
-- PREDICTIONS AND EVALUATION
-- ============================================================

CREATE TABLE predictions (
    prediction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id BIGINT NOT NULL REFERENCES training_runs(run_id)
        ON DELETE CASCADE,
    sample_id BIGINT NOT NULL REFERENCES dataset_samples(sample_id),
    actual_label DOUBLE PRECISION NOT NULL,
    predicted_probability DOUBLE PRECISION NOT NULL,
    predicted_label INTEGER NOT NULL,
    inference_time_ms DOUBLE PRECISION,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (predicted_probability BETWEEN 0 AND 1),
    CHECK (predicted_label IN (0, 1)),
    CHECK (actual_label BETWEEN 0 AND 1),
    CHECK (inference_time_ms IS NULL OR inference_time_ms >= 0),

    UNIQUE(run_id, sample_id)
);

CREATE TABLE evaluation_reports (
    report_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id BIGINT NOT NULL REFERENCES training_runs(run_id),
    accuracy DOUBLE PRECISION NOT NULL,
    precision_score DOUBLE PRECISION,
    recall_score DOUBLE PRECISION,
    f1_score DOUBLE PRECISION,
    cross_entropy DOUBLE PRECISION NOT NULL,
    evaluated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (accuracy BETWEEN 0 AND 1),
    CHECK (precision_score IS NULL OR precision_score BETWEEN 0 AND 1),
    CHECK (recall_score IS NULL OR recall_score BETWEEN 0 AND 1),
    CHECK (f1_score IS NULL OR f1_score BETWEEN 0 AND 1),
    CHECK (cross_entropy >= 0)
);


-- ============================================================
-- INDEXES
-- ============================================================

CREATE INDEX idx_experiments_project_status
ON experiments(project_id, status);

CREATE INDEX idx_samples_dataset
ON dataset_samples(dataset_id, sample_index);

CREATE INDEX idx_circuits_experiment
ON quantum_circuits(experiment_id);

CREATE INDEX idx_gates_circuit_sequence
ON circuit_gates(circuit_id, sequence_number);

CREATE INDEX idx_parameters_experiment
ON model_parameters(experiment_id);

CREATE INDEX idx_runs_experiment_status
ON training_runs(experiment_id, status);

CREATE INDEX idx_metrics_run_epoch
ON training_metrics(run_id, epoch DESC);

CREATE INDEX idx_predictions_run
ON predictions(run_id);

CREATE INDEX idx_reports_run
ON evaluation_reports(run_id);


-- ============================================================
-- AUDIT LOG
-- ============================================================

CREATE TABLE audit_log (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    entity_type VARCHAR(80) NOT NULL,
    entity_id BIGINT NOT NULL,
    operation VARCHAR(30) NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ============================================================
-- STATUS TRANSITION VALIDATION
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
       AND NEW.status NOT IN ('RUNNING', 'CANCELLED', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid experiment transition: % -> %',
            OLD.status, NEW.status;
    END IF;

    IF OLD.status = 'RUNNING'
       AND NEW.status NOT IN ('COMPLETED', 'FAILED', 'CANCELLED') THEN
        RAISE EXCEPTION 'Invalid experiment transition: % -> %',
            OLD.status, NEW.status;
    END IF;

    IF OLD.status IN ('COMPLETED', 'FAILED', 'CANCELLED') THEN
        RAISE EXCEPTION 'Terminal experiment state cannot be changed.';
    END IF;

    IF NEW.status = 'RUNNING' AND NEW.started_at IS NULL THEN
        NEW.started_at = NOW();
    END IF;

    IF NEW.status IN ('COMPLETED', 'FAILED', 'CANCELLED') THEN
        NEW.completed_at = NOW();
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_experiment_transition
BEFORE UPDATE OF status ON experiments
FOR EACH ROW
EXECUTE FUNCTION validate_experiment_transition();


-- ============================================================
-- TRAINING METRIC AUDIT
-- ============================================================

CREATE OR REPLACE FUNCTION audit_training_metric()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO audit_log (
        entity_type,
        entity_id,
        operation,
        details
    )
    VALUES (
        'TRAINING_METRIC',
        NEW.metric_id,
        'INSERT',
        jsonb_build_object(
            'run_id', NEW.run_id,
            'epoch', NEW.epoch,
            'loss', NEW.training_loss,
            'accuracy', NEW.accuracy
        )
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_training_metric_audit
AFTER INSERT ON training_metrics
FOR EACH ROW
EXECUTE FUNCTION audit_training_metric();


-- ============================================================
-- EXPERIMENT ELIGIBILITY FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION is_experiment_eligible(
    p_experiment_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    valid_parameters INTEGER;
    total_parameters INTEGER;
BEGIN
    SELECT COUNT(*),
           COUNT(*) FILTER (
               WHERE parameter_value > '-Infinity'::DOUBLE PRECISION
                 AND parameter_value < 'Infinity'::DOUBLE PRECISION
           )
    INTO total_parameters, valid_parameters
    FROM model_parameters
    WHERE experiment_id = p_experiment_id;

    RETURN total_parameters > 0
       AND valid_parameters = total_parameters
       AND EXISTS (
           SELECT 1
           FROM quantum_circuits
           WHERE experiment_id = p_experiment_id
       );
END;
$$;


-- ============================================================
-- TRAINING RUN PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE start_training_run(
    p_run_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    current_status experiment_status;
BEGIN
    SELECT status
    INTO current_status
    FROM training_runs
    WHERE run_id = p_run_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Training run % does not exist.', p_run_id;
    END IF;

    IF current_status <> 'CREATED' THEN
        RAISE EXCEPTION 'Only CREATED runs can be started.';
    END IF;

    UPDATE training_runs
    SET status = 'RUNNING',
        started_at = NOW()
    WHERE run_id = p_run_id;
END;
$$;


-- ============================================================
-- REPORTING VIEWS
-- ============================================================

CREATE VIEW experiment_overview AS
SELECT
    e.experiment_id,
    e.experiment_name,
    e.algorithm,
    e.status,
    e.qubit_count,
    e.epochs,
    COUNT(DISTINCT tr.run_id) AS training_runs,
    MAX(tm.training_loss) FILTER (
        WHERE tm.epoch = e.epochs - 1
    ) AS latest_final_epoch_loss
FROM experiments e
LEFT JOIN training_runs tr
    ON tr.experiment_id = e.experiment_id
LEFT JOIN training_metrics tm
    ON tm.run_id = tr.run_id
GROUP BY
    e.experiment_id,
    e.experiment_name,
    e.algorithm,
    e.status,
    e.qubit_count,
    e.epochs;


CREATE VIEW model_evaluation_overview AS
SELECT
    tr.run_id,
    tr.experiment_id,
    tr.status,
    er.accuracy,
    er.precision_score,
    er.recall_score,
    er.f1_score,
    er.cross_entropy,
    er.evaluated_at
FROM training_runs tr
LEFT JOIN LATERAL (
    SELECT *
    FROM evaluation_reports
    WHERE run_id = tr.run_id
    ORDER BY evaluated_at DESC
    LIMIT 1
) er ON TRUE;


-- ============================================================
-- SAMPLE DATA
-- ============================================================

INSERT INTO users (username, email)
VALUES
    ('qml_admin', 'qml-admin@example.org'),
    ('researcher_01', 'researcher@example.org');

INSERT INTO projects (owner_id, project_name, description)
VALUES
    (
        1,
        'Quantum XOR Classification',
        'Two-qubit variational quantum classifier.'
    );

INSERT INTO experiments (
    project_id,
    experiment_name,
    algorithm,
    qubit_count,
    learning_rate,
    epochs
)
VALUES (
    1,
    'VQC XOR Experiment',
    'VARIATIONAL_CLASSIFIER',
    2,
    0.08,
    150
);

INSERT INTO datasets (
    project_id,
    dataset_name,
    feature_count,
    sample_count,
    normalization_method
)
VALUES (
    1,
    'XOR Dataset',
    2,
    4,
    'MIN_MAX'
);

INSERT INTO dataset_samples (
    dataset_id,
    sample_index,
    features,
    target
)
VALUES
    (1, 0, '[0.0, 0.0]', 0),
    (1, 1, '[0.0, 1.0]', 1),
    (1, 2, '[1.0, 0.0]', 1),
    (1, 3, '[1.0, 1.0]', 0);

INSERT INTO quantum_circuits (
    experiment_id,
    circuit_name,
    qubit_count,
    encoding_method,
    measurement,
    circuit_depth
)
VALUES (
    1,
    'Two-Qubit VQC',
    2,
    'ANGLE_ENCODING',
    'PAULI_ZZ',
    5
);

INSERT INTO circuit_gates (
    circuit_id,
    sequence_number,
    gate,
    target_qubit,
    parameter_index
)
VALUES
    (1, 0, 'RY', 0, NULL),
    (1, 1, 'RY', 1, NULL),
    (1, 2, 'RY', 0, 0),
    (1, 3, 'RY', 1, 1);

INSERT INTO circuit_gates (
    circuit_id,
    sequence_number,
    gate,
    target_qubit,
    control_qubit
)
VALUES
    (1, 4, 'CNOT', 1, 0);

INSERT INTO model_parameters (
    experiment_id,
    parameter_index,
    parameter_name,
    parameter_value
)
VALUES
    (1, 0, 'theta_0', 0.05),
    (1, 1, 'theta_1', -0.03);

INSERT INTO training_runs (
    experiment_id,
    dataset_id,
    run_number
)
VALUES (1, 1, 1);


-- ============================================================
-- TRANSACTIONAL WORKFLOW
-- ============================================================

COMMIT;


-- Start the experiment in a separate transaction.

BEGIN;

UPDATE experiments
SET status = 'RUNNING'
WHERE experiment_id = 1;

CALL start_training_run(1);

COMMIT;


-- ============================================================
-- SIMULATED TRAINING METRICS
-- ============================================================

BEGIN;

INSERT INTO training_metrics (
    run_id,
    epoch,
    training_loss,
    validation_loss,
    accuracy,
    gradient_norm
)
VALUES
    (1, 0, 0.6931, 0.6931, 0.50, 0.30),
    (1, 25, 0.4200, 0.4200, 0.75, 0.18),
    (1, 50, 0.2800, 0.2800, 1.00, 0.10),
    (1, 75, 0.1800, 0.1800, 1.00, 0.06),
    (1, 100, 0.1200, 0.1200, 1.00, 0.03),
    (1, 125, 0.0900, 0.0900, 1.00, 0.02),
    (1, 149, 0.0700, 0.0700, 1.00, 0.01);

UPDATE training_runs
SET status = 'COMPLETED',
    completed_at = NOW()
WHERE run_id = 1;

UPDATE experiments
SET status = 'COMPLETED'
WHERE experiment_id = 1;

COMMIT;


-- ============================================================
-- SAMPLE PREDICTIONS
-- ============================================================

INSERT INTO predictions (
    run_id,
    sample_id,
    actual_label,
    predicted_probability,
    predicted_label,
    inference_time_ms
)
SELECT
    1,
    sample_id,
    target,
    CASE
        WHEN sample_index IN (1, 2) THEN 0.95
        ELSE 0.05
    END,
    CASE
        WHEN sample_index IN (1, 2) THEN 1
        ELSE 0
    END,
    0.15
FROM dataset_samples
WHERE dataset_id = 1;

INSERT INTO evaluation_reports (
    run_id,
    accuracy,
    precision_score,
    recall_score,
    f1_score,
    cross_entropy
)
VALUES (
    1,
    1.0,
    1.0,
    1.0,
    1.0,
    0.07
);


-- ============================================================
-- RETRIEVAL QUERIES
-- ============================================================

-- Experiment and training state.

SELECT *
FROM experiment_overview
ORDER BY experiment_id;


-- Circuit gate sequence.

SELECT
    qc.circuit_name,
    cg.sequence_number,
    cg.gate,
    cg.target_qubit,
    cg.control_qubit,
    cg.parameter_index
FROM quantum_circuits qc
JOIN circuit_gates cg
    ON cg.circuit_id = qc.circuit_id
WHERE qc.experiment_id = 1
ORDER BY cg.sequence_number;


-- Model parameters.

SELECT
    parameter_name,
    parameter_value,
    trainable
FROM model_parameters
WHERE experiment_id = 1
ORDER BY parameter_index;


-- ============================================================
-- VALIDATION QUERIES
-- ============================================================

-- Detect missing model parameters.

SELECT
    e.experiment_id,
    COUNT(mp.parameter_id) AS parameter_count
FROM experiments e
LEFT JOIN model_parameters mp
    ON mp.experiment_id = e.experiment_id
GROUP BY e.experiment_id
HAVING COUNT(mp.parameter_id) = 0;


-- Detect inconsistent feature dimensions.

SELECT
    ds.sample_id,
    jsonb_array_length(ds.features) AS actual_feature_count,
    d.feature_count AS expected_feature_count
FROM dataset_samples ds
JOIN datasets d
    ON d.dataset_id = ds.dataset_id
WHERE jsonb_array_length(ds.features) <> d.feature_count;


-- Eligibility evaluation.

SELECT
    experiment_id,
    experiment_name,
    is_experiment_eligible(experiment_id) AS eligible
FROM experiments;


-- ============================================================
-- AGGREGATION AND ANALYTICS
-- ============================================================

-- Average training loss by experiment.

SELECT
    tr.experiment_id,
    AVG(tm.training_loss) AS average_loss,
    MIN(tm.training_loss) AS minimum_loss,
    MAX(tm.training_loss) AS maximum_loss,
    COUNT(tm.metric_id) AS recorded_epochs
FROM training_runs tr
JOIN training_metrics tm
    ON tm.run_id = tr.run_id
GROUP BY tr.experiment_id;


-- Latest training metric using a window function.

WITH ranked_metrics AS (
    SELECT
        tm.*,
        ROW_NUMBER() OVER (
            PARTITION BY run_id
            ORDER BY epoch DESC
        ) AS ranking
    FROM training_metrics tm
)
SELECT *
FROM ranked_metrics
WHERE ranking = 1;


-- Confusion matrix.

SELECT
    COUNT(*) FILTER (
        WHERE actual_label = 1 AND predicted_label = 1
    ) AS true_positive,

    COUNT(*) FILTER (
        WHERE actual_label = 0 AND predicted_label = 0
    ) AS true_negative,

    COUNT(*) FILTER (
        WHERE actual_label = 0 AND predicted_label = 1
    ) AS false_positive,

    COUNT(*) FILTER (
        WHERE actual_label = 1 AND predicted_label = 0
    ) AS false_negative
FROM predictions
WHERE run_id = 1;


-- ============================================================
-- REPORTING
-- ============================================================

SELECT *
FROM model_evaluation_overview
ORDER BY evaluated_at DESC NULLS LAST;


-- ============================================================
-- FAILURE CASE DEMONSTRATION
-- ============================================================

-- The following statement is intentionally invalid:
-- An experiment cannot transition from COMPLETED to RUNNING.
-- Execute separately if testing constraint enforcement.

-- UPDATE experiments
-- SET status = 'RUNNING'
-- WHERE experiment_id = 1;


-- The following statement is also intentionally invalid:
-- Invalid normalized target.

-- INSERT INTO dataset_samples (
--     dataset_id, sample_index, features, target
-- )
-- VALUES (1, 99, '[0.0, 1.0]', 2.0);


-- ============================================================
-- OPERATIONAL REPORT
-- ============================================================

SELECT
    e.experiment_name,
    e.status AS experiment_status,
    tr.run_number,
    tr.status AS run_status,
    er.accuracy,
    er.cross_entropy,
    COUNT(p.prediction_id) AS prediction_count
FROM experiments e
LEFT JOIN training_runs tr
    ON tr.experiment_id = e.experiment_id
LEFT JOIN evaluation_reports er
    ON er.run_id = tr.run_id
LEFT JOIN predictions p
    ON p.run_id = tr.run_id
GROUP BY
    e.experiment_name,
    e.status,
    tr.run_number,
    tr.status,
    er.accuracy,
    er.cross_entropy
ORDER BY e.experiment_name;
