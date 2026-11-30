"""
QUANTUM ERRORS: BIT-FLIP AND PHASE-FLIP ERRORS
Three-qubit quantum error-correction simulation.

Models:
- Pauli X: bit-flip error
- Pauli Z: phase-flip error
- Pauli Y: combined bit and phase error
- Bit-flip repetition code
- Phase-flip repetition code
- Syndrome measurement and recovery
- Independent stochastic noise channels
- Logical error detection

Python standard library only.
"""

from dataclasses import dataclass
from enum import Enum
from typing import Optional
import random
import math


class PauliError(Enum):
    NONE = "I"
    BIT_FLIP = "X"
    PHASE_FLIP = "Z"
    BIT_AND_PHASE = "Y"


class CodeType(Enum):
    BIT_FLIP = "bit_flip"
    PHASE_FLIP = "phase_flip"


@dataclass(frozen=True)
class NoiseModel:
    bit_flip_probability: float = 0.0
    phase_flip_probability: float = 0.0

    def __post_init__(self):
        for value in (
            self.bit_flip_probability,
            self.phase_flip_probability
        ):
            if not math.isfinite(value) or not 0 <= value <= 1:
                raise ValueError("Error probabilities must be between 0 and 1.")


@dataclass
class QuantumRegister:
    """
    Tracks Pauli errors on three physical qubits.

    x_errors[i] represents an X component.
    z_errors[i] represents a Z component.

    A qubit with both components has a Y error,
    up to an irrelevant global phase.
    """
    x_errors: list
    z_errors: list

    def __post_init__(self):
        if len(self.x_errors) != 3 or len(self.z_errors) != 3:
            raise ValueError("The repetition code requires three qubits.")

        if any(value not in (0, 1) for value in self.x_errors + self.z_errors):
            raise ValueError("Pauli error components must be binary.")

    @classmethod
    def clean(cls):
        return cls([0, 0, 0], [0, 0, 0])

    def apply(self, qubit: int, error: PauliError):
        if qubit not in range(3):
            raise IndexError("Qubit index must be 0, 1, or 2.")

        if error in (PauliError.BIT_FLIP, PauliError.BIT_AND_PHASE):
            self.x_errors[qubit] ^= 1

        if error in (PauliError.PHASE_FLIP, PauliError.BIT_AND_PHASE):
            self.z_errors[qubit] ^= 1

    def describe(self):
        result = []
        for x, z in zip(self.x_errors, self.z_errors):
            if x and z:
                result.append("Y")
            elif x:
                result.append("X")
            elif z:
                result.append("Z")
            else:
                result.append("I")
        return result

    def reset(self):
        self.x_errors = [0, 0, 0]
        self.z_errors = [0, 0, 0]


class QuantumNoiseChannel:
    """Applies independent stochastic Pauli noise."""

    def __init__(self, model: NoiseModel, seed: Optional[int] = None):
        self.model = model
        self.rng = random.Random(seed)

    def apply(self, register: QuantumRegister):
        events = []

        for qubit in range(3):
            x = self.rng.random() < self.model.bit_flip_probability
            z = self.rng.random() < self.model.phase_flip_probability

            if x and z:
                error = PauliError.BIT_AND_PHASE
            elif x:
                error = PauliError.BIT_FLIP
            elif z:
                error = PauliError.PHASE_FLIP
            else:
                error = PauliError.NONE

            register.apply(qubit, error)

            if error != PauliError.NONE:
                events.append((qubit, error.value))

        return events


class RepetitionCode:
    """
    Three-qubit repetition code.

    Bit-flip code:
        Logical 0 = |000>
        Logical 1 = |111>
        Stabilizers: Z0Z1 and Z1Z2

    Phase-flip code:
        Logical 0 = |+++>
        Logical 1 = |--->
        Stabilizers: X0X1 and X1X2

    The code corrects one error of its protected type.
    """

    def __init__(self, code_type: CodeType):
        self.code_type = code_type

    def syndrome(self, register: QuantumRegister):
        if self.code_type == CodeType.BIT_FLIP:
            errors = register.x_errors
        else:
            errors = register.z_errors

        # Syndrome bits correspond to adjacent stabilizer outcomes.
        return (
            errors[0] ^ errors[1],
            errors[1] ^ errors[2]
        )

    @staticmethod
    def identify_error(syndrome):
        mapping = {
            (1, 0): 0,
            (1, 1): 1,
            (0, 1): 2,
            (0, 0): None
        }
        return mapping[syndrome]

    def correct(self, register: QuantumRegister):
        syndrome = self.syndrome(register)
        qubit = self.identify_error(syndrome)

        if qubit is not None:
            if self.code_type == CodeType.BIT_FLIP:
                register.x_errors[qubit] ^= 1
            else:
                register.z_errors[qubit] ^= 1

        return {
            "code": self.code_type.value,
            "syndrome": syndrome,
            "corrected_qubit": qubit,
            "remaining_errors": register.describe()
        }

    def logical_error(self, register: QuantumRegister):
        """
        A logical error occurs when the remaining protected
        Pauli component has odd parity.
        """
        errors = (
            register.x_errors
            if self.code_type == CodeType.BIT_FLIP
            else register.z_errors
        )
        return sum(errors) % 2 == 1


class QuantumExperiment:
    def __init__(self, code_type: CodeType, noise: NoiseModel):
        self.code = RepetitionCode(code_type)
        self.channel = QuantumNoiseChannel(noise)
        self.statistics = {
            "experiments": 0,
            "errors_detected": 0,
            "successful_corrections": 0,
            "logical_failures": 0
        }

    def run(self, register=None):
        register = register or QuantumRegister.clean()

        before = register.describe()
        events = self.channel.apply(register)

        syndrome = self.code.syndrome(register)
        detected = syndrome != (0, 0)

        if detected:
            self.statistics["errors_detected"] += 1

        correction = self.code.correct(register)
        failed = self.code.logical_error(register)

        if detected and not failed:
            self.statistics["successful_corrections"] += 1

        if failed:
            self.statistics["logical_failures"] += 1

        self.statistics["experiments"] += 1

        return {
            "before": before,
            "noise_events": events,
            "after_noise": correction["remaining_errors"],
            "syndrome": syndrome,
            "correction": correction,
            "logical_failure": failed
        }

    def benchmark(self, repetitions=1000, seed=42):
        if repetitions <= 0:
            raise ValueError("Repetitions must be positive.")

        self.channel = QuantumNoiseChannel(
            self.channel.model,
            seed=seed
        )

        results = []

        for _ in range(repetitions):
            results.append(self.run())

        return {
            "statistics": self.statistics.copy(),
            "logical_failure_rate": (
                self.statistics["logical_failures"] / repetitions
            ),
            "results": results
        }


def demonstrate_basic_errors():
    print("\nBASIC PAULI ERROR OPERATIONS")

    cases = [
        (0, PauliError.BIT_FLIP),
        (1, PauliError.PHASE_FLIP),
        (2, PauliError.BIT_AND_PHASE)
    ]

    for qubit, error in cases:
        register = QuantumRegister.clean()
        register.apply(qubit, error)

        print(f"Qubit {qubit}: {error.value}")
        print("Register:", register.describe())


def demonstrate_correction():
    print("\nBIT-FLIP ERROR CORRECTION")

    register = QuantumRegister.clean()
    register.apply(1, PauliError.BIT_FLIP)

    code = RepetitionCode(CodeType.BIT_FLIP)

    print("Before correction:", register.describe())
    print("Syndrome:", code.syndrome(register))
    print("Correction:", code.correct(register))
    print("After correction:", register.describe())

    print("\nPHASE-FLIP ERROR CORRECTION")

    register = QuantumRegister.clean()
    register.apply(2, PauliError.PHASE_FLIP)

    code = RepetitionCode(CodeType.PHASE_FLIP)

    print("Before correction:", register.describe())
    print("Syndrome:", code.syndrome(register))
    print("Correction:", code.correct(register))
    print("After correction:", register.describe())


def demonstrate_combined_errors():
    print("\nCOMBINED PAULI ERRORS")

    register = QuantumRegister.clean()

    register.apply(0, PauliError.BIT_FLIP)
    register.apply(1, PauliError.PHASE_FLIP)
    register.apply(2, PauliError.BIT_AND_PHASE)

    print("Initial errors:", register.describe())

    bit_code = RepetitionCode(CodeType.BIT_FLIP)
    phase_code = RepetitionCode(CodeType.PHASE_FLIP)

    print("Bit syndrome:", bit_code.syndrome(register))
    print("Phase syndrome:", phase_code.syndrome(register))

    bit_code.correct(register)
    phase_code.correct(register)

    print("After both corrections:", register.describe())


def demonstrate_double_error():
    print("\nTWO BIT-FLIP ERRORS")

    register = QuantumRegister.clean()
    register.apply(0, PauliError.BIT_FLIP)
    register.apply(1, PauliError.BIT_FLIP)

    code = RepetitionCode(CodeType.BIT_FLIP)

    print("Initial errors:", register.describe())
    print("Syndrome:", code.syndrome(register))

    correction = code.correct(register)

    print("Correction:", correction)
    print("Logical failure:", code.logical_error(register))


def run_assertions():
    # Every single bit-flip position must be correctable.
    for qubit in range(3):
        register = QuantumRegister.clean()
        register.apply(qubit, PauliError.BIT_FLIP)

        code = RepetitionCode(CodeType.BIT_FLIP)
        code.correct(register)

        assert register.x_errors == [0, 0, 0]
        assert not code.logical_error(register)

    # Every single phase-flip position must be correctable.
    for qubit in range(3):
        register = QuantumRegister.clean()
        register.apply(qubit, PauliError.PHASE_FLIP)

        code = RepetitionCode(CodeType.PHASE_FLIP)
        code.correct(register)

        assert register.z_errors == [0, 0, 0]
        assert not code.logical_error(register)

    # One X and one Z error on the same qubit are independently correctable.
    register = QuantumRegister.clean()
    register.apply(1, PauliError.BIT_AND_PHASE)

    RepetitionCode(CodeType.BIT_FLIP).correct(register)
    RepetitionCode(CodeType.PHASE_FLIP).correct(register)

    assert register.describe() == ["I", "I", "I"]

    # Two X errors exceed the correction capability.
    register = QuantumRegister.clean()
    register.apply(0, PauliError.BIT_FLIP)
    register.apply(1, PauliError.BIT_FLIP)

    code = RepetitionCode(CodeType.BIT_FLIP)
    code.correct(register)

    assert code.logical_error(register)

    # Invalid probabilities must be rejected.
    try:
        NoiseModel(bit_flip_probability=1.5)
        raise AssertionError("Invalid probability was accepted.")
    except ValueError:
        pass

    print("\nAll validation assertions passed.")


def main():
    demonstrate_basic_errors()
    demonstrate_correction()
    demonstrate_combined_errors()
    demonstrate_double_error()
    run_assertions()

    print("\nSTOCHASTIC QUANTUM NOISE BENCHMARK")

    noise = NoiseModel(
        bit_flip_probability=0.05,
        phase_flip_probability=0.03
    )

    experiment = QuantumExperiment(CodeType.BIT_FLIP, noise)
    report = experiment.benchmark(1000)

    for key, value in report["statistics"].items():
        print(f"{key}: {value}")

    print(
        "Logical failure rate:",
        f"{report['logical_failure_rate']:.4f}"
    )


if __name__ == "__main__":
    main()
