#!/usr/bin/env python3
"""
Three-Qubit Phase-Flip Quantum Error-Correction Code.

Implements:
- Three-qubit phase-flip encoding.
- State-vector quantum simulation.
- Hadamard and Pauli-Z gates.
- Stabilizer measurements.
- Syndrome extraction.
- Single-qubit phase-error injection.
- Syndrome-based recovery.
- Independent phase-noise simulation.
- Logical-state fidelity evaluation.
- Exhaustive single-error testing.
- Multiple-error failure demonstration.

No external dependencies required.
"""

from __future__ import annotations

import math
import random
from dataclasses import dataclass
from enum import Enum
from typing import Optional


EPSILON = 1e-10
NUM_QUBITS = 3
STATE_SIZE = 2 ** NUM_QUBITS


class QuantumError(Exception):
    """Base exception for quantum simulation errors."""


class InvalidStateError(QuantumError):
    """Raised when a quantum state is invalid."""


class InvalidSyndromeError(QuantumError):
    """Raised when a syndrome cannot be decoded."""


class Gate(Enum):
    HADAMARD = "H"
    PHASE_FLIP = "Z"


@dataclass(frozen=True)
class Syndrome:
    """Two stabilizer measurement outcomes."""

    first: int
    second: int

    def __post_init__(self):
        if self.first not in (0, 1) or self.second not in (0, 1):
            raise InvalidSyndromeError("Syndrome bits must be binary.")

    @property
    def error_position(self) -> Optional[int]:
        """
        Stabilizers:
            S1 = X0 X1
            S2 = X1 X2

        Syndrome mapping:
            00: no error
            10: error on qubit 0
            11: error on qubit 1
            01: error on qubit 2
        """
        mapping = {
            (0, 0): None,
            (1, 0): 0,
            (1, 1): 1,
            (0, 1): 2,
        }
        try:
            return mapping[(self.first, self.second)]
        except KeyError as exc:
            raise InvalidSyndromeError("Unknown syndrome.") from exc


class QuantumState:
    """Three-qubit pure state represented by eight complex amplitudes."""

    def __init__(self, amplitudes):
        if len(amplitudes) != STATE_SIZE:
            raise InvalidStateError("Three qubits require eight amplitudes.")

        self.amplitudes = [complex(value) for value in amplitudes]
        self.normalize()

    def normalize(self):
        norm = math.sqrt(sum(abs(a) ** 2 for a in self.amplitudes))

        if norm < EPSILON:
            raise InvalidStateError("Zero-norm quantum state.")

        self.amplitudes = [a / norm for a in self.amplitudes]

    def copy(self) -> "QuantumState":
        return QuantumState(self.amplitudes.copy())

    def apply_hadamard(self, qubit: int):
        self._validate_qubit(qubit)

        mask = 1 << (2 - qubit)
        scale = 1 / math.sqrt(2)
        result = self.amplitudes.copy()

        for index in range(STATE_SIZE):
            if index & mask == 0:
                paired = index | mask
                a = self.amplitudes[index]
                b = self.amplitudes[paired]

                result[index] = (a + b) * scale
                result[paired] = (a - b) * scale

        self.amplitudes = result

    def apply_z(self, qubit: int):
        self._validate_qubit(qubit)

        mask = 1 << (2 - qubit)

        for index in range(STATE_SIZE):
            if index & mask:
                self.amplitudes[index] *= -1

    def apply_cnot(self, control: int, target: int):
        self._validate_qubit(control)
        self._validate_qubit(target)

        if control == target:
            raise ValueError("Control and target must differ.")

        control_mask = 1 << (2 - control)
        target_mask = 1 << (2 - target)

        result = [0j] * STATE_SIZE

        for index, amplitude in enumerate(self.amplitudes):
            destination = index

            if index & control_mask:
                destination ^= target_mask

            result[destination] = amplitude

        self.amplitudes = result

    @staticmethod
    def _validate_qubit(qubit: int):
        if not isinstance(qubit, int) or not 0 <= qubit < NUM_QUBITS:
            raise ValueError("Qubit index must be 0, 1, or 2.")

    def expectation_x_pair(self, first: int, second: int) -> float:
        """Calculate expectation value of X_first X_second."""

        self._validate_qubit(first)
        self._validate_qubit(second)

        if first == second:
            raise ValueError("Stabilizer qubits must differ.")

        first_mask = 1 << (2 - first)
        second_mask = 1 << (2 - second)
        value = 0j

        for index, amplitude in enumerate(self.amplitudes):
            paired = index ^ first_mask ^ second_mask
            value += self.amplitudes[paired].conjugate() * amplitude

        return float(value.real)

    def measure_x_pair(self, first: int, second: int,
                       rng: random.Random) -> int:
        """
        Projectively measure X_first X_second.

        Returns:
            0 for eigenvalue +1.
            1 for eigenvalue -1.
        """

        expectation = self.expectation_x_pair(first, second)

        probability_negative = max(
            0.0, min(1.0, (1.0 - expectation) / 2.0)
        )

        outcome = int(rng.random() < probability_negative)
        eigenvalue = -1 if outcome else 1

        first_mask = 1 << (2 - first)
        second_mask = 1 << (2 - second)

        result = [0j] * STATE_SIZE

        for index, amplitude in enumerate(self.amplitudes):
            paired = index ^ first_mask ^ second_mask

            result[index] = (
                amplitude + eigenvalue * self.amplitudes[paired]
            ) / 2

        self.amplitudes = result
        self.normalize()

        return outcome

    def fidelity(self, reference: "QuantumState") -> float:
        """Calculate pure-state fidelity."""

        overlap = sum(
            a.conjugate() * b
            for a, b in zip(reference.amplitudes, self.amplitudes)
        )

        return min(1.0, abs(overlap) ** 2)


class PhaseFlipCode:
    """
    Three-qubit phase-flip repetition code.

    Logical basis:
        |0L> = |+++>
        |1L> = |--->

    Stabilizer generators:
        S1 = X0 X1
        S2 = X1 X2

    Logical operators:
        X_L = Z0 Z1 Z2
        Z_L = X0 X1 X2
    """

    def __init__(self, seed: int = 42):
        self.rng = random.Random(seed)

    @staticmethod
    def logical_state(alpha: complex, beta: complex) -> QuantumState:
        norm = abs(alpha) ** 2 + abs(beta) ** 2

        if norm < EPSILON:
            raise InvalidStateError("Logical amplitudes cannot both be zero.")

        scale = math.sqrt(norm)
        alpha /= scale
        beta /= scale

        amplitudes = [0j] * STATE_SIZE

        amplitudes[0] = alpha / math.sqrt(2)
        amplitudes[7] = beta / math.sqrt(2)

        return QuantumState(amplitudes)

    @staticmethod
    def encode(alpha: complex, beta: complex) -> QuantumState:
        """
        Prepare:
            alpha|000> + beta|111>

        Apply H to all three qubits:
            alpha|+++> + beta|--->
        """

        norm = abs(alpha) ** 2 + abs(beta) ** 2

        if norm < EPSILON:
            raise InvalidStateError("Invalid logical input.")

        scale = math.sqrt(norm)
        alpha /= scale
        beta /= scale

        state = QuantumState([
            alpha, 0, 0, 0, 0, 0, 0, beta
        ])

        for qubit in range(NUM_QUBITS):
            state.apply_hadamard(qubit)

        return state

    def inject_phase_error(self, state: QuantumState,
                           qubit: int):
        QuantumState._validate_qubit(qubit)
        state.apply_z(qubit)

    def extract_syndrome(self, state: QuantumState) -> Syndrome:
        first = state.measure_x_pair(0, 1, self.rng)
        second = state.measure_x_pair(1, 2, self.rng)

        return Syndrome(first, second)

    def recover(self, state: QuantumState,
                syndrome: Syndrome) -> Optional[int]:
        """
        Apply the correction identified by the syndrome.
        """

        error_position = syndrome.error_position

        if error_position is not None:
            state.apply_z(error_position)

        return error_position

    def correct(self, state: QuantumState):
        syndrome = self.extract_syndrome(state)
        correction = self.recover(state, syndrome)

        return syndrome, correction

    def simulate_independent_noise(
        self,
        state: QuantumState,
        probability: float
    ) -> list[int]:
        """
        Apply independent stochastic Z errors.

        Returns the physical qubit indices receiving errors.
        """

        if not 0 <= probability <= 1:
            raise ValueError("Probability must be between zero and one.")

        errors = []

        for qubit in range(NUM_QUBITS):
            if self.rng.random() < probability:
                self.inject_phase_error(state, qubit)
                errors.append(qubit)

        return errors


def demonstrate_single_errors():
    print("\nSINGLE-QUBIT PHASE-ERROR CORRECTION")
    print("-" * 55)

    code = PhaseFlipCode(seed=1234)

    alpha = complex(0.6, 0.2)
    beta = complex(0.4, math.sqrt(0.56))

    reference = code.encode(alpha, beta)

    for qubit in range(NUM_QUBITS):
        corrupted = reference.copy()

        code.inject_phase_error(corrupted, qubit)

        syndrome, correction = code.correct(corrupted)
        fidelity = corrupted.fidelity(reference)

        print(
            f"Error: Z{qubit} | "
            f"Syndrome: {syndrome.first}{syndrome.second} | "
            f"Correction: Z{correction} | "
            f"Fidelity: {fidelity:.6f}"
        )

        assert math.isclose(fidelity, 1.0, abs_tol=EPSILON)


def demonstrate_no_error():
    print("\nNO-ERROR SCENARIO")
    print("-" * 55)

    code = PhaseFlipCode(seed=7)
    original = code.encode(1 / math.sqrt(2), 1j / math.sqrt(2))
    recovered = original.copy()

    syndrome, correction = code.correct(recovered)

    print(f"Syndrome: {syndrome.first}{syndrome.second}")
    print(f"Correction: {correction}")
    print(f"Fidelity: {recovered.fidelity(original):.6f}")


def demonstrate_multiple_errors():
    print("\nMULTIPLE-ERROR SCENARIO")
    print("-" * 55)

    code = PhaseFlipCode(seed=11)
    original = code.encode(1 / math.sqrt(2), 1 / math.sqrt(2))
    corrupted = original.copy()

    corrupted.apply_z(0)
    corrupted.apply_z(1)

    syndrome, correction = code.correct(corrupted)
    fidelity = corrupted.fidelity(original)

    print(f"Applied errors: Z0, Z1")
    print(f"Measured syndrome: {syndrome.first}{syndrome.second}")
    print(f"Selected correction: {correction}")
    print(f"Logical-state fidelity: {fidelity:.6f}")

    assert math.isclose(fidelity, 0.0, abs_tol=EPSILON)


def demonstrate_noise():
    print("\nSTOCHASTIC PHASE-NOISE EXPERIMENT")
    print("-" * 55)

    probability = 0.10
    trials = 1000

    code = PhaseFlipCode(seed=2026)

    alpha = 1 / math.sqrt(2)
    beta = 1j / math.sqrt(2)

    reference = code.encode(alpha, beta)

    corrected_successes = 0
    uncorrected_successes = 0
    multi_error_events = 0

    for _ in range(trials):
        noisy = reference.copy()

        errors = code.simulate_independent_noise(
            noisy, probability
        )

        if len(errors) <= 1:
            corrected_successes += 1
        else:
            multi_error_events += 1

        noisy.fidelity(reference)

        if len(errors) == 0:
            uncorrected_successes += 1

        syndrome, _ = code.correct(noisy)

        if len(errors) <= 1:
            assert math.isclose(
                noisy.fidelity(reference),
                1.0,
                abs_tol=EPSILON
            )

    print(f"Physical phase-error probability: {probability:.2f}")
    print(f"Trials: {trials}")
    print(f"Events with two or more errors: {multi_error_events}")
    print(
        f"Correctable events: {corrected_successes}/{trials}"
    )
    print(f"Zero-error events: {uncorrected_successes}/{trials}")
    print(
        f"Theoretical correctable probability: "
        f"{(1 - probability) ** 3 + "
        f"3 * probability * (1 - probability) ** 2:.6f}"
    )


def run_tests():
    code = PhaseFlipCode(seed=99)

    # Validate normalization and preservation of arbitrary amplitudes.
    test_vectors = [
        (1, 0),
        (0, 1),
        (1 / math.sqrt(2), 1 / math.sqrt(2)),
        (0.6 + 0.2j, 0.4 + math.sqrt(0.56) * 1j),
    ]

    for alpha, beta in test_vectors:
        reference = code.encode(alpha, beta)

        assert math.isclose(
            sum(abs(a) ** 2 for a in reference.amplitudes),
            1.0,
            abs_tol=EPSILON
        )

        for qubit in range(NUM_QUBITS):
            corrupted = reference.copy()
            corrupted.apply_z(qubit)

            syndrome, _ = code.correct(corrupted)

            assert syndrome.error_position == qubit
            assert math.isclose(
                corrupted.fidelity(reference),
                1.0,
                abs_tol=EPSILON
            )

    # Invalid probability must be rejected.
    try:
        code.simulate_independent_noise(
            code.encode(1, 0), 1.5
        )
        raise AssertionError("Invalid probability was accepted.")
    except ValueError:
        pass

    # Invalid qubit index must be rejected.
    try:
        QuantumState._validate_qubit(3)
        raise AssertionError("Invalid qubit index was accepted.")
    except ValueError:
        pass

    print("\nAll validation and correction tests passed.")


def main():
    print("=" * 55)
    print("THREE-QUBIT PHASE-FLIP ERROR-CORRECTION CODE")
    print("=" * 55)

    demonstrate_no_error()
    demonstrate_single_errors()
    demonstrate_multiple_errors()
    demonstrate_noise()
    run_tests()


if __name__ == "__main__":
    main()
