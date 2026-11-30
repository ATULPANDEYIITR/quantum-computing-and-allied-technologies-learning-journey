"use strict";

/*
 * QUANTUM ERRORS: BIT-FLIP AND PHASE-FLIP ERRORS
 *
 * Event-driven quantum noise simulation.
 *
 * Features:
 * - Pauli error representation
 * - Independent stochastic X and Z channels
 * - Three-qubit repetition-code policies
 * - Syndrome calculation
 * - Error recovery
 * - Asynchronous experiment execution
 * - Event-driven experiment monitoring
 * - Reproducible pseudorandom noise
 *
 * Runtime: Node.js 18+
 */

const { EventEmitter } = require("node:events");
const crypto = require("node:crypto");

const Pauli = Object.freeze({
    I: "I",
    X: "X",
    Z: "Z",
    Y: "Y"
});

const Code = Object.freeze({
    BIT_FLIP: "BIT_FLIP",
    PHASE_FLIP: "PHASE_FLIP"
});

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class QuantumRegister {
    constructor(size = 3) {
        if (size !== 3) {
            throw new ValidationError(
                "This implementation requires exactly three qubits."
            );
        }

        this.size = size;
        this.x = new Uint8Array(size);
        this.z = new Uint8Array(size);
    }

    apply(qubit, pauli) {
        if (!Number.isInteger(qubit) ||
            qubit < 0 ||
            qubit >= this.size) {
            throw new ValidationError("Invalid qubit index.");
        }

        if (!Object.values(Pauli).includes(pauli)) {
            throw new ValidationError("Unknown Pauli operator.");
        }

        if (pauli === Pauli.X || pauli === Pauli.Y) {
            this.x[qubit] ^= 1;
        }

        if (pauli === Pauli.Z || pauli === Pauli.Y) {
            this.z[qubit] ^= 1;
        }
    }

    getOperators() {
        return Array.from({ length: this.size }, (_, i) => {
            if (this.x[i] && this.z[i]) return Pauli.Y;
            if (this.x[i]) return Pauli.X;
            if (this.z[i]) return Pauli.Z;
            return Pauli.I;
        });
    }

    snapshot() {
        return Object.freeze({
            x: Array.from(this.x),
            z: Array.from(this.z),
            operators: this.getOperators()
        });
    }
}

class RandomGenerator {
    constructor(seed = 12345) {
        this.state = seed >>> 0;
    }

    next() {
        // Mulberry32 deterministic pseudorandom generator.
        this.state += 0x6D2B79F5;

        let t = this.state;

        t = Math.imul(t ^ (t >>> 15), t | 1);
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61);

        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    }
}

class NoiseChannel {
    constructor({
        bitFlipProbability = 0,
        phaseFlipProbability = 0,
        seed = 12345
    } = {}) {
        this.validateProbability(bitFlipProbability);
        this.validateProbability(phaseFlipProbability);

        this.pX = bitFlipProbability;
        this.pZ = phaseFlipProbability;
        this.random = new RandomGenerator(seed);
    }

    validateProbability(value) {
        if (typeof value !== "number" ||
            !Number.isFinite(value) ||
            value < 0 ||
            value > 1) {
            throw new ValidationError(
                "Noise probability must be between zero and one."
            );
        }
    }

    inject(register) {
        const events = [];

        for (let i = 0; i < register.size; i++) {
            const x = this.random.next() < this.pX;
            const z = this.random.next() < this.pZ;

            const operator = x && z
                ? Pauli.Y
                : x
                    ? Pauli.X
                    : z
                        ? Pauli.Z
                        : Pauli.I;

            register.apply(i, operator);

            if (operator !== Pauli.I) {
                events.push(Object.freeze({
                    qubit: i,
                    operator
                }));
            }
        }

        return events;
    }
}

class SyndromeDecoder {
    constructor(codeType) {
        if (!Object.values(Code).includes(codeType)) {
            throw new ValidationError("Invalid error-correction code.");
        }

        this.codeType = codeType;
    }

    calculate(register) {
        const errors = this.codeType === Code.BIT_FLIP
            ? register.x
            : register.z;

        return [
            errors[0] ^ errors[1],
            errors[1] ^ errors[2]
        ];
    }

    decode(syndrome) {
        const key = syndrome.join(",");

        const lookup = new Map([
            ["1,0", 0],
            ["1,1", 1],
            ["0,1", 2],
            ["0,0", null]
        ]);

        if (!lookup.has(key)) {
            throw new ValidationError("Invalid syndrome.");
        }

        return lookup.get(key);
    }

    recover(register) {
        const syndrome = this.calculate(register);
        const qubit = this.decode(syndrome);

        if (qubit !== null) {
            const target = this.codeType === Code.BIT_FLIP
                ? register.x
                : register.z;

            target[qubit] ^= 1;
        }

        return Object.freeze({
            syndrome,
            correctedQubit: qubit,
            residualErrors: register.getOperators()
        });
    }

    hasLogicalError(register) {
        const errors = this.codeType === Code.BIT_FLIP
            ? register.x
            : register.z;

        return errors.reduce((sum, value) => sum + value, 0) % 2 === 1;
    }
}

class QuantumExperiment extends EventEmitter {
    constructor(configuration) {
        super();

        this.channel = new NoiseChannel(configuration);

        this.statistics = {
            experiments: 0,
            detected: 0,
            corrected: 0,
            failures: 0
        };

        this.running = false;
    }

    async execute(codeType, experimentId) {
        if (this.running) {
            throw new Error("Experiment execution is already active.");
        }

        this.running = true;

        try {
            const register = new QuantumRegister();

            const decoder = new SyndromeDecoder(codeType);

            const initialState = register.snapshot();

            const noiseEvents = this.channel.inject(register);

            this.emit("noise", {
                experimentId,
                events: noiseEvents
            });

            const recovery = decoder.recover(register);

            const failed = decoder.hasLogicalError(register);

            const detected = recovery.syndrome.some(bit => bit === 1);

            this.statistics.experiments++;

            if (detected) {
                this.statistics.detected++;
            }

            if (detected && !failed) {
                this.statistics.corrected++;
            }

            if (failed) {
                this.statistics.failures++;
            }

            const result = Object.freeze({
                experimentId,
                codeType,
                initialState,
                noiseEvents,
                recovery,
                logicalFailure: failed
            });

            this.emit("completed", result);

            return result;
        } catch (error) {
            this.emit("experimentError", {
                experimentId,
                message: error.message
            });

            throw error;
        } finally {
            this.running = false;
        }
    }

    async benchmark(codeType, repetitions = 1000) {
        if (!Number.isInteger(repetitions) ||
            repetitions <= 0 ||
            repetitions > 1000000) {
            throw new ValidationError("Invalid benchmark size.");
        }

        const results = [];

        for (let i = 0; i < repetitions; i++) {
            results.push(
                await this.execute(codeType, crypto.randomUUID())
            );

            // Yield to the event loop periodically.
            if (i % 100 === 0) {
                await new Promise(resolve => setImmediate(resolve));
            }
        }

        return Object.freeze({
            statistics: Object.freeze({ ...this.statistics }),
            failureRate: this.statistics.failures / repetitions,
            sampleCount: results.length
        });
    }
}

class QuantumPolicyEvaluator {
    static evaluate({
        bitFlipProbability,
        phaseFlipProbability,
        maximumAllowedProbability
    }) {
        for (const probability of [
            bitFlipProbability,
            phaseFlipProbability,
            maximumAllowedProbability
        ]) {
            if (!Number.isFinite(probability) ||
                probability < 0 ||
                probability > 1) {
                throw new ValidationError("Invalid policy parameter.");
            }
        }

        const combinedErrorProbability =
            bitFlipProbability +
            phaseFlipProbability -
            bitFlipProbability * phaseFlipProbability;

        return Object.freeze({
            combinedErrorProbability,
            acceptable:
                combinedErrorProbability <= maximumAllowedProbability
        });
    }
}

async function main() {
    console.log("QUANTUM ERROR SIMULATION");

    const experiment = new QuantumExperiment({
        bitFlipProbability: 0.05,
        phaseFlipProbability: 0.03,
        seed: 2026
    });

    experiment.on("noise", event => {
        if (event.events.length > 0) {
            console.log(
                "Noise injected:",
                event.events
            );
        }
    });

    experiment.on("completed", result => {
        console.log(
            "Completed:",
            result.experimentId,
            "Logical failure:",
            result.logicalFailure
        );
    });

    experiment.on("experimentError", error => {
        console.error("Experiment error:", error);
    });

    const first = await experiment.execute(
        Code.BIT_FLIP,
        "BIT-001"
    );

    console.log("First experiment:", first.recovery);

    const second = await experiment.execute(
        Code.PHASE_FLIP,
        "PHASE-001"
    );

    console.log("Second experiment:", second.recovery);

    const policy = QuantumPolicyEvaluator.evaluate({
        bitFlipProbability: 0.05,
        phaseFlipProbability: 0.03,
        maximumAllowedProbability: 0.10
    });

    console.log("Noise policy:", policy);

    const benchmark = await experiment.benchmark(
        Code.BIT_FLIP,
        1000
    );

    console.log("Benchmark:", benchmark);
}

main().catch(error => {
    console.error(error.name + ":", error.message);
    process.exitCode = 1;
});
