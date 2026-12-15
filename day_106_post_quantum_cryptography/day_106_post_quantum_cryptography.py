# 1. PYTHON 3
# File: pqc_fundamentals.py

"""
Post-Quantum Cryptography (PQC) Fundamentals Explorer.

Educational reference tool for identifying cryptographic algorithms,
their purposes, standardization status, and quantum-computing risks.

This program does not implement cryptographic operations.
"""

import argparse
import sys
from dataclasses import dataclass
from typing import Dict


@dataclass(frozen=True)
class Algorithm:
    name: str
    family: str
    purpose: str
    standard: str
    quantum_impact: str
    security_notes: str


ALGORITHMS = [
    Algorithm(
        "ML-KEM",
        "Lattice-based",
        "Key encapsulation mechanism",
        "NIST FIPS 203",
        "Designed to resist known quantum attacks",
        "Post-quantum key establishment; formerly CRYSTALS-Kyber."
    ),
    Algorithm(
        "ML-DSA",
        "Lattice-based",
        "Digital signatures",
        "NIST FIPS 204",
        "Designed to resist known quantum attacks",
        "Post-quantum signatures; formerly CRYSTALS-Dilithium."
    ),
    Algorithm(
        "SLH-DSA",
        "Hash-based",
        "Digital signatures",
        "NIST FIPS 205",
        "Designed to resist known quantum attacks",
        "Stateless hash-based signatures; formerly SPHINCS+."
    ),
    Algorithm(
        "RSA",
        "Integer factorization",
        "Encryption and digital signatures",
        "Classical cryptography",
        "Vulnerable to sufficiently capable quantum computers",
        "Shor's algorithm threatens RSA's factoring security."
    ),
    Algorithm(
        "ECDH",
        "Elliptic-curve cryptography",
        "Key agreement",
        "Classical cryptography",
        "Vulnerable to sufficiently capable quantum computers",
        "Shor's algorithm threatens elliptic-curve discrete logarithms."
    ),
    Algorithm(
        "ECDSA",
        "Elliptic-curve cryptography",
        "Digital signatures",
        "Classical cryptography",
        "Vulnerable to sufficiently capable quantum computers",
        "Requires migration to quantum-resistant signature schemes."
    ),
    Algorithm(
        "AES-256",
        "Symmetric cryptography",
        "Data encryption",
        "NIST FIPS 197",
        "Reduced effective security against idealized Grover search",
        "AES-256 provides a larger security margin against quantum search."
    ),
    Algorithm(
        "SHA-256",
        "Cryptographic hash",
        "Hashing and integrity verification",
        "NIST FIPS 180-4",
        "Reduced collision and preimage security margins",
        "Grover and quantum collision algorithms affect security analysis."
    ),
]

INDEX: Dict[str, Algorithm] = {
    algorithm.name.upper(): algorithm
    for algorithm in ALGORITHMS
}


def validate_name(name: str) -> str:
    if not isinstance(name, str):
        raise ValueError("Algorithm name must be a string.")

    normalized = name.strip().upper()

    if not normalized:
        raise ValueError("Algorithm name cannot be empty.")

    if len(normalized) > 40:
        raise ValueError("Algorithm name is too long.")

    return normalized


def get_algorithm(name: str) -> Algorithm:
    normalized = validate_name(name)

    if normalized not in INDEX:
        raise ValueError(
            f"Unknown algorithm: {normalized}. "
            "Use --list to see supported algorithms."
        )

    return INDEX[normalized]


def display_algorithm(algorithm: Algorithm) -> None:
    print("\n" + "=" * 65)
    print(f"Algorithm       : {algorithm.name}")
    print(f"Family          : {algorithm.family}")
    print(f"Purpose         : {algorithm.purpose}")
    print(f"Standard        : {algorithm.standard}")
    print(f"Quantum impact  : {algorithm.quantum_impact}")
    print(f"Security notes  : {algorithm.security_notes}")
    print("=" * 65)


def display_all() -> None:
    print("\nPOST-QUANTUM CRYPTOGRAPHY FUNDAMENTALS")
    print("-" * 65)

    for algorithm in ALGORITHMS:
        print(
            f"{algorithm.name:<12} "
            f"{algorithm.family:<28} "
            f"{algorithm.purpose}"
        )

    print("-" * 65)
    print(f"Total algorithms: {len(ALGORITHMS)}")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Explore post-quantum cryptography fundamentals."
    )

    parser.add_argument(
        "algorithm",
        nargs="?",
        help="Algorithm name, such as ML-KEM or RSA."
    )

    parser.add_argument(
        "--list",
        action="store_true",
        help="Display all supported algorithms."
    )

    args = parser.parse_args()

    try:
        if args.list:
            display_all()
            return 0

        if args.algorithm is None:
            parser.print_help()
            return 0

        algorithm = get_algorithm(args.algorithm)
        display_algorithm(algorithm)
        return 0

    except ValueError as error:
        print(f"Error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
