"use strict";

/*
 * Three-Qubit Bit-Flip Quantum Error Correction
 *
 * Implements a state-vector quantum simulator with:
 * - Logical encoding
 * - Pauli gates
 * - Controlled-X gates
 * - Stabilizer syndrome extraction
 * - Projective syndrome measurement
 * - Recovery operations
 * - Depolarized bit-flip probability experiments
 * - Asynchronous experiment execution
 * - Event-driven experiment monitoring
 *
 * Runtime: Node.js 18+
 */

const { EventEmitter } = require("node:events");
const assert = require("node:assert/strict");

const DIMENSION = 8;
const EPSILON = 1e-10;

const ErrorLocation = Object.freeze({
    NONE: "NONE",
    QUBIT_0: "QUBIT_0",
    QUBIT_1: "QUBIT_1",
    QUBIT_2: "QUBIT_2"
});

const SYNDROME_MAP = new Map([
    ["00", ErrorLocation.NONE],
    ["10", ErrorLocation.QUBIT_0],
    ["11", ErrorLocation.QUBIT_1],
    ["01", ErrorLocation.QUBIT_2]
]);

class QuantumValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "QuantumValidationError";
    }
}

class QuantumState {
    constructor(alpha, beta) {
        this.alpha = Complex.from(alpha);
        this.beta = Complex.from(beta);

        const norm =
            this.alpha.absSquared() +
            this.beta.absSquared();

        if (Math.abs(norm - 1) > EPSILON) {
            throw new QuantumValidationError(
                "Logical state must be normalized."
            );
        }

        Object.freeze(this);
    }
}

class Complex {
    constructor(real, imaginary = 0) {
        if (!Number.isFinite(real) || !Number.isFinite(imaginary)) {
            throw new QuantumValidationError(
                "Complex amplitudes must be finite."
            );
        }

        this.re = real;
        this.im = imaginary;
    }

    static from(value) {
        if (value instanceof Complex) {
            return value;
        }

        if (typeof value === "number") {
            return new Complex(value);
        }

        throw new QuantumValidationError(
            "Amplitude must be a number or Complex instance."
        );
    }

    add(other) {
        return new Complex(
            this.re + other.re,
            this.im + other.im
        );
    }

    subtract(other) {
        return new Complex(
            this.re - other.re,
            this.im - other.im
        );
    }

    multiply(other) {
        return new Complex(
            this.re * other.re - this.im * other.im,
            this.re * other.im + this.im * other.re
        );
    }

    conjugate() {
        return new Complex(this.re, -this.im);
    }

    scale(value) {
        return new Complex(
            this.re * value,
            this.im * value
        );
    }

    absSquared() {
        return this.re ** 2 + this.im ** 2;
    }
}

class RandomSource {
    constructor(seed = 123456789) {
        this.state = seed >>> 0;
    }

    next() {
        // Deterministic xorshift32 generator for reproducible experiments.
        let x = this.state;

        x ^= x << 13;
        x ^= x >>> 17;
        x ^= x << 5;

        this.state = x >>> 0;

        return this.state / 4294967296;
    }
}

class ThreeQubitSimulator extends EventEmitter {

    constructor(seed = 123456789) {
        super();
        this.random = new RandomSource(seed);
    }

    validate(state) {
        if (!Array.isArray(state) || state.length !== DIMENSION) {
            throw new QuantumValidationError(
                "An eight-amplitude state is required."
            );
        }

        let norm = 0;

        for (const amplitude of state) {
            if (!(amplitude instanceof Complex)) {
                throw new QuantumValidationError(
                    "Invalid amplitude representation."
                );
            }

            norm += amplitude.absSquared();
        }

        if (Math.abs(norm - 1) > EPSILON) {
            throw new QuantumValidationError(
                `State normalization error: ${norm}`
            );
        }
    }

    encode(logicalState) {
        if (!(logicalState instanceof QuantumState)) {
            throw new QuantumValidationError(
                "Invalid logical quantum state."
            );
        }

        const state = Array.from(
            { length: DIMENSION },
            () => new Complex(0)
        );

        state[0] = logicalState.alpha;
        state[7] = logicalState.beta;

        return state;
    }

    applyX(state, qubit) {
        this.validate(state);
        this.validateQubit(qubit);

        const mask = 1 << (2 - qubit);

        const result = Array(DIMENSION);

        for (let i = 0; i < DIMENSION; i++) {
            result[i ^ mask] = state[i];
        }

        return result;
    }

    applyZ(state, qubit) {
        this.validate(state);
        this.validateQubit(qubit);

        const mask = 1 << (2 - qubit);

        return state.map((amplitude, index) => {
            return index & mask
                ? amplitude.scale(-1)
                : amplitude;
        });
    }

    applyHadamard(state, qubit) {
        this.validate(state);
        this.validateQubit(qubit);

        const mask = 1 << (2 - qubit);
        const result = state.slice();
        const factor = 1 / Math.sqrt(2);

        for (let i = 0; i < DIMENSION; i++) {
            if ((i & mask) === 0) {
                const j = i | mask;
                const a = state[i];
                const b = state[j];

                result[i] = a.add(b).scale(factor);
                result[j] = a.subtract(b).scale(factor);
            }
        }

        return result;
    }

    applyCNOT(state, control, target) {
        this.validate(state);
        this.validateQubit(control);
        this.validateQubit(target);

        if (control === target) {
            throw new QuantumValidationError(
                "Control and target must differ."
            );
        }

        const controlMask = 1 << (2 - control);
        const targetMask = 1 << (2 - target);

        const result = state.slice();

        for (let i = 0; i < DIMENSION; i++) {
            if (
                (i & controlMask) !== 0 &&
                (i & targetMask) === 0
            ) {
                const j = i | targetMask;

                result[i] = state[j];
                result[j] = state[i];
            }
        }

        return result;
    }

    validateQubit(qubit) {
        if (![0, 1, 2].includes(qubit)) {
            throw new QuantumValidationError(
                "Qubit index must be 0, 1, or 2."
            );
        }
    }

    syndromeDistribution(state) {
        this.validate(state);

        const distribution = new Map();

        for (let index = 0; index < DIMENSION; index++) {
            const probability = state[index].absSquared();

            if (probability < EPSILON) {
                continue;
            }

            const q0 = (index >> 2) & 1;
            const q1 = (index >> 1) & 1;
            const q2 = index & 1;

            const syndrome =
                `${q0 ^ q1}${q1 ^ q2}`;

            distribution.set(
                syndrome,
                (distribution.get(syndrome) || 0) + probability
            );
        }

        return distribution;
    }

    measureSyndrome(state) {
        const distribution = this.syndromeDistribution(state);

        const draw = this.random.next();
        let cumulative = 0;

        for (const [syndrome, probability] of distribution) {
            cumulative += probability;

            if (draw < cumulative) {
                this.emit("syndrome", {
                    syndrome,
                    probability
                });

                return syndrome;
            }
        }

        return [...distribution.keys()].at(-1);
    }

    identifyError(syndrome) {
        const error = SYNDROME_MAP.get(syndrome);

        if (!error) {
            throw new QuantumValidationError(
                "Unknown syndrome."
            );
        }

        return error;
    }

    correct(state, error) {
        const mapping = {
            [ErrorLocation.NONE]: null,
            [ErrorLocation.QUBIT_0]: 0,
            [ErrorLocation.QUBIT_1]: 1,
            [ErrorLocation.QUBIT_2]: 2
        };

        if (!(error in mapping)) {
            throw new QuantumValidationError(
                "Unsupported recovery operation."
            );
        }

        const qubit = mapping[error];

        return qubit === null
            ? state.slice()
            : this.applyX(state, qubit);
    }

    fidelity(original, recovered) {
        this.validate(recovered);

        const alpha = original.alpha;
        const beta = original.beta;

        const overlap =
            alpha.conjugate().multiply(recovered[0])
                .add(
                    beta.conjugate().multiply(recovered[7])
                );

        return Math.min(1, overlap.absSquared());
    }

    run(logicalState, errorQubits = []) {
        if (!Array.isArray(errorQubits)) {
            throw new QuantumValidationError(
                "Error locations must be an array."
            );
        }

        if (new Set(errorQubits).size !== errorQubits.length) {
            throw new QuantumValidationError(
                "Duplicate error locations."
            );
        }

        errorQubits.forEach(q => this.validateQubit(q));

        const encoded = this.encode(logicalState);
        let corrupted = encoded.slice();

        for (const qubit of errorQubits) {
            corrupted = this.applyX(corrupted, qubit);
        }

        const syndrome = this.measureSyndrome(corrupted);
        const detected = this.identifyError(syndrome);
        const recovered = this.correct(corrupted, detected);
        const fidelity = this.fidelity(logicalState, recovered);

        const result = Object.freeze({
            errorQubits: [...errorQubits],
            syndrome,
            detected,
            fidelity,
            success: Math.abs(fidelity - 1) < EPSILON
        });

        this.emit("experiment", result);

        return result;
    }

    async runBatch(logicalState, experiments) {
        if (!Number.isInteger(experiments) || experiments <= 0) {
            throw new QuantumValidationError(
                "Experiment count must be a positive integer."
            );
        }

        const results = [];

        for (let i = 0; i < experiments; i++) {
            // Yield control to the event loop between experiments.
            await new Promise(resolve => setImmediate(resolve));

            const errors = [];

            for (let qubit = 0; qubit < 3; qubit++) {
                if (this.random.next() < 0.05) {
                    errors.push(qubit);
                }
            }

            results.push(this.run(logicalState, errors));
        }

        const successes = results.filter(r => r.success).length;

        return {
            experiments,
            successes,
            failures: experiments - successes,
            successRate: successes / experiments,
            theoreticalFailureRate: 3 * 0.05 ** 2 * 0.95 + 0.05 ** 3
        };
    }
}

async function main() {
    const simulator = new ThreeQubitSimulator(2026);

    const logical = new QuantumState(
        new Complex(1 / Math.sqrt(2)),
        new Complex(1 / Math.sqrt(2))
    );

    simulator.on("syndrome", event => {
        console.log(
            `Measured syndrome ${event.syndrome}`
        );
    });

    simulator.on("experiment", event => {
        console.log(
            `Detected ${event.detected}, fidelity ${event.fidelity.toFixed(4)}`
        );
    });

    console.log("\nTHREE-QUBIT BIT-FLIP CODE\n");

    for (const errors of [[], [0], [1], [2], [0, 1], [0, 1, 2]]) {
        console.log(`\nPhysical errors: ${JSON.stringify(errors)}`);

        const result = simulator.run(logical, errors);

        console.log(result);
    }

    console.log("\nAsynchronous Monte Carlo experiment:");

    const statistics = await simulator.runBatch(logical, 1000);

    console.log(statistics);

    console.log("\nRunning validation tests...");

    const testSimulator = new ThreeQubitSimulator(42);

    for (let qubit = 0; qubit < 3; qubit++) {
        const result = testSimulator.run(logical, [qubit]);
        assert.equal(result.success, true);
        assert.ok(Math.abs(result.fidelity - 1) < EPSILON);
    }

    assert.throws(
        () => testSimulator.applyX([], 0),
        QuantumValidationError
    );

    assert.throws(
        () => testSimulator.applyX(testSimulator.encode(logical), 4),
        QuantumValidationError
    );

    assert.throws(
        () => testSimulator.run(logical, [0, 0]),
        QuantumValidationError
    );

    console.log("All tests passed.");
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
