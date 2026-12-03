"use strict";

/*
 * Three-Qubit Phase-Flip Quantum Error Correction.
 *
 * Node.js 18+.
 *
 * Implements a complex-amplitude state-vector simulator,
 * stabilizer measurements, syndrome decoding, recovery,
 * stochastic phase noise, and asynchronous experiments.
 */

const QUBITS = 3;
const SIZE = 1 << QUBITS;
const EPSILON = 1e-10;

class QuantumError extends Error {}

class ValidationError extends QuantumError {}

class Complex {
    constructor(re = 0, im = 0) {
        this.re = re;
        this.im = im;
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

    scale(value) {
        return new Complex(
            this.re * value,
            this.im * value
        );
    }

    conjugate() {
        return new Complex(this.re, -this.im);
    }

    magnitudeSquared() {
        return this.re ** 2 + this.im ** 2;
    }
}

function validateQubit(qubit) {
    if (!Number.isInteger(qubit) || qubit < 0 || qubit >= QUBITS) {
        throw new ValidationError("Qubit index must be 0, 1, or 2.");
    }
}

class QuantumState {
    constructor(amplitudes) {
        if (!Array.isArray(amplitudes) || amplitudes.length !== SIZE) {
            throw new ValidationError(
                "A three-qubit state requires eight amplitudes."
            );
        }

        this.amplitudes = amplitudes.map(a =>
            a instanceof Complex
                ? new Complex(a.re, a.im)
                : new Complex(a, 0)
        );

        this.normalize();
    }

    normalize() {
        const norm = Math.sqrt(
            this.amplitudes.reduce(
                (sum, a) => sum + a.magnitudeSquared(),
                0
            )
        );

        if (!Number.isFinite(norm) || norm < EPSILON) {
            throw new QuantumError("Invalid state normalization.");
        }

        this.amplitudes = this.amplitudes.map(
            a => a.scale(1 / norm)
        );
    }

    clone() {
        return new QuantumState(this.amplitudes);
    }

    hadamard(qubit) {
        validateQubit(qubit);

        const mask = 1 << (2 - qubit);
        const factor = 1 / Math.sqrt(2);
        const result = this.amplitudes.map(
            a => new Complex(a.re, a.im)
        );

        for (let i = 0; i < SIZE; i++) {
            if ((i & mask) === 0) {
                const j = i | mask;
                const a = this.amplitudes[i];
                const b = this.amplitudes[j];

                result[i] = a.add(b).scale(factor);
                result[j] = a.subtract(b).scale(factor);
            }
        }

        this.amplitudes = result;
    }

    phaseFlip(qubit) {
        validateQubit(qubit);

        const mask = 1 << (2 - qubit);

        this.amplitudes = this.amplitudes.map(
            (amplitude, index) =>
                (index & mask)
                    ? amplitude.scale(-1)
                    : amplitude
        );
    }

    cnot(control, target) {
        validateQubit(control);
        validateQubit(target);

        if (control === target) {
            throw new ValidationError(
                "Control and target must differ."
            );
        }

        const controlMask = 1 << (2 - control);
        const targetMask = 1 << (2 - target);
        const result = Array.from(
            { length: SIZE },
            () => new Complex()
        );

        for (let i = 0; i < SIZE; i++) {
            const destination =
                (i & controlMask)
                    ? i ^ targetMask
                    : i;

            result[destination] = this.amplitudes[i];
        }

        this.amplitudes = result;
    }

    expectationXPair(first, second) {
        validateQubit(first);
        validateQubit(second);

        if (first === second) {
            throw new ValidationError(
                "Stabilizer indices must differ."
            );
        }

        const mask =
            (1 << (2 - first)) |
            (1 << (2 - second));

        let expectation = 0;

        for (let i = 0; i < SIZE; i++) {
            const paired = this.amplitudes[i ^ mask];
            const amplitude = this.amplitudes[i];

            const product = paired.conjugate().multiply(amplitude);
            expectation += product.re;
        }

        return expectation;
    }

    measureXPair(first, second, rng) {
        const expectation = this.expectationXPair(first, second);

        const probabilityNegative = Math.max(
            0,
            Math.min(1, (1 - expectation) / 2)
        );

        const outcome = rng() < probabilityNegative ? 1 : 0;
        const eigenvalue = outcome === 1 ? -1 : 1;

        const mask =
            (1 << (2 - first)) |
            (1 << (2 - second));

        const result = [];

        for (let i = 0; i < SIZE; i++) {
            const projected = this.amplitudes[i].add(
                this.amplitudes[i ^ mask].scale(eigenvalue)
            ).scale(0.5);

            result.push(projected);
        }

        this.amplitudes = result;
        this.normalize();

        return outcome;
    }

    fidelity(reference) {
        let real = 0;
        let imaginary = 0;

        for (let i = 0; i < SIZE; i++) {
            const a = reference.amplitudes[i].conjugate();
            const product = a.multiply(this.amplitudes[i]);

            real += product.re;
            imaginary += product.im;
        }

        return Math.min(
            1,
            real * real + imaginary * imaginary
        );
    }
}

class SeededRandom {
    constructor(seed = 2026) {
        this.state = seed >>> 0;
    }

    next() {
        this.state = (
            Math.imul(this.state, 1664525) + 1013904223
        ) >>> 0;

        return this.state / 4294967296;
    }
}

class PhaseFlipCode {
    constructor(seed = 2026) {
        this.random = new SeededRandom(seed);
    }

    encode(alpha, beta) {
        const norm = Math.sqrt(
            alpha.magnitudeSquared() +
            beta.magnitudeSquared()
        );

        if (norm < EPSILON) {
            throw new ValidationError("Invalid logical input.");
        }

        alpha = alpha.scale(1 / norm);
        beta = beta.scale(1 / norm);

        const amplitudes = Array.from(
            { length: SIZE },
            () => new Complex()
        );

        // Repetition encoding followed by three Hadamard gates.
        amplitudes[0] = alpha;
        amplitudes[7] = beta;

        const state = new QuantumState(amplitudes);

        for (let q = 0; q < QUBITS; q++) {
            state.hadamard(q);
        }

        return state;
    }

    extractSyndrome(state) {
        return {
            first: state.measureXPair(
                0, 1, () => this.random.next()
            ),
            second: state.measureXPair(
                1, 2, () => this.random.next()
            )
        };
    }

    decode(syndrome) {
        const key = `${syndrome.first}${syndrome.second}`;

        const decoder = new Map([
            ["00", null],
            ["10", 0],
            ["11", 1],
            ["01", 2]
        ]);

        if (!decoder.has(key)) {
            throw new QuantumError("Unknown syndrome.");
        }

        return decoder.get(key);
    }

    recover(state, syndrome) {
        const qubit = this.decode(syndrome);

        if (qubit !== null) {
            state.phaseFlip(qubit);
        }

        return qubit;
    }

    applyNoise(state, probability) {
        if (
            typeof probability !== "number" ||
            !Number.isFinite(probability) ||
            probability < 0 ||
            probability > 1
        ) {
            throw new ValidationError(
                "Probability must be between zero and one."
            );
        }

        const errors = [];

        for (let qubit = 0; qubit < QUBITS; qubit++) {
            if (this.random.next() < probability) {
                state.phaseFlip(qubit);
                errors.push(qubit);
            }
        }

        return errors;
    }

    correct(state) {
        const syndrome = this.extractSyndrome(state);
        const correction = this.recover(state, syndrome);

        return { syndrome, correction };
    }
}

class Experiment {
    constructor(code, probability) {
        if (probability < 0 || probability > 1) {
            throw new ValidationError("Invalid noise probability.");
        }

        this.code = code;
        this.probability = probability;
        this.results = [];
    }

    async execute(trials) {
        if (!Number.isInteger(trials) || trials <= 0) {
            throw new ValidationError(
                "Trial count must be a positive integer."
            );
        }

        const alpha = new Complex(
            1 / Math.sqrt(2), 0
        );

        const beta = new Complex(
            0, 1 / Math.sqrt(2)
        );

        const reference = this.code.encode(alpha, beta);

        let correctable = 0;
        let uncorrectable = 0;

        for (let i = 0; i < trials; i++) {
            const noisy = reference.clone();

            const errors = this.code.applyNoise(
                noisy, this.probability
            );

            const result = this.code.correct(noisy);
            const fidelity = noisy.fidelity(reference);

            const success = errors.length <= 1 &&
                Math.abs(fidelity - 1) < 1e-8;

            if (success) {
                correctable++;
            } else {
                uncorrectable++;
            }

            this.results.push({
                errors,
                syndrome: result.syndrome,
                fidelity,
                success
            });

            // Yield periodically so large experiments do not
            // monopolize the JavaScript event loop.
            if (i % 100 === 99) {
                await new Promise(resolve => setImmediate(resolve));
            }
        }

        return {
            trials,
            correctable,
            uncorrectable,
            observedSuccessRate: correctable / trials,
            theoreticalSuccessRate:
                (1 - this.probability) ** 3 +
                3 * this.probability *
                (1 - this.probability) ** 2
        };
    }
}

async function main() {
    const code = new PhaseFlipCode(12345);

    const alpha = new Complex(0.6, 0.2);
    const beta = new Complex(0.4, Math.sqrt(0.56));

    const reference = code.encode(alpha, beta);

    console.log("THREE-QUBIT PHASE-FLIP CODE");
    console.log("----------------------------------------");

    for (let qubit = 0; qubit < QUBITS; qubit++) {
        const corrupted = reference.clone();

        corrupted.phaseFlip(qubit);

        const { syndrome, correction } = code.correct(corrupted);

        console.log({
            error: `Z${qubit}`,
            syndrome,
            correction: correction === null
                ? "none"
                : `Z${correction}`,
            fidelity: corrupted.fidelity(reference)
        });

        if (Math.abs(corrupted.fidelity(reference) - 1) > EPSILON) {
            throw new QuantumError("Single-error recovery failed.");
        }
    }

    console.log("\nMULTIPLE-ERROR TEST");

    const multiple = reference.clone();
    multiple.phaseFlip(0);
    multiple.phaseFlip(1);

    const multipleResult = code.correct(multiple);

    console.log({
        syndrome: multipleResult.syndrome,
        correction: multipleResult.correction,
        fidelity: multiple.fidelity(reference)
    });

    console.log("\nASYNC NOISE EXPERIMENT");

    const experiment = new Experiment(
        new PhaseFlipCode(2026),
        0.1
    );

    const report = await experiment.execute(1000);

    console.log(report);

    console.log("\nAll single-error recovery checks passed.");
}

main().catch(error => {
    console.error("Experiment failed:", error.message);
    process.exitCode = 1;
});
