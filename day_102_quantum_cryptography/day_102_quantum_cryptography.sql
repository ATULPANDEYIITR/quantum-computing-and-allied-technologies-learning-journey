/*
 * QUANTUM CRYPTOGRAPHY
 * BB84 Quantum Key Distribution and Security Monitoring
 *
 * PostgreSQL 15+
 *
 * Models:
 * - Organizations and protocol participants
 * - QKD sessions
 * - BB84 transmission records
 * - Measurement bases
 * - Basis reconciliation
 * - Intercept-resend attack observations
 * - QBER verification
 * - Security policies
 * - Authentication state
 * - Session eligibility
 * - Security audit events
 *
 * This database stores simulation metadata and demonstration records.
 * It does not store production quantum states or secret cryptographic keys.
 */

BEGIN;

DROP SCHEMA IF EXISTS quantum_security CASCADE;

CREATE SCHEMA quantum_security;

SET search_path TO quantum_security, public;

-- ============================================================
-- 1. DOMAIN TYPES
-- ============================================================

CREATE TYPE participant_role AS ENUM (
    'SENDER',
    'RECEIVER',
    'EAVESDROPPER',
    'SECURITY_AUDITOR',
    'SYSTEM_OPERATOR'
);

CREATE TYPE quantum_basis AS ENUM (
    'RECTILINEAR',
    'DIAGONAL'
);

CREATE TYPE session_status AS ENUM (
    'CREATED',
    'TRANSMITTING',
    'SIFTING',
    'VERIFYING',
    'ACCEPTED',
    'ABORTED',
    'FAILED'
);

CREATE TYPE security_decision AS ENUM (
    'PENDING',
    'ACCEPTED',
    'REJECTED'
);

CREATE TYPE attack_type AS ENUM (
    'INTERCEPT_RESEND',
    'CHANNEL_NOISE',
    'REPLAY',
    'UNAUTHORIZED_MODIFICATION',
    'NONE'
);

-- ============================================================
-- 2. ORGANIZATIONS AND PARTICIPANTS
-- ============================================================

CREATE TABLE organization (
    organization_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_name VARCHAR(150) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE participant (
    participant_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_id BIGINT NOT NULL
        REFERENCES organization(organization_id),
    participant_name VARCHAR(120) NOT NULL,
    role participant_role NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (organization_id, participant_name, role)
);

CREATE INDEX idx_participant_role_active
    ON participant(role, active);

-- ============================================================
-- 3. SECURITY POLICY
-- ============================================================

CREATE TABLE security_policy (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    policy_name VARCHAR(150) NOT NULL UNIQUE,

    maximum_qber NUMERIC(8,7) NOT NULL
        CHECK (maximum_qber BETWEEN 0 AND 1),

    minimum_sample_size INTEGER NOT NULL
        CHECK (minimum_sample_size >= 10),

    minimum_remaining_bits INTEGER NOT NULL
        CHECK (minimum_remaining_bits > 0),

    require_authenticated_channel BOOLEAN NOT NULL DEFAULT TRUE,

    allow_unverified_session BOOLEAN NOT NULL DEFAULT FALSE,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- 4. QKD SESSION
-- ============================================================

CREATE TABLE qkd_session (
    session_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    organization_id BIGINT NOT NULL
        REFERENCES organization(organization_id),

    sender_id BIGINT NOT NULL
        REFERENCES participant(participant_id),

    receiver_id BIGINT NOT NULL
        REFERENCES participant(participant_id),

    policy_id BIGINT NOT NULL
        REFERENCES security_policy(policy_id),

    status session_status NOT NULL DEFAULT 'CREATED',

    transmission_count INTEGER NOT NULL
        CHECK (transmission_count BETWEEN 100 AND 1000000),

    channel_noise NUMERIC(8,7) NOT NULL
        CHECK (channel_noise BETWEEN 0 AND 1),

    eavesdropper_probability NUMERIC(8,7) NOT NULL
        CHECK (eavesdropper_probability BETWEEN 0 AND 1),

    authenticated_channel BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    completed_at TIMESTAMPTZ,

    CHECK (sender_id <> receiver_id),

    CHECK (
        (status IN ('ACCEPTED', 'ABORTED', 'FAILED'))
        = (completed_at IS NOT NULL)
    )
);

CREATE INDEX idx_qkd_session_organization_date
    ON qkd_session(organization_id, created_at DESC);

CREATE INDEX idx_qkd_session_status
    ON qkd_session(status, created_at DESC);

CREATE INDEX idx_qkd_session_policy
    ON qkd_session(policy_id, status);

-- ============================================================
-- 5. TRANSMISSION RECORDS
-- ============================================================

CREATE TABLE transmission (
    transmission_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    session_id UUID NOT NULL
        REFERENCES qkd_session(session_id) ON DELETE CASCADE,

    sequence_number INTEGER NOT NULL
        CHECK (sequence_number >= 0),

    sender_bit SMALLINT NOT NULL
        CHECK (sender_bit IN (0, 1)),

    sender_basis quantum_basis NOT NULL,

    receiver_basis quantum_basis NOT NULL,

    receiver_bit SMALLINT NOT NULL
        CHECK (receiver_bit IN (0, 1)),

    intercepted BOOLEAN NOT NULL DEFAULT FALSE,

    channel_error BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (session_id, sequence_number)
);

CREATE INDEX idx_transmission_session
    ON transmission(session_id, sequence_number);

CREATE INDEX idx_transmission_sift
    ON transmission(session_id, sender_basis, receiver_basis);

-- ============================================================
-- 6. BASIS RECONCILIATION
-- ============================================================

CREATE TABLE sifted_bit (
    sifted_bit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    session_id UUID NOT NULL
        REFERENCES qkd_session(session_id) ON DELETE CASCADE,

    transmission_id BIGINT NOT NULL UNIQUE
        REFERENCES transmission(transmission_id) ON DELETE CASCADE,

    sender_bit SMALLINT NOT NULL
        CHECK (sender_bit IN (0, 1)),

    receiver_bit SMALLINT NOT NULL
        CHECK (receiver_bit IN (0, 1)),

    included_in_verification BOOLEAN NOT NULL DEFAULT FALSE,

    error_detected BOOLEAN GENERATED ALWAYS AS
        (sender_bit <> receiver_bit) STORED,

    CHECK (
        (sender_bit <> receiver_bit) OR
        (sender_bit = receiver_bit)
    )
);

CREATE INDEX idx_sifted_session_verification
    ON sifted_bit(session_id, included_in_verification);

-- ============================================================
-- 7. ATTACK OBSERVATIONS
-- ============================================================

CREATE TABLE attack_observation (
    observation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    session_id UUID NOT NULL
        REFERENCES qkd_session(session_id) ON DELETE CASCADE,

    transmission_id BIGINT
        REFERENCES transmission(transmission_id) ON DELETE SET NULL,

    attack attack_type NOT NULL,

    observed BOOLEAN NOT NULL DEFAULT TRUE,

    severity SMALLINT NOT NULL
        CHECK (severity BETWEEN 0 AND 5),

    details JSONB NOT NULL DEFAULT '{}'::jsonb,

    observed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_attack_session_time
    ON attack_observation(session_id, observed_at DESC);

CREATE INDEX idx_attack_type
    ON attack_observation(attack, observed);

CREATE INDEX idx_attack_details
    ON attack_observation USING GIN(details);

-- ============================================================
-- 8. QBER VERIFICATION
-- ============================================================

CREATE TABLE qber_verification (
    verification_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    session_id UUID NOT NULL UNIQUE
        REFERENCES qkd_session(session_id) ON DELETE CASCADE,

    policy_id BIGINT NOT NULL
        REFERENCES security_policy(policy_id),

    sample_size INTEGER NOT NULL
        CHECK (sample_size > 0),

    error_count INTEGER NOT NULL
        CHECK (error_count >= 0),

    qber NUMERIC(10,8) GENERATED ALWAYS AS
        (error_count::NUMERIC / sample_size) STORED,

    sifted_count INTEGER NOT NULL
        CHECK (sifted_count >= sample_size),

    remaining_count INTEGER GENERATED ALWAYS AS
        (sifted_count - sample_size) STORED,

    decision security_decision NOT NULL DEFAULT 'PENDING',

    verified_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (error_count <= sample_size)
);

CREATE INDEX idx_qber_decision_date
    ON qber_verification(decision, verified_at DESC);

-- ============================================================
-- 9. SECURITY AUDIT
-- ============================================================

CREATE TABLE security_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    session_id UUID
        REFERENCES qkd_session(session_id) ON DELETE SET NULL,

    actor_id BIGINT
        REFERENCES participant(participant_id) ON DELETE SET NULL,

    event_type VARCHAR(100) NOT NULL,

    event_details JSONB NOT NULL DEFAULT '{}'::jsonb,

    event_time TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_security_audit_session
    ON security_audit(session_id, event_time DESC);

-- ============================================================
-- 10. DATA INTEGRITY TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION validate_transmission()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    expected_count INTEGER;
    current_status session_status;
BEGIN
    SELECT transmission_count, status
    INTO expected_count, current_status
    FROM qkd_session
    WHERE session_id = NEW.session_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'QKD session does not exist.';
    END IF;

    IF current_status NOT IN ('CREATED', 'TRANSMITTING') THEN
        RAISE EXCEPTION
            'Transmissions cannot be added in session state %',
            current_status;
    END IF;

    IF NEW.sequence_number >= expected_count THEN
        RAISE EXCEPTION
            'Sequence number exceeds configured transmission count.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM transmission t
        WHERE t.session_id = NEW.session_id
    ) THEN
        UPDATE qkd_session
        SET status = 'TRANSMITTING'
        WHERE session_id = NEW.session_id
          AND status = 'CREATED';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transmission
BEFORE INSERT ON transmission
FOR EACH ROW
EXECUTE FUNCTION validate_transmission();

-- ============================================================
-- 11. BASIS SIFTING PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE perform_basis_sifting(
    p_session_id UUID
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status session_status;
BEGIN
    SELECT status
    INTO v_status
    FROM qkd_session
    WHERE session_id = p_session_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Session not found.';
    END IF;

    IF v_status NOT IN ('TRANSMITTING', 'SIFTING') THEN
        RAISE EXCEPTION
            'Cannot perform sifting from state %',
            v_status;
    END IF;

    INSERT INTO sifted_bit (
        session_id,
        transmission_id,
        sender_bit,
        receiver_bit
    )
    SELECT
        t.session_id,
        t.transmission_id,
        t.sender_bit,
        t.receiver_bit
    FROM transmission t
    WHERE t.session_id = p_session_id
      AND t.sender_basis = t.receiver_basis
    ON CONFLICT (transmission_id) DO NOTHING;

    UPDATE qkd_session
    SET status = 'SIFTING'
    WHERE session_id = p_session_id;

    INSERT INTO security_audit (
        session_id,
        event_type,
        event_details
    )
    SELECT
        p_session_id,
        'BASIS_SIFTING_COMPLETED',
        jsonb_build_object(
            'sifted_count',
            COUNT(*)
        )
    FROM sifted_bit
    WHERE session_id = p_session_id;
END;
$$;

-- ============================================================
-- 12. QBER CALCULATION
-- ============================================================

CREATE OR REPLACE FUNCTION calculate_qber(
    p_session_id UUID
)
RETURNS TABLE (
    sample_size BIGINT,
    error_count BIGINT,
    qber NUMERIC
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        COUNT(*) AS sample_size,
        COUNT(*) FILTER (WHERE error_detected) AS error_count,
        COALESCE(
            COUNT(*) FILTER (WHERE error_detected)::NUMERIC
            / NULLIF(COUNT(*), 0),
            0
        ) AS qber
    FROM sifted_bit
    WHERE session_id = p_session_id
      AND included_in_verification = TRUE;
$$;

-- ============================================================
-- 13. MERGE-LIKE KEY-ESTABLISHMENT ELIGIBILITY
-- ============================================================

CREATE OR REPLACE FUNCTION evaluate_session_security(
    p_session_id UUID
)
RETURNS TABLE (
    eligible BOOLEAN,
    decision security_decision,
    reason TEXT,
    measured_qber NUMERIC,
    remaining_bits INTEGER
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_session qkd_session%ROWTYPE;
    v_policy security_policy%ROWTYPE;
    v_sample INTEGER;
    v_errors INTEGER;
    v_qber NUMERIC;
    v_remaining INTEGER;
    v_reason TEXT;
BEGIN
    SELECT *
    INTO v_session
    FROM qkd_session
    WHERE session_id = p_session_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Unknown session.';
    END IF;

    SELECT *
    INTO v_policy
    FROM security_policy
    WHERE policy_id = v_session.policy_id;

    SELECT
        COUNT(*) FILTER (WHERE included_in_verification),
        COUNT(*) FILTER (
            WHERE included_in_verification AND error_detected
        ),
        COUNT(*) FILTER (WHERE NOT included_in_verification)
    INTO v_sample, v_errors, v_remaining
    FROM sifted_bit
    WHERE session_id = p_session_id;

    v_qber := COALESCE(
        v_errors::NUMERIC / NULLIF(v_sample, 0),
        0
    );

    v_reason := 'ALL_SECURITY_CONDITIONS_SATISFIED';

    IF NOT v_session.authenticated_channel
       AND v_policy.require_authenticated_channel THEN
        v_reason := 'UNAUTHENTICATED_CLASSICAL_CHANNEL';

    ELSIF v_sample < v_policy.minimum_sample_size THEN
        v_reason := 'INSUFFICIENT_VERIFICATION_SAMPLE';

    ELSIF v_remaining < v_policy.minimum_remaining_bits THEN
        v_reason := 'INSUFFICIENT_REMAINING_BITS';

    ELSIF v_qber > v_policy.maximum_qber THEN
        v_reason := 'QBER_THRESHOLD_EXCEEDED';
    END IF;

    RETURN QUERY
    SELECT
        v_reason = 'ALL_SECURITY_CONDITIONS_SATISFIED',
        CASE
            WHEN v_reason = 'ALL_SECURITY_CONDITIONS_SATISFIED'
                THEN 'ACCEPTED'::security_decision
            ELSE 'REJECTED'::security_decision
        END,
        v_reason,
        v_qber,
        v_remaining;
END;
$$;

-- ============================================================
-- 14. VERIFICATION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE finalize_qkd_session(
    p_session_id UUID
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status session_status;
    v_result RECORD;
    v_policy_id BIGINT;
    v_sample INTEGER;
    v_errors INTEGER;
    v_sifted INTEGER;
BEGIN
    SELECT status, policy_id
    INTO v_status, v_policy_id
    FROM qkd_session
    WHERE session_id = p_session_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Session not found.';
    END IF;

    IF v_status <> 'SIFTING' THEN
        RAISE EXCEPTION
            'Session must be in SIFTING state before verification.';
    END IF;

    UPDATE qkd_session
    SET status = 'VERIFYING'
    WHERE session_id = p_session_id;

    SELECT
        COUNT(*) FILTER (WHERE included_in_verification),
        COUNT(*) FILTER (
            WHERE included_in_verification AND error_detected
        ),
        COUNT(*)
    INTO v_sample, v_errors, v_sifted
    FROM sifted_bit
    WHERE session_id = p_session_id;

    IF v_sample = 0 THEN
        RAISE EXCEPTION 'Verification sample is empty.';
    END IF;

    INSERT INTO qber_verification (
        session_id,
        policy_id,
        sample_size,
        error_count,
        sifted_count
    )
    VALUES (
        p_session_id,
        v_policy_id,
        v_sample,
        v_errors,
        v_sifted
    )
    ON CONFLICT (session_id) DO UPDATE
    SET
        policy_id = EXCLUDED.policy_id,
        sample_size = EXCLUDED.sample_size,
        error_count = EXCLUDED.error_count,
        sifted_count = EXCLUDED.sifted_count,
        verified_at = CURRENT_TIMESTAMP;

    SELECT *
    INTO v_result
    FROM evaluate_session_security(p_session_id);

    UPDATE qber_verification
    SET decision = v_result.decision
    WHERE session_id = p_session_id;

    UPDATE qkd_session
    SET
        status = CASE
            WHEN v_result.eligible THEN 'ACCEPTED'
            ELSE 'ABORTED'
        END,
        completed_at = CURRENT_TIMESTAMP
    WHERE session_id = p_session_id;

    INSERT INTO security_audit (
        session_id,
        event_type,
        event_details
    )
    VALUES (
        p_session_id,
        'SECURITY_DECISION',
        jsonb_build_object(
            'eligible', v_result.eligible,
            'decision', v_result.decision,
            'reason', v_result.reason,
            'qber', v_result.measured_qber,
            'remaining_bits', v_result.remaining_bits
        )
    );
END;
$$;

-- ============================================================
-- 15. MONITORING VIEW
-- ============================================================

CREATE OR REPLACE VIEW session_security_dashboard AS
SELECT
    s.session_id,
    o.organization_name,
    sender.participant_name AS sender,
    receiver.participant_name AS receiver,
    s.status,
    s.transmission_count,
    COALESCE(t.transmitted_count, 0) AS recorded_transmissions,
    COALESCE(sb.sifted_count, 0) AS sifted_bits,
    q.sample_size,
    q.error_count,
    q.qber,
    q.decision,
    s.authenticated_channel,
    s.created_at,
    s.completed_at
FROM qkd_session s
JOIN organization o
    ON o.organization_id = s.organization_id
JOIN participant sender
    ON sender.participant_id = s.sender_id
JOIN participant receiver
    ON receiver.participant_id = s.receiver_id
LEFT JOIN (
    SELECT session_id, COUNT(*) AS transmitted_count
    FROM transmission
    GROUP BY session_id
) t ON t.session_id = s.session_id
LEFT JOIN (
    SELECT session_id, COUNT(*) AS sifted_count
    FROM sifted_bit
    GROUP BY session_id
) sb ON sb.session_id = s.session_id
LEFT JOIN qber_verification q
    ON q.session_id = s.session_id;

-- ============================================================
-- 16. SAMPLE ORGANIZATION AND PARTICIPANTS
-- ============================================================

INSERT INTO organization(organization_name)
VALUES ('Quantum Security Research Laboratory');

INSERT INTO participant (
    organization_id,
    participant_name,
    role
)
SELECT
    organization_id,
    records.participant_name,
    records.role::participant_role
FROM organization
CROSS JOIN (
    VALUES
        ('Alice', 'SENDER'),
        ('Bob', 'RECEIVER'),
        ('Eve', 'EAVESDROPPER'),
        ('Security Auditor', 'SECURITY_AUDITOR'),
        ('System Operator', 'SYSTEM_OPERATOR')
) AS records(participant_name, role);

INSERT INTO security_policy (
    policy_name,
    maximum_qber,
    minimum_sample_size,
    minimum_remaining_bits,
    require_authenticated_channel
)
VALUES
(
    'Standard BB84 Demonstration',
    0.11,
    20,
    10,
    TRUE
),
(
    'Strict Quantum Channel Demonstration',
    0.05,
    50,
    20,
    TRUE
);

-- ============================================================
-- 17. SAMPLE SESSION
-- ============================================================

INSERT INTO qkd_session (
    session_id,
    organization_id,
    sender_id,
    receiver_id,
    policy_id,
    transmission_count,
    channel_noise,
    eavesdropper_probability,
    authenticated_channel
)
SELECT
    '11111111-1111-4111-8111-111111111111',
    o.organization_id,
    alice.participant_id,
    bob.participant_id,
    p.policy_id,
    100,
    0.01,
    0.00,
    TRUE
FROM organization o
JOIN participant alice
    ON alice.organization_id = o.organization_id
   AND alice.participant_name = 'Alice'
   AND alice.role = 'SENDER'
JOIN participant bob
    ON bob.organization_id = o.organization_id
   AND bob.participant_name = 'Bob'
   AND bob.role = 'RECEIVER'
JOIN security_policy p
    ON p.policy_name = 'Standard BB84 Demonstration';

-- Deterministic sample transmissions.
-- Twenty-five matching-basis positions and twenty-five
-- mismatching-basis positions are represented.

INSERT INTO transmission (
    session_id,
    sequence_number,
    sender_bit,
    sender_basis,
    receiver_basis,
    receiver_bit,
    intercepted
)
SELECT
    '11111111-1111-4111-8111-111111111111',
    n,
    (n % 2)::SMALLINT,
    CASE
        WHEN n <= 50 THEN 'RECTILINEAR'::quantum_basis
        ELSE 'DIAGONAL'::quantum_basis
    END,
    CASE
        WHEN n <= 25 THEN 'RECTILINEAR'::quantum_basis
        WHEN n <= 50 THEN 'DIAGONAL'::quantum_basis
        ELSE 'RECTILINEAR'::quantum_basis
    END,
    CASE
        WHEN n = 1 THEN ((n % 2) # 1)::SMALLINT
        ELSE (n % 2)::SMALLINT
    END,
    FALSE
FROM generate_series(0, 99) AS numbers(n);

-- The sample session contains 25 matching-basis transmissions.
CALL perform_basis_sifting(
    '11111111-1111-4111-8111-111111111111'
);

-- Use 20 bits for verification and retain 5 demonstration bits.
-- One sampled bit differs, producing QBER = 5%.
WITH ranked AS (
    SELECT
        sifted_bit_id,
        ROW_NUMBER() OVER (
            ORDER BY sifted_bit_id
        ) AS position
    FROM sifted_bit
    WHERE session_id =
        '11111111-1111-4111-8111-111111111111'
)
UPDATE sifted_bit s
SET included_in_verification = (r.position <= 20)
FROM ranked r
WHERE s.sifted_bit_id = r.sifted_bit_id;

-- Record an educational attack observation.
INSERT INTO attack_observation (
    session_id,
    attack,
    observed,
    severity,
    details
)
VALUES (
    '11111111-1111-4111-8111-111111111111',
    'CHANNEL_NOISE',
    TRUE,
    1,
    '{"source":"simulated_channel","classification":"educational"}'
);

-- ============================================================
-- 18. TRANSACTIONAL VERIFICATION
-- ============================================================

SAVEPOINT before_verification;

CALL finalize_qkd_session(
    '11111111-1111-4111-8111-111111111111'
);

-- ============================================================
-- 19. RETRIEVAL AND VALIDATION QUERIES
-- ============================================================

-- Session dashboard.
SELECT *
FROM session_security_dashboard
ORDER BY created_at DESC;

-- Basis reconciliation statistics.
SELECT
    session_id,
    COUNT(*) AS sifted_count,
    COUNT(*) FILTER (
        WHERE sender_bit <> receiver_bit
    ) AS total_errors
FROM sifted_bit
GROUP BY session_id;

-- QBER verification result.
SELECT *
FROM calculate_qber(
    '11111111-1111-4111-8111-111111111111'
);

-- Attack observations.
SELECT
    attack,
    severity,
    details,
    observed_at
FROM attack_observation
WHERE observed = TRUE
ORDER BY observed_at DESC;

-- Eligibility determination.
SELECT *
FROM evaluate_session_security(
    '11111111-1111-4111-8111-111111111111'
);

-- ============================================================
-- 20. AGGREGATION AND REPORTING
-- ============================================================

SELECT
    status,
    COUNT(*) AS session_count,
    AVG(channel_noise) AS average_channel_noise,
    AVG(eavesdropper_probability) AS average_eavesdropper_probability
FROM qkd_session
GROUP BY status
ORDER BY status;

SELECT
    decision,
    COUNT(*) AS verification_count,
    AVG(qber) AS average_qber,
    MAX(qber) AS maximum_qber
FROM qber_verification
GROUP BY decision;

SELECT
    o.organization_name,
    COUNT(DISTINCT s.session_id) AS total_sessions,
    COUNT(*) FILTER (
        WHERE s.status = 'ACCEPTED'
    ) AS accepted_sessions,
    COUNT(*) FILTER (
        WHERE s.status = 'ABORTED'
    ) AS aborted_sessions
FROM organization o
LEFT JOIN qkd_session s
    ON s.organization_id = o.organization_id
GROUP BY o.organization_name;

-- ============================================================
-- 21. COMMON TABLE EXPRESSION: ERROR ANALYSIS
-- ============================================================

WITH session_errors AS (
    SELECT
        session_id,
        COUNT(*) AS sifted_count,
        COUNT(*) FILTER (
            WHERE error_detected
        ) AS errors,
        COUNT(*) FILTER (
            WHERE included_in_verification
        ) AS sampled_count
    FROM sifted_bit
    GROUP BY session_id
),
session_rates AS (
    SELECT
        session_id,
        sifted_count,
        errors,
        sampled_count,
        errors::NUMERIC / NULLIF(sampled_count, 0) AS measured_qber
    FROM session_errors
)
SELECT
    session_id,
    sifted_count,
    errors,
    sampled_count,
    measured_qber,
    CASE
        WHEN measured_qber > 0.11 THEN 'ABORT'
        WHEN sampled_count < 20 THEN 'INSUFFICIENT_DATA'
        ELSE 'WITHIN_THRESHOLD'
    END AS diagnostic
FROM session_rates;

-- ============================================================
-- 22. FAILURE CASE: POLICY CONFLICT
-- ============================================================

-- This session uses an unauthenticated classical channel.
-- The security evaluation must reject it even with zero QBER.

INSERT INTO qkd_session (
    session_id,
    organization_id,
    sender_id,
    receiver_id,
    policy_id,
    transmission_count,
    channel_noise,
    eavesdropper_probability,
    authenticated_channel
)
SELECT
    '22222222-2222-4222-8222-222222222222',
    o.organization_id,
    alice.participant_id,
    bob.participant_id,
    p.policy_id,
    100,
    0.00,
    0.00,
    FALSE
FROM organization o
JOIN participant alice
    ON alice.organization_id = o.organization_id
   AND alice.participant_name = 'Alice'
JOIN participant bob
    ON bob.organization_id = o.organization_id
   AND bob.participant_name = 'Bob'
JOIN security_policy p
    ON p.policy_name = 'Standard BB84 Demonstration';

-- ============================================================
-- 23. AUDIT RETRIEVAL
-- ============================================================

SELECT
    event_type,
    event_details,
    event_time
FROM security_audit
ORDER BY event_time DESC;

COMMIT;

/*
 * Security boundaries:
 *
 * 1. A low QBER is not proof of unconditional security.
 * 2. The public classical channel must be authenticated.
 * 3. The demonstration does not implement information reconciliation.
 * 4. The demonstration does not implement privacy amplification.
 * 5. No raw production secret keys are stored in these tables.
 * 6. Database access should use least-privilege roles and TLS.
 * 7. Real deployments require finite-key analysis, device validation,
 *    authenticated classical communication, and secure key custody.
 *
 * The SQL model stores simulated observations and governance decisions.
 */
