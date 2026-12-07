#!/usr/bin/env python3
"""
Logical Qubit Simulator: Physical Qubits vs Logical Qubits

Models:
- Physical qubits and their error characteristics.
- Logical qubits encoded using a repetition code.
- Bit-flip error detection and majority-vote correction.
- Syndrome extraction.
- Logical error probability.
- Encoding overhead and resource efficiency.
- Fault-tolerance thresholds.
- Monte Carlo error-rate experiments.

Uses only the Python standard library.
"""

from __future__ import annotations

import json
import math
import random
import statistics
from dataclasses import dataclass, asdict
from enum import Enum
from pathlib import Path
from typing import Optional


class QubitState(Enum):
    ZERO = "0"
    ONE = "1"


class ErrorType(Enum):
    NONE = "none"
    BIT_FLIP = "bit_flip"


@dataclass
class PhysicalQubit:
    qubit_id: int
    state: QubitState
    error_probability: float
    error: ErrorType = ErrorType.NONE

    def __post_init__(self):
        if self.qubit_id < 0:
            raise ValueError("Qubit ID cannot be negative.")
        if not 0 <= self.error_probability <= 1:
            raise ValueError("Error probability must be between 0 and 1.")

    def apply_noise(self, rng: random.Random) -> bool:
        """Apply a stochastic bit-flip channel."""
        if rng.random() < self.error_probability:
            self.state = (
                QubitState.ONE
                if self.state == QubitState.ZERO
                else QubitState.ZERO
            )
            self.error = ErrorType.BIT_FLIP
            return True

        self.error = ErrorType.NONE
        return False


@dataclass
class Syndrome:
    measurements: tuple[int, ...]
    detected: bool

    def __str__(self):
        return "".join(map(str, self.measurements))


@dataclass
class LogicalQubit:
    logical_id: int
    physical_qubits: list[PhysicalQubit]
    correction_count: int = 0

    def __post_init__(self):
        if self.logical_id < 0:
            raise ValueError("Logical qubit ID cannot be negative.")
        if len(self.physical_qubits) < 3:
            raise ValueError("Repetition encoding requires at least 3 qubits.")
        if len(self.physical_qubits) % 2 == 0:
            raise ValueError("Repetition code requires an odd number of qubits.")

    @property
    def code_distance(self) -> int:
        return len(self.physical_qubits)

    @property
    def minimum_correctable_errors(self) -> int:
        return (self.code_distance - 1) // 2

    @property
    def physical_qubit_count(self) -> int:
        return len(self.physical_qubits)

    def encoded_value(self) -> QubitState:
        """Determine the logical value using majority voting."""
        ones = sum(
            q.state == QubitState.ONE
            for q in self.physical_qubits
        )
        return (
            QubitState.ONE
            if ones > len(self.physical_qubits) // 2
            else QubitState.ZERO
        )

    def syndrome(self) -> Syndrome:
        """Compare neighboring physical qubits using parity checks."""
        measurements = tuple(
            int(
                self.physical_qubits[i].state
                != self.physical_qubits[i + 1].state
            )
            for i in range(len(self.physical_qubits) - 1)
        )
        return Syndrome(
            measurements=measurements,
            detected=any(measurements)
        )

    def correct_errors(self) -> bool:
        """
        Correct bit-flip errors by majority voting.

        Returns True when at least one physical bit is corrected.
        """
        before = [q.state for q in self.physical_qubits]
        logical_value = self.encoded_value()

        changed = False

        for qubit in self.physical_qubits:
            if qubit.state != logical_value:
                qubit.state = logical_value
                qubit.error = ErrorType.NONE
                changed = True

        if changed:
            self.correction_count += 1

        return changed

    def apply_noise(self, rng: random.Random) -> int:
        return sum(q.apply_noise(rng) for q in self.physical_qubits)

    def physical_error_count(self, expected: QubitState) -> int:
        return sum(q.state != expected for q in self.physical_qubits)

    def decode(self) -> QubitState:
        return self.encoded_value()


class QuantumRegister:
    def __init__(self, physical_error_probability: float, seed: int = 42):
        if not 0 <= physical_error_probability <= 1:
            raise ValueError("Invalid physical error probability.")

        self.error_probability = physical_error_probability
        self.rng = random.Random(seed)
        self.logical_qubits: list[LogicalQubit] = []
        self.next_physical_id = 0

    def encode(self, logical_value: QubitState, distance: int = 3) -> LogicalQubit:
        if distance < 3 or distance % 2 == 0:
            raise ValueError("Distance must be an odd integer >= 3.")

        physical = []

        for _ in range(distance):
            physical.append(
                PhysicalQubit(
                    qubit_id=self.next_physical_id,
                    state=logical_value,
                    error_probability=self.error_probability
                )
            )
            self.next_physical_id += 1

        logical = LogicalQubit(
            logical_id=len(self.logical_qubits),
            physical_qubits=physical
        )

        self.logical_qubits.append(logical)
        return logical

    def run_cycle(self, logical: LogicalQubit) -> dict:
        """Execute noise, syndrome measurement, and recovery."""
        original = logical.decode()

        introduced = logical.apply_noise(self.rng)
        syndrome = logical.syndrome()
        detected = syndrome.detected

        corrected = logical.correct_errors()
        final = logical.decode()

        return {
            "logical_id": logical.logical_id,
            "physical_errors_introduced": introduced,
            "syndrome": str(syndrome),
            "error_detected": detected,
            "correction_performed": corrected,
            "logical_value_before": original.value,
            "logical_value_after": final.value,
            "logical_value_preserved": original == final
        }


def theoretical_logical_error_rate(
    physical_error_rate: float,
    distance: int
) -> float:
    """
    Probability of majority failure for an odd-length repetition code.

    Assumes independent bit-flip errors and ideal correction.
    """
    if not 0 <= physical_error_rate <= 1:
        raise ValueError("Error rate must be between 0 and 1.")

    if distance < 1 or distance % 2 == 0:
        raise ValueError("Distance must be a positive odd integer.")

    threshold = distance // 2 + 1

    return sum(
        math.comb(distance, k)
        * physical_error_rate ** k
        * (1 - physical_error_rate) ** (distance - k)
        for k in range(threshold, distance + 1)
    )


def monte_carlo_experiment(
    physical_error_rate: float,
    distance: int,
    trials: int = 100_000,
    seed: int = 42
) -> dict:
    if trials <= 0:
        raise ValueError("Trials must be positive.")

    rng = random.Random(seed)
    failures = 0

    for _ in range(trials):
        errors = sum(
            rng.random() < physical_error_rate
            for _ in range(distance)
        )
        if errors > distance // 2:
            failures += 1

    measured = failures / trials

    return {
        "physical_error_rate": physical_error_rate,
        "code_distance": distance,
        "trials": trials,
        "logical_failures": failures,
        "measured_logical_error_rate": measured,
        "theoretical_logical_error_rate":
            theoretical_logical_error_rate(
                physical_error_rate, distance
            )
    }


def compare_encoding_overhead(distances: list[int]) -> list[dict]:
    results = []

    for distance in distances:
        results.append({
            "distance": distance,
            "physical_qubits_per_logical_qubit": distance,
            "correctable_bit_flip_errors": (distance - 1) // 2
        })

    return results


def run_tests():
    assert theoretical_logical_error_rate(0.0, 3) == 0.0
    assert theoretical_logical_error_rate(1.0, 3) == 1.0
    assert abs(
        theoretical_logical_error_rate(0.1, 3) - 0.028
    ) < 1e-10

    register = QuantumRegister(0.0)
    logical = register.encode(QubitState.ZERO, 3)

    logical.physical_qubits[0].state = QubitState.ONE
    assert logical.syndrome().detected
    assert logical.correct_errors()
    assert logical.decode() == QubitState.ZERO

    try:
        register.encode(QubitState.ZERO, 4)
        raise AssertionError("Even code distance should fail.")
    except ValueError:
        pass

    result = monte_carlo_experiment(0.1, 3, 1000)
    assert 0 <= result["measured_logical_error_rate"] <= 1

    print("All tests passed.")


def main():
    print("=" * 68)
    print("PHYSICAL QUBITS VS LOGICAL QUBITS")
    print("=" * 68)

    physical_error_rate = 0.01
    register = QuantumRegister(physical_error_rate, seed=42)

    logical = register.encode(QubitState.ZERO, distance=5)

    print("\n1. Logical qubit encoding")
    print(f"Logical qubit ID: {logical.logical_id}")
    print(f"Physical qubits: {logical.physical_qubit_count}")
    print(f"Code distance: {logical.code_distance}")
    print(
        "Correctable errors:",
        logical.minimum_correctable_errors
    )

    print("\n2. Physical qubit states before noise")
    print([q.state.value for q in logical.physical_qubits])

    print("\n3. Noise and error correction")
    for cycle in range(1, 6):
        result = register.run_cycle(logical)
        print(f"Cycle {cycle}: {result}")

    print("\n4. Theoretical logical error probabilities")

    rates = [0.001, 0.01, 0.05, 0.1]
    distances = [3, 5, 7, 9]

    for rate in rates:
        print(f"\nPhysical error rate: {rate:.3%}")
        for distance in distances:
            logical_rate = theoretical_logical_error_rate(
                rate, distance
            )
            print(
                f"Distance {distance}: "
                f"{logical_rate:.8%}"
            )

    print("\n5. Monte Carlo validation")
    for distance in distances:
        result = monte_carlo_experiment(
            physical_error_rate=0.01,
            distance=distance,
            trials=50_000,
            seed=distance
        )
        print(json.dumps(result, indent=2))

    print("\n6. Encoding overhead")
    print(json.dumps(
        compare_encoding_overhead(distances),
        indent=2
    ))

    print("\n7. Tests")
    run_tests()

    # Persist results without requiring third-party packages.
    report = {
        "physical_error_rate": physical_error_rate,
        "encoding": asdict(logical),
        "theoretical_rates": {
            str(d): theoretical_logical_error_rate(
                physical_error_rate, d
            )
            for d in distances
        }
    }

    output_path = Path("logical_qubit_report.json")
    temporary_path = output_path.with_suffix(".tmp")

    temporary_path.write_text(
        json.dumps(report, indent=2),
        encoding="utf-8"
    )
    temporary_path.replace(output_path)

    print(f"\nReport saved to {output_path.resolve()}")


if __name__ == "__main__":
    main()
