#!/usr/bin/env python3
"""
Surface Codes: A Toric-Code Quantum Error Correction Simulator

Implements:
- Periodic square-lattice surface (toric) code
- Data-qubit and stabilizer representation
- X and Z stabilizer measurements
- Bit-flip and phase-flip noise
- Syndrome extraction
- Minimum-weight perfect matching by exact dynamic programming
- Error correction and logical-error detection
- Repeated measurement rounds
- Monte Carlo logical error-rate estimation

Uses only the Python standard library.
"""

from __future__ import annotations

import argparse
import itertools
import math
import random
import statistics
import sys
from dataclasses import dataclass
from enum import Enum
from functools import lru_cache
from typing import Iterable


class ErrorType(Enum):
    X = "X"
    Z = "Z"


@dataclass(frozen=True)
class Qubit:
    """A data qubit located on a horizontal or vertical lattice edge."""

    orientation: str
    x: int
    y: int


@dataclass(frozen=True)
class Syndrome:
    error_type: ErrorType
    defects: tuple[int, ...]


@dataclass
class RoundResult:
    round_number: int
    x_syndrome: Syndrome
    z_syndrome: Syndrome
    correction_count: int
    logical_failure: bool


class SurfaceCode:
    """
    Periodic square-lattice toric code.

    Lattice:
      - L² vertices
      - L² plaquettes
      - 2L² data qubits
      - X-type star stabilizers
      - Z-type plaquette stabilizers

    Encodes two logical qubits.

    The code distance is L for the square toric lattice.
    """

    def __init__(self, distance: int):
        if distance < 3:
            raise ValueError("Code distance must be at least 3.")

        self.distance = distance
        self.vertex_count = distance * distance
        self.qubit_count = 2 * self.vertex_count

        self.x_checks = []
        self.z_checks = []

        self._build_lattice()
        self._validate_code()

        self.logical_x = self._build_logical_x()
        self.logical_z = self._build_logical_z()

    def vertex(self, x: int, y: int) -> int:
        return (y % self.distance) * self.distance + (
            x % self.distance
        )

    def horizontal(self, x: int, y: int) -> int:
        return self.vertex(x, y)

    def vertical(self, x: int, y: int) -> int:
        return self.vertex(x, y) + self.vertex_count

    def _build_lattice(self) -> None:
        L = self.distance

        # X stabilizers are vertex stars.
        for y in range(L):
            for x in range(L):
                check = {
                    self.horizontal(x, y),
                    self.horizontal(x - 1, y),
                    self.vertical(x, y),
                    self.vertical(x, y - 1),
                }
                self.x_checks.append(frozenset(check))

        # Z stabilizers are plaquette boundaries.
        for y in range(L):
            for x in range(L):
                check = {
                    self.horizontal(x, y),
                    self.horizontal(x, y + 1),
                    self.vertical(x, y),
                    self.vertical(x + 1, y),
                }
                self.z_checks.append(frozenset(check))

    def _validate_code(self) -> None:
        # Every X stabilizer must commute with every Z stabilizer.
        for x_check in self.x_checks:
            for z_check in self.z_checks:
                overlap = len(x_check.intersection(z_check))
                if overlap % 2:
                    raise ValueError(
                        "Invalid code: stabilizers do not commute."
                    )

        # Independent stabilizer count must encode two logical qubits.
        rank_x = binary_rank(self.x_checks, self.qubit_count)
        rank_z = binary_rank(self.z_checks, self.qubit_count)

        logical_qubits = (
            self.qubit_count - rank_x - rank_z
        )

        if logical_qubits != 2:
            raise ValueError(
                f"Expected two logical qubits, found {logical_qubits}."
            )

    def _build_logical_x(self) -> frozenset[int]:
        # Horizontal non-contractible X loop.
        return frozenset(
            self.horizontal(x, 0)
            for x in range(self.distance)
        )

    def _build_logical_z(self) -> frozenset[int]:
        # Vertical non-contractible Z loop.
        return frozenset(
            self.vertical(0, y)
            for y in range(self.distance)
        )

    def measure_x_stabilizers(
        self, z_errors: set[int]
    ) -> Syndrome:
        """
        Z errors anticommute with X stabilizers.
        """
        defects = tuple(
            i
            for i, check in enumerate(self.x_checks)
            if len(check.intersection(z_errors)) % 2
        )
        return Syndrome(ErrorType.Z, defects)

    def measure_z_stabilizers(
        self, x_errors: set[int]
    ) -> Syndrome:
        """
        X errors anticommute with Z stabilizers.
        """
        defects = tuple(
            i
            for i, check in enumerate(self.z_checks)
            if len(check.intersection(x_errors)) % 2
        )
        return Syndrome(ErrorType.X, defects)

    def apply_noise(
        self,
        probability: float,
        rng: random.Random,
    ) -> tuple[set[int], set[int]]:
        if not 0.0 <= probability <= 1.0:
            raise ValueError("Error probability must be between 0 and 1.")

        x_errors = set()
        z_errors = set()

        for qubit in range(self.qubit_count):
            if rng.random() < probability:
                x_errors.add(qubit)

            if rng.random() < probability:
                z_errors.add(qubit)

        return x_errors, z_errors

    def shortest_path(
        self,
        first: int,
        second: int,
        check_type: ErrorType,
    ) -> list[int]:
        """
        Find a shortest data-qubit path connecting two syndrome defects.

        X-error decoding uses the dual lattice.
        Z-error decoding uses the primal lattice.
        """

        L = self.distance
        start = first
        target = second

        adjacency: dict[int, list[tuple[int, int]]] = {
            i: [] for i in range(self.vertex_count)
        }

        for y in range(L):
            for x in range(L):
                current = self.vertex(x, y)

                right = self.vertex(x + 1, y)
                down = self.vertex(x, y + 1)

                if check_type == ErrorType.Z:
                    right_edge = self.horizontal(x, y)
                    down_edge = self.vertical(x, y)

                else:
                    right_edge = self.vertical(x + 1, y)
                    down_edge = self.horizontal(x, y + 1)

                adjacency[current].append(
                    (right, right_edge)
                )
                adjacency[right].append(
                    (current, right_edge)
                )

                adjacency[current].append(
                    (down, down_edge)
                )
                adjacency[down].append(
                    (current, down_edge)
                )

        queue = [start]
        parent: dict[int, tuple[int, int] | None] = {
            start: None
        }

        head = 0

        while head < len(queue):
            current = queue[head]
            head += 1

            if current == target:
                break

            for neighbor, edge in adjacency[current]:
                if neighbor not in parent:
                    parent[neighbor] = (current, edge)
                    queue.append(neighbor)

        if target not in parent:
            raise RuntimeError("No correction path exists.")

        path = []
        current = target

        while current != start:
            previous, edge = parent[current]
            path.append(edge)
            current = previous

        return path

    def correction_cost_matrix(
        self,
        defects: tuple[int, ...],
        error_type: ErrorType,
    ) -> list[list[int]]:
        count = len(defects)

        distances = [
            [0] * count for _ in range(count)
        ]

        for i in range(count):
            for j in range(i + 1, count):
                path = self.shortest_path(
                    defects[i], defects[j], error_type
                )
                distances[i][j] = len(path)
                distances[j][i] = len(path)

        return distances

    def decode(
        self,
        syndrome: Syndrome,
    ) -> set[int]:
        """
        Exact minimum-weight pairing for an even number of defects.

        Dynamic programming has exponential complexity in the number
        of defects, making it suitable for small demonstration codes.
        Production decoders use scalable matching algorithms.
        """

        defects = syndrome.defects

        if not defects:
            return set()

        if len(defects) % 2:
            raise ValueError(
                "Periodic code requires an even number of defects."
            )

        distances = self.correction_cost_matrix(
            defects, syndrome.error_type
        )

        paths = {}

        for i in range(len(defects)):
            for j in range(i + 1, len(defects)):
                paths[(i, j)] = self.shortest_path(
                    defects[i],
                    defects[j],
                    syndrome.error_type,
                )

        @lru_cache(maxsize=None)
        def solve(mask: int) -> tuple[int, tuple[tuple[int, int], ...]]:
            if mask == 0:
                return 0, ()

            first = (mask & -mask).bit_length() - 1
            remaining = mask & ~(1 << first)

            best_cost = math.inf
            best_pairs = ()

            for second in range(first + 1, len(defects)):
                if not (remaining & (1 << second)):
                    continue

                new_mask = remaining & ~(1 << second)

                cost, pairs = solve(new_mask)
                cost += distances[first][second]

                if cost < best_cost:
                    best_cost = cost
                    best_pairs = pairs + ((first, second),)

            return best_cost, best_pairs

        _, matching = solve((1 << len(defects)) - 1)

        correction = set()

        for i, j in matching:
            for edge in paths[(i, j)]:
                if edge in correction:
                    correction.remove(edge)
                else:
                    correction.add(edge)

        return correction

    def has_logical_failure(
        self,
        x_errors: set[int],
        z_errors: set[int],
    ) -> bool:
        """
        Detect nontrivial logical residual operators.

        Residual X operators are tested against logical Z loops.
        Residual Z operators are tested against logical X loops.

        A nonzero parity means an anticommuting logical operation.
        """

        x_failure = (
            len(x_errors.intersection(self.logical_z)) % 2 != 0
        )

        z_failure = (
            len(z_errors.intersection(self.logical_x)) % 2 != 0
        )

        return x_failure or z_failure


def binary_rank(
    rows: Iterable[Iterable[int]],
    width: int,
) -> int:
    """Gaussian elimination over GF(2)."""

    basis: dict[int, int] = {}

    for row in rows:
        value = 0

        for bit in row:
            value ^= 1 << bit

        while value:
            pivot = value.bit_length() - 1

            if pivot not in basis:
                basis[pivot] = value
                break

            value ^= basis[pivot]

    return len(basis)


class SurfaceCodeExperiment:
    def __init__(
        self,
        distance: int,
        error_probability: float,
        seed: int = 42,
    ):
        if not 0 <= error_probability <= 1:
            raise ValueError("Invalid noise probability.")

        self.code = SurfaceCode(distance)
        self.probability = error_probability
        self.rng = random.Random(seed)

    def run_round(self, round_number: int) -> RoundResult:
        x_errors, z_errors = self.code.apply_noise(
            self.probability,
            self.rng,
        )

        x_syndrome = self.code.measure_x_stabilizers(z_errors)
        z_syndrome = self.code.measure_z_stabilizers(x_errors)

        x_correction = self.code.decode(z_syndrome)
        z_correction = self.code.decode(x_syndrome)

        x_errors.symmetric_difference_update(x_correction)
        z_errors.symmetric_difference_update(z_correction)

        failure = self.code.has_logical_failure(
            x_errors, z_errors
        )

        return RoundResult(
            round_number=round_number,
            x_syndrome=x_syndrome,
            z_syndrome=z_syndrome,
            correction_count=(
                len(x_correction) + len(z_correction)
            ),
            logical_failure=failure,
        )

    def run(self, rounds: int) -> list[RoundResult]:
        if rounds <= 0:
            raise ValueError("Round count must be positive.")

        return [
            self.run_round(number)
            for number in range(1, rounds + 1)
        ]


def monte_carlo(
    distances: list[int],
    probabilities: list[float],
    trials: int,
    seed: int,
) -> None:
    if trials <= 0:
        raise ValueError("Trials must be positive.")

    print("\nMONTE CARLO LOGICAL ERROR EXPERIMENT")
    print("-" * 65)
    print(
        f"{'Distance':>10} {'Physical p':>12} "
        f"{'Failures':>12} {'Logical rate':>15}"
    )

    for distance in distances:
        for probability in probabilities:
            failures = 0

            experiment = SurfaceCodeExperiment(
                distance,
                probability,
                seed,
            )

            for _ in range(trials):
                result = experiment.run_round(1)
                failures += int(result.logical_failure)

            rate = failures / trials

            print(
                f"{distance:>10} {probability:>12.4f} "
                f"{failures:>12} {rate:>15.6f}"
            )


def demonstrate() -> None:
    print("SURFACE CODE QUANTUM ERROR CORRECTION")
    print("=" * 65)

    code = SurfaceCode(3)

    print(f"Code distance: {code.distance}")
    print(f"Physical data qubits: {code.qubit_count}")
    print(f"X stabilizers: {len(code.x_checks)}")
    print(f"Z stabilizers: {len(code.z_checks)}")
    print("Logical qubits: 2")
    print("Stabilizer commutation: verified")

    experiment = SurfaceCodeExperiment(
        distance=3,
        error_probability=0.08,
        seed=42,
    )

    print("\nREPEATED ERROR CORRECTION ROUNDS")
    print("-" * 65)

    for result in experiment.run(5):
        print(
            f"Round {result.round_number}: "
            f"X defects={result.x_syndrome.defects}, "
            f"Z defects={result.z_syndrome.defects}, "
            f"corrections={result.correction_count}, "
            f"logical failure={result.logical_failure}"
        )


def run_tests() -> None:
    code = SurfaceCode(3)

    assert code.qubit_count == 18
    assert len(code.x_checks) == 9
    assert len(code.z_checks) == 9

    # A single X error creates two Z-check defects.
    x_error = {code.horizontal(0, 0)}
    syndrome = code.measure_z_stabilizers(x_error)
    assert len(syndrome.defects) == 2

    # A single Z error creates two X-check defects.
    z_error = {code.vertical(0, 0)}
    syndrome = code.measure_x_stabilizers(z_error)
    assert len(syndrome.defects) == 2

    # A single-edge error can be corrected.
    experiment = SurfaceCodeExperiment(3, 0.0)
    experiment.rng = random.Random(10)

    correction = code.decode(
        code.measure_z_stabilizers(x_error)
    )

    residual = x_error.symmetric_difference(correction)

    assert not code.has_logical_failure(residual, set())

    assert binary_rank(code.x_checks, 18) == 8
    assert binary_rank(code.z_checks, 18) == 8

    try:
        SurfaceCode(2)
        raise AssertionError("Invalid distance was accepted.")
    except ValueError:
        pass

    print("\nAll validation tests passed.")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Surface-code quantum error correction simulator."
    )

    parser.add_argument("--distance", type=int, default=3)
    parser.add_argument("--probability", type=float, default=0.08)
    parser.add_argument("--rounds", type=int, default=5)
    parser.add_argument("--trials", type=int, default=100)
    parser.add_argument("--benchmark", action="store_true")
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--seed", type=int, default=42)

    args = parser.parse_args()

    try:
        if args.test:
            run_tests()
            return

        if args.benchmark:
            monte_carlo(
                distances=[3, 4, 5],
                probabilities=[0.01, 0.03, 0.05],
                trials=args.trials,
                seed=args.seed,
            )
            return

        experiment = SurfaceCodeExperiment(
            args.distance,
            args.probability,
            args.seed,
        )

        print(
            f"Surface code distance={args.distance}, "
            f"physical error probability={args.probability}"
        )

        for result in experiment.run(args.rounds):
            print(result)

    except (ValueError, RuntimeError) as error:
        print(f"Simulation error: {error}", file=sys.stderr)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
