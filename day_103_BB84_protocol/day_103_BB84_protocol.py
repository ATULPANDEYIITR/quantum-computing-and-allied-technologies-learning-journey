#!/usr/bin/env python3
"""
BB84 Quantum Key Distribution Simulator.

Educational simulation of Alice, Bob, and an optional intercept-resend
eavesdropper (Eve). Uses Python's secrets module for secure randomness.
"""

import argparse
import secrets
from typing import List, Dict, Any


def random_bit() -> int:
    return secrets.randbelow(2)


def random_basis() -> str:
    return "Z" if random_bit() == 0 else "X"


def measure(
    prepared_bit: int,
    prepared_basis: str,
    measurement_basis: str
) -> int:
    """Measure a quantum state in the selected basis."""
    if prepared_basis == measurement_basis:
        return prepared_bit
    return random_bit()


def simulate_bb84(
    rounds: int,
    eve_probability: float,
    sample_rate: float
) -> Dict[str, Any]:

    if not isinstance(rounds, int) or isinstance(rounds, bool):
        raise ValueError("Rounds must be an integer.")

    if rounds < 1 or rounds > 1_000_000:
        raise ValueError("Rounds must be between 1 and 1,000,000.")

    if not 0 <= eve_probability <= 1:
        raise ValueError("Eve probability must be between 0 and 1.")

    if not 0 < sample_rate < 1:
        raise ValueError("Sample rate must be between 0 and 1.")

    alice_bits = [random_bit() for _ in range(rounds)]
    alice_bases = [random_basis() for _ in range(rounds)]
    bob_bases = [random_basis() for _ in range(rounds)]

    bob_bits = []
    intercepted = 0

    for i in range(rounds):
        bit = alice_bits[i]
        basis = alice_bases[i]

        if secrets.randbelow(10**9) < int(eve_probability * 10**9):
            intercepted += 1

            eve_basis = random_basis()
            eve_bit = measure(bit, basis, eve_basis)

            # Eve resends a state prepared in her measurement basis.
            bit = eve_bit
            basis = eve_basis

        bob_bit = measure(bit, basis, bob_bases[i])
        bob_bits.append(bob_bit)

    # Sifting: retain positions where Alice and Bob used the same basis.
    sifted_positions = [
        i for i in range(rounds)
        if alice_bases[i] == bob_bases[i]
    ]

    if len(sifted_positions) < 2:
        raise ValueError(
            "Insufficient matching bases. Increase the number of rounds."
        )

    # Randomly select positions for error estimation.
    shuffled_positions = sifted_positions.copy()

    for i in range(len(shuffled_positions) - 1, 0, -1):
        j = secrets.randbelow(i + 1)
        shuffled_positions[i], shuffled_positions[j] = (
            shuffled_positions[j],
            shuffled_positions[i]
        )

    sample_size = max(1, int(len(sifted_positions) * sample_rate))
    sample_size = min(sample_size, len(sifted_positions) - 1)

    sample_positions = set(shuffled_positions[:sample_size])

    errors = sum(
        alice_bits[i] != bob_bits[i]
        for i in sample_positions
    )

    qber = errors / sample_size

    # Exclude publicly compared bits from the remaining key.
    final_positions = [
        i for i in sifted_positions
        if i not in sample_positions
    ]

    final_key = "".join(str(alice_bits[i]) for i in final_positions)

    return {
        "transmitted": rounds,
        "intercepted": intercepted,
        "sifted": len(sifted_positions),
        "sample_size": sample_size,
        "errors": errors,
        "qber": qber,
        "secure_status": qber < 0.11,
        "alice_key": final_key,
        "bob_key": "".join(str(bob_bits[i]) for i in final_positions),
    }


def main():
    parser = argparse.ArgumentParser(
        description="BB84 Quantum Key Distribution Simulator"
    )

    parser.add_argument(
        "--rounds", type=int, default=1000,
        help="Number of transmitted quantum bits."
    )

    parser.add_argument(
        "--eve", type=float, default=0.0,
        help="Probability of Eve intercepting a transmission."
    )

    parser.add_argument(
        "--sample-rate", type=float, default=0.20,
        help="Fraction of sifted bits used for error estimation."
    )

    args = parser.parse_args()

    try:
        result = simulate_bb84(
            args.rounds,
            args.eve,
            args.sample_rate
        )

        print("\n========== BB84 SIMULATION ==========")
        print(f"Transmitted bits : {result['transmitted']}")
        print(f"Eve interceptions: {result['intercepted']}")
        print(f"Sifted bits      : {result['sifted']}")
        print(f"Tested bits      : {result['sample_size']}")
        print(f"Detected errors  : {result['errors']}")
        print(f"QBER             : {result['qber']:.4%}")
        print(
            "Security status  :",
            "PASS (threshold check only)"
            if result["secure_status"]
            else "FAIL (abort recommended)"
        )

        print("\nAlice's remaining key:", result["alice_key"])
        print("Bob's remaining key  :", result["bob_key"])

        if result["alice_key"] != result["bob_key"]:
            print("WARNING: Remaining keys do not match.")

        print("=====================================")

    except (ValueError, OverflowError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
