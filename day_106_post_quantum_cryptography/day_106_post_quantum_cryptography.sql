-- 5. POSTGRESQL
-- File: pqc_fundamentals.sql
--
-- Post-Quantum Cryptography Fundamentals Explorer.
-- Compatible with PostgreSQL 14+.
--
-- This database stores educational algorithm metadata.
-- It does not perform cryptographic operations.

BEGIN;

CREATE SCHEMA IF NOT EXISTS pqc_fundamentals;

CREATE TABLE IF NOT EXISTS pqc_fundamentals.algorithms (
    algorithm_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    algorithm_name VARCHAR(40) NOT NULL UNIQUE,

    algorithm_family VARCHAR(100) NOT NULL,

    purpose VARCHAR(150) NOT NULL,

    standard_reference VARCHAR(100) NOT NULL,

    quantum_impact VARCHAR(200) NOT NULL,

    security_notes TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_algorithm_name
        CHECK (algorithm_name ~ '^[A-Z0-9-]+$'),

    CONSTRAINT valid_family
        CHECK (length(trim(algorithm_family)) > 0),

    CONSTRAINT valid_purpose
        CHECK (length(trim(purpose)) > 0),

    CONSTRAINT valid_standard
        CHECK (length(trim(standard_reference)) > 0)
);

-- Insert or update the educational reference catalog.

INSERT INTO pqc_fundamentals.algorithms (
    algorithm_name,
    algorithm_family,
    purpose,
    standard_reference,
    quantum_impact,
    security_notes
)
VALUES
(
    'ML-KEM',
    'Lattice-based',
    'Key encapsulation mechanism',
    'NIST FIPS 203',
    'Designed to resist known quantum attacks',
    'Post-quantum key establishment; formerly CRYSTALS-Kyber.'
),
(
    'ML-DSA',
    'Lattice-based',
    'Digital signatures',
    'NIST FIPS 204',
    'Designed to resist known quantum attacks',
    'Post-quantum signatures; formerly CRYSTALS-Dilithium.'
),
(
    'SLH-DSA',
    'Hash-based',
    'Digital signatures',
    'NIST FIPS 205',
    'Designed to resist known quantum attacks',
    'Stateless hash-based signatures; formerly SPHINCS+.'
),
(
    'RSA',
    'Integer factorization',
    'Encryption and digital signatures',
    'Classical cryptography',
    'Vulnerable to sufficiently capable quantum computers',
    'Shors algorithm threatens RSA factoring security.'
),
(
    'ECDH',
    'Elliptic-curve cryptography',
    'Key agreement',
    'Classical cryptography',
    'Vulnerable to sufficiently capable quantum computers',
    'Shors algorithm threatens elliptic-curve discrete logarithms.'
),
(
    'ECDSA',
    'Elliptic-curve cryptography',
    'Digital signatures',
    'Classical cryptography',
    'Vulnerable to sufficiently capable quantum computers',
    'Requires migration to quantum-resistant signature schemes.'
),
(
    'AES-256',
    'Symmetric cryptography',
    'Data encryption',
    'NIST FIPS 197',
    'Reduced effective security against idealized Grover search',
    'AES-256 provides a larger security margin against quantum search.'
),
(
    'SHA-256',
    'Cryptographic hash',
    'Hashing and integrity verification',
    'NIST FIPS 180-4',
    'Reduced collision and preimage security margins',
    'Grover and quantum collision algorithms affect security analysis.'
)
ON CONFLICT (algorithm_name)
DO UPDATE SET
    algorithm_family = EXCLUDED.algorithm_family,
    purpose = EXCLUDED.purpose,
    standard_reference = EXCLUDED.standard_reference,
    quantum_impact = EXCLUDED.quantum_impact,
    security_notes = EXCLUDED.security_notes;

-- Search function.
-- Returns exactly one record for a recognized algorithm.
-- Returns zero records for an unknown algorithm.

CREATE OR REPLACE FUNCTION pqc_fundamentals.get_algorithm(
    p_algorithm_name TEXT
)
RETURNS TABLE (
    algorithm_name VARCHAR,
    algorithm_family VARCHAR,
    purpose VARCHAR,
    standard_reference VARCHAR,
    quantum_impact VARCHAR,
    security_notes TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_name TEXT;
BEGIN
    IF p_algorithm_name IS NULL THEN
        RAISE EXCEPTION 'Algorithm name cannot be NULL.'
            USING ERRCODE = '22004';
    END IF;

    v_name := upper(trim(p_algorithm_name));

    IF v_name = '' THEN
        RAISE EXCEPTION 'Algorithm name cannot be empty.'
            USING ERRCODE = '22023';
    END IF;

    IF length(v_name) > 40 THEN
        RAISE EXCEPTION 'Algorithm name is too long.'
            USING ERRCODE = '22023';
    END IF;

    IF v_name !~ '^[A-Z0-9-]+$' THEN
        RAISE EXCEPTION 'Algorithm name contains invalid characters.'
            USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    SELECT
        a.algorithm_name,
        a.algorithm_family,
        a.purpose,
        a.standard_reference,
        a.quantum_impact,
        a.security_notes
    FROM pqc_fundamentals.algorithms AS a
    WHERE a.algorithm_name = v_name;
END;
$$;

COMMIT;

-- ============================================================
-- EXECUTION EXAMPLES
-- ============================================================

-- Display all algorithms.
SELECT
    algorithm_name,
    algorithm_family,
    purpose,
    standard_reference,
    quantum_impact
FROM pqc_fundamentals.algorithms
ORDER BY algorithm_name;

-- Search for a post-quantum key encapsulation mechanism.
SELECT *
FROM pqc_fundamentals.get_algorithm('ML-KEM');

-- Search for a post-quantum digital signature algorithm.
SELECT *
FROM pqc_fundamentals.get_algorithm('ML-DSA');

-- Search for classical cryptography.
SELECT *
FROM pqc_fundamentals.get_algorithm('RSA');

-- Search for symmetric encryption.
SELECT *
FROM pqc_fundamentals.get_algorithm('AES-256');

-- Find algorithms vulnerable to sufficiently capable
-- quantum computers.
SELECT
    algorithm_name,
    algorithm_family,
    quantum_impact
FROM pqc_fundamentals.algorithms
WHERE quantum_impact LIKE 'Vulnerable%';

-- Count algorithms by cryptographic family.
SELECT
    algorithm_family,
    COUNT(*) AS algorithm_count
FROM pqc_fundamentals.algorithms
GROUP BY algorithm_family
ORDER BY algorithm_family;

-- Find post-quantum standardized algorithms.
SELECT
    algorithm_name,
    standard_reference,
    purpose
FROM pqc_fundamentals.algorithms
WHERE standard_reference LIKE 'NIST FIPS%'
ORDER BY algorithm_name;
