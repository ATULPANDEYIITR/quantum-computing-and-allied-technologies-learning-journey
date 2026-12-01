"use strict";

/*
 * Classical vs Quantum Error Correction
 *
 * Event-driven error correction laboratory.
 *
 * Demonstrates:
 * 1. Classical repetition-code encoding and decoding.
 * 2. Quantum Pauli error classification.
 * 3. Stabilizer syndrome interpretation.
 * 4. CSS-style separation of bit and phase errors.
 * 5. Policy-based recovery decisions.
 * 6. Asynchronous experiment execution.
 *
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only.
 */

const { EventEmitter } = require("node:events");
const assert = require("node:assert/strict");

// ==========================================================
// 1. DOMAIN CONSTANTS
// ==========================================================

const ErrorKind = Object.freeze({
    NONE: "NONE",
    X: "X",
    Y: "Y",
    Z: "Z"
});

const RecoveryState = Object.freeze({
    PENDING: "PENDING",
    CORRECTED: "CORRECTED",
    NO_ERROR: "NO_ERROR",
    UNCORRECTABLE: "UNCORRECTABLE",
    REJECTED: "REJECTED"
});

const ErrorPolicy = Object.freeze({
    CLASSICAL_REPETITION: "CLASSICAL_REPETITION",
    QUANTUM_BIT_FLIP: "QUANTUM_BIT_FLIP",
    QUANTUM_PHASE_FLIP: "QUANTUM_PHASE_FLIP",
    QUANTUM_CSS: "QUANTUM_CSS"
});

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class RecoveryError extends Error {
    constructor(message) {
        super(message);
        this.name = "RecoveryError";
    }
}

function validateProbability(value, name = "probability") {
    if (
        typeof value !== "number" ||
        !Number.isFinite(value) ||
        value < 0 ||
        value > 1
    ) {
        throw new ValidationError(
            `${name} must be a finite number in [0, 1].`
        );
    }
}

function validateQubit(index) {
    if (!Number.isInteger(index) || index < 0 || index > 2) {
        throw new ValidationError("Qubit index must be 0, 1, or 2.");
    }
}

// ==========================================================
// 2. CLASSICAL REPETITION CODING
// ==========================================================

class ClassicalCode {
    static encode(bit) {
        if (bit !== 0 && bit !== 1) {
            throw new ValidationError("Logical input must be binary.");
        }

        return Object.freeze([bit, bit, bit]);
    }

    static applyErrors(codeword, positions) {
        this.validateWord(codeword);

        if (!Array.isArray(positions)) {
            throw new ValidationError("Error positions must be an array.");
        }

        const received = [...codeword];
        const uniquePositions = new Set(positions);

        for (const position of uniquePositions) {
            if (!Number.isInteger(position) || position < 0 || position > 2) {
                throw new ValidationError("Invalid bit error position.");
            }

            received[position] ^= 1;
        }

        return Object.freeze(received);
    }

    static validateWord(word) {
        if (
            !Array.isArray(word) ||
            word.length !== 3 ||
            word.some(bit => bit !== 0 && bit !== 1)
        ) {
            throw new ValidationError("Expected a three-bit binary word.");
        }
    }

    static calculateSyndrome(word) {
        this.validateWord(word);

        return Object.freeze([
            word[0] ^ word[1],
            word[1] ^ word[2]
        ]);
    }

    static decode(received) {
        this.validateWord(received);

        const syndrome = this.calculateSyndrome(received);
        const corrected = [...received];

        const syndromeMap = new Map([
            ["0,0", -1],
            ["1,0", 0],
            ["1,1", 1],
            ["0,1", 2]
        ]);

        const errorPosition = syndromeMap.get(syndrome.join(","));

        if (errorPosition !== -1) {
            corrected[errorPosition] ^= 1;
        }

        return Object.freeze({
            received,
            syndrome,
            corrected: Object.freeze(corrected),
            decodedBit: corrected[0],
            status: errorPosition === -1
                ? RecoveryState.NO_ERROR
                : RecoveryState.CORRECTED
        });
    }

    static successProbability(p) {
        validateProbability(p);

        return (1 - p) ** 3 + 3 * p * (1 - p) ** 2;
    }
}

// ==========================================================
// 3. QUANTUM ERROR CLASSIFICATION
// ==========================================================

class PauliError {
    constructor(kind, qubit) {
        if (!Object.values(ErrorKind).includes(kind)) {
            throw new ValidationError("Unknown Pauli error.");
        }

        validateQubit(qubit);

        this.kind = kind;
        this.qubit = qubit;

        Object.freeze(this);
    }

    get bitComponent() {
        return this.kind === ErrorKind.X || this.kind === ErrorKind.Y;
    }

    get phaseComponent() {
        return this.kind === ErrorKind.Z || this.kind === ErrorKind.Y;
    }

    toJSON() {
        return {
            kind: this.kind,
            qubit: this.qubit,
            bitComponent: this.bitComponent,
            phaseComponent: this.phaseComponent
        };
    }
}

// ==========================================================
// 4. STABILIZER SYNDROME ENGINE
// ==========================================================

class StabilizerEngine {
    /*
     * Bit-flip repetition stabilizers:
     *
     * S1 = Z0 Z1
     * S2 = Z1 Z2
     *
     * A physical X error produces:
     *
     * X0 -> 10
     * X1 -> 11
     * X2 -> 01
     *
     * Phase errors commute with these Z-type stabilizers.
     */

    static bitFlipSyndrome(error) {
        if (!(error instanceof PauliError)) {
            throw new ValidationError("Expected a PauliError.");
        }

        const result = [0, 0];

        if (error.bitComponent) {
            if (error.qubit === 0) {
                result[0] = 1;
            } else if (error.qubit === 1) {
                result[0] = 1;
                result[1] = 1;
            } else {
                result[1] = 1;
            }
        }

        return Object.freeze(result);
    }

    /*
     * Phase-flip repetition stabilizers:
     *
     * S1 = X0 X1
     * S2 = X1 X2
     *
     * Physical Z errors produce the same syndrome pattern
     * as physical X errors in the bit-flip code.
     */

    static phaseFlipSyndrome(error) {
        if (!(error instanceof PauliError)) {
            throw new ValidationError("Expected a PauliError.");
        }

        const result = [0, 0];

        if (error.phaseComponent) {
            if (error.qubit === 0) {
                result[0] = 1;
            } else if (error.qubit === 1) {
                result[0] = 1;
                result[1] = 1;
            } else {
                result[1] = 1;
            }
        }

        return Object.freeze(result);
    }

    static syndromeToPosition(syndrome) {
        const map = new Map([
            ["0,0", null],
            ["1,0", 0],
            ["1,1", 1],
            ["0,1", 2]
        ]);

        return map.get(syndrome.join(","));
    }
}

// ==========================================================
// 5. RECOVERY POLICIES
// ==========================================================

class RecoveryPolicy {
    constructor(name, correctableErrors) {
        this.name = name;
        this.correctableErrors = new Set(correctableErrors);
    }

    permits(error) {
        return this.correctableErrors.has(error);
    }
}

const POLICIES = Object.freeze({
    [ErrorPolicy.QUANTUM_BIT_FLIP]: new RecoveryPolicy(
        ErrorPolicy.QUANTUM_BIT_FLIP,
        [ErrorKind.NONE, ErrorKind.X]
    ),

    [ErrorPolicy.QUANTUM_PHASE_FLIP]: new RecoveryPolicy(
        ErrorPolicy.QUANTUM_PHASE_FLIP,
        [ErrorKind.NONE, ErrorKind.Z]
    ),

    [ErrorPolicy.QUANTUM_CSS]: new RecoveryPolicy(
        ErrorPolicy.QUANTUM_CSS,
        [ErrorKind.NONE, ErrorKind.X, ErrorKind.Y, ErrorKind.Z]
    )
});

// ==========================================================
// 6. QUANTUM RECOVERY SERVICE
// ==========================================================

class QuantumRecoveryService {
    constructor(policyName) {
        const policy = POLICIES[policyName];

        if (!policy) {
            throw new ValidationError("Unsupported recovery policy.");
        }

        this.policy = policy;
    }

    recover(error) {
        if (!(error instanceof PauliError)) {
            throw new ValidationError("Invalid quantum error.");
        }

        if (!this.policy.permits(error.kind)) {
            return Object.freeze({
                status: RecoveryState.UNCORRECTABLE,
                originalError: error,
                recoveredError: null,
                explanation:
                    "The selected code does not independently correct " +
                    "this error component."
            });
        }

        const corrections = [];

        if (error.bitComponent) {
            const syndrome = StabilizerEngine.bitFlipSyndrome(error);
            const position =
                StabilizerEngine.syndromeToPosition(syndrome);

            if (position !== null) {
                corrections.push({
                    operation: ErrorKind.X,
                    qubit: position,
                    syndrome
                });
            }
        }

        if (error.phaseComponent) {
            const syndrome = StabilizerEngine.phaseFlipSyndrome(error);
            const position =
                StabilizerEngine.syndromeToPosition(syndrome);

            if (position !== null) {
                corrections.push({
                    operation: ErrorKind.Z,
                    qubit: position,
                    syndrome
                });
            }
        }

        return Object.freeze({
            status: corrections.length === 0
                ? RecoveryState.NO_ERROR
                : RecoveryState.CORRECTED,
            originalError: error,
            corrections: Object.freeze(corrections),
            explanation:
                "Syndrome information identifies the error component " +
                "without directly measuring the logical amplitudes."
        });
    }
}

// ==========================================================
// 7. ASYNCHRONOUS EXPERIMENT ENGINE
// ==========================================================

class ExperimentEngine extends EventEmitter {
    constructor() {
        super();
        this.experiments = new Map();
        this.nextId = 1;
        this.closed = false;
    }

    submit(experiment) {
        if (this.closed) {
            throw new RecoveryError("Experiment engine is closed.");
        }

        if (!experiment || typeof experiment.run !== "function") {
            throw new ValidationError("Experiment must provide run().");
        }

        const id = this.nextId++;

        const record = {
            id,
            status: RecoveryState.PENDING,
            result: null,
            error: null
        };

        this.experiments.set(id, record);

        const promise = Promise.resolve()
            .then(() => experiment.run())
            .then(result => {
                record.status = RecoveryState.CORRECTED;
                record.result = result;

                this.emit("completed", {
                    id,
                    result
                });

                return result;
            })
            .catch(error => {
                record.status = RecoveryState.REJECTED;
                record.error = error.message;

                this.emit("failed", {
                    id,
                    message: error.message
                });

                throw error;
            });

        return Object.freeze({ id, promise });
    }

    getStatus(id) {
        const record = this.experiments.get(id);

        if (!record) {
            throw new ValidationError("Unknown experiment identifier.");
        }

        return Object.freeze({ ...record });
    }

    close() {
        this.closed = true;
    }
}

// ==========================================================
// 8. EXPERIMENT COMPARISON
// ==========================================================

class ComparisonLaboratory {
    constructor() {
        this.classicalTrials = 0;
        this.classicalFailures = 0;
        this.quantumTrials = 0;
        this.quantumFailures = 0;
    }

    runClassicalExperiment(bit, errorPositions) {
        const encoded = ClassicalCode.encode(bit);
        const received = ClassicalCode.applyErrors(
            encoded,
            errorPositions
        );

        const result = ClassicalCode.decode(received);

        this.classicalTrials++;

        if (result.decodedBit !== bit) {
            this.classicalFailures++;
        }

        return result;
    }

    runQuantumExperiment(error, policyName) {
        const service = new QuantumRecoveryService(policyName);
        const result = service.recover(error);

        this.quantumTrials++;

        if (result.status === RecoveryState.UNCORRECTABLE) {
            this.quantumFailures++;
        }

        return result;
    }

    report() {
        return Object.freeze({
            classical: {
                trials: this.classicalTrials,
                failures: this.classicalFailures,
                successRate: this.classicalTrials === 0
                    ? null
                    : 1 - this.classicalFailures / this.classicalTrials
            },
            quantum: {
                trials: this.quantumTrials,
                failures: this.quantumFailures,
                successfulPolicyRate: this.quantumTrials === 0
                    ? null
                    : 1 - this.quantumFailures / this.quantumTrials
            }
        });
    }
}

// ==========================================================
// 9. VALIDATION AND AUTOMATED TESTS
// ==========================================================

function runTests() {
    // Classical encoding.
    assert.deepEqual(ClassicalCode.encode(0), [0, 0, 0]);
    assert.deepEqual(ClassicalCode.encode(1), [1, 1, 1]);

    // Single-error correction.
    for (let position = 0; position < 3; position++) {
        const encoded = ClassicalCode.encode(1);
        const received = ClassicalCode.applyErrors(
            encoded,
            [position]
        );

        assert.equal(ClassicalCode.decode(received).decodedBit, 1);
    }

    // Double errors exceed the correction capacity.
    const doubleError = ClassicalCode.decode([1, 1, 0]);
    assert.equal(doubleError.decodedBit, 1);

    // Error syndrome.
    assert.deepEqual(
        StabilizerEngine.bitFlipSyndrome(
            new PauliError(ErrorKind.X, 0)
        ),
        [1, 0]
    );

    // Bit-flip code rejects phase errors.
    const bitPolicy = new QuantumRecoveryService(
        ErrorPolicy.QUANTUM_BIT_FLIP
    );

    assert.equal(
        bitPolicy.recover(
            new PauliError(ErrorKind.Z, 1)
        ).status,
        RecoveryState.UNCORRECTABLE
    );

    // CSS-style policy accepts all single-qubit Pauli errors.
    const cssPolicy = new QuantumRecoveryService(
        ErrorPolicy.QUANTUM_CSS
    );

    for (const kind of [ErrorKind.X, ErrorKind.Y, ErrorKind.Z]) {
        assert.equal(
            cssPolicy.recover(new PauliError(kind, 1)).status,
            RecoveryState.CORRECTED
        );
    }

    // No-error state.
    assert.equal(
        cssPolicy.recover(new PauliError(ErrorKind.NONE, 0)).status,
        RecoveryState.NO_ERROR
    );

    // Probability boundaries.
    assert.equal(ClassicalCode.successProbability(0), 1);
    assert.equal(ClassicalCode.successProbability(1), 0);

    assert.throws(() => ClassicalCode.encode(2));
    assert.throws(() => validateProbability(-0.1));
    assert.throws(() => new PauliError(ErrorKind.X, 4));

    console.log("All validation tests passed.");
}

// ==========================================================
// 10. EXECUTABLE APPLICATION
// ==========================================================

async function main() {
    console.log("CLASSICAL VS QUANTUM ERROR CORRECTION");
    console.log("=".repeat(65));

    runTests();

    const laboratory = new ComparisonLaboratory();

    console.log("\nCLASSICAL EXPERIMENTS");

    for (let position = 0; position < 3; position++) {
        const result = laboratory.runClassicalExperiment(
            1,
            [position]
        );

        console.log({
            received: result.received,
            syndrome: result.syndrome,
            corrected: result.corrected,
            status: result.status
        });
    }

    console.log("\nQUANTUM EXPERIMENTS");

    for (const kind of Object.values(ErrorKind)) {
        const error = new PauliError(kind, 1);

        const result = laboratory.runQuantumExperiment(
            error,
            ErrorPolicy.QUANTUM_CSS
        );

        console.log({
            error: error.toJSON(),
            status: result.status,
            corrections: result.corrections
        });
    }

    console.log("\nERROR POLICY COMPARISON");

    for (const policyName of [
        ErrorPolicy.QUANTUM_BIT_FLIP,
        ErrorPolicy.QUANTUM_PHASE_FLIP,
        ErrorPolicy.QUANTUM_CSS
    ]) {
        const service = new QuantumRecoveryService(policyName);

        const result = service.recover(
            new PauliError(ErrorKind.Y, 0)
        );

        console.log(policyName, result.status);
    }

    console.log("\nASYNC EXPERIMENT PROCESSING");

    const engine = new ExperimentEngine();

    engine.on("completed", event => {
        console.log(`Experiment ${event.id} completed.`);
    });

    engine.on("failed", event => {
        console.error(`Experiment ${event.id} failed: ${event.message}`);
    });

    const jobs = [];

    for (let qubit = 0; qubit < 3; qubit++) {
        jobs.push(engine.submit({
            run: async () => {
                await Promise.resolve();

                const service = new QuantumRecoveryService(
                    ErrorPolicy.QUANTUM_CSS
                );

                return service.recover(
                    new PauliError(ErrorKind.Y, qubit)
                );
            }
        }));
    }

    await Promise.all(jobs.map(job => job.promise));

    console.log("\nLABORATORY REPORT");

    console.log(
        JSON.stringify(laboratory.report(), null, 2)
    );

    engine.close();
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
