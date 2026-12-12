/*
 * BB84 Quantum Key Distribution Simulator
 * PostgreSQL 14+
 *
 * IMPORTANT:
 * PostgreSQL random() is not cryptographically secure.
 * This implementation is for database-based educational simulation only.
 */

CREATE SCHEMA IF NOT EXISTS bb84_demo;

CREATE OR REPLACE FUNCTION bb84_demo.simulate_bb84(
    p_rounds INTEGER DEFAULT 1000,
    p_eve_probability NUMERIC DEFAULT 0,
    p_sample_rate NUMERIC DEFAULT 0.20
)
RETURNS TABLE (
    transmitted_bits INTEGER,
    intercepted_bits INTEGER,
    sifted_bits INTEGER,
    tested_bits INTEGER,
    detected_errors INTEGER,
    qber NUMERIC,
    security_status TEXT,
    alice_final_key TEXT,
    bob_final_key TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_alice_bits INTEGER[];
    v_bob_bits INTEGER[];

    v_alice_bases TEXT[];
    v_bob_bases TEXT[];

    v_eve_basis TEXT;
    v_eve_bit INTEGER;

    v_sifted_positions INTEGER[];
    v_sample_positions INTEGER[];

    v_position INTEGER;
    v_bit INTEGER;
    v_basis TEXT;

    v_intercepted INTEGER := 0;
    v_sifted INTEGER := 0;
    v_sample_size INTEGER;
    v_errors INTEGER := 0;

    v_qber NUMERIC := 0;

    v_alice_key TEXT := '';
    v_bob_key TEXT := '';

    v_temp INTEGER;
    v_random_index INTEGER;
    v_index INTEGER;

BEGIN
    -- Input validation.

    IF p_rounds IS NULL OR
       p_rounds < 1 OR
       p_rounds > 1000000 THEN

        RAISE EXCEPTION
            'Rounds must be between 1 and 1000000.';
    END IF;

    IF p_eve_probability IS NULL OR
       p_eve_probability < 0 OR
       p_eve_probability > 1 THEN

        RAISE EXCEPTION
            'Eve probability must be between 0 and 1.';
    END IF;

    IF p_sample_rate IS NULL OR
       p_sample_rate <= 0 OR
       p_sample_rate >= 1 THEN

        RAISE EXCEPTION
            'Sample rate must be between 0 and 1.';
    END IF;

    -- Generate Alice's bits and bases.

    v_alice_bits := ARRAY[]::INTEGER[];
    v_bob_bits := ARRAY[]::INTEGER[];

    v_alice_bases := ARRAY[]::TEXT[];
    v_bob_bases := ARRAY[]::TEXT[];

    FOR v_index IN 1..p_rounds LOOP

        v_alice_bits := array_append(
            v_alice_bits,
            floor(random() * 2)::INTEGER
        );

        v_alice_bases := array_append(
            v_alice_bases,
            CASE WHEN random() < 0.5 THEN 'Z' ELSE 'X' END
        );

        v_bob_bases := array_append(
            v_bob_bases,
            CASE WHEN random() < 0.5 THEN 'Z' ELSE 'X' END
        );

    END LOOP;

    -- Quantum transmission and optional intercept-resend attack.

    FOR v_index IN 1..p_rounds LOOP

        v_bit := v_alice_bits[v_index];
        v_basis := v_alice_bases[v_index];

        IF random() < p_eve_probability THEN

            v_intercepted := v_intercepted + 1;

            v_eve_basis :=
                CASE WHEN random() < 0.5 THEN 'Z' ELSE 'X' END;

            IF v_basis = v_eve_basis THEN
                v_eve_bit := v_bit;
            ELSE
                v_eve_bit := floor(random() * 2)::INTEGER;
            END IF;

            v_bit := v_eve_bit;
            v_basis := v_eve_basis;

        END IF;

        -- Bob measures the received state.

        IF v_basis = v_bob_bases[v_index] THEN
            v_temp := v_bit;
        ELSE
            v_temp := floor(random() * 2)::INTEGER;
        END IF;

        v_bob_bits := array_append(v_bob_bits, v_temp);

    END LOOP;

    -- Sifting: retain matching measurement bases.

    v_sifted_positions := ARRAY[]::INTEGER[];

    FOR v_index IN 1..p_rounds LOOP

        IF v_alice_bases[v_index] = v_bob_bases[v_index] THEN

            v_sifted_positions := array_append(
                v_sifted_positions,
                v_index
            );

        END IF;

    END LOOP;

    v_sifted := cardinality(v_sifted_positions);

    IF v_sifted < 2 THEN
        RAISE EXCEPTION
            'Insufficient sifted bits. Increase transmission rounds.';
    END IF;

    -- Randomize the sifted positions using Fisher-Yates shuffle.

    FOR v_index IN REVERSE v_sifted..2 LOOP

        v_random_index := floor(random() * v_index)::INTEGER + 1;

        v_temp := v_sifted_positions[v_index];

        v_sifted_positions[v_index] :=
            v_sifted_positions[v_random_index];

        v_sifted_positions[v_random_index] := v_temp;

    END LOOP;

    -- Select public error-estimation sample.

    v_sample_size := GREATEST(
        1,
        floor(v_sifted * p_sample_rate)::INTEGER
    );

    v_sample_size := LEAST(v_sample_size, v_sifted - 1);

    v_sample_positions := ARRAY[]::INTEGER[];

    FOR v_index IN 1..v_sample_size LOOP

        v_position := v_sifted_positions[v_index];

        v_sample_positions := array_append(
            v_sample_positions,
            v_position
        );

        IF v_alice_bits[v_position] <> v_bob_bits[v_position] THEN
            v_errors := v_errors + 1;
        END IF;

    END LOOP;

    -- Calculate quantum bit error rate.

    v_qber := v_errors::NUMERIC / v_sample_size;

    -- Construct remaining keys after excluding sample bits.

    FOR v_index IN 1..v_sifted LOOP

        IF v_index > v_sample_size THEN

            v_position := v_sifted_positions[v_index];

            v_alice_key := v_alice_key ||
                v_alice_bits[v_position]::TEXT;

            v_bob_key := v_bob_key ||
                v_bob_bits[v_position]::TEXT;

        END IF;

    END LOOP;

    -- Return simulation results.

    RETURN QUERY
    SELECT
        p_rounds,
        v_intercepted,
        v_sifted,
        v_sample_size,
        v_errors,
        v_qber,
        CASE
            WHEN v_qber < 0.11
                THEN 'PASS (threshold check only)'
            ELSE 'FAIL (abort recommended)'
        END,
        v_alice_key,
        v_bob_key;

END;
$$;

-- Example 1: Normal BB84 communication without Eve.

SELECT *
FROM bb84_demo.simulate_bb84(
    10000,
    0.0,
    0.20
);

-- Example 2: Partial interception by Eve.

SELECT *
FROM bb84_demo.simulate_bb84(
    10000,
    0.50,
    0.20
);

-- Example 3: Full intercept-resend attack.

SELECT *
FROM bb84_demo.simulate_bb84(
    10000,
    1.0,
    0.20
);

-- Example 4: Input validation test.
-- Uncomment to test invalid input.

-- SELECT * FROM bb84_demo.simulate_bb84(0, 0.0, 0.20);

-- Remove the demonstration function and schema if required.
-- DROP SCHEMA bb84_demo CASCADE;
