#!/usr/bin/env python3
"""
Quantum Attacks: Shor's Algorithm and Cryptographic Threat Assessment

Educational implementation of Shor's factoring workflow using classical
period finding. This demonstrates the mathematical post-processing of
Shor's algorithm, not an actual quantum computation.

Supports:
- RSA modulus validation
- Classical simulation of quantum order finding
- Greatest common divisor calculations
- Non-trivial factor extraction
- RSA totient calculation
- Private exponent recovery
- Cryptographic threat reporting
"""

from __future__ import annotations

import argparse
import math
import sys
from dataclasses import dataclass
from typing import Optional

MAX_MODULUS = 1_000_000_000
MAX_PERIOD_ITERATIONS = 1_000_000
MAX_BASE_ATTEMPTS = 64


@dataclass
class ThreatReport:
    modulus: int
    public_exponent: int
    factor_p: Optional[int]
    factor_q: Optional[int]
    period: Optional[int]
    totient: Optional[int]
    private_exponent: Optional[int]
    status: str
    explanation: str


def modular_power(base: int, exponent: int, modulus: int) -> int:
    """Calculate modular exponentiation efficiently."""
    if modulus <= 0 or exponent < 0:
        raise ValueError("Invalid modular exponentiation parameters.")

    result = 1
    base %= modulus

    while exponent:
        if exponent & 1:
            result = (result * base) % modulus

        base = (base * base) % modulus
        exponent >>= 1

    return result


def find_order(base: int, modulus: int) -> Optional[int]:
    """
    Find the multiplicative order of base modulo modulus.

    This uses classical iteration as an educational substitute
    for quantum period estimation.
    """
    value = 1

    for exponent in range(1, MAX_PERIOD_ITERATIONS + 1):
        value = (value * base) % modulus

        if value == 1:
            return exponent

    return None


def extended_gcd(a: int, b: int) -> tuple[int, int, int]:
    """Return gcd(a, b) and Bezout coefficients."""
    if b == 0:
        return a, 1, 0

    gcd_value, x1, y1 = extended_gcd(b, a % b)

    return gcd_value, y1, x1 - (a // b) * y1


def modular_inverse(value: int, modulus: int) -> Optional[int]:
    """Calculate a modular inverse when one exists."""
    gcd_value, x, _ = extended_gcd(value, modulus)

    if gcd_value != 1:
        return None

    return x % modulus


def extract_factors(
    base: int,
    period: int,
    modulus: int
) -> Optional[tuple[int, int]]:
    """Extract non-trivial factors from an even period."""
    if period <= 0 or period % 2 != 0:
        return None

    half_power = modular_power(base, period // 2, modulus)

    if half_power == modulus - 1:
        return None

    factor_a = math.gcd(half_power - 1, modulus)
    factor_b = math.gcd(half_power + 1, modulus)

    for factor in (factor_a, factor_b):
        if 1 < factor < modulus and modulus % factor == 0:
            return factor, modulus // factor

    return None


def factor_modulus(
    modulus: int
) -> tuple[Optional[int], Optional[int], Optional[int]]:
    """
    Demonstrate Shor's order-finding and factor-extraction stages.

    The search is deterministic and bounded for reproducibility.
    """
    if modulus < 4:
        raise ValueError("Modulus must be at least 4.")

    if modulus % 2 == 0:
        return 2, modulus // 2, None

    for base in range(2, min(modulus, MAX_BASE_ATTEMPTS + 2)):
        common = math.gcd(base, modulus)

        if 1 < common < modulus:
            return common, modulus // common, None

        if common != 1:
            continue

        period = find_order(base, modulus)

        if period is None:
            continue

        factors = extract_factors(base, period, modulus)

        if factors:
            p, q = factors
            return min(p, q), max(p, q), period

    return None, None, None


def assess_threat(modulus: int, public_exponent: int) -> ThreatReport:
    """Perform an educational RSA vulnerability assessment."""
    if not isinstance(modulus, int) or isinstance(modulus, bool):
        raise ValueError("Modulus must be an integer.")

    if not isinstance(public_exponent, int) or isinstance(public_exponent, bool):
        raise ValueError("Public exponent must be an integer.")

    if modulus < 4 or modulus > MAX_MODULUS:
        raise ValueError(
            f"Modulus must be between 4 and {MAX_MODULUS:,}."
        )

    if not 1 < public_exponent < modulus:
        raise ValueError("Public exponent must satisfy 1 < e < N.")

    if public_exponent % 2 == 0:
        raise ValueError("RSA public exponent must be odd.")

    p, q, period = factor_modulus(modulus)

    if p is None or q is None:
        return ThreatReport(
            modulus, public_exponent, None, None, period,
            None, None, "NOT_FACTORED",
            "No non-trivial factor was found within the configured "
            "search limits. This does not establish quantum resistance."
        )

    if p * q != modulus or p == q:
        raise ArithmeticError("Factorization validation failed.")

    phi = (p - 1) * (q - 1)

    private_exponent = modular_inverse(public_exponent, phi)

    if private_exponent is None:
        status = "INVALID_RSA_PARAMETERS"
        explanation = (
            "The modulus was factored, but the public exponent has "
            "no modular inverse modulo the RSA totient."
        )
    else:
        status = "RSA_KEY_COMPROMISED"
        explanation = (
            "The modulus was factored successfully. The RSA private "
            "exponent was recovered from the public parameters."
        )

    return ThreatReport(
        modulus, public_exponent, p, q, period,
        phi, private_exponent, status, explanation
    )


def print_report(report: ThreatReport) -> None:
    """Display the cryptographic threat assessment."""
    print("\n" + "=" * 60)
    print("QUANTUM CRYPTOGRAPHIC THREAT ASSESSMENT")
    print("=" * 60)

    print(f"RSA modulus (N):       {report.modulus}")
    print(f"Public exponent (e):   {report.public_exponent}")
    print(f"Assessment status:     {report.status}")

    if report.factor_p is not None:
        print(f"Factor p:              {report.factor_p}")
        print(f"Factor q:              {report.factor_q}")
        print(f"Calculated totient:    {report.totient}")

    if report.period is not None:
        print(f"Multiplicative order:  {report.period}")

    if report.private_exponent is not None:
        print(f"Private exponent (d):  {report.private_exponent}")

    print(f"\nExplanation: {report.explanation}")

    print("\nSECURITY RECOMMENDATION")
    print("-" * 60)
    print("1. Inventory RSA and other public-key cryptographic systems.")
    print("2. Identify long-lived encrypted data vulnerable to harvest-now,")
    print("   decrypt-later attacks.")
    print("3. Plan migration to standardized post-quantum cryptography.")
    print("4. Evaluate ML-KEM for key establishment and ML-DSA for signatures.")
    print("5. Maintain cryptographic agility and test migration procedures.")
    print("6. Do not interpret failure of this classical demonstration")
    print("   as evidence of quantum resistance.")

    print("=" * 60)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Educational Shor algorithm threat assessment."
    )

    parser.add_argument(
        "--modulus",
        type=int,
        default=15,
        help="RSA modulus N (default: 15)."
    )

    parser.add_argument(
        "--exponent",
        type=int,
        default=3,
        help="RSA public exponent e (default: 3)."
    )

    args = parser.parse_args()

    try:
        report = assess_threat(args.modulus, args.exponent)
        print_report(report)

    except (ValueError, ArithmeticError) as error:
        print(f"Error: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
