#!/usr/bin/env python3
"""E91 Entanglement-Based Quantum Key Distribution Simulator.

Educational simulation of:
- Singlet-state measurement correlations
- Alice and Bob basis selection
- Key sifting
- CHSH Bell inequality testing
- Sample-based quantum bit error rate estimation

This simulator does not implement a complete production QKD security proof.
"""

import argparse
import json
import math
import random
import sys
from collections import defaultdict
from typing import Dict, List, Tuple


ALICE_BASES = (0.0, 45.0)
BOB_BASES = (22.5, 67.5, 90.0)


def validate_parameters(
    rounds: int,
    visibility: float,
    sample_fraction: float,
    seed: int,
) -> None:
    if not isinstance(rounds, int) or isinstance(rounds, bool):
        raise ValueError("Rounds must be an integer.")

    if not 100 <= rounds <= 10_000_000:
        raise ValueError("Rounds must be between 100 and 10,000,000.")

    if not math.isfinite(visibility) or not 0.0 <= visibility <= 1.0:
        raise ValueError("Visibility must be between 0 and 1.")

    if not math.isfinite(sample_fraction):
        raise ValueError("Sample fraction must be finite.")

    if not 0.05 <= sample_fraction <= 0.50:
        raise ValueError("Sample fraction must be between 0.05 and 0.50.")

    if not isinstance(seed, int) or isinstance(seed, bool):
        raise ValueError("Seed must be an integer.")

    if not 0 <= seed <= 2**32 - 1:
        raise ValueError("Seed must be an unsigned 32-bit integer.")


def correlation(alice_angle: float, bob_angle: float, visibility: float) -> float:
    """Calculate the noisy singlet-state correlation."""
    return -visibility * math.cos(
        math.radians(2.0 * (alice_angle - bob_angle))
    )


def simulate_measurement(
    alice_angle: float,
    bob_angle: float,
    visibility: float,
    rng: random.Random,
) -> Tuple[int, int]:
    """Generate correlated binary measurement outcomes."""
    alice_bit = rng.randint(0, 1)

    expected_correlation = correlation(
        alice_angle, bob_angle, visibility
    )

    probability_equal = (1.0 + expected_correlation) / 2.0

    bob_bit = (
        alice_bit
        if rng.random() < probability_equal
        else 1 - alice_bit
    )

    return alice_bit, bob_bit


def safe_error_rate(errors: int, total: int):
    if total == 0:
        return None

    return errors / total


def simulate_e91(
    rounds: int,
    visibility: float = 1.0,
    sample_fraction: float = 0.20,
    seed: int = 42,
) -> Dict:
    validate_parameters(rounds, visibility, sample_fraction, seed)

    rng = random.Random(seed)

    key_rounds: List[Tuple[int, int]] = []
    bell_data = defaultdict(lambda: [0, 0])

    for _ in range(rounds):
        alice_angle = rng.choice(ALICE_BASES)
        bob_angle = rng.choice(BOB_BASES)

        alice_bit, bob_bit = simulate_measurement(
            alice_angle,
            bob_angle,
            visibility,
            rng,
        )

        if alice_angle == 0.0 and bob_angle == 90.0:
            key_rounds.append((alice_bit, bob_bit))
        else:
            pair = (alice_angle, bob_angle)
            bell_data[pair][0] += 1
            bell_data[pair][1] += (
                1 if alice_bit == bob_bit else -1
            )

    # Estimate CHSH correlations from Bell-test rounds.
    settings = [
        (0.0, 22.5),
        (0.0, 67.5),
        (45.0, 22.5),
        (45.0, 67.5),
    ]

    correlations = {}
    insufficient_settings = []

    for alice_angle, bob_angle in settings:
        count, signed_sum = bell_data[(alice_angle, bob_angle)]

        name = f"A{alice_angle:g}_B{bob_angle:g}"

        if count == 0:
            correlations[name] = None
            insufficient_settings.append(name)
        else:
            correlations[name] = signed_sum / count

    if insufficient_settings:
        chsh_value = None
        bell_violation = False
    else:
        e00 = correlations["A0_B22.5"]
        e01 = correlations["A0_B67.5"]
        e10 = correlations["A45_B22.5"]
        e11 = correlations["A45_B67.5"]

        chsh_value = abs(e00 - e01 + e10 + e11)
        bell_violation = chsh_value > 2.0

    # Randomly select key bits for public error estimation.
    key_count = len(key_rounds)

    sample_count = min(
        key_count,
        int(key_count * sample_fraction),
    )

    sample_indices = set(
        rng.sample(range(key_count), sample_count)
    ) if sample_count else set()

    sample_errors = 0
    remaining_alice = []
    remaining_bob = []

    for index, (alice_bit, bob_bit) in enumerate(key_rounds):
        if index in sample_indices:
            if alice_bit != bob_bit:
                sample_errors += 1
        else:
            remaining_alice.append(alice_bit)
            remaining_bob.append(bob_bit)

    qber = safe_error_rate(sample_errors, sample_count)

    remaining_errors = sum(
        a != b
        for a, b in zip(remaining_alice, remaining_bob)
    )

    remaining_qber = safe_error_rate(
        remaining_errors,
        len(remaining_alice),
    )

    return {
        "protocol": "E91",
        "description": "Entanglement-based quantum key distribution",
        "parameters": {
            "rounds": rounds,
            "visibility": visibility,
            "sample_fraction": sample_fraction,
            "seed": seed,
        },
        "statistics": {
            "total_rounds": rounds,
            "key_rounds": key_count,
            "bell_test_rounds": rounds - key_count,
            "disclosed_key_sample": sample_count,
            "remaining_raw_key_bits": len(remaining_alice),
        },
        "bell_test": {
            "correlations": correlations,
            "chsh_value": chsh_value,
            "classical_limit": 2.0,
            "quantum_maximum": 2.0 * math.sqrt(2.0),
            "bell_inequality_violated": bell_violation,
            "insufficient_settings": insufficient_settings,
        },
        "key_analysis": {
            "sample_errors": sample_errors,
            "estimated_qber": qber,
            "remaining_errors": remaining_errors,
            "remaining_qber": remaining_qber,
            "alice_raw_key": "".join(map(str, remaining_alice)),
            "bob_raw_key": "".join(map(str, remaining_bob)),
            "raw_keys_match": remaining_alice == remaining_bob,
        },
        "security_notice": (
            "Educational simulation only. CHSH violation and QBER "
            "are not sufficient to establish composable security. "
            "Error correction, authentication, finite-key analysis, "
            "and privacy amplification are not implemented."
        ),
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Simulate the E91 entanglement-based QKD protocol."
    )

    parser.add_argument("--rounds", type=int, default=100000)
    parser.add_argument("--visibility", type=float, default=1.0)
    parser.add_argument("--sample", type=float, default=0.20)
    parser.add_argument("--seed", type=int, default=42)

    args = parser.parse_args()

    try:
        result = simulate_e91(
            rounds=args.rounds,
            visibility=args.visibility,
            sample_fraction=args.sample,
            seed=args.seed,
        )

        print(json.dumps(result, indent=2))
        return 0

    except (ValueError, OverflowError) as exc:
        print(f"Input error: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
