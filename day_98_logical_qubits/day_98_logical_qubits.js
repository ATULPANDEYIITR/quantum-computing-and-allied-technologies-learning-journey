"use strict";

/*
 * Logical Qubit Resource and Error Management Engine.
 *
 * Engineering perspective:
 * - Event-driven physical-qubit error simulation.
 * - Logical-qubit encoding and syndrome extraction.
 * - Asynchronous error-correction cycles.
 * - Resource allocation and code-distance analysis.
 * - Monte Carlo benchmarking.
 * - Immutable policy configuration.
 *
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only.
 */

const fs = require("node:fs/promises");
const { EventEmitter } = require("node:events");

const State = Object.freeze({
    ZERO: 0,
    ONE: 1
});

const EventType = Object.freeze({
    ENCODED: "logical:encoded",
    NOISE: "physical:noise",
    SYNDROME: "logical:syndrome",
    CORRECTED: "logical:corrected",
    FAILURE: "logical:failure"
});

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class PhysicalQubit {
    constructor(id, state, errorProbability) {
        if (!Number.isInteger(id) || id < 0) {
            throw new ValidationError("Invalid physical qubit ID.");
        }

        if (![State.ZERO, State.ONE].includes(state)) {
            throw new ValidationError("Invalid qubit state.");
        }

        if (
            !Number.isFinite(errorProbability) ||
            errorProbability < 0 ||
            errorProbability > 1
        ) {
            throw new ValidationError("Invalid error probability.");
        }

        this.id = id;
        this.state = state;
        this.errorProbability = errorProbability;
        this.errorCount = 0;
    }

    applyNoise(rng) {
        if (rng() < this.errorProbability) {
            this.state ^= 1;
            this.errorCount++;
            return true;
        }
        return false;
    }
}

class LogicalQubit {
    constructor(id, physicalQubits) {
        if (!Array.isArray(physicalQubits) ||
            physicalQubits.length < 3 ||
            physicalQubits.length % 2 === 0) {
            throw new ValidationError(
                "Logical qubit requires an odd number of at least three physical qubits."
            );
        }

        this.id = id;
        this.physicalQubits = physicalQubits;
        this.correctionCount = 0;
    }

    get codeDistance() {
        return this.physicalQubits.length;
    }

    get correctableErrors() {
        return Math.floor((this.codeDistance - 1) / 2);
    }

    decode() {
        let ones = 0;

        for (const qubit of this.physicalQubits) {
            ones += qubit.state;
        }

        return ones > Math.floor(this.codeDistance / 2)
            ? State.ONE
            : State.ZERO;
    }

    extractSyndrome() {
        const syndrome = [];

        for (let i = 0; i < this.codeDistance - 1; i++) {
            syndrome.push(
                this.physicalQubits[i].state ^
                this.physicalQubits[i + 1].state
            );
        }

        return Object.freeze({
            bits: Object.freeze(syndrome),
            detected: syndrome.some(Boolean)
        });
    }

    recover() {
        const logicalValue = this.decode();
        let corrections = 0;

        for (const qubit of this.physicalQubits) {
            if (qubit.state !== logicalValue) {
                qubit.state = logicalValue;
                corrections++;
            }
        }

        this.correctionCount += corrections;

        return corrections;
    }
}

class DeterministicRandom {
    constructor(seed = 123456789) {
        this.state = seed >>> 0;
    }

    next() {
        // Mulberry32 pseudorandom number generator.
        let t = this.state += 0x6D2B79F5;
        t = Math.imul(t ^ (t >>> 15), t | 1);
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    }
}

class QuantumRepository extends EventEmitter {
    constructor(policy = {}) {
        super();

        this.policy = Object.freeze({
            physicalErrorRate: policy.physicalErrorRate ?? 0.01,
            maximumPhysicalQubits: policy.maximumPhysicalQubits ?? 1000,
            minimumCodeDistance: policy.minimumCodeDistance ?? 3
        });

        const p = this.policy;

        if (
            !Number.isFinite(p.physicalErrorRate) ||
            p.physicalErrorRate < 0 ||
            p.physicalErrorRate > 1
        ) {
            throw new ValidationError("Invalid physical error rate.");
        }

        if (
            !Number.isInteger(p.maximumPhysicalQubits) ||
            p.maximumPhysicalQubits < 3
        ) {
            throw new ValidationError("Invalid qubit resource limit.");
        }

        this.qubits = new Map();
        this.logicalQubits = new Map();
        this.nextPhysicalId = 0;
        this.nextLogicalId = 0;
        this.random = new DeterministicRandom();
    }

    allocateLogicalQubit(state = State.ZERO, distance = 3) {
        if (![State.ZERO, State.ONE].includes(state)) {
            throw new ValidationError("Invalid logical state.");
        }

        if (
            !Number.isInteger(distance) ||
            distance < this.policy.minimumCodeDistance ||
            distance % 2 === 0
        ) {
            throw new ValidationError("Invalid code distance.");
        }

        const allocated = this.qubits.size;

        if (
            allocated + distance >
            this.policy.maximumPhysicalQubits
        ) {
            throw new Error("Physical qubit capacity exceeded.");
        }

        const physical = [];

        for (let i = 0; i < distance; i++) {
            const qubit = new PhysicalQubit(
                this.nextPhysicalId++,
                state,
                this.policy.physicalErrorRate
            );

            this.qubits.set(qubit.id, qubit);
            physical.push(qubit);
        }

        const logical = new LogicalQubit(
            this.nextLogicalId++,
            physical
        );

        this.logicalQubits.set(logical.id, logical);

        this.emit(EventType.ENCODED, {
            logicalId: logical.id,
            physicalIds: physical.map(q => q.id),
            distance
        });

        return logical;
    }

    async executeCycle(logicalId) {
        const logical = this.logicalQubits.get(logicalId);

        if (!logical) {
            throw new Error(`Unknown logical qubit: ${logicalId}`);
        }

        const originalValue = logical.decode();
        let errors = 0;

        // Yield between physical-qubit operations to model asynchronous work.
        for (const qubit of logical.physicalQubits) {
            await Promise.resolve();

            if (qubit.applyNoise(() => this.random.next())) {
                errors++;
                this.emit(EventType.NOISE, {
                    logicalId,
                    physicalId: qubit.id
                });
            }
        }

        const syndrome = logical.extractSyndrome();

        this.emit(EventType.SYNDROME, {
            logicalId,
            syndrome: syndrome.bits,
            detected: syndrome.detected
        });

        const corrections = logical.recover();
        const finalValue = logical.decode();

        const result = {
            logicalId,
            introducedErrors: errors,
            syndrome: syndrome.bits,
            detected: syndrome.detected,
            corrections,
            originalValue,
            finalValue,
            preserved: originalValue === finalValue
        };

        if (result.preserved) {
            this.emit(EventType.CORRECTED, result);
        } else {
            this.emit(EventType.FAILURE, result);
        }

        return Object.freeze(result);
    }

    resourceReport() {
        const logicalCount = this.logicalQubits.size;
        const physicalCount = this.qubits.size;

        return Object.freeze({
            logicalQubits: logicalCount,
            physicalQubits: physicalCount,
            overheadRatio: logicalCount === 0
                ? 0
                : physicalCount / logicalCount,
            utilization: physicalCount /
                this.policy.maximumPhysicalQubits
        });
    }
}

function binomialLogicalErrorRate(p, distance) {
    if (!Number.isFinite(p) || p < 0 || p > 1) {
        throw new ValidationError("Invalid probability.");
    }

    if (!Number.isInteger(distance) ||
        distance < 1 || distance % 2 === 0) {
        throw new ValidationError("Distance must be positive and odd.");
    }

    const threshold = Math.floor(distance / 2) + 1;

    function choose(n, k) {
        let value = 1;

        for (let i = 1; i <= k; i++) {
            value = value * (n - i + 1) / i;
        }

        return value;
    }

    let probability = 0;

    for (let errors = threshold; errors <= distance; errors++) {
        probability += choose(distance, errors) *
            p ** errors *
            (1 - p) ** (distance - errors);
    }

    return probability;
}

async function benchmark(p, distance, trials, seed = 1234) {
    if (!Number.isInteger(trials) || trials <= 0) {
        throw new ValidationError("Trials must be positive.");
    }

    const rng = new DeterministicRandom(seed);
    const threshold = Math.floor(distance / 2) + 1;
    let failures = 0;

    for (let trial = 0; trial < trials; trial++) {
        let errors = 0;

        for (let i = 0; i < distance; i++) {
            if (rng.next() < p) errors++;
        }

        if (errors >= threshold) failures++;

        if (trial % 10000 === 0) {
            await Promise.resolve();
        }
    }

    return Object.freeze({
        physicalErrorRate: p,
        codeDistance: distance,
        trials,
        failures,
        measuredRate: failures / trials,
        theoreticalRate: binomialLogicalErrorRate(p, distance)
    });
}

async function runTests() {
    const repository = new QuantumRepository({
        physicalErrorRate: 0,
        maximumPhysicalQubits: 20
    });

    let encodedEvents = 0;
    repository.on(EventType.ENCODED, () => encodedEvents++);

    const logical = repository.allocateLogicalQubit(State.ZERO, 3);

    logical.physicalQubits[0].state = State.ONE;

    const syndrome = logical.extractSyndrome();

    if (!syndrome.detected) {
        throw new Error("Syndrome detection test failed.");
    }

    logical.recover();

    if (logical.decode() !== State.ZERO) {
        throw new Error("Recovery test failed.");
    }

    if (encodedEvents !== 1) {
        throw new Error("Event handling test failed.");
    }

    if (Math.abs(binomialLogicalErrorRate(0.1, 3) - 0.028) > 1e-10) {
        throw new Error("Probability test failed.");
    }

    let rejected = false;

    try {
        repository.allocateLogicalQubit(State.ZERO, 4);
    } catch (error) {
        rejected = error instanceof ValidationError;
    }

    if (!rejected) {
        throw new Error("Invalid distance was accepted.");
    }

    console.log("All JavaScript tests passed.");
}

async function main() {
    const repository = new QuantumRepository({
        physicalErrorRate: 0.01,
        maximumPhysicalQubits: 100
    });

    repository.on(EventType.NOISE, event => {
        console.log("Physical error:", event);
    });

    repository.on(EventType.SYNDROME, event => {
        console.log("Syndrome:", event);
    });

    repository.on(EventType.FAILURE, event => {
        console.error("Logical failure:", event);
    });

    const logical = repository.allocateLogicalQubit(
        State.ZERO,
        5
    );

    console.log("\nLogical qubit allocation");
    console.log(repository.resourceReport());

    console.log("\nAsynchronous error-correction cycles");

    for (let i = 0; i < 5; i++) {
        console.log(await repository.executeCycle(logical.id));
    }

    console.log("\nLogical error-rate analysis");

    const reports = [];

    for (const distance of [3, 5, 7, 9]) {
        reports.push(
            await benchmark(0.01, distance, 50000, distance)
        );
    }

    console.table(reports);

    const report = {
        resources: repository.resourceReport(),
        benchmarks: reports
    };

    // Write atomically so an interrupted run does not corrupt the report.
    const temporary = "logical_qubit_report.json.tmp";

    await fs.writeFile(
        temporary,
        JSON.stringify(report, null, 2),
        { encoding: "utf8", mode: 0o600 }
    );

    await fs.rename(temporary, "logical_qubit_report.json");

    await runTests();
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
