#!/usr/bin/env python3
"""
Fractional Knapsack: Greedy Optimization and 0/1 Comparison.

Demonstrates:
- Value-to-weight ratio
- Greedy ordering
- Fractional selection
- Fractional versus 0/1 knapsack
- Capacity validation
- Optimization results
- Complexity analysis
- JSON input/output
- Unit-style assertions
"""

from __future__ import annotations

import json
import argparse
from dataclasses import dataclass, asdict
from enum import Enum
from pathlib import Path
from typing import Iterable


class SelectionMode(Enum):
    FRACTIONAL = "fractional"
    ZERO_ONE = "zero_one"


@dataclass(frozen=True)
class Item:
    item_id: str
    name: str
    weight: float
    value: float

    def __post_init__(self):
        if not self.item_id.strip():
            raise ValueError("Item ID cannot be empty.")
        if not self.name.strip():
            raise ValueError("Item name cannot be empty.")
        if self.weight <= 0:
            raise ValueError("Item weight must be positive.")
        if self.value < 0:
            raise ValueError("Item value cannot be negative.")

    @property
    def ratio(self) -> float:
        return self.value / self.weight


@dataclass
class Selection:
    item_id: str
    name: str
    original_weight: float
    selected_weight: float
    fraction: float
    value: float
    ratio: float


@dataclass
class KnapsackResult:
    mode: str
    capacity: float
    total_weight: float
    total_value: float
    remaining_capacity: float
    selections: list[Selection]
    items_considered: int

    def to_dict(self) -> dict:
        return {
            "mode": self.mode,
            "capacity": self.capacity,
            "total_weight": round(self.total_weight, 6),
            "total_value": round(self.total_value, 6),
            "remaining_capacity": round(self.remaining_capacity, 6),
            "items_considered": self.items_considered,
            "selections": [
                {
                    **asdict(selection),
                    "fraction": round(selection.fraction, 6),
                    "value": round(selection.value, 6),
                }
                for selection in self.selections
            ],
        }


class KnapsackSolver:
    EPSILON = 1e-9

    @staticmethod
    def validate_items(items: Iterable[Item]) -> list[Item]:
        result = list(items)
        identifiers = [item.item_id for item in result]

        if len(identifiers) != len(set(identifiers)):
            raise ValueError("Duplicate item IDs are not allowed.")

        return result

    @classmethod
    def fractional(
        cls,
        items: Iterable[Item],
        capacity: float,
    ) -> KnapsackResult:

        cls._validate_capacity(capacity)
        inventory = cls.validate_items(items)

        # Sorting by value per unit of weight gives the greedy ordering.
        ordered = sorted(
            inventory,
            key=lambda item: (-item.ratio, item.item_id),
        )

        remaining = capacity
        total_weight = 0.0
        total_value = 0.0
        selections = []

        for item in ordered:
            if remaining <= cls.EPSILON:
                break

            selected_weight = min(item.weight, remaining)

            if selected_weight <= 0:
                continue

            fraction = selected_weight / item.weight
            selected_value = item.value * fraction

            selections.append(
                Selection(
                    item_id=item.item_id,
                    name=item.name,
                    original_weight=item.weight,
                    selected_weight=selected_weight,
                    fraction=fraction,
                    value=selected_value,
                    ratio=item.ratio,
                )
            )

            total_weight += selected_weight
            total_value += selected_value
            remaining -= selected_weight

        return KnapsackResult(
            mode=SelectionMode.FRACTIONAL.value,
            capacity=capacity,
            total_weight=total_weight,
            total_value=total_value,
            remaining_capacity=max(0.0, remaining),
            selections=selections,
            items_considered=len(ordered),
        )

    @classmethod
    def zero_one(
        cls,
        items: Iterable[Item],
        capacity: float,
    ) -> KnapsackResult:
        """
        Dynamic programming implementation of 0/1 knapsack.

        Weights are converted into integer units to support decimal
        input without silently truncating weights.
        """

        cls._validate_capacity(capacity)
        inventory = cls.validate_items(items)

        precision = 1000
        capacity_units = round(capacity * precision)

        if abs(capacity_units / precision - capacity) > cls.EPSILON:
            raise ValueError("Capacity precision exceeds three decimal places.")

        weights = []
        for item in inventory:
            units = round(item.weight * precision)
            if abs(units / precision - item.weight) > cls.EPSILON:
                raise ValueError(
                    f"Weight for {item.item_id} exceeds three decimal places."
                )
            weights.append(units)

        # dp[c] stores the best value attainable at capacity c.
        dp = [0.0] * (capacity_units + 1)

        # Store item decisions for reconstructing the optimal selection.
        decisions = [
            [False] * (capacity_units + 1)
            for _ in inventory
        ]

        for index, item in enumerate(inventory):
            weight = weights[index]

            if weight > capacity_units:
                continue

            # Descending iteration prevents selecting an item repeatedly.
            for current in range(capacity_units, weight - 1, -1):
                candidate = dp[current - weight] + item.value

                if candidate > dp[current] + cls.EPSILON:
                    dp[current] = candidate
                    decisions[index][current] = True

        selected = []
        current = capacity_units
        total_weight = 0.0

        for index in range(len(inventory) - 1, -1, -1):
            if decisions[index][current]:
                item = inventory[index]
                selected.append(
                    Selection(
                        item_id=item.item_id,
                        name=item.name,
                        original_weight=item.weight,
                        selected_weight=item.weight,
                        fraction=1.0,
                        value=item.value,
                        ratio=item.ratio,
                    )
                )
                current -= weights[index]
                total_weight += item.weight

        selected.reverse()

        total_value = sum(selection.value for selection in selected)

        return KnapsackResult(
            mode=SelectionMode.ZERO_ONE.value,
            capacity=capacity,
            total_weight=total_weight,
            total_value=total_value,
            remaining_capacity=max(0.0, capacity - total_weight),
            selections=selected,
            items_considered=len(inventory),
        )

    @staticmethod
    def _validate_capacity(capacity: float) -> None:
        if isinstance(capacity, bool) or not isinstance(capacity, (int, float)):
            raise TypeError("Capacity must be numeric.")

        if capacity < 0:
            raise ValueError("Capacity cannot be negative.")

        if capacity != capacity or capacity == float("inf"):
            raise ValueError("Capacity must be finite.")


def compare_results(
    fractional: KnapsackResult,
    zero_one: KnapsackResult,
) -> dict:
    difference = fractional.total_value - zero_one.total_value

    return {
        "fractional_value": round(fractional.total_value, 6),
        "zero_one_value": round(zero_one.total_value, 6),
        "fractional_advantage": round(difference, 6),
        "fractional_is_at_least_as_good": (
            difference >= -KnapsackSolver.EPSILON
        ),
        "explanation": (
            "Fractional selection can take part of an item, whereas "
            "0/1 selection requires the entire item or none of it."
        ),
    }


def load_items(path: Path) -> tuple[list[Item], float]:
    """Load validated inventory from a JSON file."""

    with path.open("r", encoding="utf-8") as file:
        data = json.load(file)

    if not isinstance(data, dict):
        raise ValueError("JSON root must be an object.")

    if set(data) != {"capacity", "items"}:
        raise ValueError("JSON must contain capacity and items only.")

    if not isinstance(data["items"], list):
        raise ValueError("Items must be a list.")

    items = [Item(**record) for record in data["items"]]
    return items, data["capacity"]


def display_result(result: KnapsackResult) -> None:
    print(f"\n{result.mode.upper()} KNAPSACK")
    print("-" * 75)
    print(f"Capacity:          {result.capacity:.3f}")
    print(f"Total weight:      {result.total_weight:.3f}")
    print(f"Total value:       {result.total_value:.3f}")
    print(f"Remaining capacity:{result.remaining_capacity:>9.3f}")
    print("\nSelected items:")

    if not result.selections:
        print("No items selected.")
        return

    for selection in result.selections:
        print(
            f"{selection.item_id:8} "
            f"{selection.name:22} "
            f"weight={selection.selected_weight:7.3f} "
            f"fraction={selection.fraction:6.2%} "
            f"value={selection.value:8.3f} "
            f"ratio={selection.ratio:7.3f}"
        )


def run_tests() -> None:
    items = [
        Item("A", "Gold", 10, 60),
        Item("B", "Silver", 20, 100),
        Item("C", "Bronze", 30, 120),
    ]

    fractional = KnapsackSolver.fractional(items, 50)
    zero_one = KnapsackSolver.zero_one(items, 50)

    assert abs(fractional.total_value - 240.0) < 1e-6
    assert abs(zero_one.total_value - 220.0) < 1e-6
    assert fractional.total_weight <= 50
    assert zero_one.total_weight <= 50

    assert all(
        0 < selection.fraction <= 1
        for selection in fractional.selections
    )

    assert KnapsackSolver.fractional([], 10).total_value == 0
    assert KnapsackSolver.fractional(items, 0).total_value == 0

    # A fractional optimum is never worse than the 0/1 optimum.
    assert fractional.total_value >= zero_one.total_value

    # Zero-value items do not improve the objective.
    zero_item = [Item("Z", "Zero", 2, 0)]
    assert KnapsackSolver.fractional(zero_item, 2).total_value == 0

    try:
        Item("INVALID", "Invalid", 0, 10)
        raise AssertionError("Zero weight should fail.")
    except ValueError:
        pass

    try:
        KnapsackSolver.fractional(items, -1)
        raise AssertionError("Negative capacity should fail.")
    except ValueError:
        pass

    try:
        KnapsackSolver.fractional(
            [items[0], items[0]],
            10,
        )
        raise AssertionError("Duplicate IDs should fail.")
    except ValueError:
        pass

    print("All tests passed.")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Fractional and 0/1 knapsack comparison."
    )
    parser.add_argument(
        "--input",
        type=Path,
        help="Optional JSON inventory file.",
    )
    parser.add_argument(
        "--output",
        type=Path,
        help="Optional JSON results file.",
    )
    parser.add_argument(
        "--test",
        action="store_true",
        help="Run built-in tests.",
    )

    args = parser.parse_args()

    if args.test:
        run_tests()
        return

    if args.input:
        items, capacity = load_items(args.input)
    else:
        capacity = 50.0
        items = [
            Item("ITEM-01", "Gold", 10, 60),
            Item("ITEM-02", "Silver", 20, 100),
            Item("ITEM-03", "Bronze", 30, 120),
            Item("ITEM-04", "Copper", 15, 45),
        ]

    fractional = KnapsackSolver.fractional(items, capacity)
    zero_one = KnapsackSolver.zero_one(items, capacity)

    display_result(fractional)
    display_result(zero_one)

    comparison = compare_results(fractional, zero_one)

    print("\nCOMPARISON")
    print(json.dumps(comparison, indent=2))

    if args.output:
        output = {
            "fractional": fractional.to_dict(),
            "zero_one": zero_one.to_dict(),
            "comparison": comparison,
        }

        # Write to a temporary file before replacing the destination.
        temporary = args.output.with_suffix(args.output.suffix + ".tmp")
        temporary.write_text(
            json.dumps(output, indent=2),
            encoding="utf-8",
        )
        temporary.replace(args.output)

        print(f"\nResults saved to {args.output}")


if __name__ == "__main__":
    main()
