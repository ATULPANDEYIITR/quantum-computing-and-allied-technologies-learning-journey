/*
 * QUANTUM-SAFE SECURITY MIGRATION FRAMEWORK
 *
 * PostgreSQL-compatible implementation.
 * Includes cryptographic inventory, risk scoring,
 * migration recommendations, and assessment reporting.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS quantum_security;

CREATE TABLE IF NOT EXISTS quantum_security.crypto_assets (
    asset_id VARCHAR(50) PRIMARY KEY,

    asset_name VARCHAR(200) NOT NULL,

    algorithm VARCHAR(100) NOT NULL,

    asset_type VARCHAR(30) NOT NULL
        CHECK (
            asset_type IN (
                'KEY_EXCHANGE',
                'SIGNATURE',
                'ENCRYPTION',
                'HASH'
            )
        ),

    data_sensitivity VARCHAR(20) NOT NULL
        CHECK (
            data_sensitivity IN (
                'LOW',
                'MEDIUM',
                'HIGH',
                'CRITICAL'
            )
        ),

    data_lifetime_years INTEGER NOT NULL
        CHECK (data_lifetime_years >= 0),

    exposure VARCHAR(20) NOT NULL
        CHECK (
            exposure IN (
                'INTERNET',
                'INTERNAL',
                'ISOLATED'
            )
        ),

    migration_complexity INTEGER NOT NULL
        CHECK (migration_complexity BETWEEN 1 AND 5),

    replacement_available BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS quantum_security.migration_assessments (
    assessment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    asset_id VARCHAR(50) NOT NULL
        REFERENCES quantum_security.crypto_assets(asset_id)
        ON DELETE CASCADE,

    quantum_vulnerable BOOLEAN NOT NULL,

    hndl_risk BOOLEAN NOT NULL,

    migration_priority INTEGER NOT NULL
        CHECK (migration_priority BETWEEN 0 AND 100),

    recommendation TEXT NOT NULL,

    assessed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

/*
 * Inventory data.
 */

INSERT INTO quantum_security.crypto_assets (
    asset_id,
    asset_name,
    algorithm,
    asset_type,
    data_sensitivity,
    data_lifetime_years,
    exposure,
    migration_complexity,
    replacement_available
)
VALUES
(
    'CRYPTO-001',
    'External TLS Gateway',
    'RSA-2048',
    'KEY_EXCHANGE',
    'HIGH',
    15,
    'INTERNET',
    3,
    TRUE
),
(
    'CRYPTO-002',
    'Digital Signing Service',
    'ECDSA-P256',
    'SIGNATURE',
    'CRITICAL',
    20,
    'INTERNET',
    4,
    TRUE
),
(
    'CRYPTO-003',
    'Database Encryption',
    'AES-256',
    'ENCRYPTION',
    'HIGH',
    15,
    'INTERNAL',
    2,
    TRUE
),
(
    'CRYPTO-004',
    'Document Integrity',
    'SHA-256',
    'HASH',
    'MEDIUM',
    5,
    'INTERNAL',
    1,
    TRUE
),
(
    'CRYPTO-005',
    'Legacy VPN',
    'RSA-3072',
    'KEY_EXCHANGE',
    'HIGH',
    10,
    'INTERNET',
    5,
    TRUE
),
(
    'CRYPTO-006',
    'Offline Archive',
    'ECC-P384',
    'KEY_EXCHANGE',
    'CRITICAL',
    25,
    'ISOLATED',
    4,
    TRUE
)
ON CONFLICT (asset_id)
DO UPDATE SET
    asset_name = EXCLUDED.asset_name,
    algorithm = EXCLUDED.algorithm,
    asset_type = EXCLUDED.asset_type,
    data_sensitivity = EXCLUDED.data_sensitivity,
    data_lifetime_years = EXCLUDED.data_lifetime_years,
    exposure = EXCLUDED.exposure,
    migration_complexity = EXCLUDED.migration_complexity,
    replacement_available = EXCLUDED.replacement_available;

/*
 * Main migration assessment view.
 */

CREATE OR REPLACE VIEW quantum_security.migration_assessment AS

WITH classified AS (
    SELECT
        a.*,

        (
            UPPER(a.algorithm) IN (
                'RSA-2048',
                'RSA-3072',
                'ECDSA-P256',
                'ECC-P384',
                'ECDH-P256'
            )
        ) AS quantum_vulnerable,

        (
            a.data_sensitivity IN ('HIGH', 'CRITICAL')
            AND a.data_lifetime_years >= 5
        ) AS hndl_risk,

        CASE a.exposure
            WHEN 'INTERNET' THEN 30
            WHEN 'INTERNAL' THEN 20
            WHEN 'ISOLATED' THEN 10
        END AS exposure_score

    FROM quantum_security.crypto_assets a
),

scored AS (
    SELECT
        c.*,

        CASE
            WHEN quantum_vulnerable THEN
                GREATEST(
                    0,
                    LEAST(
                        100,
                        40
                        + LEAST(data_lifetime_years, 20) * 2
                        + exposure_score
                        + CASE
                            WHEN replacement_available THEN 10
                            ELSE 0
                          END
                        - migration_complexity * 3
                    )
                )
            ELSE 0
        END AS migration_priority

    FROM classified c
)

SELECT
    asset_id,
    asset_name,
    algorithm,
    asset_type,
    data_sensitivity,
    data_lifetime_years,
    exposure,
    quantum_vulnerable,
    hndl_risk,
    migration_priority,

    CASE
        WHEN algorithm IN (
            'RSA-2048',
            'RSA-3072',
            'ECDSA-P256',
            'ECC-P384',
            'ECDH-P256'
        ) AND asset_type = 'SIGNATURE'
        THEN 'ML-DSA (FIPS 204) or SLH-DSA (FIPS 205)'

        WHEN algorithm IN (
            'RSA-2048',
            'RSA-3072',
            'ECDSA-P256',
            'ECC-P384',
            'ECDH-P256'
        )
        THEN 'ML-KEM (FIPS 203), hybrid transition where appropriate'

        WHEN algorithm LIKE 'AES%'
        THEN 'Retain AES-256; review key management'

        WHEN algorithm LIKE 'SHA%'
        THEN 'Retain SHA-256; assess hash security requirements'

        ELSE 'Perform cryptographic assessment'
    END AS recommendation

FROM scored;

/*
 * Assessment execution.
 * Each execution creates a new historical assessment record.
 */

INSERT INTO quantum_security.migration_assessments (
    asset_id,
    quantum_vulnerable,
    hndl_risk,
    migration_priority,
    recommendation
)
SELECT
    asset_id,
    quantum_vulnerable,
    hndl_risk,
    migration_priority,
    recommendation
FROM quantum_security.migration_assessment;

/*
 * Detailed migration report.
 */

SELECT
    asset_id,
    asset_name,
    algorithm,
    quantum_vulnerable,
    hndl_risk,
    migration_priority,
    recommendation
FROM quantum_security.migration_assessment
ORDER BY
    migration_priority DESC,
    asset_id ASC;

/*
 * Summary statistics.
 */

SELECT
    COUNT(*) AS total_assets,

    COUNT(*) FILTER (
        WHERE quantum_vulnerable
    ) AS quantum_vulnerable_assets,

    COUNT(*) FILTER (
        WHERE hndl_risk
    ) AS hndl_risk_assets,

    COUNT(*) FILTER (
        WHERE quantum_vulnerable
          AND migration_priority >= 80
    ) AS critical_priority_assets

FROM quantum_security.migration_assessment;

/*
 * Migration queue.
 */

SELECT
    asset_id,
    asset_name,
    migration_priority,
    recommendation
FROM quantum_security.migration_assessment
WHERE quantum_vulnerable = TRUE
ORDER BY migration_priority DESC;

/*
 * Historical assessment tracking.
 */

SELECT
    asset_id,
    COUNT(*) AS assessment_count,
    MAX(assessed_at) AS last_assessment
FROM quantum_security.migration_assessments
GROUP BY asset_id
ORDER BY asset_id;

COMMIT;
