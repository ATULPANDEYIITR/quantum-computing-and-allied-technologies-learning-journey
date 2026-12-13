-- ================================================================
-- E91 ENTANGLEMENT-BASED QUANTUM KEY DISTRIBUTION SIMULATOR
-- PostgreSQL 14+
--
-- Implements:
-- 1. Singlet-state measurement correlations.
-- 2. Alice and Bob measurement basis selection.
-- 3. Key sifting.
-- 4. CHSH Bell inequality estimation.
-- 5. Sample-based quantum bit error rate estimation.
--
-- Educational simulation only.
-- This does not implement a complete secure QKD system.
-- ================================================================

CREATE OR REPLACE FUNCTION e91_simulate(
    p_rounds INTEGER DEFAULT 100000,
    p_visibility DOUBLE PRECISION DEFAULT 1.0,
    p_sample_fraction DOUBLE PRECISION DEFAULT 0.20,
    p_seed DOUBLE PRECISION DEFAULT 0.42
)
RETURNS JSONB
LANGUAGE plpgsql
AS $function$
DECLARE
    v_alice_angle DOUBLE PRECISION;
    v_bob_angle DOUBLE PRECISION;

    v_alice_bit INTEGER;
    v_bob_bit INTEGER;

    v_probability_equal DOUBLE PRECISION;
    v_correlation DOUBLE PRECISION;

    v_key_count INTEGER := 0;
    v_bell_count INTEGER := 0;

    v_sample_count INTEGER := 0;
    v_sample_errors INTEGER := 0;

    v_remaining_errors INTEGER := 0;

    v_key_alice TEXT := '';
    v_key_bob TEXT := '';

    v_key_alice_array INTEGER[] := ARRAY[]::INTEGER[];
    v_key_bob_array INTEGER[] := ARRAY[]::INTEGER[];

    v_sample_indices INTEGER[] := ARRAY[]::INTEGER[];

    v_sample_qber DOUBLE PRECISION;
    v_remaining_qber DOUBLE PRECISION;

    v_e00 DOUBLE PRECISION;
    v_e01 DOUBLE PRECISION;
    v_e10 DOUBLE PRECISION;
    v_e11 DOUBLE PRECISION;

    v_chsh DOUBLE PRECISION;

    v_key_rounds JSONB;

    v_bell_stats JSONB;
    v_correlations JSONB := '{}'::JSONB;
    v_insufficient TEXT[] := ARRAY[]::TEXT[];

    v_result JSONB;

    v_a0_b22_count INTEGER := 0;
    v_a0_b22_sum INTEGER := 0;

    v_a0_b67_count INTEGER := 0;
    v_a0_b67_sum INTEGER := 0;

    v_a45_b22_count INTEGER := 0;
    v_a45_b22_sum INTEGER := 0;

    v_a45_b67_count INTEGER := 0;
    v_a45_b67_sum INTEGER := 0;

    v_sample_index INTEGER;
    v_remaining_index INTEGER := 0;

    v_random DOUBLE PRECISION;

    v_alice_bases CONSTANT DOUBLE PRECISION[] :=
        ARRAY[0.0, 45.0];

    v_bob_bases CONSTANT DOUBLE PRECISION[] :=
        ARRAY[22.5, 67.5, 90.0];

    v_pi CONSTANT DOUBLE PRECISION :=
        3.14159265358979323846;

BEGIN

    -- ------------------------------------------------------------
    -- Input validation
    -- ------------------------------------------------------------

    IF p_rounds IS NULL OR p_rounds < 100
       OR p_rounds > 10000000 THEN
        RAISE EXCEPTION
            'Rounds must be between 100 and 10000000.';
    END IF;

    IF p_visibility IS NULL
       OR p_visibility < 0.0
       OR p_visibility > 1.0
       OR p_visibility IN (
           'NaN'::DOUBLE PRECISION,
           'Infinity'::DOUBLE PRECISION,
           '-Infinity'::DOUBLE PRECISION
       ) THEN
        RAISE EXCEPTION
            'Visibility must be finite and between 0 and 1.';
    END IF;

    IF p_sample_fraction IS NULL
       OR p_sample_fraction < 0.05
       OR p_sample_fraction > 0.50
       OR p_sample_fraction IN (
           'NaN'::DOUBLE PRECISION,
           'Infinity'::DOUBLE PRECISION,
           '-Infinity'::DOUBLE PRECISION
       ) THEN
        RAISE EXCEPTION
            'Sample fraction must be between 0.05 and 0.50.';
    END IF;

    IF p_seed IS NULL
       OR p_seed < 0.0
       OR p_seed >= 1.0
       OR p_seed IN (
           'NaN'::DOUBLE PRECISION,
           'Infinity'::DOUBLE PRECISION,
           '-Infinity'::DOUBLE PRECISION
       ) THEN
        RAISE EXCEPTION
            'Seed must be finite and in the interval [0,1).';
    END IF;

    -- PostgreSQL setseed affects the session random generator.
    PERFORM setseed(p_seed);

    -- ------------------------------------------------------------
    -- Measurement simulation
    -- ------------------------------------------------------------

    FOR v_sample_index IN 1..p_rounds LOOP

        v_random := random();

        v_alice_angle :=
            v_alice_bases[
                1 + floor(v_random * 2)::INTEGER
            ];

        v_random := random();

        v_bob_angle :=
            v_bob_bases[
                1 + floor(v_random * 3)::INTEGER
            ];

        -- Alice's outcome is uniformly random.
        v_alice_bit :=
            CASE WHEN random() < 0.5 THEN 0 ELSE 1 END;

        -- Singlet-state correlation:
        -- E(a,b) = -V*cos(2*(a-b)).
        v_correlation :=
            -p_visibility * cos(
                2.0 * (v_alice_angle - v_bob_angle)
                * v_pi / 180.0
            );

        v_probability_equal :=
            (1.0 + v_correlation) / 2.0;

        -- Bob's measurement is correlated with Alice's result.
        IF random() < v_probability_equal THEN
            v_bob_bit := v_alice_bit;
        ELSE
            v_bob_bit := 1 - v_alice_bit;
        END IF;

        -- Key basis: Alice 0 degrees, Bob 90 degrees.
        IF v_alice_angle = 0.0 AND v_bob_angle = 90.0 THEN

            v_key_count := v_key_count + 1;

            v_key_alice_array :=
                array_append(v_key_alice_array, v_alice_bit);

            v_key_bob_array :=
                array_append(v_key_bob_array, v_bob_bit);

        ELSE

            v_bell_count := v_bell_count + 1;

            -- Record Bell-test correlations by measurement setting.
            IF v_alice_angle = 0.0
               AND v_bob_angle = 22.5 THEN

                v_a0_b22_count := v_a0_b22_count + 1;

                v_a0_b22_sum := v_a0_b22_sum +
                    CASE WHEN v_alice_bit = v_bob_bit
                         THEN 1 ELSE -1 END;

            ELSIF v_alice_angle = 0.0
               AND v_bob_angle = 67.5 THEN

                v_a0_b67_count := v_a0_b67_count + 1;

                v_a0_b67_sum := v_a0_b67_sum +
                    CASE WHEN v_alice_bit = v_bob_bit
                         THEN 1 ELSE -1 END;

            ELSIF v_alice_angle = 45.0
               AND v_bob_angle = 22.5 THEN

                v_a45_b22_count := v_a45_b22_count + 1;

                v_a45_b22_sum := v_a45_b22_sum +
                    CASE WHEN v_alice_bit = v_bob_bit
                         THEN 1 ELSE -1 END;

            ELSIF v_alice_angle = 45.0
               AND v_bob_angle = 67.5 THEN

                v_a45_b67_count := v_a45_b67_count + 1;

                v_a45_b67_sum := v_a45_b67_sum +
                    CASE WHEN v_alice_bit = v_bob_bit
                         THEN 1 ELSE -1 END;

            END IF;

        END IF;

    END LOOP;

    -- ------------------------------------------------------------
    -- Calculate correlations and CHSH value
    -- ------------------------------------------------------------

    IF v_a0_b22_count > 0 THEN
        v_e00 := v_a0_b22_sum::DOUBLE PRECISION
                 / v_a0_b22_count;

        v_correlations :=
            v_correlations ||
            jsonb_build_object('A0_B22.5', v_e00);
    ELSE
        v_insufficient :=
            array_append(v_insufficient, 'A0_B22.5');
    END IF;

    IF v_a0_b67_count > 0 THEN
        v_e01 := v_a0_b67_sum::DOUBLE PRECISION
                 / v_a0_b67_count;

        v_correlations :=
            v_correlations ||
            jsonb_build_object('A0_B67.5', v_e01);
    ELSE
        v_insufficient :=
            array_append(v_insufficient, 'A0_B67.5');
    END IF;

    IF v_a45_b22_count > 0 THEN
        v_e10 := v_a45_b22_sum::DOUBLE PRECISION
                 / v_a45_b22_count;

        v_correlations :=
            v_correlations ||
            jsonb_build_object('A45_B22.5', v_e10);
    ELSE
        v_insufficient :=
            array_append(v_insufficient, 'A45_B22.5');
    END IF;

    IF v_a45_b67_count > 0 THEN
        v_e11 := v_a45_b67_sum::DOUBLE PRECISION
                 / v_a45_b67_count;

        v_correlations :=
            v_correlations ||
            jsonb_build_object('A45_B67.5', v_e11);
    ELSE
        v_insufficient :=
            array_append(v_insufficient, 'A45_B67.5');
    END IF;

    IF cardinality(v_insufficient) = 0 THEN

        v_chsh := abs(v_e00 - v_e01 + v_e10 + v_e11);

    ELSE

        v_chsh := NULL;

    END IF;

    -- ------------------------------------------------------------
    -- Random key sample selection
    -- ------------------------------------------------------------

    v_sample_count := floor(
        v_key_count * p_sample_fraction
    )::INTEGER;

    IF v_key_count > 0 AND v_sample_count > 0 THEN

        SELECT array_agg(sample_index ORDER BY random())
        INTO v_sample_indices
        FROM generate_series(
            1,
            v_key_count
        ) AS sample_index;

        v_sample_indices :=
            v_sample_indices[1:v_sample_count];

    END IF;

    -- ------------------------------------------------------------
    -- Estimate QBER and construct remaining raw keys.
    -- ------------------------------------------------------------

    FOR v_sample_index IN 1..v_key_count LOOP

        IF v_sample_index = ANY(
            COALESCE(v_sample_indices, ARRAY[]::INTEGER[])
        ) THEN

            IF v_key_alice_array[v_sample_index]
               <> v_key_bob_array[v_sample_index] THEN

                v_sample_errors := v_sample_errors + 1;

            END IF;

        ELSE

            v_remaining_index := v_remaining_index + 1;

            v_key_alice := v_key_alice ||
                v_key_alice_array[v_sample_index]::TEXT;

            v_key_bob := v_key_bob ||
                v_key_bob_array[v_sample_index]::TEXT;

            IF v_key_alice_array[v_sample_index]
               <> v_key_bob_array[v_sample_index] THEN

                v_remaining_errors := v_remaining_errors + 1;

            END IF;

        END IF;

    END LOOP;

    -- ------------------------------------------------------------
    -- Calculate error rates safely.
    -- ------------------------------------------------------------

    IF v_sample_count > 0 THEN
        v_sample_qber :=
            v_sample_errors::DOUBLE PRECISION / v_sample_count;
    ELSE
        v_sample_qber := NULL;
    END IF;

    IF v_remaining_index > 0 THEN
        v_remaining_qber :=
            v_remaining_errors::DOUBLE PRECISION / v_remaining_index;
    ELSE
        v_remaining_qber := NULL;
    END IF;

    -- ------------------------------------------------------------
    -- Return structured JSONB result.
    -- ------------------------------------------------------------

    v_result := jsonb_build_object(
        'protocol', 'E91',

        'description',
        'Entanglement-based quantum key distribution',

        'parameters',
        jsonb_build_object(
            'rounds', p_rounds,
            'visibility', p_visibility,
            'sample_fraction', p_sample_fraction,
            'seed', p_seed
        ),

        'statistics',
        jsonb_build_object(
            'total_rounds', p_rounds,
            'key_rounds', v_key_count,
            'bell_test_rounds', v_bell_count,
            'disclosed_key_sample', v_sample_count,
            'remaining_raw_key_bits', v_remaining_index
        ),

        'bell_test',
        jsonb_build_object(
            'correlations', v_correlations,
            'chsh_value', v_chsh,
            'classical_limit', 2.0,
            'quantum_maximum', 2.0 * sqrt(2.0),
            'bell_inequality_violated',
                COALESCE(v_chsh > 2.0, FALSE),
            'insufficient_settings', to_jsonb(v_insufficient)
        ),

        'key_analysis',
        jsonb_build_object(
            'sample_errors', v_sample_errors,
            'estimated_qber', v_sample_qber,
            'remaining_errors', v_remaining_errors,
            'remaining_qber', v_remaining_qber,
            'alice_raw_key', v_key_alice,
            'bob_raw_key', v_key_bob,
            'raw_keys_match', v_key_alice = v_key_bob
        ),

        'security_notice',
        'Educational simulation only. Error correction, authentication, finite-key analysis and privacy amplification are not implemented.'
    );

    RETURN v_result;

END;
$function$;

-- ================================================================
-- EXECUTION EXAMPLE
-- ================================================================

SELECT jsonb_pretty(
    e91_simulate(
        p_rounds => 100000,
        p_visibility => 1.0,
        p_sample_fraction => 0.20,
        p_seed => 0.42
    )
) AS e91_simulation_result;

-- No persistent measurement records are created.
-- The function returns a JSONB simulation result.
