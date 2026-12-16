/*
 * Lattice-Based Cryptography
 * Educational Learning With Errors (LWE) implementation.
 *
 * Requirements:
 * PostgreSQL 13+
 * pgcrypto extension
 *
 * WARNING:
 * This is a mathematical demonstration, not production cryptography.
 * Use standardized ML-KEM (FIPS 203) in production.
 */

CREATE EXTENSION IF NOT EXISTS pgcrypto;

DROP SCHEMA IF EXISTS lattice_crypto CASCADE;

CREATE SCHEMA lattice_crypto;

SET search_path TO lattice_crypto, public;

-- Cryptographic demonstration parameters.

CREATE TABLE parameters (
    parameter_id INTEGER PRIMARY KEY,
    modulus INTEGER NOT NULL CHECK (modulus > 2),
    dimension_n INTEGER NOT NULL CHECK (dimension_n > 0),
    dimension_m INTEGER NOT NULL CHECK (dimension_m > 0)
);

INSERT INTO parameters
VALUES (1, 257, 8, 16);

-- Generate an integer using PostgreSQL cryptographic randomness.
-- The modulo operation introduces a small sampling bias.

CREATE OR REPLACE FUNCTION random_integer(
    minimum_value INTEGER,
    maximum_value INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
    random_value BIGINT;
    range_size BIGINT;
BEGIN
    IF minimum_value > maximum_value THEN
        RAISE EXCEPTION 'Invalid random integer range';
    END IF;

    range_size :=
        maximum_value::BIGINT - minimum_value::BIGINT + 1;

    random_value :=
        (
            get_byte(gen_random_bytes(4), 0)::BIGINT * 16777216
            + get_byte(gen_random_bytes(4), 1)::BIGINT * 65536
            + get_byte(gen_random_bytes(4), 2)::BIGINT * 256
            + get_byte(gen_random_bytes(4), 3)::BIGINT
        ) % range_size;

    RETURN minimum_value + random_value::INTEGER;
END;
$$;

-- Normalize a number into Z_q.

CREATE OR REPLACE FUNCTION modular_reduce(
    value BIGINT,
    modulus INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF modulus <= 0 THEN
        RAISE EXCEPTION 'Modulus must be positive';
    END IF;

    RETURN ((value % modulus) + modulus) % modulus;
END;
$$;

-- Generate an LWE key pair.
-- The returned JSON object contains both keys for demonstration.

CREATE OR REPLACE FUNCTION generate_keys()
RETURNS JSONB
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
    q INTEGER := 257;
    n INTEGER := 8;
    m INTEGER := 16;

    a INTEGER[][];
    b INTEGER[];
    secret INTEGER[];
    errors INTEGER[];

    row_index INTEGER;
    column_index INTEGER;
    total BIGINT;

    public_key JSONB;
BEGIN
    a := array_fill(0, ARRAY[m, n]);
    b := array_fill(0, ARRAY[m]);
    secret := array_fill(0, ARRAY[n]);
    errors := array_fill(0, ARRAY[m]);

    FOR column_index IN 1..n LOOP
        secret[column_index] := random_integer(0, 1);
    END LOOP;

    FOR row_index IN 1..m LOOP
        errors[row_index] := random_integer(-1, 1);

        FOR column_index IN 1..n LOOP
            a[row_index][column_index] := random_integer(0, q - 1);
        END LOOP;
    END LOOP;

    FOR row_index IN 1..m LOOP
        total := errors[row_index];

        FOR column_index IN 1..n LOOP
            total := total
                + a[row_index][column_index]
                * secret[column_index];
        END LOOP;

        b[row_index] := modular_reduce(total, q);
    END LOOP;

    public_key := jsonb_build_object(
        'a', to_jsonb(a),
        'b', to_jsonb(b)
    );

    RETURN jsonb_build_object(
        'public_key', public_key,
        'private_key', to_jsonb(secret),
        'modulus', q,
        'n', n,
        'm', m
    );
END;
$$;

-- Encrypt a binary message using the public key.

CREATE OR REPLACE FUNCTION encrypt_message(
    public_key JSONB,
    message INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
    q INTEGER := 257;
    n INTEGER := 8;
    m INTEGER := 16;

    a INTEGER[][];
    b INTEGER[];
    r INTEGER[];

    u INTEGER[];
    v BIGINT := 0;

    i INTEGER;
    j INTEGER;
    total BIGINT;
BEGIN
    IF message NOT IN (0, 1) OR message IS NULL THEN
        RAISE EXCEPTION 'Message must be 0 or 1';
    END IF;

    IF public_key IS NULL
       OR jsonb_typeof(public_key) <> 'object'
       OR jsonb_typeof(public_key -> 'a') <> 'array'
       OR jsonb_typeof(public_key -> 'b') <> 'array' THEN
        RAISE EXCEPTION 'Invalid public key';
    END IF;

    BEGIN
        SELECT array_agg(
            ARRAY(
                SELECT jsonb_array_elements_text(row_data)::INTEGER
            )
            ORDER BY row_number
        )
        INTO a
        FROM jsonb_array_elements(public_key -> 'a')
             WITH ORDINALITY AS rows(row_data, row_number);

        SELECT array_agg(value::INTEGER ORDER BY ordinal)
        INTO b
        FROM jsonb_array_elements_text(public_key -> 'b')
             WITH ORDINALITY AS values_table(value, ordinal);

    EXCEPTION WHEN OTHERS THEN
        RAISE EXCEPTION 'Malformed public key';
    END;

    IF array_length(a, 1) <> m
       OR array_length(b, 1) <> m THEN
        RAISE EXCEPTION 'Invalid public key dimensions';
    END IF;

    FOR i IN 1..m LOOP
        IF array_length(a[i], 1) <> n
           OR b[i] < 0 OR b[i] >= q THEN
            RAISE EXCEPTION 'Invalid public key element';
        END IF;

        FOR j IN 1..n LOOP
            IF a[i][j] < 0 OR a[i][j] >= q THEN
                RAISE EXCEPTION 'Invalid matrix element';
            END IF;
        END LOOP;
    END LOOP;

    r := array_fill(0, ARRAY[m]);
    u := array_fill(0, ARRAY[n]);

    FOR i IN 1..m LOOP
        r[i] := random_integer(0, 1);
    END LOOP;

    FOR j IN 1..n LOOP
        total := 0;

        FOR i IN 1..m LOOP
            total := total + r[i] * a[i][j];
        END LOOP;

        u[j] := modular_reduce(total, q);
    END LOOP;

    FOR i IN 1..m LOOP
        v := v + r[i] * b[i];
    END LOOP;

    v := modular_reduce(v + message * (q / 2), q);

    RETURN jsonb_build_object(
        'u', to_jsonb(u),
        'v', v
    );
END;
$$;

-- Decrypt the ciphertext using the private key.

CREATE OR REPLACE FUNCTION decrypt_message(
    private_key JSONB,
    ciphertext JSONB
)
RETURNS INTEGER
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    q INTEGER := 257;
    n INTEGER := 8;

    secret INTEGER[];
    u INTEGER[];

    v INTEGER;
    product BIGINT := 0;
    phase INTEGER;

    distance_zero INTEGER;
    distance_one INTEGER;
    half INTEGER := 257 / 2;

    i INTEGER;
BEGIN
    IF private_key IS NULL
       OR ciphertext IS NULL
       OR jsonb_typeof(private_key) <> 'array'
       OR jsonb_typeof(ciphertext) <> 'object'
       OR jsonb_typeof(ciphertext -> 'u') <> 'array'
       OR jsonb_typeof(ciphertext -> 'v') <> 'number' THEN
        RAISE EXCEPTION 'Invalid decryption input';
    END IF;

    BEGIN
        SELECT array_agg(value::INTEGER ORDER BY ordinal)
        INTO secret
        FROM jsonb_array_elements_text(private_key)
             WITH ORDINALITY AS values_table(value, ordinal);

        SELECT array_agg(value::INTEGER ORDER BY ordinal)
        INTO u
        FROM jsonb_array_elements_text(ciphertext -> 'u')
             WITH ORDINALITY AS values_table(value, ordinal);

        v := (ciphertext ->> 'v')::INTEGER;

    EXCEPTION WHEN OTHERS THEN
        RAISE EXCEPTION 'Malformed ciphertext or private key';
    END;

    IF array_length(secret, 1) <> n
       OR array_length(u, 1) <> n THEN
        RAISE EXCEPTION 'Invalid vector dimensions';
    END IF;

    IF v < 0 OR v >= q THEN
        RAISE EXCEPTION 'Invalid ciphertext scalar';
    END IF;

    FOR i IN 1..n LOOP
        IF secret[i] < 0 OR secret[i] >= q
           OR u[i] < 0 OR u[i] >= q THEN
            RAISE EXCEPTION 'Invalid vector element';
        END IF;

        product := product + secret[i] * u[i];
    END LOOP;

    phase := modular_reduce(v - product, q);

    distance_zero := LEAST(phase, q - phase);

    distance_one := LEAST(
        ABS(phase - half),
        ABS(q - phase + half)
    );

    RETURN CASE
        WHEN distance_zero < distance_one THEN 0
        ELSE 1
    END;
END;
$$;

-- Execute an independent demonstration.

DO $$
DECLARE
    keys JSONB;
    public_key JSONB;
    private_key JSONB;

    ciphertext JSONB;

    original_message INTEGER := 1;
    recovered_message INTEGER;
BEGIN
    keys := generate_keys();

    public_key := keys -> 'public_key';
    private_key := keys -> 'private_key';

    ciphertext := encrypt_message(
        public_key,
        original_message
    );

    recovered_message := decrypt_message(
        private_key,
        ciphertext
    );

    RAISE NOTICE 'Original message: %', original_message;
    RAISE NOTICE 'Ciphertext: %', ciphertext;
    RAISE NOTICE 'Decrypted message: %', recovered_message;

    RAISE NOTICE 'Verification: %',
        CASE
            WHEN original_message = recovered_message
                THEN 'SUCCESS'
            ELSE 'FAILURE'
        END;
END;
$$;
