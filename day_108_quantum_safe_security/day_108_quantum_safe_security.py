#!/usr/bin/env python3
"""
Quantum-Safe Security Migration and Prioritization Engine.

Evaluates cryptographic assets, identifies quantum-vulnerable
algorithms, calculates migration priorities, and recommends
post-quantum cryptographic replacements.
"""

from dataclasses import dataclass
from typing import List


@dataclass(frozen=True)
class CryptoAsset:
    asset_id: str
    name: str
    algorithm: str
    asset_type: str
    data_sensitivity: str
    data_lifetime_years: int
    exposure: str
    migration_complexity: int
    replacement_available: bool


ASSETS = [
    CryptoAsset(
        "CRYPTO-001", "External TLS Gateway", "RSA-2048",
        "KEY_EXCHANGE", "HIGH", 15, "INTERNET", 3, True
    ),
    CryptoAsset(
        "CRYPTO-002", "Digital Signing Service", "ECDSA-P256",
        "SIGNATURE", "CRITICAL", 20, "INTERNET", 4, True
    ),
    CryptoAsset(
        "CRYPTO-003", "Database Encryption", "AES-256",
        "ENCRYPTION", "HIGH", 15, "INTERNAL", 2, True
    ),
    CryptoAsset(
        "CRYPTO-004", "Document Integrity", "SHA-256",
        "HASH", "MEDIUM", 5, "INTERNAL", 1, True
    ),
    CryptoAsset(
        "CRYPTO-005", "Legacy VPN", "RSA-3072",
        "KEY_EXCHANGE", "HIGH", 10, "INTERNET", 5, True
    ),
    CryptoAsset(
        "CRYPTO-006", "Offline Archive", "ECC-P384",
        "KEY_EXCHANGE", "CRITICAL", 25, "ISOLATED", 4, True
    ),
]

QUANTUM_VULNERABLE = {
    "RSA-2048",
    "RSA-3072",
    "ECDSA-P256",
    "ECC-P384",
    "ECDH-P256",
}

EXPOSURE_SCORES = {
    "INTERNET": 30,
    "INTERNAL": 20,
    "ISOLATED": 10,
}

VALID_SENSITIVITY = {"LOW", "MEDIUM", "HIGH", "CRITICAL"}
VALID_EXPOSURE = set(EXPOSURE_SCORES)


def validate_asset(asset: CryptoAsset) -> None:
    if not asset.asset_id or not asset.name:
        raise ValueError("Asset ID and name are required.")

    if asset.data_lifetime_years < 0:
        raise ValueError("Data lifetime cannot be negative.")

    if not 1 <= asset.migration_complexity <= 5:
        raise ValueError("Migration complexity must be between 1 and 5.")

    if asset.exposure not in VALID_EXPOSURE:
        raise ValueError(f"Invalid exposure: {asset.exposure}")

    if asset.data_sensitivity not in VALID_SENSITIVITY:
        raise ValueError("Invalid data sensitivity.")

    if not asset.algorithm:
        raise ValueError("Cryptographic algorithm is required.")


def is_quantum_vulnerable(asset: CryptoAsset) -> bool:
    return asset.algorithm.upper() in QUANTUM_VULNERABLE


def calculate_priority(asset: CryptoAsset) -> int:
    vulnerable = is_quantum_vulnerable(asset)

    if not vulnerable:
        return 0

    score = (
        40
        + min(asset.data_lifetime_years, 20) * 2
        + EXPOSURE_SCORES[asset.exposure]
        + (10 if asset.replacement_available else 0)
        - asset.migration_complexity * 3
    )

    return max(0, min(score, 100))


def get_recommendation(asset: CryptoAsset) -> str:
    if asset.algorithm.upper() in {
        "RSA-2048", "RSA-3072", "ECDSA-P256", "ECC-P384", "ECDH-P256"
    }:
        if asset.asset_type == "SIGNATURE":
            return "ML-DSA (FIPS 204) or SLH-DSA (FIPS 205)"
        return "ML-KEM (FIPS 203), preferably hybrid during transition"

    if asset.algorithm.upper().startswith("AES"):
        return "Retain AES-256; review key management and implementation"

    if asset.algorithm.upper().startswith("SHA"):
        return "Retain SHA-256; assess hash security requirements"

    return "Perform cryptographic assessment and select an approved alternative"


def requires_hndl_protection(asset: CryptoAsset) -> bool:
    return (
        asset.data_sensitivity in {"HIGH", "CRITICAL"}
        and asset.data_lifetime_years >= 5
    )


def assess_asset(asset: CryptoAsset) -> dict:
    validate_asset(asset)

    vulnerable = is_quantum_vulnerable(asset)

    return {
        "id": asset.asset_id,
        "name": asset.name,
        "algorithm": asset.algorithm,
        "quantum_vulnerable": vulnerable,
        "hndl_risk": requires_hndl_protection(asset),
        "priority": calculate_priority(asset),
        "recommendation": get_recommendation(asset),
    }


def run_assessment() -> None:
    print("=" * 90)
    print("QUANTUM-SAFE SECURITY MIGRATION ASSESSMENT")
    print("=" * 90)

    results = [assess_asset(asset) for asset in ASSETS]

    results.sort(
        key=lambda result: result["priority"],
        reverse=True
    )

    for result in results:
        print(f"\nAsset: {result['name']}")
        print(f"ID: {result['id']}")
        print(f"Current algorithm: {result['algorithm']}")
        print(f"Quantum vulnerable: {'YES' if result['quantum_vulnerable'] else 'NO'}")
        print(f"Harvest-now-decrypt-later risk: {'YES' if result['hndl_risk'] else 'NO'}")
        print(f"Migration priority: {result['priority']}/100")
        print(f"Recommendation: {result['recommendation']}")

    vulnerable_count = sum(
        result["quantum_vulnerable"] for result in results
    )

    hndl_count = sum(
        result["hndl_risk"] for result in results
    )

    print("\n" + "=" * 90)
    print("ASSESSMENT SUMMARY")
    print("=" * 90)
    print(f"Total assets: {len(results)}")
    print(f"Quantum-vulnerable assets: {vulnerable_count}")
    print(f"Assets requiring HNDL protection: {hndl_count}")
    print(f"Assets requiring migration: {vulnerable_count}")

    print("\nMigration strategy:")
    print("1. Discover and inventory cryptographic assets.")
    print("2. Prioritize long-lived sensitive information.")
    print("3. Replace vulnerable public-key cryptography.")
    print("4. Introduce hybrid cryptographic deployments where appropriate.")
    print("5. Validate interoperability and security.")
    print("6. Monitor cryptographic dependencies and implementation changes.")


if __name__ == "__main__":
    try:
        run_assessment()
    except (ValueError, TypeError) as error:
        print(f"Assessment failed: {error}")
