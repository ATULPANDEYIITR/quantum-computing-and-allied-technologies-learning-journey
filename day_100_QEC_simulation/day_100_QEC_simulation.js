"use strict";

/**
 * Quantum Error Correction Simulation
 *
 * Event-driven three-qubit bit-flip repetition code.
 *
 * Features:
 * - Logical encoding
 * - Independent bit-flip noise
 * - Stabilizer syndrome measurements
 * - Syndrome-to-correction mapping
 * - Correction event dispatch
 * - Monte Carlo evaluation
 * - Analytical logical error probability
 * - Asynchronous experiment execution
 *
 * Run:
 * node qec_simulation.js
 */

const { EventEmitter } = require("node:events");
const { randomUUID } = require("node:crypto");

const QUBIT_COUNT = 3;

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class SimulationError extends Error {
    constructor(message) {
        super(message);
        this.name = "SimulationError";
    }
}

const LogicalState = Object.freeze({
    ZERO: 0,
    ONE: 1
});

function validateBit(value) {
    if (value !== 0 && value !== 1) {
        throw new ValidationError("Logical and physical bits must be 0 or 1.");
    }
}

function validateProbability(probability) {
    if (
        typeof probability !== "number" ||
        !Number.isFinite(probability) ||
        probability < 0 ||
        probability > 1
    ) {
        throw new ValidationError(
            "Error probability must be a finite number between 0 and 1."
        );
    }
}

function validateTrials(trials) {
    if (!Number.isSafeInteger(trials) || trials <= 0) {
        throw new ValidationError(
            "Trial count must be a positive safe integer."
        );
    }
}

function validateRegister(qubits) {
    if (!Array.isArray(qubits) || qubits.length !== QUBIT_COUNT) {
        throw new ValidationError("A register must contain exactly three qubits.");
    }

    qubits.forEach(validateBit);
}

class SeededRandom {
    /**
     * Deterministic generator for reproducible simulation.
     * This is not a cryptographic random-number generator.
     */
    constructor(seed = 42) {
        if (!Number.isSafeInteger(seed)) {
            throw new ValidationError("Seed must be a safe integer.");
        }

        this.state = seed >>> 0;
    }

    next() {
        this.state = (this.state + 0x6D2B79F5) >>> 0;

        let value = this.state;

        value = Math.imul(
            value ^ (value >>> 15),
            value | 1
        );

        value ^= value + Math.imul(
            value ^ (value >>> 7),
            value | 61
        );

        return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
    }
}

class QuantumRegister {
    constructor(logicalBit) {
        validateBit(logicalBit);
        this.qubits = Array(QUBIT_COUNT).fill(logicalBit);
    }

    static from(qubits) {
        validateRegister(qubits);
        const register = Object.create(QuantumRegister.prototype);
        register.qubits = [...qubits];
        return register;
    }

    snapshot() {
        return Object.freeze([...this.qubits]);
    }

    applyBitFlip(position) {
        if (!Number.isInteger(position) || position < 0 || position >= 3) {
            throw new ValidationError("Invalid qubit position.");
        }

        this.qubits[position] ^= 1;
    }

    decode() {
        return Number(this.qubits.reduce((sum, bit) => sum + bit, 0) >= 2);
    }
}

class NoiseChannel {
    constructor(random) {
        this.random = random;
    }

    apply(register, probability) {
        validateProbability(probability);

        const errors = [];

        for (let index = 0; index < QUBIT_COUNT; index++) {
            if (this.random.next() < probability) {
                register.applyBitFlip(index);
                errors.push(index);
            }
        }

        return Object.freeze(errors);
    }
}

class StabilizerMeasurement {
    /**
     * Measures Z0Z1 and Z1Z2.
     *
     * Computational-basis parity:
     * equal bits -> 0
     * unequal bits -> 1
     */
    measure(register) {
        const qubits = register.snapshot();

        return Object.freeze({
            first: qubits[0] ^ qubits[1],
            second: qubits[1] ^ qubits[2]
        });
    }

    identify(syndrome) {
        const key = `${syndrome.first}${syndrome.second}`;

        const lookup = new Map([
            ["00", null],
            ["10", 0],
            ["11", 1],
            ["01", 2]
        ]);

        if (!lookup.has(key)) {
            throw new SimulationError("Unknown syndrome.");
        }

        return lookup.get(key);
    }
}

class CorrectionEngine extends EventEmitter {
    constructor() {
        super();
    }

    correct(register, syndrome) {
        const measurement = new StabilizerMeasurement();
        const position = measurement.identify(syndrome);

        if (position !== null) {
            register.applyBitFlip(position);

            this.emit("correction", {
                position,
                syndrome
            });
        }

        return position;
    }
}

class QECController extends EventEmitter {
    constructor(seed = 42) {
        super();

        this.random = new SeededRandom(seed);
        this.noise = new NoiseChannel(this.random);
        this.measurement = new StabilizerMeasurement();
        this.correction = new CorrectionEngine();

        this.correction.on("correction", event => {
            this.emit("correction", event);
        });
    }

    execute(logicalBit, probability) {
        validateBit(logicalBit);
        validateProbability(probability);

        const register = new QuantumRegister(logicalBit);
        const original = register.snapshot();

        const errors = this.noise.apply(register, probability);
        const noisy = register.snapshot();

        const syndrome = this.measurement.measure(register);
        const correctionPosition = this.correction.correct(
            register,
            syndrome
        );

        const corrected = register.snapshot();
        const decoded = register.decode();

        const result = Object.freeze({
            id: randomUUID(),
            original,
            noisy,
            errors,
            syndrome,
            correctionPosition,
            corrected,
            decoded,
            success: decoded === logicalBit
        });

        this.emit("completed", result);

        return result;
    }
}

class ExperimentRunner {
    constructor(controller) {
        this.controller = controller;
    }

    async run({
        trials,
        errorRate,
        logicalBit = LogicalState.ZERO,
        batchSize = 1000
    }) {
        validateTrials(trials);
        validateProbability(errorRate);
        validateBit(logicalBit);

        if (!Number.isSafeInteger(batchSize) || batchSize <= 0) {
            throw new ValidationError("Batch size must be positive.");
        }

        let failures = 0;
        let corrections = 0;
        let completed = 0;

        while (completed < trials) {
            const currentBatch = Math.min(
                batchSize,
                trials - completed
            );

            for (let index = 0; index < currentBatch; index++) {
                const result = this.controller.execute(
                    logicalBit,
                    errorRate
                );

                if (!result.success) {
                    failures++;
                }

                if (result.correctionPosition !== null) {
                    corrections++;
                }
            }

            completed += currentBatch;

            this.controller.emit("progress", {
                completed,
                total: trials
            });

            // Yield to the event loop between batches.
            await new Promise(resolve => setImmediate(resolve));
        }

        const observed = failures / trials;

        return Object.freeze({
            trials,
            errorRate,
            failures,
            observedLogicalErrorRate: observed,
            theoreticalLogicalErrorRate:
                3 * errorRate ** 2 - 2 * errorRate ** 3,
            corrections,
            improvementRatio:
                errorRate === 0 ? null : observed / errorRate
        });
    }
}

function printSingleResult(result) {
    console.log("\nSingle execution");
    console.log("------------------------------");
    console.log("Initial register:", result.original);
    console.log("Noisy register:", result.noisy);
    console.log("Actual errors:", result.errors);
    console.log("Syndrome:", result.syndrome);
    console.log("Corrected position:", result.correctionPosition);
    console.log("Corrected register:", result.corrected);
    console.log("Decoded bit:", result.decoded);
    console.log("Success:", result.success);
}

async function main() {
    const controller = new QECController(42);

    controller.on("correction", event => {
        console.log(
            `Correction event: X applied to qubit ${event.position}`
        );
    });

    controller.on("progress", event => {
        if (event.completed === event.total) {
            console.log(`Completed ${event.completed} trials.`);
        }
    });

    controller.on("completed", result => {
        if (!result.success) {
            console.error(
                `Logical failure detected: ${result.id}`
            );
        }
    });

    const runner = new ExperimentRunner(controller);

    const single = controller.execute(
        LogicalState.ZERO,
        0.10
    );

    printSingleResult(single);

    console.log("\nMonte Carlo results");
    console.log("------------------------------");

    for (const probability of [
        0.001,
        0.01,
        0.05,
        0.10,
        0.15,
        0.20,
        0.30
    ]) {
        const report = await runner.run({
            trials: 10000,
            errorRate: probability,
            logicalBit: LogicalState.ZERO,
            batchSize: 1000
        });

        console.log({
            physicalErrorRate: probability,
            observedLogicalErrorRate:
                report.observedLogicalErrorRate,
            theoreticalLogicalErrorRate:
                report.theoreticalLogicalErrorRate,
            logicalFailures: report.failures
        });
    }

    runAssertions();
}

function runAssertions() {
    const measurement = new StabilizerMeasurement();
    const correction = new CorrectionEngine();

    const expected = [
        { qubits: [1, 0, 0], position: 0 },
        { qubits: [0, 1, 0], position: 1 },
        { qubits: [0, 0, 1], position: 2 },
        { qubits: [1, 1, 1], position: null }
    ];

    for (const test of expected) {
        const register = QuantumRegister.from(test.qubits);
        const syndrome = measurement.measure(register);

        const position = correction.correct(
            register,
            syndrome
        );

        if (position !== test.position) {
            throw new SimulationError("Syndrome test failed.");
        }
    }

    const twoErrorRegister = QuantumRegister.from([1, 1, 0]);
    const syndrome = measurement.measure(twoErrorRegister);

    correction.correct(twoErrorRegister, syndrome);

    if (twoErrorRegister.decode() !== 1) {
        throw new SimulationError(
            "Two-error limitation test failed."
        );
    }

    const expectedProbability = 3 * 0.1 ** 2 - 2 * 0.1 ** 3;

    if (Math.abs(expectedProbability - 0.028) > 1e-12) {
        throw new SimulationError("Analytical probability test failed.");
    }

    console.log("\nAll deterministic assertions passed.");
}

main().catch(error => {
    console.error("QEC simulation failed:", error.message);
    process.exitCode = 1;
});
