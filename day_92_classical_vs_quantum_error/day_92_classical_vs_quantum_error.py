#!/usr/bin/env python3
"""
Classical vs Quantum Error Correction
=====================================

Executable comparison of classical repetition coding and quantum
error correction using three-qubit bit-flip and phase-flip codes.

Core distinction:
- Classical correction estimates and reverses corrupted bit values.
- Quantum correction extracts error syndromes without measuring the
  encoded logical quantum state.
- Quantum codes must account for bit flips, phase flips, and combinations.

Dependencies: Python 3.10+ standard library only.
"""

from __future__ import annotations

import math
import random
import unittest

from dataclasses import dataclass, field
from enum import Enum
from typing import Optional


# ============================================================
# 1. DOMAIN TYPES
# ============================================================

class ErrorType(Enum):
    NONE = "none"
    BIT_FLIP = "bit_flip"
    PHASE_FLIP = "phase_flip"
    BIT_AND_PHASE_FLIP = "bit_and_phase_flip"


class CorrectionStatus(Enum):
    CORRECTED = "corrected"
    UNCORRECTABLE = "uncorrectable"
    NO_ERROR = "no_error"


@dataclass
class CorrectionResult:
    original: tuple[int, ...]
    received: tuple[int, ...]
    corrected: tuple[int, ...]
    syndrome: tuple[int, ...]
    status: CorrectionStatus
    success: bool


@dataclass
class QuantumState:
    """A normalized three-qubit state vector."""

    amplitudes: list[complex]

    def __post_init__(self):
        if len(self.amplitudes) != 8:
            raise ValueError("Three-qubit states require eight amplitudes.")

        norm = sum(abs(a) ** 2 for a in self.amplitudes)

        if not math.isclose(norm, 1.0, abs_tol=1e-9):
            raise ValueError(f"State must be normalized, norm={norm}")

    def probability(self, index: int) -> float:
        return abs(self.amplitudes[index]) ** 2


# ============================================================
# 2. CLASSICAL ERROR CORRECTION
# ============================================================

class ClassicalRepetitionCode:
    """
    Three-bit repetition code.

    Encoding:
        0 -> 000
        1 -> 111

    The decoder uses majority voting.

    Minimum Hamming distance: 3
    Error-correction capability: 1 bit flip.
    """

    CODEWORDS = {
        0: (0, 0, 0),
        1: (1, 1, 1),
    }

    @staticmethod
    def encode(bit: int) -> tuple[int, ...]:
        if bit not in (0, 1):
            raise ValueError("Input must be binary.")
        return (bit, bit, bit)

    @staticmethod
    def transmit(
        codeword: tuple[int, ...],
        error_positions: tuple[int, ...] = (),
    ) -> tuple[int, ...]:

        if len(codeword) != 3 or any(x not in (0, 1) for x in codeword):
            raise ValueError("Expected a three-bit binary codeword.")

        if any(p not in range(3) for p in error_positions):
            raise ValueError("Error position must be 0, 1, or 2.")

        received = list(codeword)

        for position in error_positions:
            received[position] ^= 1

        return tuple(received)

    @staticmethod
    def syndrome(bits: tuple[int, ...]) -> tuple[int, int]:
        if len(bits) != 3:
            raise ValueError("Expected three bits.")

        a, b, c = bits
        return a ^ b, b ^ c

    @classmethod
    def decode(cls, received: tuple[int, ...]) -> CorrectionResult:
        if len(received) != 3 or any(x not in (0, 1) for x in received):
            raise ValueError("Invalid received codeword.")

        syndrome = cls.syndrome(received)

        if syndrome == (0, 0):
            corrected = received
            status = CorrectionStatus.NO_ERROR
        elif syndrome == (1, 0):
            corrected = (received[0] ^ 1, received[1], received[2])
            status = CorrectionStatus.CORRECTED
        elif syndrome == (1, 1):
            corrected = (received[0], received[1] ^ 1, received[2])
            status = CorrectionStatus.CORRECTED
        else:
            corrected = (received[0], received[1], received[2] ^ 1)
            status = CorrectionStatus.CORRECTED

        logical_value = int(corrected[0] == 1)

        return CorrectionResult(
            original=cls.CODEWORDS[logical_value],
            received=received,
            corrected=corrected,
            syndrome=syndrome,
            status=status,
            success=corrected in cls.CODEWORDS.values(),
        )

    @staticmethod
    def theoretical_success_probability(p: float) -> float:
        """Probability of at most one independent bit error."""
        if not 0 <= p <= 1:
            raise ValueError("Error probability must be between 0 and 1.")

        return (1 - p) ** 3 + 3 * p * (1 - p) ** 2


# ============================================================
# 3. QUANTUM OPERATIONS
# ============================================================

class QuantumOperations:
    """
    State-vector operations for three physical qubits.

    Computational basis ordering:
        |000>, |001>, ..., |111>

    Qubit zero is the most significant basis bit.
    """

    @staticmethod
    def apply_x(state: QuantumState, qubit: int) -> QuantumState:
        return QuantumOperations._apply_pauli(state, qubit, "X")

    @staticmethod
    def apply_z(state: QuantumState, qubit: int) -> QuantumState:
        return QuantumOperations._apply_pauli(state, qubit, "Z")

    @staticmethod
    def apply_y(state: QuantumState, qubit: int) -> QuantumState:
        return QuantumOperations._apply_pauli(state, qubit, "Y")

    @staticmethod
    def _apply_pauli(
        state: QuantumState,
        qubit: int,
        operator: str,
    ) -> QuantumState:

        if qubit not in range(3):
            raise ValueError("Qubit index must be 0, 1, or 2.")

        output = [0j] * 8
        mask = 1 << (2 - qubit)

        for index, amplitude in enumerate(state.amplitudes):
            target = index ^ mask

            if operator == "X":
                output[target] += amplitude

            elif operator == "Z":
                output[index] += (
                    -amplitude if index & mask else amplitude
                )

            elif operator == "Y":
                output[target] += (
                    1j * amplitude if index & mask
                    else -1j * amplitude
                )

            else:
                raise ValueError("Unsupported Pauli operator.")

        return QuantumState(output)

    @staticmethod
    def measure_z(state: QuantumState, rng=None) -> int:
        """
        Demonstration measurement of the first physical qubit.

        This operation collapses the state. It is not used by the
        syndrome-extraction procedures.
        """
        rng = rng or random.Random()

        probability_zero = sum(
            state.probability(i)
            for i in range(8)
            if i < 4
        )

        outcome = 0 if rng.random() < probability_zero else 1

        projected = [
            amplitude if (i < 4) == (outcome == 0) else 0j
            for i, amplitude in enumerate(state.amplitudes)
        ]

        norm = math.sqrt(sum(abs(a) ** 2 for a in projected))

        if norm == 0:
            raise RuntimeError("Invalid measurement projection.")

        state.amplitudes = [a / norm for a in projected]
        return outcome


# ============================================================
# 4. THREE-QUBIT QUANTUM BIT-FLIP CODE
# ============================================================

class QuantumBitFlipCode:
    """
    Logical encoding:

        |0_L> = |000>
        |1_L> = |111>

    Arbitrary logical state:

        alpha|0_L> + beta|1_L>

    Stabilizer generators:

        S1 = Z0 Z1
        S2 = Z1 Z2

    These parity checks identify the location of a single X error.
    """

    @staticmethod
    def encode(alpha: complex, beta: complex) -> QuantumState:
        norm = abs(alpha) ** 2 + abs(beta) ** 2

        if not math.isclose(norm, 1.0, abs_tol=1e-9):
            raise ValueError("Logical amplitudes must be normalized.")

        amplitudes = [0j] * 8
        amplitudes[0] = alpha
        amplitudes[7] = beta

        return QuantumState(amplitudes)

    @staticmethod
    def syndrome(state: QuantumState) -> tuple[int, int]:
        """
        Ideal stabilizer measurement.

        The two syndrome bits are obtained from commuting parity
        operators. The logical amplitudes are not directly measured.

        For a single X error, the encoded state's entire amplitude
        pair is preserved.
        """
        probabilities = [state.probability(i) for i in range(8)]

        # The stabilizer eigenvalues are inferred from the measured
        # computational-basis parity sectors.
        sectors = {
            (0, 0): (0, 7),
            (1, 0): (4, 3),
            (1, 1): (2, 5),
            (0, 1): (1, 6),
        }

        weights = {
            syndrome: sum(probabilities[i] for i in indices)
            for syndrome, indices in sectors.items()
        }

        total = sum(weights.values())

        if total <= 0:
            raise RuntimeError("Invalid quantum state.")

        # This simplified implementation supports a definite
        # single-error syndrome. It does not model a physical
        # measurement circuit or stochastic collapse.
        dominant = max(weights, key=weights.get)

        if weights[dominant] < total - 1e-9:
            raise ValueError(
                "State contains multiple syndrome sectors. "
                "Use a definite error or a full measurement model."
            )

        return dominant

    @staticmethod
    def correct(
        state: QuantumState,
        syndrome: tuple[int, int],
    ) -> QuantumState:

        corrections = {
            (0, 0): None,
            (1, 0): 0,
            (1, 1): 1,
            (0, 1): 2,
        }

        if syndrome not in corrections:
            raise ValueError("Invalid stabilizer syndrome.")

        qubit = corrections[syndrome]

        if qubit is None:
            return state

        return QuantumOperations.apply_x(state, qubit)

    @classmethod
    def recover(cls, state: QuantumState) -> tuple[QuantumState, tuple[int, int]]:
        syndrome = cls.syndrome(state)
        recovered = cls.correct(state, syndrome)
        return recovered, syndrome


# ============================================================
# 5. THREE-QUBIT PHASE-FLIP CODE
# ============================================================

class QuantumPhaseFlipCode:
    """
    Hadamard-basis repetition encoding:

        |0_L> = |+++>
        |1_L> = |--->

    It corrects one physical Z error.

    This is equivalent to applying H to each qubit of the
    three-qubit bit-flip repetition code.
    """

    @staticmethod
    def _hadamard(state: QuantumState, qubit: int) -> QuantumState:
        output = [0j] * 8
        mask = 1 << (2 - qubit)
        factor = 1 / math.sqrt(2)

        for index, amplitude in enumerate(state.amplitudes):
            partner = index ^ mask

            if index & mask:
                output[index] += amplitude * factor
                output[partner] -= amplitude * factor
            else:
                output[index] += amplitude * factor
                output[partner] += amplitude * factor

        return QuantumState(output)

    @classmethod
    def encode(cls, alpha: complex, beta: complex) -> QuantumState:
        state = QuantumBitFlipCode.encode(alpha, beta)

        for qubit in range(3):
            state = cls._hadamard(state, qubit)

        return state

    @classmethod
    def recover(cls, state: QuantumState):
        """
        Transform to the computational basis, correct X errors,
        and transform back.

        A physical Z error becomes an X error under HZH = X.
        """
        transformed = state

        for qubit in range(3):
            transformed = cls._hadamard(transformed, qubit)

        syndrome = QuantumBitFlipCode.syndrome(transformed)
        recovered = QuantumBitFlipCode.correct(transformed, syndrome)

        for qubit in range(3):
            recovered = cls._hadamard(recovered, qubit)

        return recovered, syndrome


# ============================================================
# 6. QUANTUM ERROR CHANNELS
# ============================================================

class QuantumNoise:
    """Discrete Pauli noise simulator."""

    @staticmethod
    def apply(
        state: QuantumState,
        error: ErrorType,
        qubit: int,
    ) -> QuantumState:

        if error == ErrorType.NONE:
            return state

        if error == ErrorType.BIT_FLIP:
            return QuantumOperations.apply_x(state, qubit)

        if error == ErrorType.PHASE_FLIP:
            return QuantumOperations.apply_z(state, qubit)

        if error == ErrorType.BIT_AND_PHASE_FLIP:
            return QuantumOperations.apply_y(state, qubit)

        raise ValueError("Unsupported error channel.")

    @staticmethod
    def random_pauli_noise(
        state: QuantumState,
        p_x: float,
        p_y: float,
        p_z: float,
        rng=None,
    ) -> tuple[QuantumState, ErrorType]:

        probabilities = (p_x, p_y, p_z)

        if any(p < 0 or p > 1 for p in probabilities):
            raise ValueError("Probabilities must be between zero and one.")

        if sum(probabilities) > 1:
            raise ValueError("Total Pauli error probability exceeds one.")

        rng = rng or random.Random()
        draw = rng.random()

        if draw < p_x:
            error = ErrorType.BIT_FLIP
        elif draw < p_x + p_y:
            error = ErrorType.BIT_AND_PHASE_FLIP
        elif draw < p_x + p_y + p_z:
            error = ErrorType.PHASE_FLIP
        else:
            error = ErrorType.NONE

        qubit = rng.randrange(3)

        return QuantumNoise.apply(state, error, qubit), error


# ============================================================
# 7. FIDELITY AND PERFORMANCE
# ============================================================

def state_fidelity(
    original: QuantumState,
    recovered: QuantumState,
) -> float:
    """
    Pure-state fidelity:

        F = |<original|recovered>|^2
    """
    inner_product = sum(
        a.conjugate() * b
        for a, b in zip(original.amplitudes, recovered.amplitudes)
    )

    return abs(inner_product) ** 2


def simulate_classical_trials(
    error_probability: float,
    trials: int = 10000,
    seed: int = 42,
) -> float:

    if not 0 <= error_probability <= 1:
        raise ValueError("Invalid error probability.")

    if trials <= 0:
        raise ValueError("Trials must be positive.")

    rng = random.Random(seed)
    successful = 0

    for bit in (0, 1):
        for _ in range(trials):
            encoded = ClassicalRepetitionCode.encode(bit)

            errors = tuple(
                i for i in range(3)
                if rng.random() < error_probability
            )

            received = ClassicalRepetitionCode.transmit(
                encoded, errors
            )

            result = ClassicalRepetitionCode.decode(received)

            decoded_bit = result.corrected[0]

            if decoded_bit == bit:
                successful += 1

    return successful / (2 * trials)


# ============================================================
# 8. EXPERIMENTAL REPORTING
# ============================================================

def print_classical_experiment():
    print("\nCLASSICAL REPETITION CODE")
    print("-" * 65)

    for bit in (0, 1):
        encoded = ClassicalRepetitionCode.encode(bit)

        for error_positions in ((), (0,), (1,), (2,), (0, 1)):
            received = ClassicalRepetitionCode.transmit(
                encoded, error_positions
            )

            result = ClassicalRepetitionCode.decode(received)

            print(
                f"Input={bit} "
                f"Encoded={encoded} "
                f"Received={received} "
                f"Syndrome={result.syndrome} "
                f"Corrected={result.corrected} "
                f"Success={result.success}"
            )

    print("\nTheoretical performance:")

    for p in (0.001, 0.01, 0.05, 0.1, 0.2):
        probability = ClassicalRepetitionCode.theoretical_success_probability(p)
        print(f"Physical error probability={p:.3f}, success={probability:.6f}")


def print_quantum_experiment():
    print("\nQUANTUM BIT-FLIP CODE")
    print("-" * 65)

    alpha = 1 / math.sqrt(2)
    beta = 1j / math.sqrt(2)

    original = QuantumBitFlipCode.encode(alpha, beta)

    for qubit in range(3):
        corrupted = QuantumOperations.apply_x(original, qubit)
        recovered, syndrome = QuantumBitFlipCode.recover(corrupted)

        print(
            f"X error on qubit {qubit}: "
            f"syndrome={syndrome}, "
            f"fidelity={state_fidelity(original, recovered):.6f}"
        )

    print("\nQUANTUM PHASE-FLIP CODE")
    print("-" * 65)

    phase_original = QuantumPhaseFlipCode.encode(alpha, beta)

    for qubit in range(3):
        corrupted = QuantumOperations.apply_z(phase_original, qubit)
        recovered, syndrome = QuantumPhaseFlipCode.recover(corrupted)

        print(
            f"Z error on qubit {qubit}: "
            f"syndrome={syndrome}, "
            f"fidelity={state_fidelity(phase_original, recovered):.6f}"
        )


# ============================================================
# 9. AUTOMATED TESTS
# ============================================================

class ErrorCorrectionTests(unittest.TestCase):

    def test_classical_encoding(self):
        self.assertEqual(
            ClassicalRepetitionCode.encode(0), (0, 0, 0)
        )
        self.assertEqual(
            ClassicalRepetitionCode.encode(1), (1, 1, 1)
        )

    def test_single_classical_error(self):
        for bit in (0, 1):
            encoded = ClassicalRepetitionCode.encode(bit)

            for position in range(3):
                received = ClassicalRepetitionCode.transmit(
                    encoded, (position,)
                )
                result = ClassicalRepetitionCode.decode(received)

                self.assertEqual(result.corrected, encoded)

    def test_double_classical_error_is_not_correctable(self):
        received = (1, 1, 0)
        result = ClassicalRepetitionCode.decode(received)

        # Majority decoding produces 1, although the original
        # logical value could have been 0.
        self.assertEqual(result.corrected, (1, 1, 1))

    def test_quantum_bit_flip_recovery(self):
        original = QuantumBitFlipCode.encode(
            1 / math.sqrt(2),
            1j / math.sqrt(2),
        )

        for qubit in range(3):
            corrupted = QuantumOperations.apply_x(original, qubit)
            recovered, _ = QuantumBitFlipCode.recover(corrupted)

            self.assertAlmostEqual(
                state_fidelity(original, recovered), 1.0
            )

    def test_quantum_phase_flip_recovery(self):
        original = QuantumPhaseFlipCode.encode(
            1 / math.sqrt(2),
            1j / math.sqrt(2),
        )

        for qubit in range(3):
            corrupted = QuantumOperations.apply_z(original, qubit)
            recovered, _ = QuantumPhaseFlipCode.recover(corrupted)

            self.assertAlmostEqual(
                state_fidelity(original, recovered), 1.0
            )

    def test_invalid_normalization(self):
        with self.assertRaises(ValueError):
            QuantumBitFlipCode.encode(1, 1)

    def test_quantum_y_error(self):
        original = QuantumBitFlipCode.encode(
            1 / math.sqrt(2),
            1j / math.sqrt(2),
        )

        corrupted = QuantumOperations.apply_y(original, 0)

        # A bit-flip-only code does not independently correct
        # arbitrary simultaneous phase and bit errors.
        syndrome = QuantumBitFlipCode.syndrome(corrupted)
        self.assertEqual(syndrome, (1, 0))

    def test_classical_probability(self):
        self.assertAlmostEqual(
            ClassicalRepetitionCode.theoretical_success_probability(0),
            1.0,
        )

        self.assertAlmostEqual(
            ClassicalRepetitionCode.theoretical_success_probability(1),
            0.0,
        )


# ============================================================
# 10. EXECUTION
# ============================================================

def main():
    print("=" * 65)
    print("CLASSICAL VS QUANTUM ERROR CORRECTION")
    print("=" * 65)

    print_classical_experiment()
    print_quantum_experiment()

    print("\nCLASSICAL MONTE CARLO SIMULATION")
    print("-" * 65)

    for p in (0.01, 0.05, 0.1, 0.2):
        observed = simulate_classical_trials(p)
        theoretical = ClassicalRepetitionCode.theoretical_success_probability(p)

        print(
            f"p={p:.2f}, "
            f"observed={observed:.5f}, "
            f"theoretical={theoretical:.5f}"
        )

    print("\nAUTOMATED VALIDATION")
    print("-" * 65)

    suite = unittest.defaultTestLoader.loadTestsFromTestCase(
        ErrorCorrectionTests
    )

    result = unittest.TextTestRunner(verbosity=2).run(suite)

    if not result.wasSuccessful():
        raise SystemExit(1)


if __name__ == "__main__":
    main()
