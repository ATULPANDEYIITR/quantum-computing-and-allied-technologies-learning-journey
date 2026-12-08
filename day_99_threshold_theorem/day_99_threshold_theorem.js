"use strict";

/*
 * Threshold Theorem: Error Thresholds
 *
 * Event-driven quantum fault-tolerance policy evaluator.
 *
 * Recursive model:
 *     p_next = A * p_current^2
 *
 * Threshold:
 *     p_threshold = 1 / A
 *
 * Includes:
 * - Code configuration
 * - Noise model validation
 * - Error-threshold evaluation
 * - Concatenation analysis
 * - Monte Carlo experiments
 * - Asynchronous experiment scheduling
 * - Event-driven reporting
 * - Resource estimation
 *
 * Runtime: Node.js 18+
 */

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");
const path = require("node:path");
const crypto = require("node:crypto");

class ThresholdError extends Error {
    constructor(message, code = "THRESHOLD_ERROR") {
        super(message);
        this.name = "ThresholdError";
        this.code = code;
    }
}

const NoiseModel = Object.freeze({
    INDEPENDENT: "INDEPENDENT",
    CORRELATED: "CORRELATED",
    ERASURE: "ERASURE"
});

const ExperimentStatus = Object.freeze({
    CREATED: "CREATED",
    RUNNING: "RUNNING",
    COMPLETED: "COMPLETED",
    FAILED: "FAILED"
});

function validateProbability(value, label) {
    if (
        typeof value !== "number" ||
        !Number.isFinite(value) ||
        value < 0 ||
        value > 1
    ) {
        throw new ThresholdError(
            `${label} must be a finite probability between 0 and 1.`,
            "INVALID_PROBABILITY"
        );
    }
}

function validateInteger(value, label, minimum, maximum) {
    if (
        !Number.isSafeInteger(value) ||
        value < minimum ||
        value > maximum
    ) {
        throw new ThresholdError(
            `${label} must be an integer between ${minimum} and ${maximum}.`,
            "INVALID_INTEGER"
        );
    }
}

class QuantumCode {
    constructor({
        name,
        amplificationFactor,
        distance,
        physicalQubits,
        overheadFactor
    }) {
        if (
            typeof name !== "string" ||
            name.trim().length === 0
        ) {
            throw new ThresholdError("Code name is required.");
        }

        if (
            !Number.isFinite(amplificationFactor) ||
            amplificationFactor <= 0
        ) {
            throw new ThresholdError(
                "Amplification factor must be positive."
            );
        }

        validateInteger(distance, "Code distance", 3, 999);

        if (distance % 2 === 0) {
            throw new ThresholdError(
                "Code distance must be odd."
            );
        }

        validateInteger(
            physicalQubits,
            "Physical qubits",
            1,
            Number.MAX_SAFE_INTEGER
        );

        if (
            !Number.isFinite(overheadFactor) ||
            overheadFactor < 1
        ) {
            throw new ThresholdError(
                "Overhead factor must be at least one."
            );
        }

        this.name = name.trim();
        this.amplificationFactor = amplificationFactor;
        this.distance = distance;
        this.physicalQubits = physicalQubits;
        this.overheadFactor = overheadFactor;

        Object.freeze(this);
    }

    get threshold() {
        return 1 / this.amplificationFactor;
    }
}

class ThresholdPolicy {
    constructor(code, noiseModel = NoiseModel.INDEPENDENT) {
        if (!(code instanceof QuantumCode)) {
            throw new ThresholdError(
                "A valid quantum code is required."
            );
        }

        if (!Object.values(NoiseModel).includes(noiseModel)) {
            throw new ThresholdError("Unsupported noise model.");
        }

        this.code = code;
        this.noiseModel = noiseModel;
    }

    evaluate(physicalErrorRate, levels) {
        validateProbability(
            physicalErrorRate,
            "Physical error rate"
        );

        validateInteger(levels, "Levels", 0, 30);

        const threshold = this.code.threshold;
        let logicalErrorRate = physicalErrorRate;

        const progression = [logicalErrorRate];

        for (let level = 0; level < levels; level++) {
            logicalErrorRate = Math.min(
                1,
                this.code.amplificationFactor *
                logicalErrorRate *
                logicalErrorRate
            );

            progression.push(logicalErrorRate);

            if (logicalErrorRate === 0) {
                break;
            }
        }

        const resourceMultiplier = Math.pow(
            this.code.overheadFactor,
            levels
        );

        const physicalQubits =
            this.code.physicalQubits * resourceMultiplier;

        if (!Number.isSafeInteger(Math.ceil(physicalQubits))) {
            throw new ThresholdError(
                "Physical resource estimate exceeds safe integer precision."
            );
        }

        const belowThreshold =
            physicalErrorRate < threshold;

        return Object.freeze({
            code: this.code.name,
            noiseModel: this.noiseModel,
            physicalErrorRate,
            threshold,
            belowThreshold,
            levels,
            logicalErrorRate,
            progression,
            physicalQubits: Math.ceil(physicalQubits),
            converged:
                belowThreshold &&
                logicalErrorRate < physicalErrorRate,
            correlationWarning:
                this.noiseModel === NoiseModel.CORRELATED
        });
    }

    minimumLevels(physicalErrorRate, targetErrorRate, maxLevels = 30) {
        validateProbability(physicalErrorRate, "Physical error rate");
        validateProbability(targetErrorRate, "Target error rate");
        validateInteger(maxLevels, "Maximum levels", 0, 30);

        let rate = physicalErrorRate;

        for (let level = 0; level <= maxLevels; level++) {
            if (rate <= targetErrorRate) {
                return level;
            }

            rate = Math.min(
                1,
                this.code.amplificationFactor * rate * rate
            );
        }

        return null;
    }
}

class ExperimentRepository {
    constructor() {
        this.experiments = new Map();
    }

    create(configuration) {
        const id = crypto.randomUUID();

        const experiment = {
            id,
            configuration,
            status: ExperimentStatus.CREATED,
            result: null,
            error: null,
            createdAt: new Date().toISOString()
        };

        this.experiments.set(id, experiment);

        return experiment;
    }

    update(id, changes) {
        const experiment = this.experiments.get(id);

        if (!experiment) {
            throw new ThresholdError(
                `Experiment ${id} does not exist.`
            );
        }

        Object.assign(experiment, changes);

        return experiment;
    }

    get(id) {
        const experiment = this.experiments.get(id);

        if (!experiment) {
            throw new ThresholdError("Experiment not found.");
        }

        return structuredClone(experiment);
    }

    list() {
        return [...this.experiments.values()].map(
            experiment => structuredClone(experiment)
        );
    }
}

class MonteCarloEngine {
    constructor(seed = 42) {
        this.seed = seed >>> 0;
    }

    randomGenerator() {
        let state = this.seed;

        return function () {
            state ^= state << 13;
            state ^= state >>> 17;
            state ^= state << 5;

            return (state >>> 0) / 4294967296;
        };
    }

    run(physicalErrorRate, trials) {
        validateProbability(
            physicalErrorRate,
            "Physical error rate"
        );

        validateInteger(trials, "Trials", 1, 10000000);

        const random = this.randomGenerator();
        let failures = 0;

        for (let trial = 0; trial < trials; trial++) {
            let errors = 0;

            for (let component = 0; component < 5; component++) {
                if (random() < physicalErrorRate) {
                    errors++;
                }
            }

            if (errors >= 2) {
                failures++;
            }
        }

        const observedRate = failures / trials;

        const theoreticalRate =
            1 -
            Math.pow(1 - physicalErrorRate, 5) -
            5 *
            physicalErrorRate *
            Math.pow(1 - physicalErrorRate, 4);

        return Object.freeze({
            trials,
            failures,
            observedRate,
            theoreticalRate,
            absoluteDifference: Math.abs(
                observedRate - theoreticalRate
            )
        });
    }
}

class ThresholdEventService extends EventEmitter {
    constructor(policy, repository, simulator) {
        super();

        this.policy = policy;
        this.repository = repository;
        this.simulator = simulator;
    }

    async execute(configuration) {
        const experiment = this.repository.create(configuration);

        this.emit("experiment:created", {
            id: experiment.id
        });

        this.repository.update(experiment.id, {
            status: ExperimentStatus.RUNNING
        });

        this.emit("experiment:started", {
            id: experiment.id
        });

        try {
            // Yield to the event loop before executing computation.
            await new Promise(resolve => setImmediate(resolve));

            const analysis = this.policy.evaluate(
                configuration.physicalErrorRate,
                configuration.levels
            );

            const simulation = this.simulator.run(
                configuration.physicalErrorRate,
                configuration.trials
            );

            const result = {
                analysis,
                simulation,
                requiredLevels: this.policy.minimumLevels(
                    configuration.physicalErrorRate,
                    configuration.targetErrorRate
                )
            };

            this.repository.update(experiment.id, {
                status: ExperimentStatus.COMPLETED,
                result
            });

            this.emit("experiment:completed", {
                id: experiment.id,
                result
            });

            return this.repository.get(experiment.id);

        } catch (error) {
            this.repository.update(experiment.id, {
                status: ExperimentStatus.FAILED,
                error: error.message
            });

            this.emit("experiment:failed", {
                id: experiment.id,
                message: error.message
            });

            throw error;
        }
    }
}

async function writeReport(filePath, experiments) {
    const absolutePath = path.resolve(filePath);
    const directory = path.dirname(absolutePath);

    await fs.mkdir(directory, {
        recursive: true
    });

    const temporaryPath =
        `${absolutePath}.${crypto.randomUUID()}.tmp`;

    try {
        await fs.writeFile(
            temporaryPath,
            JSON.stringify(experiments, null, 2),
            {
                encoding: "utf8",
                flag: "wx",
                mode: 0o600
            }
        );

        await fs.rename(temporaryPath, absolutePath);

    } catch (error) {
        await fs.rm(temporaryPath, {
            force: true
        });

        throw error;
    }
}

async function main() {
    const code = new QuantumCode({
        name: "Illustrative Concatenated Code",
        amplificationFactor: 100,
        distance: 3,
        physicalQubits: 5,
        overheadFactor: 5
    });

    const policy = new ThresholdPolicy(
        code,
        NoiseModel.INDEPENDENT
    );

    const repository = new ExperimentRepository();

    const simulator = new MonteCarloEngine(2026);

    const service = new ThresholdEventService(
        policy,
        repository,
        simulator
    );

    service.on("experiment:created", event => {
        console.log("Created:", event.id);
    });

    service.on("experiment:started", event => {
        console.log("Started:", event.id);
    });

    service.on("experiment:completed", event => {
        console.log(
            "Completed. Logical error:",
            event.result.analysis.logicalErrorRate
        );
    });

    service.on("experiment:failed", event => {
        console.error("Failed:", event.message);
    });

    const result = await service.execute({
        physicalErrorRate: 0.001,
        levels: 3,
        trials: 100000,
        targetErrorRate: 1e-12
    });

    console.log("\nTHRESHOLD REPORT");
    console.log("================");
    console.log(JSON.stringify(result.result, null, 2));

    console.log("\nEXPERIMENT HISTORY");

    for (const experiment of repository.list()) {
        console.log({
            id: experiment.id,
            status: experiment.status
        });
    }

    await writeReport(
        "reports/threshold-report.json",
        repository.list()
    );

    console.log("\nReport written successfully.");
}

main().catch(error => {
    console.error(
        `${error.name}: ${error.message}`
    );

    process.exitCode = 1;
});
