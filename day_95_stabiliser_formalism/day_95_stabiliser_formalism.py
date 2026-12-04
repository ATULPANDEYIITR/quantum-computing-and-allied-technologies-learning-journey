#!/usr/bin/env python3
"""
Stabilizer Formalism: A Binary Symplectic Quantum-State Simulator.

Dependencies: Python 3.10+ standard library only.

Pauli convention:
    P(x,z) = i^phase X^x Z^z

The simulator supports:
    - Pauli operators and multiplication
    - Binary symplectic representation
    - Commutation and anticommutation tests
    - Stabilizer-group validation
    - Clifford gates: H, S, S-dagger, CNOT
    - Stabilizer-state measurement in the computational basis
    - Deterministic and probabilistic measurement
    - Bell-state and GHZ-state construction
    - Symplectic matrix rank and independence
"""

from __future__ import annotations

import random
import logging
from dataclasses import dataclass
from enum import Enum
from typing import Iterable, Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("stabilizer")


class StabilizerError(Exception):
    """Base exception for stabilizer formalism errors."""


class InvalidPauliError(StabilizerError):
    """Invalid Pauli operator."""


class InvalidStabilizerError(StabilizerError):
    """Invalid stabilizer group."""


class InvalidCircuitError(StabilizerError):
    """Invalid quantum circuit operation."""


class Gate(Enum):
    H = "H"
    S = "S"
    SDG = "SDG"
    CNOT = "CNOT"


@dataclass(frozen=True)
class Pauli:
    """
    Pauli operator represented by:
        i^phase X^x Z^z

    x and z are binary vectors.
    phase belongs to {0, 1, 2, 3}.
    """

    x: tuple[int, ...]
    z: tuple[int, ...]
    phase: int = 0

    def __post_init__(self):
        if len(self.x) != len(self.z):
            raise InvalidPauliError("X and Z vectors must have equal lengths.")

        if not self.x:
            raise InvalidPauliError("Pauli operator must contain at least one qubit.")

        if any(bit not in (0, 1) for bit in self.x + self.z):
            raise InvalidPauliError("Pauli vectors must contain binary values.")

        if self.phase not in range(4):
            raise InvalidPauliError("Phase must be between 0 and 3.")

    @property
    def n(self) -> int:
        return len(self.x)

    def multiply(self, other: Pauli) -> Pauli:
        """Multiply operators while preserving noncommutative phase."""

        self._check_size(other)

        cross = sum(
            self.z[i] * other.x[i]
            for i in range(self.n)
        )

        phase = (self.phase + other.phase + 2 * cross) % 4

        x = tuple(
            self.x[i] ^ other.x[i]
            for i in range(self.n)
        )

        z = tuple(
            self.z[i] ^ other.z[i]
            for i in range(self.n)
        )

        return Pauli(x, z, phase)

    def commutes_with(self, other: Pauli) -> bool:
        """Binary symplectic inner product."""

        self._check_size(other)

        value = sum(
            self.x[i] * other.z[i]
            + self.z[i] * other.x[i]
            for i in range(self.n)
        ) % 2

        return value == 0

    def anticommutes_with(self, other: Pauli) -> bool:
        return not self.commutes_with(other)

    def _check_size(self, other: Pauli):
        if self.n != other.n:
            raise InvalidPauliError("Pauli operators have different dimensions.")

    def label(self) -> str:
        symbols = []

        for x, z in zip(self.x, self.z):
            symbols.append({
                (0, 0): "I",
                (1, 0): "X",
                (0, 1): "Z",
                (1, 1): "Y"
            }[(x, z)])

        prefix = {
            0: "+",
            1: "+i",
            2: "-",
            3: "-i"
        }[self.phase]

        return prefix + "".join(symbols)


def identity(n: int) -> Pauli:
    if n < 1:
        raise ValueError("Number of qubits must be positive.")

    return Pauli((0,) * n, (0,) * n)


def single_pauli(n: int, qubit: int, operator: str) -> Pauli:
    if not 0 <= qubit < n:
        raise ValueError("Qubit index outside circuit.")

    if operator not in ("I", "X", "Y", "Z"):
        raise InvalidPauliError("Unknown Pauli operator.")

    x = [0] * n
    z = [0] * n
    phase = 0

    if operator in ("X", "Y"):
        x[qubit] = 1

    if operator in ("Z", "Y"):
        z[qubit] = 1

    if operator == "Y":
        phase = 1

    return Pauli(tuple(x), tuple(z), phase)


def symplectic_product(a: Pauli, b: Pauli) -> int:
    return int(a.anticommutes_with(b))


def symplectic_matrix(generators: Iterable[Pauli]) -> list[list[int]]:
    generators = list(generators)

    return [
        [symplectic_product(a, b) for b in generators]
        for a in generators
    ]


def binary_rank(rows: Iterable[Iterable[int]]) -> int:
    """Gaussian elimination over GF(2)."""

    matrix = [list(row) for row in rows]

    if not matrix:
        return 0

    columns = len(matrix[0])

    if any(len(row) != columns for row in matrix):
        raise ValueError("Matrix must be rectangular.")

    rank = 0

    for column in range(columns):
        pivot = next(
            (
                index for index in range(rank, len(matrix))
                if matrix[index][column] == 1
            ),
            None
        )

        if pivot is None:
            continue

        matrix[rank], matrix[pivot] = matrix[pivot], matrix[rank]

        for index in range(len(matrix)):
            if index != rank and matrix[index][column]:
                matrix[index] = [
                    a ^ b
                    for a, b in zip(matrix[index], matrix[rank])
                ]

        rank += 1

        if rank == len(matrix):
            break

    return rank


class StabilizerState:
    """
    Pure stabilizer state represented by n independent
    commuting Hermitian generators.
    """

    def __init__(
        self,
        n: int,
        generators: Optional[list[Pauli]] = None,
        rng: Optional[random.Random] = None
    ):
        if not 1 <= n <= 20:
            raise ValueError("Simulator supports 1 to 20 qubits.")

        self.n = n
        self.rng = rng or random.Random()

        if generators is None:
            generators = [
                single_pauli(n, q, "Z")
                for q in range(n)
            ]

        self.generators = list(generators)
        self.validate()

    def validate(self):
        if len(self.generators) != self.n:
            raise InvalidStabilizerError(
                "A pure n-qubit stabilizer state requires n generators."
            )

        for generator in self.generators:
            if generator.n != self.n:
                raise InvalidStabilizerError("Generator dimension mismatch.")

            if generator.phase not in (0, 2):
                raise InvalidStabilizerError(
                    "Stabilizer generators must be Hermitian."
                )

        for i, first in enumerate(self.generators):
            for second in self.generators[i + 1:]:
                if first.anticommutes_with(second):
                    raise InvalidStabilizerError(
                        "Stabilizer generators must commute."
                    )

        rows = [
            list(generator.x + generator.z)
            for generator in self.generators
        ]

        if binary_rank(rows) != self.n:
            raise InvalidStabilizerError(
                "Stabilizer generators must be independent."
            )

    def apply_pauli_map(self, mapping: dict[int, Pauli]):
        """
        Conjugate every generator by a Clifford gate.

        Mapping contains images of individual X and Z operators.
        Original operators are multiplied in canonical X-then-Z order.
        """

        transformed = []

        for generator in self.generators:
            result = Pauli((0,) * self.n, (0,) * self.n, generator.phase)

            for q in range(self.n):
                if generator.x[q]:
                    result = result.multiply(mapping[q])

            for q in range(self.n):
                if generator.z[q]:
                    result = result.multiply(mapping[self.n + q])

            transformed.append(result)

        self.generators = transformed
        self.validate()

    def h(self, q: int):
        if not 0 <= q < self.n:
            raise ValueError("Invalid qubit.")

        mapping = {}

        for i in range(self.n):
            mapping[i] = single_pauli(
                self.n, i, "Z" if i == q else "X"
            )

            mapping[self.n + i] = single_pauli(
                self.n, i, "X" if i == q else "Z"
            )

        self.apply_pauli_map(mapping)

    def s(self, q: int):
        if not 0 <= q < self.n:
            raise ValueError("Invalid qubit.")

        mapping = {}

        for i in range(self.n):
            mapping[i] = (
                single_pauli(self.n, i, "Y")
                if i == q
                else single_pauli(self.n, i, "X")
            )

            mapping[self.n + i] = single_pauli(self.n, i, "Z")

        self.apply_pauli_map(mapping)

    def sdg(self, q: int):
        if not 0 <= q < self.n:
            raise ValueError("Invalid qubit.")

        mapping = {}

        for i in range(self.n):
            mapping[i] = (
                Pauli(
                    single_pauli(self.n, i, "Y").x,
                    single_pauli(self.n, i, "Y").z,
                    3
                )
                if i == q
                else single_pauli(self.n, i, "X")
            )

            mapping[self.n + i] = single_pauli(self.n, i, "Z")

        self.apply_pauli_map(mapping)

    def cnot(self, control: int, target: int):
        if control == target:
            raise InvalidCircuitError(
                "Control and target must be different."
            )

        if not (
            0 <= control < self.n
            and 0 <= target < self.n
        ):
            raise ValueError("Invalid CNOT qubit index.")

        mapping = {}

        for i in range(self.n):
            x = [0] * self.n
            x[i] = 1

            if i == control:
                x[target] = 1

            mapping[i] = Pauli(tuple(x), (0,) * self.n)

            z = [0] * self.n
            z[i] = 1

            if i == target:
                z[control] = 1

            mapping[self.n + i] = Pauli((0,) * self.n, tuple(z))

        self.apply_pauli_map(mapping)

    def _deterministic_measurement(self, q: int) -> int:
        """
        Find the stabilizer product equal to +Zq or -Zq.

        Enumeration is intentionally bounded by the simulator's
        maximum of 20 qubits.
        """

        target = single_pauli(self.n, q, "Z")

        for mask in range(1 << self.n):
            product = identity(self.n)

            for index in range(self.n):
                if mask & (1 << index):
                    product = product.multiply(self.generators[index])

            if product.x == target.x and product.z == target.z:
                if product.phase == 0:
                    return 0

                if product.phase == 2:
                    return 1

        raise InvalidStabilizerError(
            "Could not derive deterministic measurement outcome."
        )

    def measure_z(self, q: int) -> int:
        """
        Projective Z measurement.

        If an anticommuting generator exists, the outcome is random
        and that generator is replaced by the measured observable.

        Otherwise, the result follows from the stabilizer group.
        """

        if not 0 <= q < self.n:
            raise ValueError("Invalid measurement qubit.")

        observable = single_pauli(self.n, q, "Z")

        pivot = next(
            (
                index for index, generator in enumerate(self.generators)
                if generator.anticommutes_with(observable)
            ),
            None
        )

        if pivot is None:
            return self._deterministic_measurement(q)

        outcome = self.rng.randint(0, 1)
        pivot_generator = self.generators[pivot]

        updated = []

        for index, generator in enumerate(self.generators):
            if index != pivot and generator.anticommutes_with(observable):
                generator = generator.multiply(pivot_generator)

            updated.append(generator)

        replacement = Pauli(
            observable.x,
            observable.z,
            2 if outcome else 0
        )

        updated[pivot] = replacement
        self.generators = updated
        self.validate()

        return outcome

    def describe(self) -> list[str]:
        return [generator.label() for generator in self.generators]

    def copy(self) -> StabilizerState:
        return StabilizerState(
            self.n,
            self.generators.copy(),
            self.rng
        )


class QuantumCircuit:
    """Validated sequence of Clifford operations."""

    def __init__(self, n: int, seed: int = 42):
        self.state = StabilizerState(
            n,
            rng=random.Random(seed)
        )
        self.operations: list[tuple] = []

    def apply(self, gate: Gate, *qubits: int):
        if gate == Gate.H and len(qubits) == 1:
            self.state.h(qubits[0])

        elif gate == Gate.S and len(qubits) == 1:
            self.state.s(qubits[0])

        elif gate == Gate.SDG and len(qubits) == 1:
            self.state.sdg(qubits[0])

        elif gate == Gate.CNOT and len(qubits) == 2:
            self.state.cnot(*qubits)

        else:
            raise InvalidCircuitError(
                f"Invalid operands for gate {gate.value}."
            )

        self.operations.append((gate.value, qubits))

    def measure_all(self) -> str:
        return "".join(
            str(self.state.measure_z(q))
            for q in range(self.state.n)
        )


def demonstrate():
    print("\nSTABILIZER FORMALISM")
    print("=" * 55)

    # Fundamental Pauli commutation.
    x = single_pauli(2, 0, "X")
    z = single_pauli(2, 0, "Z")

    print("X and Z anticommute:", x.anticommutes_with(z))

    # Construct a Bell state.
    bell = QuantumCircuit(2, seed=7)
    bell.apply(Gate.H, 0)
    bell.apply(Gate.CNOT, 0, 1)

    print("\nBell-state generators:")
    print(bell.state.describe())

    print("Symplectic commutation matrix:")
    for row in symplectic_matrix(bell.state.generators):
        print(row)

    # Both Bell qubits must have identical measurement outcomes.
    outcomes = set()

    for seed in range(100):
        circuit = QuantumCircuit(2, seed=seed)
        circuit.apply(Gate.H, 0)
        circuit.apply(Gate.CNOT, 0, 1)
        outcomes.add(circuit.measure_all())

    print("Bell measurement outcomes:", sorted(outcomes))

    assert outcomes <= {"00", "11"}
    assert outcomes == {"00", "11"}

    # GHZ state.
    ghz = QuantumCircuit(3)
    ghz.apply(Gate.H, 0)
    ghz.apply(Gate.CNOT, 0, 1)
    ghz.apply(Gate.CNOT, 0, 2)

    print("\nGHZ-state generators:")
    print(ghz.state.describe())

    # Measurement consistency.
    ghz_outcomes = set()

    for seed in range(100):
        circuit = QuantumCircuit(3, seed)
        circuit.apply(Gate.H, 0)
        circuit.apply(Gate.CNOT, 0, 1)
        circuit.apply(Gate.CNOT, 0, 2)
        ghz_outcomes.add(circuit.measure_all())

    print("GHZ measurement outcomes:", sorted(ghz_outcomes))
    assert ghz_outcomes <= {"000", "111"}

    # A phase gate changes X into Y.
    phase_state = StabilizerState(1)
    phase_state.h(0)
    phase_state.s(0)

    print("\nPhase-transformed generator:")
    print(phase_state.describe())

    # Validate independence and dimension.
    rank = binary_rank([
        list(generator.x + generator.z)
        for generator in bell.state.generators
    ])

    print("Bell stabilizer rank:", rank)
    assert rank == 2

    # Edge cases.
    try:
        bell.state.cnot(0, 0)
    except InvalidCircuitError as error:
        print("Expected validation error:", error)

    try:
        Pauli((0, 1), (0,), 0)
    except InvalidPauliError as error:
        print("Expected Pauli error:", error)

    print("\nAll stabilizer checks passed.")


if __name__ == "__main__":
    demonstrate()
