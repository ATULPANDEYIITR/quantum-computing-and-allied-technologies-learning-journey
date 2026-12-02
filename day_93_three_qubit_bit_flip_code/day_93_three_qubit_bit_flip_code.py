#!/usr/bin/env python3
"""
Three-Qubit Bit-Flip Quantum Error Correction Code

Implements:
- Three-qubit logical encoding
- Pauli-X bit-flip errors
- Ancilla-free syndrome extraction
- Error identification and correction
- Logical state verification
- Single-qubit and multiple-qubit error experiments
- Error-correction performance analysis
- Repeated Monte Carlo simulations

Uses a state-vector representation and Python standard library only.
"""

from __future__ import annotations

import math
import random
import unittest

from dataclasses import dataclass
from enum import Enum
from typing import Optional


class PauliError(Enum):
    NONE = "I"
    X = "X"


class ErrorLocation(Enum):
    NONE = 0
    QUBIT_0 = 1
    QUBIT_1 = 2
    QUBIT_2 = 3
    MULTIPLE = 4


@dataclass(frozen=True)
class QuantumState:
    alpha: complex
    beta: complex

    def __post_init__(self):
        norm = abs(self.alpha) ** 2 + abs(self.beta) ** 2
        if not math.isclose(norm, 1.0, rel_tol=1e-9, abs_tol=1e-9):
            raise ValueError("Quantum state must be normalized.")

    def probabilities(self):
        return {
            "zero": abs(self.alpha) ** 2,
            "one": abs(self.beta) ** 2,
        }


@dataclass
class ExperimentResult:
    original_state: QuantumState
    encoded_state: list[complex]
    corrupted_state: list[complex]
    syndrome: tuple[int, int]
    detected_error: ErrorLocation
    corrected_state: list[complex]
    fidelity: float
    success: bool


class ThreeQubitBitFlipCode:
    """
    Logical encoding:

        |0_L> = |000>
        |1_L> = |111>

        |psi_L> = alpha|000> + beta|111>

    Syndrome measurements:

        S1 = Z0 Z1
        S2 = Z1 Z2

    Syndrome mapping:

        00 -> No error
        10 -> Error on qubit 0
        11 -> Error on qubit 1
        01 -> Error on qubit 2
    """

    DIMENSION = 8

    SYNDROME_MAP = {
        (0, 0): ErrorLocation.NONE,
        (1, 0): ErrorLocation.QUBIT_0,
        (1, 1): ErrorLocation.QUBIT_1,
        (0, 1): ErrorLocation.QUBIT_2,
    }

    def __init__(self, seed: Optional[int] = None):
        self.random = random.Random(seed)

    @staticmethod
    def basis_index(bits: tuple[int, int, int]) -> int:
        if len(bits) != 3 or any(bit not in (0, 1) for bit in bits):
            raise ValueError("Exactly three binary values are required.")

        return (bits[0] << 2) | (bits[1] << 1) | bits[2]

    @staticmethod
    def validate_state(state: list[complex]):
        if len(state) != 8:
            raise ValueError("Three-qubit state requires eight amplitudes.")

        if not all(math.isfinite(z.real) and math.isfinite(z.imag)
                   for z in state):
            raise ValueError("State contains non-finite amplitudes.")

        norm = sum(abs(a) ** 2 for a in state)

        if not math.isclose(norm, 1.0, abs_tol=1e-9):
            raise ValueError(f"Invalid state normalization: {norm}")

    @staticmethod
    def encode(state: QuantumState) -> list[complex]:
        """
        Encodes one logical qubit into three physical qubits.

        The resulting state is:
        alpha|000> + beta|111>.
        """

        encoded = [0j] * 8
        encoded[0] = state.alpha
        encoded[7] = state.beta

        return encoded

    @staticmethod
    def apply_x(state: list[complex], qubit: int) -> list[complex]:
        """
        Applies Pauli-X to one physical qubit.

        Qubit numbering:
            0 = most significant bit
            1 = middle bit
            2 = least significant bit
        """

        if qubit not in (0, 1, 2):
            raise ValueError("Qubit must be 0, 1, or 2.")

        mask = 1 << (2 - qubit)
        result = [0j] * 8

        for index, amplitude in enumerate(state):
            result[index ^ mask] = amplitude

        return result

    @staticmethod
    def apply_z(state: list[complex], qubit: int) -> list[complex]:
        """Applies a Pauli-Z phase operation."""

        if qubit not in (0, 1, 2):
            raise ValueError("Invalid qubit.")

        mask = 1 << (2 - qubit)
        result = state.copy()

        for index in range(8):
            if index & mask:
                result[index] *= -1

        return result

    @staticmethod
    def apply_hadamard_single(state: list[complex], qubit: int):
        """Applies a Hadamard gate to one qubit."""

        if qubit not in (0, 1, 2):
            raise ValueError("Invalid qubit.")

        mask = 1 << (2 - qubit)
        result = state.copy()
        scale = 1 / math.sqrt(2)

        for index in range(8):
            if index & mask == 0:
                other = index | mask
                a, b = state[index], state[other]

                result[index] = (a + b) * scale
                result[other] = (a - b) * scale

        return result

    @staticmethod
    def apply_controlled_x(
        state: list[complex],
        control: int,
        target: int
    ):
        """Applies a controlled-X gate."""

        if control not in (0, 1, 2):
            raise ValueError("Invalid control qubit.")

        if target not in (0, 1, 2) or target == control:
            raise ValueError("Invalid target qubit.")

        control_mask = 1 << (2 - control)
        target_mask = 1 << (2 - target)

        result = state.copy()

        for index in range(8):
            if index & control_mask and not index & target_mask:
                other = index | target_mask
                result[index] = state[other]
                result[other] = state[index]

        return result

    @staticmethod
    def syndrome(state: list[complex]) -> tuple[int, int]:
        """
        Performs ideal stabilizer syndrome extraction.

        S1 = Z0Z1
        S2 = Z1Z2

        Returns binary syndrome bits.
        """

        ThreeQubitBitFlipCode.validate_state(state)

        probabilities = {}

        for index, amplitude in enumerate(state):
            bits = (
                (index >> 2) & 1,
                (index >> 1) & 1,
                index & 1,
            )

            syndrome = (
                bits[0] ^ bits[1],
                bits[1] ^ bits[2],
            )

            probabilities[syndrome] = (
                probabilities.get(syndrome, 0.0)
                + abs(amplitude) ** 2
            )

        # Measurement samples one syndrome sector.
        outcomes = list(probabilities.items())
        threshold = random.random()
        cumulative = 0.0

        for outcome, probability in outcomes:
            cumulative += probability
            if threshold <= cumulative:
                return outcome

        return outcomes[-1][0]

    @staticmethod
    def deterministic_syndrome(state: list[complex]):
        """
        Returns a syndrome only when the state has support
        in exactly one syndrome sector.
        """

        ThreeQubitBitFlipCode.validate_state(state)

        sectors = {}

        for index, amplitude in enumerate(state):
            if abs(amplitude) < 1e-12:
                continue

            bits = (
                (index >> 2) & 1,
                (index >> 1) & 1,
                index & 1,
            )

            syndrome = (
                bits[0] ^ bits[1],
                bits[1] ^ bits[2],
            )

            sectors[syndrome] = (
                sectors.get(syndrome, 0.0)
                + abs(amplitude) ** 2
            )

        if len(sectors) != 1:
            raise ValueError(
                "State spans multiple syndrome sectors. "
                "A measurement outcome must be sampled."
            )

        return next(iter(sectors))

    @staticmethod
    def identify_error(syndrome: tuple[int, int]) -> ErrorLocation:
        if syndrome not in ThreeQubitBitFlipCode.SYNDROME_MAP:
            raise ValueError("Invalid syndrome.")

        return ThreeQubitBitFlipCode.SYNDROME_MAP[syndrome]

    @staticmethod
    def correct(
        state: list[complex],
        error: ErrorLocation
    ) -> list[complex]:

        if error == ErrorLocation.NONE:
            return state.copy()

        if error == ErrorLocation.MULTIPLE:
            raise ValueError("Multiple errors cannot be corrected by this decoder.")

        qubit = error.value - 1
        return ThreeQubitBitFlipCode.apply_x(state, qubit)

    @staticmethod
    def logical_fidelity(
        original: QuantumState,
        recovered: list[complex]
    ) -> float:
        """
        Calculates fidelity with the original logical state.

        Only the logical code-space amplitudes are used.
        """

        ThreeQubitBitFlipCode.validate_state(recovered)

        overlap = (
            original.alpha.conjugate() * recovered[0]
            + original.beta.conjugate() * recovered[7]
        )

        return min(1.0, max(0.0, abs(overlap) ** 2))

    def run_experiment(
        self,
        logical_state: QuantumState,
        error_qubits: tuple[int, ...] = ()
    ) -> ExperimentResult:

        if len(set(error_qubits)) != len(error_qubits):
            raise ValueError("Duplicate error locations are not allowed.")

        if any(q not in (0, 1, 2) for q in error_qubits):
            raise ValueError("Invalid error location.")

        encoded = self.encode(logical_state)
        corrupted = encoded.copy()

        for qubit in error_qubits:
            corrupted = self.apply_x(corrupted, qubit)

        syndrome = self.deterministic_syndrome(corrupted)

        detected = self.identify_error(syndrome)

        corrected = self.correct(corrupted, detected)

        fidelity = self.logical_fidelity(logical_state, corrected)

        return ExperimentResult(
            logical_state,
            encoded,
            corrupted,
            syndrome,
            detected,
            corrected,
            fidelity,
            math.isclose(fidelity, 1.0, abs_tol=1e-9),
        )

    def random_error_experiment(
        self,
        logical_state: QuantumState,
        probability: float
    ) -> ExperimentResult:

        if not 0 <= probability <= 1:
            raise ValueError("Probability must be between zero and one.")

        errors = tuple(
            q for q in range(3)
            if self.random.random() < probability
        )

        return self.run_experiment(logical_state, errors)

    def monte_carlo(
        self,
        logical_state: QuantumState,
        probability: float,
        trials: int = 10000
    ):

        if trials <= 0:
            raise ValueError("Trials must be positive.")

        successes = 0
        failures = 0

        for _ in range(trials):
            result = self.random_error_experiment(
                logical_state,
                probability
            )

            if result.success:
                successes += 1
            else:
                failures += 1

        return {
            "trials": trials,
            "physical_error_probability": probability,
            "successes": successes,
            "failures": failures,
            "success_rate": successes / trials,
            "failure_rate": failures / trials,
            "theoretical_failure_rate": (
                3 * probability ** 2 * (1 - probability)
                + probability ** 3
            ),
        }


class BitFlipCodeTests(unittest.TestCase):

    def setUp(self):
        self.code = ThreeQubitBitFlipCode(seed=42)
        self.state = QuantumState(
            alpha=complex(1 / math.sqrt(2)),
            beta=complex(1 / math.sqrt(2))
        )

    def test_encoding(self):
        encoded = self.code.encode(self.state)

        self.assertAlmostEqual(abs(encoded[0]) ** 2, 0.5)
        self.assertAlmostEqual(abs(encoded[7]) ** 2, 0.5)

    def test_all_single_bit_flips(self):
        for qubit in range(3):
            result = self.code.run_experiment(
                self.state,
                (qubit,)
            )

            self.assertTrue(result.success)
            self.assertAlmostEqual(result.fidelity, 1.0)

    def test_no_error(self):
        result = self.code.run_experiment(self.state)

        self.assertEqual(result.syndrome, (0, 0))
        self.assertTrue(result.success)

    def test_double_error(self):
        result = self.code.run_experiment(self.state, (0, 1))

        self.assertFalse(result.success)
        self.assertAlmostEqual(result.fidelity, 0.0)

    def test_syndrome_mapping(self):
        expected = {
            (0, 0): ErrorLocation.NONE,
            (1, 0): ErrorLocation.QUBIT_0,
            (1, 1): ErrorLocation.QUBIT_1,
            (0, 1): ErrorLocation.QUBIT_2,
        }

        for syndrome, error in expected.items():
            self.assertEqual(
                self.code.identify_error(syndrome),
                error
            )

    def test_invalid_probability(self):
        with self.assertRaises(ValueError):
            self.code.random_error_experiment(self.state, 1.5)

    def test_invalid_qubit(self):
        with self.assertRaises(ValueError):
            self.code.apply_x([0j] * 8, 4)


def main():

    logical_state = QuantumState(
        alpha=complex(1 / math.sqrt(2)),
        beta=complex(1 / math.sqrt(2))
    )

    code = ThreeQubitBitFlipCode(seed=42)

    print("=" * 65)
    print("THREE-QUBIT BIT-FLIP QUANTUM ERROR CORRECTION")
    print("=" * 65)

    print("\nLogical input state:")
    print("|psi> = alpha|0> + beta|1>")
    print(f"alpha = {logical_state.alpha}")
    print(f"beta  = {logical_state.beta}")

    scenarios = [
        ("No error", ()),
        ("Qubit 0 error", (0,)),
        ("Qubit 1 error", (1,)),
        ("Qubit 2 error", (2,)),
        ("Two-qubit error", (0, 1)),
        ("Three-qubit error", (0, 1, 2)),
    ]

    for name, errors in scenarios:
        result = code.run_experiment(logical_state, errors)

        print(f"\nScenario: {name}")
        print(f"Physical errors: {errors}")
        print(f"Syndrome: {result.syndrome}")
        print(f"Detected: {result.detected_error.name}")
        print(f"Fidelity: {result.fidelity:.6f}")
        print(f"Successful recovery: {result.success}")

    print("\nMonte Carlo experiment:")

    statistics = code.monte_carlo(
        logical_state,
        probability=0.05,
        trials=10000
    )

    for key, value in statistics.items():
        print(f"{key}: {value}")

    print("\nRunning validation tests...")
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(
        BitFlipCodeTests
    )

    result = unittest.TextTestRunner(verbosity=1).run(suite)

    if not result.wasSuccessful():
        raise SystemExit(1)


if __name__ == "__main__":
    main()
