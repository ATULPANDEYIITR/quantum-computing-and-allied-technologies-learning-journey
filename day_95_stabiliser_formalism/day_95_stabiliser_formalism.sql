-- ============================================================
-- STABILIZER FORMALISM
-- Relational model for Clifford circuits and stabilizer states
-- PostgreSQL 15+
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS stabilizer;

SET search_path TO stabilizer, public;

-- ------------------------------------------------------------
-- Domain types
-- ------------------------------------------------------------

CREATE TYPE gate_type AS ENUM ('H', 'S', 'SDG', 'CNOT');

CREATE TYPE circuit_status AS ENUM (
    'DRAFT',
    'VALIDATED',
    'EXECUTED',
    'FAILED'
);

CREATE TYPE measurement_kind AS ENUM (
    'DETERMINISTIC',
    'PROBABILISTIC'
);

-- ------------------------------------------------------------
-- Quantum circuits
-- ------------------------------------------------------------

CREATE TABLE circuits (
    circuit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    circuit_name VARCHAR(120) NOT NULL UNIQUE,
    qubit_count INTEGER NOT NULL CHECK (qubit_count BETWEEN 1 AND 20),
    random_seed BIGINT NOT NULL DEFAULT 42,
    status circuit_status NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    executed_at TIMESTAMPTZ,
    CHECK (
        (status = 'EXECUTED' AND executed_at IS NOT NULL)
        OR
        (status <> 'EXECUTED' AND executed_at IS NULL)
    )
);

CREATE TABLE circuit_gates (
    gate_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    circuit_id BIGINT NOT NULL REFERENCES circuits(circuit_id)
        ON DELETE CASCADE,
    sequence_number INTEGER NOT NULL CHECK (sequence_number > 0),
    gate gate_type NOT NULL,
    control_qubit INTEGER,
    target_qubit INTEGER,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (circuit_id, sequence_number),

    CHECK (
        (
            gate IN ('H', 'S', 'SDG')
            AND control_qubit IS NULL
            AND target_qubit IS NOT NULL
        )
        OR
        (
            gate = 'CNOT'
            AND control_qubit IS NOT NULL
            AND target_qubit IS NOT NULL
            AND control_qubit <> target_qubit
        )
    )
);

CREATE INDEX idx_circuit_gates_sequence
ON circuit_gates(circuit_id, sequence_number);

-- ------------------------------------------------------------
-- Stabilizer generators
--
-- P(x,z) = i^phase X^x Z^z
--
-- Binary vectors are stored as strings, with the first
-- character corresponding to qubit zero.
-- ------------------------------------------------------------

CREATE TABLE stabilizer_generators (
    generator_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    circuit_id BIGINT NOT NULL REFERENCES circuits(circuit_id)
        ON DELETE CASCADE,
    generator_number INTEGER NOT NULL CHECK (generator_number > 0),
    x_vector VARCHAR(20) NOT NULL,
    z_vector VARCHAR(20) NOT NULL,
    phase SMALLINT NOT NULL CHECK (phase IN (0, 2)),
    UNIQUE (circuit_id, generator_number)
);

CREATE INDEX idx_generators_circuit
ON stabilizer_generators(circuit_id);

-- ------------------------------------------------------------
-- Measurement observations
-- ------------------------------------------------------------

CREATE TABLE measurements (
    measurement_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    circuit_id BIGINT NOT NULL REFERENCES circuits(circuit_id)
        ON DELETE CASCADE,
    qubit_index INTEGER NOT NULL CHECK (qubit_index >= 0),
    outcome SMALLINT NOT NULL CHECK (outcome IN (0, 1)),
    measurement_type measurement_kind NOT NULL,
    measured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_measurements_circuit_qubit
ON measurements(circuit_id, qubit_index);

-- ------------------------------------------------------------
-- Binary symplectic product
--
-- <(x1,z1),(x2,z2)> =
-- sum(x1*z2 + z1*x2) mod 2
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION symplectic_product(
    x1 TEXT,
    z1 TEXT,
    x2 TEXT,
    z2 TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    i INTEGER;
    result_value INTEGER := 0;
    n INTEGER;
BEGIN
    n := length(x1);

    IF n = 0
       OR length(z1) <> n
       OR length(x2) <> n
       OR length(z2) <> n THEN
        RAISE EXCEPTION 'Symplectic vectors have inconsistent dimensions';
    END IF;

    IF x1 !~ '^[01]+$'
       OR z1 !~ '^[01]+$'
       OR x2 !~ '^[01]+$'
       OR z2 !~ '^[01]+$' THEN
        RAISE EXCEPTION 'Symplectic vectors must be binary';
    END IF;

    FOR i IN 1..n LOOP
        result_value :=
            result_value
            + (
                substring(x1 FROM i FOR 1)::INTEGER
                * substring(z2 FROM i FOR 1)::INTEGER
            )
            + (
                substring(z1 FROM i FOR 1)::INTEGER
                * substring(x2 FROM i FOR 1)::INTEGER
            );
    END LOOP;

    RETURN result_value % 2;
END;
$$;

-- ------------------------------------------------------------
-- Pauli multiplication phase
--
-- (i^a X^x Z^z)(i^b X^u Z^v)
-- = i^(a+b+2 z.u) X^(x+u) Z^(z+v)
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION pauli_multiply_phase(
    phase_a INTEGER,
    phase_b INTEGER,
    z_vector TEXT,
    x_vector TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    i INTEGER;
    cross_value INTEGER := 0;
BEGIN
    IF length(z_vector) <> length(x_vector)
       OR z_vector !~ '^[01]+$'
       OR x_vector !~ '^[01]+$' THEN
        RAISE EXCEPTION 'Invalid Pauli vectors';
    END IF;

    FOR i IN 1..length(z_vector) LOOP
        cross_value :=
            cross_value
            + substring(z_vector FROM i FOR 1)::INTEGER
            * substring(x_vector FROM i FOR 1)::INTEGER;
    END LOOP;

    RETURN (phase_a + phase_b + 2 * cross_value) % 4;
END;
$$;

-- ------------------------------------------------------------
-- Generator validation
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_generator()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    expected_qubits INTEGER;
BEGIN
    SELECT qubit_count
    INTO expected_qubits
    FROM circuits
    WHERE circuit_id = NEW.circuit_id;

    IF expected_qubits IS NULL THEN
        RAISE EXCEPTION 'Circuit does not exist';
    END IF;

    IF length(NEW.x_vector) <> expected_qubits
       OR length(NEW.z_vector) <> expected_qubits THEN
        RAISE EXCEPTION 'Generator dimension does not match circuit';
    END IF;

    IF NEW.x_vector !~ '^[01]+$'
       OR NEW.z_vector !~ '^[01]+$' THEN
        RAISE EXCEPTION 'Generator vectors must be binary';
    END IF;

    IF NEW.phase NOT IN (0, 2) THEN
        RAISE EXCEPTION 'Stabilizer generator must be Hermitian';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_generator
BEFORE INSERT OR UPDATE ON stabilizer_generators
FOR EACH ROW
EXECUTE FUNCTION validate_generator();

-- ------------------------------------------------------------
-- Gate validation
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_gate()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    qubits INTEGER;
BEGIN
    SELECT qubit_count
    INTO qubits
    FROM circuits
    WHERE circuit_id = NEW.circuit_id
    FOR UPDATE;

    IF qubits IS NULL THEN
        RAISE EXCEPTION 'Circuit does not exist';
    END IF;

    IF NEW.target_qubit >= qubits
       OR NEW.target_qubit < 0 THEN
        RAISE EXCEPTION 'Target qubit is outside circuit';
    END IF;

    IF NEW.gate = 'CNOT' THEN
        IF NEW.control_qubit IS NULL
           OR NEW.control_qubit < 0
           OR NEW.control_qubit >= qubits
           OR NEW.control_qubit = NEW.target_qubit THEN
            RAISE EXCEPTION 'Invalid CNOT operands';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_gate
BEFORE INSERT OR UPDATE ON circuit_gates
FOR EACH ROW
EXECUTE FUNCTION validate_gate();

-- ------------------------------------------------------------
-- Circuit generator commutation report
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW generator_commutation AS
SELECT
    a.circuit_id,
    a.generator_number AS generator_a,
    b.generator_number AS generator_b,
    symplectic_product(
        a.x_vector,
        a.z_vector,
        b.x_vector,
        b.z_vector
    ) AS symplectic_value,
    symplectic_product(
        a.x_vector,
        a.z_vector,
        b.x_vector,
        b.z_vector
    ) = 0 AS commutes
FROM stabilizer_generators a
JOIN stabilizer_generators b
    ON a.circuit_id = b.circuit_id
   AND a.generator_number < b.generator_number;

-- ------------------------------------------------------------
-- Stabilizer validation report
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW circuit_validation AS
SELECT
    c.circuit_id,
    c.circuit_name,
    c.qubit_count,
    COUNT(g.generator_id) AS generator_count,
    COUNT(gc.generator_a) AS generator_pairs,
    COUNT(gc.generator_a)
        FILTER (WHERE gc.symplectic_value = 1) AS anticommuting_pairs,
    CASE
        WHEN COUNT(g.generator_id) <> c.qubit_count
            THEN 'INVALID_GENERATOR_COUNT'
        WHEN COUNT(gc.generator_a)
            FILTER (WHERE gc.symplectic_value = 1) > 0
            THEN 'NONCOMMUTING_GENERATORS'
        ELSE 'COMMUTATION_VALIDATED'
    END AS validation_status
FROM circuits c
LEFT JOIN stabilizer_generators g
    ON g.circuit_id = c.circuit_id
LEFT JOIN generator_commutation gc
    ON gc.circuit_id = c.circuit_id
GROUP BY c.circuit_id, c.circuit_name, c.qubit_count;

-- ------------------------------------------------------------
-- Measurement statistics
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW measurement_statistics AS
SELECT
    circuit_id,
    qubit_index,
    COUNT(*) AS total_measurements,
    COUNT(*) FILTER (WHERE outcome = 0) AS zero_count,
    COUNT(*) FILTER (WHERE outcome = 1) AS one_count,
    ROUND(AVG(outcome::NUMERIC), 4) AS probability_of_one,
    COUNT(*) FILTER (
        WHERE measurement_type = 'DETERMINISTIC'
    ) AS deterministic_count,
    COUNT(*) FILTER (
        WHERE measurement_type = 'PROBABILISTIC'
    ) AS probabilistic_count
FROM measurements
GROUP BY circuit_id, qubit_index;

-- ------------------------------------------------------------
-- Circuit registration procedure
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE register_circuit(
    p_name VARCHAR,
    p_qubits INTEGER,
    p_seed BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    new_id BIGINT;
    q INTEGER;
BEGIN
    IF p_name IS NULL OR length(trim(p_name)) = 0 THEN
        RAISE EXCEPTION 'Circuit name is required';
    END IF;

    IF p_qubits < 1 OR p_qubits > 20 THEN
        RAISE EXCEPTION 'Qubit count must be between 1 and 20';
    END IF;

    INSERT INTO circuits(
        circuit_name,
        qubit_count,
        random_seed
    )
    VALUES (
        p_name,
        p_qubits,
        p_seed
    )
    RETURNING circuit_id INTO new_id;

    -- Computational-basis |0...0> has +Z stabilizers.
    FOR q IN 0..p_qubits - 1 LOOP
        INSERT INTO stabilizer_generators(
            circuit_id,
            generator_number,
            x_vector,
            z_vector,
            phase
        )
        VALUES (
            new_id,
            q + 1,
            repeat('0', p_qubits),
            overlay(
                repeat('0', p_qubits)
                PLACING '1'
                FROM q + 1
            ),
            0
        );
    END LOOP;
END;
$$;

-- ------------------------------------------------------------
-- Transaction-safe measurement insertion
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE record_measurement(
    p_circuit_id BIGINT,
    p_qubit INTEGER,
    p_outcome INTEGER,
    p_type measurement_kind
)
LANGUAGE plpgsql
AS $$
DECLARE
    qubits INTEGER;
BEGIN
    SELECT qubit_count
    INTO qubits
    FROM circuits
    WHERE circuit_id = p_circuit_id
    FOR UPDATE;

    IF qubits IS NULL THEN
        RAISE EXCEPTION 'Unknown circuit';
    END IF;

    IF p_qubit < 0 OR p_qubit >= qubits THEN
        RAISE EXCEPTION 'Measurement qubit outside circuit';
    END IF;

    IF p_outcome NOT IN (0, 1) THEN
        RAISE EXCEPTION 'Measurement outcome must be binary';
    END IF;

    INSERT INTO measurements(
        circuit_id,
        qubit_index,
        outcome,
        measurement_type
    )
    VALUES (
        p_circuit_id,
        p_qubit,
        p_outcome,
        p_type
    );
END;
$$;

-- ------------------------------------------------------------
-- Sample Bell-state circuit
--
-- H(0), CNOT(0,1)
--
-- Stabilizers:
-- X0 X1
-- Z0 Z1
-- ------------------------------------------------------------

CALL register_circuit('Bell State', 2, 42);

UPDATE circuits
SET status = 'VALIDATED'
WHERE circuit_name = 'Bell State';

INSERT INTO circuit_gates(
    circuit_id, sequence_number, gate, target_qubit
)
SELECT circuit_id, 1, 'H', 0
FROM circuits
WHERE circuit_name = 'Bell State';

INSERT INTO circuit_gates(
    circuit_id,
    sequence_number,
    gate,
    control_qubit,
    target_qubit
)
SELECT circuit_id, 2, 'CNOT', 0, 1
FROM circuits
WHERE circuit_name = 'Bell State';

INSERT INTO stabilizer_generators(
    circuit_id,
    generator_number,
    x_vector,
    z_vector,
    phase
)
SELECT circuit_id, 1, '11', '00', 0
FROM circuits
WHERE circuit_name = 'Bell State';

INSERT INTO stabilizer_generators(
    circuit_id,
    generator_number,
    x_vector,
    z_vector,
    phase
)
SELECT circuit_id, 2, '00', '11', 0
FROM circuits
WHERE circuit_name = 'Bell State';

-- ------------------------------------------------------------
-- Sample GHZ-state circuit
--
-- H(0), CNOT(0,1), CNOT(0,2)
--
-- Stabilizers:
-- XXX
-- ZZI
-- ZIZ
-- ------------------------------------------------------------

CALL register_circuit('GHZ State', 3, 42);

INSERT INTO circuit_gates(
    circuit_id, sequence_number, gate, target_qubit
)
SELECT circuit_id, 1, 'H', 0
FROM circuits
WHERE circuit_name = 'GHZ State';

INSERT INTO circuit_gates(
    circuit_id,
    sequence_number,
    gate,
    control_qubit,
    target_qubit
)
SELECT circuit_id, 2, 'CNOT', 0, 1
FROM circuits
WHERE circuit_name = 'GHZ State';

INSERT INTO circuit_gates(
    circuit_id,
    sequence_number,
    gate,
    control_qubit,
    target_qubit
)
SELECT circuit_id, 3, 'CNOT', 0, 2
FROM circuits
WHERE circuit_name = 'GHZ State';

INSERT INTO stabilizer_generators(
    circuit_id, generator_number, x_vector, z_vector, phase
)
SELECT circuit_id, 1, '111', '000', 0
FROM circuits
WHERE circuit_name = 'GHZ State';

INSERT INTO stabilizer_generators(
    circuit_id, generator_number, x_vector, z_vector, phase
)
SELECT circuit_id, 2, '000', '110', 0
FROM circuits
WHERE circuit_name = 'GHZ State';

INSERT INTO stabilizer_generators(
    circuit_id, generator_number, x_vector, z_vector, phase
)
SELECT circuit_id, 3, '000', '101', 0
FROM circuits
WHERE circuit_name = 'GHZ State';

-- ------------------------------------------------------------
-- Invalid circuit example: incorrect dimensions.
-- The nested exception block rolls back only this operation.
-- ------------------------------------------------------------

DO $$
BEGIN
    BEGIN
        INSERT INTO stabilizer_generators(
            circuit_id,
            generator_number,
            x_vector,
            z_vector,
            phase
        )
        SELECT circuit_id, 99, '1', '1', 0
        FROM circuits
        WHERE circuit_name = 'Bell State';

        RAISE EXCEPTION 'Expected dimension validation failure';

    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE 'Expected validation result: %', SQLERRM;
    END;
END;
$$;

-- ------------------------------------------------------------
-- Demonstrate measurement records
-- ------------------------------------------------------------

DO $$
DECLARE
    bell_id BIGINT;
BEGIN
    SELECT circuit_id INTO bell_id
    FROM circuits
    WHERE circuit_name = 'Bell State';

    CALL record_measurement(
        bell_id, 0, 0, 'PROBABILISTIC'
    );

    CALL record_measurement(
        bell_id, 1, 0, 'PROBABILISTIC'
    );

    CALL record_measurement(
        bell_id, 0, 1, 'PROBABILISTIC'
    );

    CALL record_measurement(
        bell_id, 1, 1, 'PROBABILISTIC'
    );
END;
$$;

-- ------------------------------------------------------------
-- Retrieval: circuit definitions and gates
-- ------------------------------------------------------------

SELECT
    c.circuit_name,
    c.qubit_count,
    g.sequence_number,
    g.gate,
    g.control_qubit,
    g.target_qubit
FROM circuits c
LEFT JOIN circuit_gates g
    ON g.circuit_id = c.circuit_id
ORDER BY c.circuit_id, g.sequence_number;

-- ------------------------------------------------------------
-- Evaluation: commutation of stabilizer generators
-- ------------------------------------------------------------

SELECT *
FROM generator_commutation
ORDER BY circuit_id, generator_a, generator_b;

-- ------------------------------------------------------------
-- Validation: generator count and pairwise commutation
-- ------------------------------------------------------------

SELECT *
FROM circuit_validation
ORDER BY circuit_id;

-- ------------------------------------------------------------
-- Aggregation: measurement distribution
-- ------------------------------------------------------------

SELECT *
FROM measurement_statistics
ORDER BY circuit_id, qubit_index;

-- ------------------------------------------------------------
-- Workflow: update execution state
-- ------------------------------------------------------------

BEGIN;

UPDATE circuits
SET
    status = 'EXECUTED',
    executed_at = CURRENT_TIMESTAMP
WHERE circuit_name IN ('Bell State', 'GHZ State')
  AND status IN ('DRAFT', 'VALIDATED');

COMMIT;

-- ------------------------------------------------------------
-- Reporting: circuit size and gate complexity
-- ------------------------------------------------------------

SELECT
    c.circuit_name,
    c.qubit_count,
    COUNT(g.gate_id) AS gate_count,
    COUNT(g.gate_id) FILTER (WHERE g.gate = 'H') AS hadamard_gates,
    COUNT(g.gate_id) FILTER (WHERE g.gate = 'S') AS phase_gates,
    COUNT(g.gate_id) FILTER (WHERE g.gate = 'CNOT') AS entangling_gates,
    c.status
FROM circuits c
LEFT JOIN circuit_gates g
    ON g.circuit_id = c.circuit_id
GROUP BY c.circuit_id
ORDER BY c.circuit_name;

COMMIT;
