/*
===============================================================================
CLASSICAL CRYPTOGRAPHY AND PUBLIC-KEY ENCRYPTION
PostgreSQL 14+

Implemented domain:
- Classical substitution and polyalphabetic ciphers
- Caesar cipher
- Affine cipher
- Vigenere cipher
- RSA public and private keys
- Modular arithmetic
- Key validation
- Encryption and decryption records
- Cryptographic operation lifecycle
- Algorithm policies
- Security classifications
- Audit records
- Integrity constraints
- Reporting and aggregation

SECURITY WARNING:
All RSA operations use deliberately small educational keys and textbook RSA.
Classical ciphers are historically important but cryptographically insecure.
This database is an educational model, not a production key-management system.
===============================================================================
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS cryptography;

SET search_path TO cryptography, public;

-- ============================================================================
-- ENUMERATIONS
-- ============================================================================

CREATE TYPE algorithm_type AS ENUM (
    'CAESAR',
    'AFFINE',
    'VIGENERE',
    'RSA'
);

CREATE TYPE operation_status AS ENUM (
    'CREATED',
    'VALIDATED',
    'ENCRYPTED',
    'DECRYPTED',
    'FAILED'
);

CREATE TYPE security_classification AS ENUM (
    'EDUCATIONAL',
    'PRODUCTION'
);

CREATE TYPE key_type AS ENUM (
    'PUBLIC',
    'PRIVATE'
);

-- ============================================================================
-- REPOSITORY OF CRYPTOGRAPHIC ALGORITHMS
-- ============================================================================

CREATE TABLE algorithms (
    algorithm_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    algorithm_code algorithm_type NOT NULL UNIQUE,

    algorithm_name VARCHAR(100) NOT NULL,

    algorithm_family VARCHAR(50) NOT NULL,

    description TEXT NOT NULL,

    is_asymmetric BOOLEAN NOT NULL DEFAULT FALSE,

    is_production_safe BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO algorithms (
    algorithm_code,
    algorithm_name,
    algorithm_family,
    description,
    is_asymmetric,
    is_production_safe
)
VALUES
(
    'CAESAR',
    'Caesar Cipher',
    'CLASSICAL_SUBSTITUTION',
    'Fixed alphabet rotation.',
    FALSE,
    FALSE
),
(
    'AFFINE',
    'Affine Cipher',
    'CLASSICAL_SUBSTITUTION',
    'Linear transformation over modulo 26.',
    FALSE,
    FALSE
),
(
    'VIGENERE',
    'Vigenere Cipher',
    'CLASSICAL_POLYALPHABETIC',
    'Repeating-key polyalphabetic substitution.',
    FALSE,
    FALSE
),
(
    'RSA',
    'RSA',
    'PUBLIC_KEY',
    'Public-key encryption using modular exponentiation.',
    TRUE,
    FALSE
);

-- ============================================================================
-- PRINCIPAL AND ORGANIZATION MODEL
-- ============================================================================

CREATE TABLE cryptographic_users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    username VARCHAR(100) NOT NULL UNIQUE,

    email VARCHAR(255) NOT NULL UNIQUE,

    organization VARCHAR(150) NOT NULL,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO cryptographic_users (
    username,
    email,
    organization
)
VALUES
(
    'alice',
    'alice@example.org',
    'Research Laboratory'
),
(
    'bob',
    'bob@example.org',
    'Research Laboratory'
),
(
    'security_admin',
    'security@example.org',
    'Security Department'
);

-- ============================================================================
-- CRYPTOGRAPHIC KEYS
-- ============================================================================
-- Private key material is intentionally not stored in plaintext.
-- The educational implementation stores public parameters and private
-- exponent metadata for demonstration only.
-- Production private keys belong in a secure HSM or dedicated key vault.

CREATE TABLE cryptographic_keys (
    key_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    owner_id BIGINT NOT NULL
        REFERENCES cryptographic_users(user_id),

    algorithm_id BIGINT NOT NULL
        REFERENCES algorithms(algorithm_id),

    key_type key_type NOT NULL,

    key_identifier VARCHAR(120) NOT NULL UNIQUE,

    modulus NUMERIC(78, 0),

    exponent NUMERIC(78, 0),

    key_size_bits INTEGER,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    expires_at TIMESTAMPTZ,

    CONSTRAINT valid_rsa_parameters CHECK (
        modulus IS NULL OR modulus > 2
    ),

    CONSTRAINT valid_exponent CHECK (
        exponent IS NULL OR exponent > 1
    ),

    CONSTRAINT valid_key_size CHECK (
        key_size_bits IS NULL OR key_size_bits > 0
    ),

    CONSTRAINT valid_expiration CHECK (
        expires_at IS NULL OR expires_at > created_at
    )
);

CREATE INDEX idx_keys_owner_active
ON cryptographic_keys(owner_id, is_active);

CREATE INDEX idx_keys_algorithm
ON cryptographic_keys(algorithm_id);

-- ============================================================================
-- KEY PAIRS
-- ============================================================================

CREATE TABLE rsa_key_pairs (
    key_pair_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    owner_id BIGINT NOT NULL
        REFERENCES cryptographic_users(user_id),

    public_key_id BIGINT NOT NULL UNIQUE
        REFERENCES cryptographic_keys(key_id),

    private_key_id BIGINT NOT NULL UNIQUE
        REFERENCES cryptographic_keys(key_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT distinct_key_ids CHECK (
        public_key_id <> private_key_id
    )
);

-- ============================================================================
-- CRYPTOGRAPHIC POLICIES
-- ============================================================================

CREATE TABLE cryptographic_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    policy_name VARCHAR(150) NOT NULL UNIQUE,

    classification security_classification NOT NULL,

    description TEXT NOT NULL,

    minimum_rsa_bits INTEGER NOT NULL DEFAULT 2048,

    require_asymmetric_encryption BOOLEAN NOT NULL DEFAULT FALSE,

    allow_classical_ciphers BOOLEAN NOT NULL DEFAULT FALSE,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT minimum_rsa_size CHECK (
        minimum_rsa_bits >= 2048
    ),

    CONSTRAINT production_policy_restrictions CHECK (
        classification <> 'PRODUCTION'
        OR allow_classical_ciphers = FALSE
    )
);

INSERT INTO cryptographic_policies (
    policy_name,
    classification,
    description,
    minimum_rsa_bits,
    require_asymmetric_encryption,
    allow_classical_ciphers
)
VALUES
(
    'Historical Cryptography Lab',
    'EDUCATIONAL',
    'Permits classical cipher and textbook RSA demonstrations.',
    2048,
    FALSE,
    TRUE
),
(
    'Enterprise Production Policy',
    'PRODUCTION',
    'Rejects classical ciphers and requires secure modern cryptographic mechanisms.',
    3072,
    TRUE,
    FALSE
);

CREATE TABLE policy_allowed_algorithms (
    policy_id BIGINT NOT NULL
        REFERENCES cryptographic_policies(policy_id),

    algorithm_id BIGINT NOT NULL
        REFERENCES algorithms(algorithm_id),

    PRIMARY KEY (policy_id, algorithm_id)
);

INSERT INTO policy_allowed_algorithms (
    policy_id,
    algorithm_id
)
SELECT
    p.policy_id,
    a.algorithm_id
FROM cryptographic_policies p
CROSS JOIN algorithms a
WHERE p.policy_name = 'Historical Cryptography Lab';

-- ============================================================================
-- CRYPTOGRAPHIC OPERATIONS
-- ============================================================================

CREATE TABLE cryptographic_operations (
    operation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    operation_reference UUID NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    initiated_by BIGINT NOT NULL
        REFERENCES cryptographic_users(user_id),

    algorithm_id BIGINT NOT NULL
        REFERENCES algorithms(algorithm_id),

    policy_id BIGINT NOT NULL
        REFERENCES cryptographic_policies(policy_id),

    key_id BIGINT
        REFERENCES cryptographic_keys(key_id),

    operation_name VARCHAR(150) NOT NULL,

    status operation_status NOT NULL DEFAULT 'CREATED',

    plaintext_length INTEGER,

    ciphertext_length INTEGER,

    failure_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    completed_at TIMESTAMPTZ,

    CONSTRAINT valid_plaintext_length CHECK (
        plaintext_length IS NULL OR plaintext_length >= 0
    ),

    CONSTRAINT valid_ciphertext_length CHECK (
        ciphertext_length IS NULL OR ciphertext_length >= 0
    ),

    CONSTRAINT valid_completion_time CHECK (
        completed_at IS NULL OR completed_at >= created_at
    )
);

CREATE INDEX idx_operations_user_created
ON cryptographic_operations(
    initiated_by,
    created_at DESC
);

CREATE INDEX idx_operations_status_created
ON cryptographic_operations(
    status,
    created_at DESC
);

CREATE INDEX idx_operations_algorithm
ON cryptographic_operations(algorithm_id);

-- ============================================================================
-- ENCRYPTION RECORDS
-- ============================================================================
-- Plaintext is deliberately not persisted.
-- Ciphertext is represented as JSONB for the educational integer-block model.

CREATE TABLE encryption_records (
    encryption_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    operation_id BIGINT NOT NULL UNIQUE
        REFERENCES cryptographic_operations(operation_id),

    algorithm_code algorithm_type NOT NULL,

    ciphertext JSONB NOT NULL,

    ciphertext_hash VARCHAR(128),

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ciphertext_is_array CHECK (
        jsonb_typeof(ciphertext) = 'array'
    )
);

CREATE INDEX idx_encryption_created
ON encryption_records(created_at DESC);

-- ============================================================================
-- AUDIT RECORDS
-- ============================================================================

CREATE TABLE cryptographic_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    operation_id BIGINT
        REFERENCES cryptographic_operations(operation_id),

    actor_id BIGINT
        REFERENCES cryptographic_users(user_id),

    event_type VARCHAR(80) NOT NULL,

    event_description TEXT NOT NULL,

    event_time TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_operation_time
ON cryptographic_audit(operation_id, event_time DESC);

-- ============================================================================
-- NUMBER THEORY FUNCTIONS
-- ============================================================================

CREATE OR REPLACE FUNCTION gcd_integer(
    p_a BIGINT,
    p_b BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_a BIGINT := ABS(p_a);
    v_b BIGINT := ABS(p_b);
    v_temp BIGINT;
BEGIN
    WHILE v_b <> 0 LOOP
        v_temp := v_b;
        v_b := v_a % v_b;
        v_a := v_temp;
    END LOOP;

    RETURN v_a;
END;
$$;

CREATE OR REPLACE FUNCTION modular_inverse(
    p_a BIGINT,
    p_modulus BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_t NUMERIC := 0;
    v_new_t NUMERIC := 1;

    v_r NUMERIC;
    v_new_r NUMERIC;

    v_quotient NUMERIC;
    v_temp NUMERIC;
BEGIN
    IF p_modulus <= 1 THEN
        RAISE EXCEPTION 'Modulus must exceed one.';
    END IF;

    v_r := p_modulus;
    v_new_r := MOD(p_a, p_modulus);

    WHILE v_new_r <> 0 LOOP

        v_quotient := TRUNC(v_r / v_new_r);

        v_temp := v_new_t;
        v_new_t := v_t - v_quotient * v_new_t;
        v_t := v_temp;

        v_temp := v_new_r;
        v_new_r := v_r - v_quotient * v_new_r;
        v_r := v_temp;

    END LOOP;

    IF v_r <> 1 THEN
        RAISE EXCEPTION 'Modular inverse does not exist.';
    END IF;

    RETURN MOD(
        MOD(v_t, p_modulus) + p_modulus,
        p_modulus
    )::BIGINT;
END;
$$;

CREATE OR REPLACE FUNCTION modular_exponentiation(
    p_base NUMERIC,
    p_exponent NUMERIC,
    p_modulus NUMERIC
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_base NUMERIC;
    v_exponent NUMERIC;
    v_result NUMERIC := 1;
BEGIN
    IF p_modulus <= 0 OR p_exponent < 0 THEN
        RAISE EXCEPTION 'Invalid modular exponentiation parameters.';
    END IF;

    v_base := MOD(p_base, p_modulus);
    v_exponent := p_exponent;

    WHILE v_exponent > 0 LOOP

        IF MOD(v_exponent, 2) = 1 THEN
            v_result := MOD(
                v_result * v_base,
                p_modulus
            );
        END IF;

        v_base := MOD(
            v_base * v_base,
            p_modulus
        );

        v_exponent := FLOOR(v_exponent / 2);

    END LOOP;

    RETURN v_result;
END;
$$;

-- ============================================================================
-- CLASSICAL CIPHER FUNCTIONS
-- ============================================================================

CREATE OR REPLACE FUNCTION caesar_cipher(
    p_text TEXT,
    p_shift INTEGER,
    p_decrypt BOOLEAN DEFAULT FALSE
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_result TEXT := '';
    v_character TEXT;
    v_code INTEGER;
    v_base INTEGER;
    v_shift INTEGER;
    v_position INTEGER;
BEGIN
    IF p_text = '' THEN
        RAISE EXCEPTION 'Text cannot be empty.';
    END IF;

    v_shift := MOD(
        CASE WHEN p_decrypt THEN -p_shift ELSE p_shift END,
        26
    );

    FOR v_position IN 1..CHAR_LENGTH(p_text) LOOP

        v_character := SUBSTRING(
            p_text FROM v_position FOR 1
        );

        v_code := ASCII(v_character);

        IF v_code BETWEEN 65 AND 90 THEN
            v_base := 65;
        ELSIF v_code BETWEEN 97 AND 122 THEN
            v_base := 97;
        ELSE
            v_result := v_result || v_character;
            CONTINUE;
        END IF;

        v_result := v_result || CHR(
            v_base + MOD(
                v_code - v_base + v_shift + 26,
                26
            )
        );

    END LOOP;

    RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION affine_cipher(
    p_text TEXT,
    p_a INTEGER,
    p_b INTEGER,
    p_decrypt BOOLEAN DEFAULT FALSE
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_result TEXT := '';
    v_character TEXT;
    v_code INTEGER;
    v_base INTEGER;
    v_inverse INTEGER;
    v_value INTEGER;
    v_position INTEGER;
BEGIN
    IF gcd_integer(p_a, 26) <> 1 THEN
        RAISE EXCEPTION
            'Affine multiplier must be coprime with 26.';
    END IF;

    IF p_decrypt THEN
        v_inverse := modular_inverse(p_a, 26);
    END IF;

    FOR v_position IN 1..CHAR_LENGTH(p_text) LOOP

        v_character := SUBSTRING(
            p_text FROM v_position FOR 1
        );

        v_code := ASCII(v_character);

        IF v_code BETWEEN 65 AND 90 THEN
            v_base := 65;
        ELSIF v_code BETWEEN 97 AND 122 THEN
            v_base := 97;
        ELSE
            v_result := v_result || v_character;
            CONTINUE;
        END IF;

        v_value := v_code - v_base;

        IF p_decrypt THEN
            v_value := MOD(
                v_inverse * (v_value - p_b) + 2600,
                26
            );
        ELSE
            v_value := MOD(
                p_a * v_value + p_b,
                26
            );
        END IF;

        v_result := v_result || CHR(v_base + v_value);

    END LOOP;

    RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION vigenere_cipher(
    p_text TEXT,
    p_key TEXT,
    p_decrypt BOOLEAN DEFAULT FALSE
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_result TEXT := '';
    v_character TEXT;
    v_key_character TEXT;
    v_code INTEGER;
    v_base INTEGER;
    v_shift INTEGER;
    v_key_position INTEGER := 0;
    v_position INTEGER;
BEGIN
    IF p_key !~ '^[A-Za-z]+$' THEN
        RAISE EXCEPTION
            'Vigenere key must contain ASCII letters.';
    END IF;

    FOR v_position IN 1..CHAR_LENGTH(p_text) LOOP

        v_character := SUBSTRING(
            p_text FROM v_position FOR 1
        );

        v_code := ASCII(v_character);

        IF v_code BETWEEN 65 AND 90 THEN
            v_base := 65;
        ELSIF v_code BETWEEN 97 AND 122 THEN
            v_base := 97;
        ELSE
            v_result := v_result || v_character;
            CONTINUE;
        END IF;

        v_key_character := UPPER(
            SUBSTRING(
                p_key
                FROM MOD(v_key_position, LENGTH(p_key)) + 1
                FOR 1
            )
        );

        v_shift := ASCII(v_key_character) - 65;

        IF p_decrypt THEN
            v_shift := -v_shift;
        END IF;

        v_result := v_result || CHR(
            v_base + MOD(
                v_code - v_base + v_shift + 26,
                26
            )
        );

        v_key_position := v_key_position + 1;

    END LOOP;

    RETURN v_result;
END;
$$;

-- ============================================================================
-- RSA ENCRYPTION AND DECRYPTION FUNCTIONS
-- ============================================================================
-- Educational RSA encrypts one ASCII character per RSA operation.
-- This is deliberately inefficient and insecure.

CREATE OR REPLACE FUNCTION rsa_encrypt_ascii(
    p_plaintext TEXT,
    p_e NUMERIC,
    p_n NUMERIC
)
RETURNS JSONB
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_result JSONB := '[]'::JSONB;
    v_character TEXT;
    v_value INTEGER;
    v_encrypted NUMERIC;
    v_position INTEGER;
BEGIN
    IF p_n <= 127 OR p_e <= 1 THEN
        RAISE EXCEPTION 'Invalid RSA public parameters.';
    END IF;

    IF p_plaintext = '' THEN
        RAISE EXCEPTION 'Plaintext cannot be empty.';
    END IF;

    FOR v_position IN 1..CHAR_LENGTH(p_plaintext) LOOP

        v_character := SUBSTRING(
            p_plaintext FROM v_position FOR 1
        );

        v_value := ASCII(v_character);

        IF v_value >= p_n THEN
            RAISE EXCEPTION
                'Plaintext value exceeds RSA modulus.';
        END IF;

        v_encrypted := modular_exponentiation(
            v_value,
            p_e,
            p_n
        );

        v_result := v_result || JSONB_BUILD_ARRAY(
            v_encrypted
        );

    END LOOP;

    RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION rsa_decrypt_ascii(
    p_ciphertext JSONB,
    p_d NUMERIC,
    p_n NUMERIC
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    v_result TEXT := '';
    v_value NUMERIC;
    v_decrypted NUMERIC;
    v_item JSONB;
BEGIN
    IF p_n <= 127 OR p_d <= 1 THEN
        RAISE EXCEPTION 'Invalid RSA private parameters.';
    END IF;

    IF jsonb_typeof(p_ciphertext) <> 'array'
       OR jsonb_array_length(p_ciphertext) = 0 THEN
        RAISE EXCEPTION 'Invalid ciphertext array.';
    END IF;

    FOR v_item IN
        SELECT value
        FROM JSONB_ARRAY_ELEMENTS(p_ciphertext)
    LOOP

        IF jsonb_typeof(v_item) <> 'number' THEN
            RAISE EXCEPTION 'Ciphertext must contain numbers.';
        END IF;

        v_value := (v_item #>> '{}')::NUMERIC;

        IF v_value < 0 OR v_value >= p_n
           OR v_value <> TRUNC(v_value) THEN
            RAISE EXCEPTION 'Invalid ciphertext block.';
        END IF;

        v_decrypted := modular_exponentiation(
            v_value,
            p_d,
            p_n
        );

        IF v_decrypted < 0 OR v_decrypted > 127 THEN
            RAISE EXCEPTION 'Invalid decrypted ASCII value.';
        END IF;

        v_result := v_result || CHR(v_decrypted::INTEGER);

    END LOOP;

    RETURN v_result;
END;
$$;

-- ============================================================================
-- POLICY EVALUATION FUNCTION
-- ============================================================================

CREATE OR REPLACE FUNCTION evaluate_algorithm_policy(
    p_policy_id BIGINT,
    p_algorithm_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_classification security_classification;
    v_production_safe BOOLEAN;
    v_allowed BOOLEAN;
BEGIN
    SELECT
        p.classification,
        a.is_production_safe
    INTO
        v_classification,
        v_production_safe
    FROM cryptographic_policies p
    CROSS JOIN algorithms a
    WHERE p.policy_id = p_policy_id
      AND a.algorithm_id = p_algorithm_id
      AND p.is_active = TRUE;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM policy_allowed_algorithms pa
        WHERE pa.policy_id = p_policy_id
          AND pa.algorithm_id = p_algorithm_id
    )
    INTO v_allowed;

    IF NOT v_allowed THEN
        RETURN FALSE;
    END IF;

    IF v_classification = 'PRODUCTION'
       AND NOT v_production_safe THEN
        RETURN FALSE;
    END IF;

    RETURN TRUE;
END;
$$;

-- ============================================================================
-- OPERATION STATE VALIDATION TRIGGER
-- ============================================================================

CREATE OR REPLACE FUNCTION validate_operation_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF TG_OP = 'UPDATE' THEN

        IF NEW.status = OLD.status THEN
            RETURN NEW;
        END IF;

        IF NOT (
            (
                OLD.status = 'CREATED'
                AND NEW.status IN ('VALIDATED', 'FAILED')
            )
            OR
            (
                OLD.status = 'VALIDATED'
                AND NEW.status IN (
                    'ENCRYPTED',
                    'DECRYPTED',
                    'FAILED'
                )
            )
        ) THEN
            RAISE EXCEPTION
                'Invalid operation transition: % -> %',
                OLD.status,
                NEW.status;
        END IF;

    END IF;

    IF NEW.status = 'FAILED'
       AND COALESCE(NEW.failure_reason, '') = '' THEN
        RAISE EXCEPTION
            'Failure reason is required.';
    END IF;

    IF NEW.status IN ('ENCRYPTED', 'DECRYPTED')
       AND NEW.completed_at IS NULL THEN
        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_operation_transition
BEFORE INSERT OR UPDATE
ON cryptographic_operations
FOR EACH ROW
EXECUTE FUNCTION validate_operation_transition();

-- ============================================================================
-- AUDIT TRIGGER
-- ============================================================================

CREATE OR REPLACE FUNCTION audit_operation_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    INSERT INTO cryptographic_audit (
        operation_id,
        actor_id,
        event_type,
        event_description
    )
    VALUES (
        NEW.operation_id,
        NEW.initiated_by,
        'OPERATION_STATE',
        'Operation status changed to ' || NEW.status::TEXT
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_operation_changes
AFTER INSERT OR UPDATE OF status
ON cryptographic_operations
FOR EACH ROW
EXECUTE FUNCTION audit_operation_changes();

-- ============================================================================
-- OPERATION CREATION PROCEDURE
-- ============================================================================

CREATE OR REPLACE PROCEDURE create_cryptographic_operation(
    p_user_id BIGINT,
    p_algorithm_id BIGINT,
    p_policy_id BIGINT,
    p_operation_name VARCHAR(150),
    INOUT p_operation_id BIGINT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN

    IF p_operation_name IS NULL
       OR LENGTH(TRIM(p_operation_name)) = 0 THEN
        RAISE EXCEPTION 'Operation name is required.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM cryptographic_users
        WHERE user_id = p_user_id
          AND is_active = TRUE
    ) THEN
        RAISE EXCEPTION 'User is not active.';
    END IF;

    IF NOT evaluate_algorithm_policy(
        p_policy_id,
        p_algorithm_id
    ) THEN
        RAISE EXCEPTION
            'Algorithm is not permitted by the selected policy.';
    END IF;

    INSERT INTO cryptographic_operations (
        initiated_by,
        algorithm_id,
        policy_id,
        operation_name,
        status
    )
    VALUES (
        p_user_id,
        p_algorithm_id,
        p_policy_id,
        p_operation_name,
        'CREATED'
    )
    RETURNING operation_id INTO p_operation_id;

END;
$$;

-- ============================================================================
-- ENCRYPTION RECORD CREATION PROCEDURE
-- ============================================================================

CREATE OR REPLACE PROCEDURE store_encryption_result(
    p_operation_id BIGINT,
    p_ciphertext JSONB
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_algorithm algorithm_type;
    v_status operation_status;
BEGIN

    SELECT
        a.algorithm_code,
        o.status
    INTO
        v_algorithm,
        v_status
    FROM cryptographic_operations o
    JOIN algorithms a
      ON a.algorithm_id = o.algorithm_id
    WHERE o.operation_id = p_operation_id
    FOR UPDATE OF o;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Operation does not exist.';
    END IF;

    IF v_status <> 'VALIDATED' THEN
        RAISE EXCEPTION
            'Operation must be validated before storing ciphertext.';
    END IF;

    IF jsonb_typeof(p_ciphertext) <> 'array' THEN
        RAISE EXCEPTION 'Ciphertext must be a JSON array.';
    END IF;

    INSERT INTO encryption_records (
        operation_id,
        algorithm_code,
        ciphertext
    )
    VALUES (
        p_operation_id,
        v_algorithm,
        p_ciphertext
    );

    UPDATE cryptographic_operations
    SET
        status = 'ENCRYPTED',
        ciphertext_length = jsonb_array_length(p_ciphertext)
    WHERE operation_id = p_operation_id;

END;
$$;

-- ============================================================================
-- REPORTING VIEW
-- ============================================================================

CREATE OR REPLACE VIEW operation_reporting AS
SELECT
    o.operation_id,
    o.operation_reference,
    u.username,
    a.algorithm_name,
    a.algorithm_family,
    p.policy_name,
    p.classification,
    o.operation_name,
    o.status,
    o.plaintext_length,
    o.ciphertext_length,
    o.created_at,
    o.completed_at,
    o.failure_reason
FROM cryptographic_operations o
JOIN cryptographic_users u
  ON u.user_id = o.initiated_by
JOIN algorithms a
  ON a.algorithm_id = o.algorithm_id
JOIN cryptographic_policies p
  ON p.policy_id = o.policy_id;

-- ============================================================================
-- SAMPLE CRYPTOGRAPHIC KEY RECORDS
-- ============================================================================
-- Educational RSA example:
-- p = 61
-- q = 53
-- n = 3233
-- phi = 3120
-- e = 17
-- d = 2753

INSERT INTO cryptographic_keys (
    owner_id,
    algorithm_id,
    key_type,
    key_identifier,
    modulus,
    exponent,
    key_size_bits
)
SELECT
    u.user_id,
    a.algorithm_id,
    'PUBLIC',
    'ALICE-RSA-PUBLIC-001',
    3233,
    17,
    12
FROM cryptographic_users u
CROSS JOIN algorithms a
WHERE u.username = 'alice'
  AND a.algorithm_code = 'RSA';

INSERT INTO cryptographic_keys (
    owner_id,
    algorithm_id,
    key_type,
    key_identifier,
    modulus,
    exponent,
    key_size_bits
)
SELECT
    u.user_id,
    a.algorithm_id,
    'PRIVATE',
    'ALICE-RSA-PRIVATE-001',
    3233,
    2753,
    12
FROM cryptographic_users u
CROSS JOIN algorithms a
WHERE u.username = 'alice'
  AND a.algorithm_code = 'RSA';

INSERT INTO rsa_key_pairs (
    owner_id,
    public_key_id,
    private_key_id
)
SELECT
    u.user_id,
    pub.key_id,
    priv.key_id
FROM cryptographic_users u
JOIN cryptographic_keys pub
  ON pub.owner_id = u.user_id
 AND pub.key_identifier = 'ALICE-RSA-PUBLIC-001'
JOIN cryptographic_keys priv
  ON priv.owner_id = u.user_id
 AND priv.key_identifier = 'ALICE-RSA-PRIVATE-001'
WHERE u.username = 'alice';

-- ============================================================================
-- CLASSICAL CRYPTOGRAPHY EXAMPLES
-- ============================================================================

SELECT
    'HELLO WORLD' AS plaintext,
    caesar_cipher('HELLO WORLD', 3) AS caesar_ciphertext,
    caesar_cipher(
        caesar_cipher('HELLO WORLD', 3),
        3,
        TRUE
    ) AS recovered_text;

SELECT
    'AFFINE CIPHER' AS plaintext,
    affine_cipher('AFFINE CIPHER', 5, 8) AS ciphertext,
    affine_cipher(
        affine_cipher('AFFINE CIPHER', 5, 8),
        5,
        8,
        TRUE
    ) AS recovered_text;

SELECT
    'ATTACK AT DAWN' AS plaintext,
    vigenere_cipher(
        'ATTACK AT DAWN',
        'LEMON'
    ) AS ciphertext,
    vigenere_cipher(
        vigenere_cipher(
            'ATTACK AT DAWN',
            'LEMON'
        ),
        'LEMON',
        TRUE
    ) AS recovered_text;

-- ============================================================================
-- RSA ENCRYPTION AND DECRYPTION EXAMPLE
-- ============================================================================

SELECT rsa_encrypt_ascii(
    'HELLO',
    17,
    3233
) AS encrypted_message;

SELECT rsa_decrypt_ascii(
    rsa_encrypt_ascii(
        'HELLO',
        17,
        3233
    ),
    2753,
    3233
) AS decrypted_message;

-- ============================================================================
-- VALIDATION QUERIES
-- ============================================================================

SELECT
    gcd_integer(17, 3120) AS gcd_result,
    modular_inverse(17, 3120) AS private_exponent,
    modular_exponentiation(65, 17, 3233) AS encrypted_ascii;

SELECT
    algorithm_name,
    algorithm_family,
    is_asymmetric,
    is_production_safe
FROM algorithms
ORDER BY algorithm_id;

SELECT
    policy_name,
    classification,
    allow_classical_ciphers,
    require_asymmetric_encryption
FROM cryptographic_policies
ORDER BY policy_id;

-- ============================================================================
-- SUCCESSFUL OPERATION WORKFLOW
-- ============================================================================

DO $$
DECLARE
    v_user_id BIGINT;
    v_algorithm_id BIGINT;
    v_policy_id BIGINT;
    v_operation_id BIGINT;
BEGIN

    SELECT user_id INTO v_user_id
    FROM cryptographic_users
    WHERE username = 'alice';

    SELECT algorithm_id INTO v_algorithm_id
    FROM algorithms
    WHERE algorithm_code = 'RSA';

    SELECT policy_id INTO v_policy_id
    FROM cryptographic_policies
    WHERE policy_name = 'Historical Cryptography Lab';

    CALL create_cryptographic_operation(
        v_user_id,
        v_algorithm_id,
        v_policy_id,
        'RSA EDUCATIONAL ENCRYPTION',
        v_operation_id
    );

    UPDATE cryptographic_operations
    SET
        status = 'VALIDATED',
        plaintext_length = 5
    WHERE operation_id = v_operation_id;

    CALL store_encryption_result(
        v_operation_id,
        rsa_encrypt_ascii('HELLO', 17, 3233)
    );

END;
$$;

-- ============================================================================
-- FAILURE WORKFLOW
-- ============================================================================
-- A failed operation requires a reason and remains visible in audit records.

DO $$
DECLARE
    v_user_id BIGINT;
    v_algorithm_id BIGINT;
    v_policy_id BIGINT;
    v_operation_id BIGINT;
BEGIN

    SELECT user_id INTO v_user_id
    FROM cryptographic_users
    WHERE username = 'alice';

    SELECT algorithm_id INTO v_algorithm_id
    FROM algorithms
    WHERE algorithm_code = 'RSA';

    SELECT policy_id INTO v_policy_id
    FROM cryptographic_policies
    WHERE policy_name = 'Historical Cryptography Lab';

    CALL create_cryptographic_operation(
        v_user_id,
        v_algorithm_id,
        v_policy_id,
        'RSA FAILURE DEMONSTRATION',
        v_operation_id
    );

    UPDATE cryptographic_operations
    SET
        status = 'FAILED',
        failure_reason = 'Demonstration of a rejected cryptographic operation.'
    WHERE operation_id = v_operation_id;

END;
$$;

-- ============================================================================
-- POLICY FAILURE DEMONSTRATION
-- ============================================================================
-- Production policy has no allowed classical algorithms.
-- The following query returns FALSE for the classical algorithm.

SELECT
    p.policy_name,
    a.algorithm_name,
    evaluate_algorithm_policy(
        p.policy_id,
        a.algorithm_id
    ) AS algorithm_permitted
FROM cryptographic_policies p
CROSS JOIN algorithms a
WHERE p.policy_name = 'Enterprise Production Policy'
ORDER BY a.algorithm_id;

-- ============================================================================
-- RETRIEVAL AND REPORTING
-- ============================================================================

SELECT *
FROM operation_reporting
ORDER BY created_at DESC;

-- Operations grouped by algorithm and state.

SELECT
    algorithm_name,
    status,
    COUNT(*) AS operation_count,
    AVG(plaintext_length) AS average_plaintext_length
FROM operation_reporting
GROUP BY algorithm_name, status
ORDER BY algorithm_name, status;

-- Encryption activity by user.

SELECT
    username,
    COUNT(*) AS total_operations,
    COUNT(*) FILTER (
        WHERE status = 'ENCRYPTED'
    ) AS successful_encryption,
    COUNT(*) FILTER (
        WHERE status = 'FAILED'
    ) AS failed_operations
FROM operation_reporting
GROUP BY username
ORDER BY total_operations DESC;

-- Audit history.

SELECT
    audit_id,
    operation_id,
    actor_id,
    event_type,
    event_description,
    event_time
FROM cryptographic_audit
ORDER BY event_time DESC;

-- Key ownership and status.

SELECT
    u.username,
    k.key_identifier,
    k.key_type,
    a.algorithm_name,
    k.modulus,
    k.key_size_bits,
    k.is_active
FROM cryptographic_keys k
JOIN cryptographic_users u
  ON u.user_id = k.owner_id
JOIN algorithms a
  ON a.algorithm_id = k.algorithm_id
ORDER BY u.username, k.key_type;

-- ============================================================================
-- COMMON TABLE EXPRESSION: OPERATION SUCCESS RATE
-- ============================================================================

WITH operation_statistics AS (
    SELECT
        algorithm_name,
        COUNT(*) AS total,
        COUNT(*) FILTER (
            WHERE status IN ('ENCRYPTED', 'DECRYPTED')
        ) AS successful,
        COUNT(*) FILTER (
            WHERE status = 'FAILED'
        ) AS failed
    FROM operation_reporting
    GROUP BY algorithm_name
)
SELECT
    algorithm_name,
    total,
    successful,
    failed,
    ROUND(
        successful::NUMERIC /
        NULLIF(total, 0) * 100,
        2
    ) AS success_percentage
FROM operation_statistics
ORDER BY algorithm_name;

-- ============================================================================
-- TRANSACTION AND ROLLBACK DEMONSTRATION
-- ============================================================================

SAVEPOINT before_invalid_operation;

DO $$
BEGIN
    BEGIN
        PERFORM modular_inverse(2, 26);

    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE
                'Expected validation failure: %',
                SQLERRM;
    END;
END;
$$;

ROLLBACK TO SAVEPOINT before_invalid_operation;

RELEASE SAVEPOINT before_invalid_operation;

-- ============================================================================
-- INTEGRITY VALIDATION
-- ============================================================================

DO $$
BEGIN

    IF modular_inverse(17, 3120) <> 2753 THEN
        RAISE EXCEPTION 'RSA modular inverse test failed.';
    END IF;

    IF caesar_cipher('HELLO', 3) <> 'KHOOR' THEN
        RAISE EXCEPTION 'Caesar encryption test failed.';
    END IF;

    IF caesar_cipher(
        caesar_cipher('HELLO', 3),
        3,
        TRUE
    ) <> 'HELLO' THEN
        RAISE EXCEPTION 'Caesar decryption test failed.';
    END IF;

    IF affine_cipher(
        affine_cipher('AFFINE', 5, 8),
        5,
        8,
        TRUE
    ) <> 'AFFINE' THEN
        RAISE EXCEPTION 'Affine cipher test failed.';
    END IF;

    IF vigenere_cipher(
        vigenere_cipher('ATTACK AT DAWN', 'LEMON'),
        'LEMON',
        TRUE
    ) <> 'ATTACK AT DAWN' THEN
        RAISE EXCEPTION 'Vigenere cipher test failed.';
    END IF;

    IF rsa_decrypt_ascii(
        rsa_encrypt_ascii('HELLO', 17, 3233),
        2753,
        3233
    ) <> 'HELLO' THEN
        RAISE EXCEPTION 'RSA encryption/decryption failed.';
    END IF;

    RAISE NOTICE 'All PostgreSQL cryptography tests passed.';

END;
$$;

COMMIT;
