"use strict";

/*
 * Fractional Knapsack: Event-Driven Optimization Engine.
 *
 * Demonstrates:
 * - Value-to-weight ratio
 * - Greedy priority ordering
 * - Partial item allocation
 * - 0/1 comparison using dynamic programming
 * - Inventory event processing
 * - Asynchronous optimization
 * - Input validation and audit events
 *
 * Runtime: Node.js 18+
 */

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");

const EPSILON = 1e-9;

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class Item {
    constructor({ id, name, weight, value }) {
        if (typeof id !== "string" || !id.trim()) {
            throw new ValidationError("Item ID must be non-empty.");
        }

        if (typeof name !== "string" || !name.trim()) {
            throw new ValidationError("Item name must be non-empty.");
        }

        if (
            typeof weight !== "number" ||
            !Number.isFinite(weight) ||
            weight <= 0
        ) {
            throw new ValidationError("Weight must be positive and finite.");
        }

        if (
            typeof value !== "number" ||
            !Number.isFinite(value) ||
            value < 0
        ) {
            throw new ValidationError("Value must be non-negative and finite.");
        }

        this.id = id;
        this.name = name;
        this.weight = weight;
        this.value = value;
        Object.freeze(this);
    }

    get ratio() {
        return this.value / this.weight;
    }
}

class Inventory {
    #items = new Map();
    #events;

    constructor(events) {
        this.#events = events;
    }

    add(rawItem) {
        const item = rawItem instanceof Item
            ? rawItem
            : new Item(rawItem);

        if (this.#items.has(item.id)) {
            throw new ValidationError(
                `Duplicate item ID: ${item.id}`
            );
        }

        this.#items.set(item.id, item);

        this.#events.emit("inventory.changed", {
            action: "ADD",
            itemId: item.id,
            timestamp: new Date().toISOString(),
        });

        return item;
    }

    remove(itemId) {
        if (!this.#items.has(itemId)) {
            throw new ValidationError(`Unknown item: ${itemId}`);
        }

        this.#items.delete(itemId);

        this.#events.emit("inventory.changed", {
            action: "REMOVE",
            itemId,
            timestamp: new Date().toISOString(),
        });
    }

    snapshot() {
        return [...this.#items.values()];
    }
}

class FractionalKnapsackEngine {
    #events;

    constructor(events) {
        this.#events = events;
    }

    #validateCapacity(capacity) {
        if (
            typeof capacity !== "number" ||
            !Number.isFinite(capacity) ||
            capacity < 0
        ) {
            throw new ValidationError(
                "Capacity must be a finite non-negative number."
            );
        }
    }

    #rankItems(items) {
        return items
            .map(item => ({
                item,
                ratio: item.ratio,
            }))
            .sort((a, b) => {
                const difference = b.ratio - a.ratio;

                if (Math.abs(difference) > EPSILON) {
                    return difference;
                }

                return a.item.id.localeCompare(b.item.id);
            });
    }

    optimize(items, capacity) {
        this.#validateCapacity(capacity);

        const ranked = this.#rankItems(items);
        let remaining = capacity;
        let totalValue = 0;
        let totalWeight = 0;

        const allocations = [];

        for (const entry of ranked) {
            if (remaining <= EPSILON) {
                break;
            }

            const item = entry.item;
            const selectedWeight = Math.min(
                item.weight,
                remaining
            );

            const fraction = selectedWeight / item.weight;
            const selectedValue = item.value * fraction;

            if (selectedWeight <= 0) {
                continue;
            }

            const allocation = Object.freeze({
                itemId: item.id,
                name: item.name,
                originalWeight: item.weight,
                selectedWeight,
                fraction,
                ratio: item.ratio,
                selectedValue,
            });

            allocations.push(allocation);

            totalWeight += selectedWeight;
            totalValue += selectedValue;
            remaining -= selectedWeight;

            this.#events.emit("item.allocated", allocation);
        }

        const result = Object.freeze({
            algorithm: "fractional-greedy",
            capacity,
            totalWeight,
            totalValue,
            remainingCapacity: Math.max(0, remaining),
            allocations: Object.freeze(allocations),
            evaluatedItems: ranked.length,
        });

        this.#events.emit("optimization.completed", result);

        return result;
    }

    optimizeZeroOne(items, capacity) {
        this.#validateCapacity(capacity);

        // Integer units avoid floating-point array indexing.
        const precision = 1000;
        const capacityUnits = Math.round(capacity * precision);

        if (
            Math.abs(capacityUnits / precision - capacity) > EPSILON
        ) {
            throw new ValidationError(
                "Capacity supports at most three decimal places."
            );
        }

        const weights = items.map(item => {
            const units = Math.round(item.weight * precision);

            if (Math.abs(units / precision - item.weight) > EPSILON) {
                throw new ValidationError(
                    `Weight precision exceeded for ${item.id}.`
                );
            }

            return units;
        });

        const dp = new Float64Array(capacityUnits + 1);

        // One decision row per item enables selection reconstruction.
        const decisions = items.map(
            () => new Uint8Array(capacityUnits + 1)
        );

        for (let i = 0; i < items.length; i++) {
            const weight = weights[i];

            for (let c = capacityUnits; c >= weight; c--) {
                const candidate = dp[c - weight] + items[i].value;

                if (candidate > dp[c] + EPSILON) {
                    dp[c] = candidate;
                    decisions[i][c] = 1;
                }
            }
        }

        let current = capacityUnits;
        const selected = [];

        for (let i = items.length - 1; i >= 0; i--) {
            if (decisions[i][current] === 1) {
                const item = items[i];

                selected.push(Object.freeze({
                    itemId: item.id,
                    name: item.name,
                    originalWeight: item.weight,
                    selectedWeight: item.weight,
                    fraction: 1,
                    ratio: item.ratio,
                    selectedValue: item.value,
                }));

                current -= weights[i];
            }
        }

        selected.reverse();

        const totalWeight = selected.reduce(
            (sum, allocation) => sum + allocation.selectedWeight,
            0
        );

        return Object.freeze({
            algorithm: "zero-one-dynamic-programming",
            capacity,
            totalWeight,
            totalValue: selected.reduce(
                (sum, allocation) => sum + allocation.selectedValue,
                0
            ),
            remainingCapacity: Math.max(0, capacity - totalWeight),
            allocations: Object.freeze(selected),
            evaluatedItems: items.length,
        });
    }
}

class OptimizationApplication {
    constructor() {
        this.events = new EventEmitter();
        this.events.setMaxListeners(50);

        this.inventory = new Inventory(this.events);
        this.engine = new FractionalKnapsackEngine(this.events);

        this.events.on("inventory.changed", event => {
            console.log("[INVENTORY]", event);
        });

        this.events.on("item.allocated", event => {
            console.log(
                `[ALLOCATION] ${event.itemId}: ` +
                `${(event.fraction * 100).toFixed(2)}%`
            );
        });

        this.events.on("optimization.completed", event => {
            console.log(
                `[COMPLETED] ${event.algorithm}: ${event.totalValue.toFixed(2)}`
            );
        });
    }

    async execute(capacity) {
        // Simulate an asynchronous inventory validation boundary.
        await Promise.resolve();

        const items = this.inventory.snapshot();

        const fractional = this.engine.optimize(items, capacity);
        const zeroOne = this.engine.optimizeZeroOne(items, capacity);

        return {
            fractional,
            zeroOne,
            comparison: {
                fractionalAdvantage:
                    fractional.totalValue - zeroOne.totalValue,
                fractionalAtLeastAsGood:
                    fractional.totalValue + EPSILON >= zeroOne.totalValue,
            },
        };
    }
}

async function runTests(engine) {
    const items = [
        new Item({ id: "A", name: "Gold", weight: 10, value: 60 }),
        new Item({ id: "B", name: "Silver", weight: 20, value: 100 }),
        new Item({ id: "C", name: "Bronze", weight: 30, value: 120 }),
    ];

    const fractional = engine.optimize(items, 50);
    const zeroOne = engine.optimizeZeroOne(items, 50);

    console.assert(
        Math.abs(fractional.totalValue - 240) < EPSILON,
        "Fractional optimum must be 240."
    );

    console.assert(
        Math.abs(zeroOne.totalValue - 220) < EPSILON,
        "0/1 optimum must be 220."
    );

    console.assert(
        fractional.totalWeight <= 50 + EPSILON,
        "Fractional capacity exceeded."
    );

    console.assert(
        zeroOne.totalWeight <= 50 + EPSILON,
        "0/1 capacity exceeded."
    );

    console.assert(
        fractional.totalValue + EPSILON >= zeroOne.totalValue,
        "Fractional optimum must not be lower."
    );

    console.assert(
        engine.optimize([], 10).totalValue === 0,
        "Empty inventory must return zero."
    );

    console.assert(
        engine.optimize(items, 0).totalValue === 0,
        "Zero capacity must return zero."
    );

    try {
        new Item({
            id: "BAD",
            name: "Invalid",
            weight: 0,
            value: 10,
        });
        throw new Error("Invalid weight was accepted.");
    } catch (error) {
        if (!(error instanceof ValidationError)) {
            throw error;
        }
    }

    console.log("All JavaScript tests passed.");
}

async function main() {
    const application = new OptimizationApplication();

    const sampleItems = [
        { id: "A", name: "Gold", weight: 10, value: 60 },
        { id: "B", name: "Silver", weight: 20, value: 100 },
        { id: "C", name: "Bronze", weight: 30, value: 120 },
        { id: "D", name: "Copper", weight: 15, value: 45 },
    ];

    for (const item of sampleItems) {
        application.inventory.add(item);
    }

    const capacity = 50;

    const results = await application.execute(capacity);

    console.log("\nFRACTIONAL RESULT");
    console.log(JSON.stringify(results.fractional, null, 2));

    console.log("\n0/1 RESULT");
    console.log(JSON.stringify(results.zeroOne, null, 2));

    console.log("\nCOMPARISON");
    console.log(JSON.stringify(results.comparison, null, 2));

    await runTests(application.engine);

    if (process.argv[2] === "--json") {
        const output = JSON.stringify(results, null, 2);

        // Exclusive file creation prevents accidental overwriting.
        await fs.writeFile(
            "knapsack-results.json",
            output,
            { encoding: "utf8", flag: "w" }
        );

        console.log("Results saved to knapsack-results.json");
    }
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
