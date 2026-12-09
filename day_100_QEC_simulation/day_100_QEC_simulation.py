#!/usr/bin/env python3
"""
Quantum Error Correction (QEC) Simulation
Three-qubit repetition code for correcting independent bit-flip errors.

Demonstrates:
- Logical qubit encoding
- Physical qubit representation
- Pauli-X bit-flip noise
- Syndrome extraction using parity checks
- Error identification and correction
- Logical failure detection
- Monte Carlo simulation
- Error-rate comparison
- Reproducible experiments
"""

from __future__ import annotations

import argparse
import math
import random
import statistics
import unittest
from dataclasses import dataclass
from enum import Enum
from typing import Optional


class LogicalBit(Enum):
    ZERO = 0
    ONE = 1


class ErrorLocation(Enum):
    NONE = "none"
    QUBIT_0 = "qubit_0"
    QUBIT_1 = "qubit_1"
    QUBIT_2 = "qubit_2"
    MULTIPLE = "multiple"


@dataclass(frozen=True)
class Syndrome:
    """Two parity measurements identifying a single bit-flip error."""

    parity_01: int
    parity_12: int

    def __post_init__(self) -> None:
        if self.parity_01 not in (0, 1):
            raise ValueError("Invalid first parity.")
        if self.parity_12 not in (0, 1):
            raise ValueError("Invalid second parity.")

    @property
    def error_position(self) -> Optional[int]:
        mapping = {
            (0, 0): None,
            (1, 0): 0,
            (1, 1): 1,
            (0, 1): 2,
        }
        return mapping[(self.parity_01, self.parity_12)]


@dataclass
class SimulationResult:
    original: int
    noisy: tuple[int, int, int]
    syndrome: Syndrome
    corrected: tuple[int, int, int]
    decoded: int
    actual_errors: int
    correction_applied: Optional[int]
    success: bool


@dataclass(frozen=True)
class ExperimentReport:
    trials: int
    physical_error_rate: float
    logical_errors: int
    logical_error_rate: float
    correction_successes: int


class ThreeQubitRepetitionCode:
    """
    Classical representation of the bit-flip repetition code.

    Quantum interpretation:
        |0_L> = |000>
        |1_L> = |111>

    Stabilizer generators:
        Z0 Z1
        Z1 Z2

    Their measurement outcomes correspond to the two parity checks.

    This model tracks computational-basis bit flips. It does not
    simulate amplitudes, phases, entanglement, or quantum measurement.
    """

    QUBIT_COUNT = 3

    @staticmethod
    def validate_bit(value: int) -> None:
        if value not in (0, 1):
            raise ValueError("A qubit value must be 0 or 1.")

    @classmethod
    def encode(cls, logical_bit: int) -> tuple[int, int, int]:
        cls.validate_bit(logical_bit)
        return (logical_bit,) * cls.QUBIT_COUNT

    @classmethod
    def apply_noise(
        cls,
        qubits: tuple[int, int, int],
        error_rate: float,
        rng: random.Random,
    ) -> tuple[tuple[int, int, int], int]:
        cls.validate_qubits(qubits)
        cls.validate_probability(error_rate)

        noisy = list(qubits)
        error_count = 0

        for index in range(cls.QUBIT_COUNT):
            if rng.random() < error_rate:
                noisy[index] ^= 1
                error_count += 1

        return tuple(noisy), error_count

    @classmethod
    def validate_qubits(cls, qubits: tuple[int, ...]) -> None:
        if len(qubits) != cls.QUBIT_COUNT:
            raise ValueError("Exactly three qubits are required.")

        for qubit in qubits:
            cls.validate_bit(qubit)

    @staticmethod
    def validate_probability(probability: float) -> None:
        if not math.isfinite(probability):
            raise ValueError("Probability must be finite.")

        if not 0.0 <= probability <= 1.0:
            raise ValueError("Probability must be between 0 and 1.")

    @classmethod
    def extract_syndrome(
        cls,
        qubits: tuple[int, int, int],
    ) -> Syndrome:
        cls.validate_qubits(qubits)

        return Syndrome(
            parity_01=qubits[0] ^ qubits[1],
            parity_12=qubits[1] ^ qubits[2],
        )

    @classmethod
    def correct(
        cls,
        qubits: tuple[int, int, int],
        syndrome: Syndrome,
    ) -> tuple[tuple[int, int, int], Optional[int]]:
        cls.validate_qubits(qubits)

        corrected = list(qubits)
        error_position = syndrome.error_position

        if error_position is not None:
            corrected[error_position] ^= 1

        return tuple(corrected), error_position

    @classmethod
    def decode(cls, qubits: tuple[int, int, int]) -> int:
        """
        Decode by majority vote.

        This is appropriate for the repetition code's computational
        basis representation.
        """
        cls.validate_qubits(qubits)
        return int(sum(qubits) >= 2)

    @classmethod
    def simulate(
        cls,
        logical_bit: int,
        error_rate: float,
        rng: random.Random,
    ) -> SimulationResult:
        cls.validate_bit(logical_bit)

        encoded = cls.encode(logical_bit)

        noisy, error_count = cls.apply_noise(
            encoded,
            error_rate,
            rng,
        )

        syndrome = cls.extract_syndrome(noisy)

        corrected, position = cls.correct(
            noisy,
            syndrome,
        )

        decoded = cls.decode(corrected)

        return SimulationResult(
            original=logical_bit,
            noisy=noisy,
            syndrome=syndrome,
            corrected=corrected,
            decoded=decoded,
            actual_errors=error_count,
            correction_applied=position,
            success=decoded == logical_bit,
        )


class MonteCarloExperiment:
    """Runs reproducible independent QEC trials."""

    def __init__(self, seed: int = 42) -> None:
        self.rng = random.Random(seed)
        self.code = ThreeQubitRepetitionCode()

    def run(
        self,
        trials: int,
        error_rate: float,
        logical_bit: int = 0,
    ) -> ExperimentReport:
        if not isinstance(trials, int) or isinstance(trials, bool):
            raise ValueError("Trial count must be an integer.")

        if trials <= 0:
            raise ValueError("Trial count must be positive.")

        self.code.validate_bit(logical_bit)
        self.code.validate_probability(error_rate)

        failures = 0
        correction_successes = 0

        for _ in range(trials):
            result = self.code.simulate(
                logical_bit,
                error_rate,
                self.rng,
            )

            if not result.success:
                failures += 1

            if result.correction_applied is not None:
                correction_successes += 1

        return ExperimentReport(
            trials=trials,
            physical_error_rate=error_rate,
            logical_errors=failures,
            logical_error_rate=failures / trials,
            correction_successes=correction_successes,
        )


def theoretical_logical_error_rate(p: float) -> float:
    """
    Probability that at least two of three qubits flip.

    P(logical failure) = 3p²(1-p) + p³
                       = 3p² - 2p³
    """
    ThreeQubitRepetitionCode.validate_probability(p)
    return 3 * p**2 - 2 * p**3


def display_result(result: SimulationResult) -> None:
    print("\nSingle QEC execution")
    print("-" * 48)
    print(f"Original logical bit : {result.original}")
    print(f"Noisy physical qubits : {result.noisy}")
    print(
        "Syndrome              : "
        f"({result.syndrome.parity_01}, "
        f"{result.syndrome.parity_12})"
    )
    print(f"Actual bit flips      : {result.actual_errors}")
    print(f"Correction position   : {result.correction_applied}")
    print(f"Corrected qubits      : {result.corrected}")
    print(f"Decoded logical bit   : {result.decoded}")
    print(f"Correction successful : {result.success}")


def display_report(report: ExperimentReport) -> None:
    theoretical = theoretical_logical_error_rate(
        report.physical_error_rate
    )

    print("\nMonte Carlo experiment")
    print("-" * 48)
    print(f"Trials                : {report.trials}")
    print(f"Physical error rate   : {report.physical_error_rate:.5f}")
    print(f"Logical failures      : {report.logical_errors}")
    print(f"Observed logical rate : {report.logical_error_rate:.6f}")
    print(f"Theoretical rate      : {theoretical:.6f}")
    print(f"Corrections applied   : {report.correction_successes}")


def compare_error_rates(
    trials: int,
    seed: int,
) -> None:
    print("\nPhysical versus logical error rates")
    print("-" * 72)
    print(
        f"{'Physical p':<15}"
        f"{'Observed':<18}"
        f"{'Theoretical':<18}"
        f"{'Improvement':<15}"
    )

    for index, p in enumerate((0.001, 0.01, 0.05, 0.10, 0.15, 0.20, 0.30)):
        experiment = MonteCarloExperiment(seed + index)

        report = experiment.run(
            trials=trials,
            error_rate=p,
        )

        theoretical = theoretical_logical_error_rate(p)
        improvement = (
            report.logical_error_rate / p if p > 0 else 0.0
        )

        print(
            f"{p:<15.3f}"
            f"{report.logical_error_rate:<18.6f}"
            f"{theoretical:<18.6f}"
            f"{improvement:<15.4f}"
        )


class QECTests(unittest.TestCase):

    def test_encoding(self) -> None:
        self.assertEqual(
            ThreeQubitRepetitionCode.encode(0),
            (0, 0, 0),
        )
        self.assertEqual(
            ThreeQubitRepetitionCode.encode(1),
            (1, 1, 1),
        )

    def test_single_error_correction(self) -> None:
        for position in range(3):
            original = [0, 0, 0]
            original[position] ^= 1
            noisy = tuple(original)

            syndrome = ThreeQubitRepetitionCode.extract_syndrome(noisy)
            corrected, detected = ThreeQubitRepetitionCode.correct(
                noisy,
                syndrome,
            )

            self.assertEqual(detected, position)
            self.assertEqual(corrected, (0, 0, 0))

    def test_two_errors_cannot_be_corrected(self) -> None:
        noisy = (1, 1, 0)

        syndrome = ThreeQubitRepetitionCode.extract_syndrome(noisy)
        corrected, _ = ThreeQubitRepetitionCode.correct(
            noisy,
            syndrome,
        )

        self.assertNotEqual(
            ThreeQubitRepetitionCode.decode(corrected),
            0,
        )

    def test_no_error(self) -> None:
        syndrome = ThreeQubitRepetitionCode.extract_syndrome(
            (1, 1, 1)
        )

        self.assertIsNone(syndrome.error_position)

    def test_theoretical_probability(self) -> None:
        self.assertAlmostEqual(
            theoretical_logical_error_rate(0.1),
            0.028,
        )

    def test_invalid_probability(self) -> None:
        with self.assertRaises(ValueError):
            theoretical_logical_error_rate(1.5)

    def test_invalid_qubit(self) -> None:
        with self.assertRaises(ValueError):
            ThreeQubitRepetitionCode.encode(2)

    def test_invalid_length(self) -> None:
        with self.assertRaises(ValueError):
            ThreeQubitRepetitionCode.validate_qubits((0, 1))

    def test_zero_noise(self) -> None:
        report = MonteCarloExperiment(42).run(100, 0.0)
        self.assertEqual(report.logical_errors, 0)

    def test_maximum_noise(self) -> None:
        report = MonteCarloExperiment(42).run(100, 1.0)
        self.assertEqual(report.logical_errors, 100)

    def test_deterministic_experiment(self) -> None:
        first = MonteCarloExperiment(123).run(1000, 0.1)
        second = MonteCarloExperiment(123).run(1000, 0.1)

        self.assertEqual(first, second)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Three-qubit quantum bit-flip error-correction simulation."
    )

    parser.add_argument(
        "--trials",
        type=int,
        default=10000,
        help="Number of Monte Carlo trials.",
    )

    parser.add_argument(
        "--error-rate",
        type=float,
        default=0.10,
        help="Independent physical bit-flip probability.",
    )

    parser.add_argument(
        "--logical-bit",
        type=int,
        choices=(0, 1),
        default=0,
        help="Logical input bit.",
    )

    parser.add_argument(
        "--seed",
        type=int,
        default=42,
        help="Random seed.",
    )

    parser.add_argument(
        "--test",
        action="store_true",
        help="Run built-in unit tests.",
    )

    args = parser.parse_args()

    try:
        if args.test:
            unittest.main(
                argv=["qec_simulation"],
                exit=False,
            )
            return

        code = ThreeQubitRepetitionCode()
        rng = random.Random(args.seed)

        result = code.simulate(
            args.logical_bit,
            args.error_rate,
            rng,
        )

        display_result(result)

        report = MonteCarloExperiment(args.seed).run(
            trials=args.trials,
            error_rate=args.error_rate,
            logical_bit=args.logical_bit,
        )

        display_report(report)

        compare_error_rates(
            trials=args.trials,
            seed=args.seed,
        )

    except (ValueError, OverflowError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
