'use strict';

/**
 * End-to-end Quantum Machine Learning project.
 *
 * Architecture:
 * Dataset -> Feature Encoding -> Quantum Statevector
 * -> Variational Circuit -> Measurement -> Optimization
 * -> Evaluation -> Model Persistence
 *
 * Runtime: Node.js 18+
 * Dependencies: None
 */

const fs = require('node:fs/promises');
const crypto = require('node:crypto');


// ============================================================
// Domain Errors
// ============================================================

class QMLError extends Error {
    constructor(message) {
        super(message);
        this.name = 'QMLError';
    }
}


// ============================================================
// Configuration
// ============================================================

const CONFIG = Object.freeze({
    qubits: 2,
    epochs: 150,
    learningRate: 0.08,
    seed: 42,
    shift: Math.PI / 2,
    modelFile: 'qml_model_js.json'
});


// ============================================================
// Reproducible Random Number Generator
// ============================================================

class RandomGenerator {
    constructor(seed) {
        this.state = seed >>> 0;
    }

    next() {
        this.state ^= this.state << 13;
        this.state ^= this.state >>> 17;
        this.state ^= this.state << 5;

        return (this.state >>> 0) / 4294967296;
    }

    between(min, max) {
        return min + this.next() * (max - min);
    }
}


// ============================================================
// Dataset and Validation
// ============================================================

class QuantumDataset {
    static createXOR() {
        return Object.freeze([
            Object.freeze({ features: [0, 0], label: 0 }),
            Object.freeze({ features: [0, 1], label: 1 }),
            Object.freeze({ features: [1, 0], label: 1 }),
            Object.freeze({ features: [1, 1], label: 0 })
        ]);
    }

    static validate(samples) {
        if (!Array.isArray(samples) || samples.length === 0) {
            throw new QMLError('Dataset must contain samples.');
        }

        for (const sample of samples) {
            if (!Array.isArray(sample.features) ||
                sample.features.length !== 2) {
                throw new QMLError('Exactly two features are required.');
            }

            if (!sample.features.every(
                x => Number.isFinite(x) && x >= 0 && x <= 1
            )) {
                throw new QMLError('Features must be in [0, 1].');
            }

            if (![0, 1].includes(sample.label)) {
                throw new QMLError('Labels must be binary.');
            }
        }
    }
}


// ============================================================
// Complex Number Operations
// ============================================================

const Complex = {
    add: (a, b) => [a[0] + b[0], a[1] + b[1]],

    multiply: (a, b) => [
        a[0] * b[0] - a[1] * b[1],
        a[0] * b[1] + a[1] * b[0]
    ],

    scale: (a, scalar) => [
        a[0] * scalar,
        a[1] * scalar
    ],

    magnitudeSquared: a => a[0] ** 2 + a[1] ** 2
};


// ============================================================
// Quantum Statevector
// ============================================================

class QuantumState {
    constructor() {
        this.amplitudes = [
            [1, 0],
            [0, 0],
            [0, 0],
            [0, 0]
        ];
    }

    ry(qubit, angle) {
        if (![0, 1].includes(qubit)) {
            throw new QMLError('Invalid qubit index.');
        }

        const c = Math.cos(angle / 2);
        const s = Math.sin(angle / 2);
        const bit = 1 << qubit;

        for (let i = 0; i < 4; i++) {
            if (i & bit) continue;

            const j = i | bit;
            const a = this.amplitudes[i];
            const b = this.amplitudes[j];

            this.amplitudes[i] = Complex.add(
                Complex.scale(a, c),
                Complex.scale(b, -s)
            );

            this.amplitudes[j] = Complex.add(
                Complex.scale(a, s),
                Complex.scale(b, c)
            );
        }
    }

    cnot(control, target) {
        if (control === target ||
            ![0, 1].includes(control) ||
            ![0, 1].includes(target)) {
            throw new QMLError('Invalid CNOT operation.');
        }

        for (let i = 0; i < 4; i++) {
            if (i & (1 << control)) {
                const j = i ^ (1 << target);

                if (i < j) {
                    [this.amplitudes[i], this.amplitudes[j]] =
                        [this.amplitudes[j], this.amplitudes[i]];
                }
            }
        }
    }

    measureZZ() {
        const probabilities = this.amplitudes.map(
            Complex.magnitudeSquared
        );

        return probabilities[0] - probabilities[1]
            - probabilities[2] + probabilities[3];
    }
}


// ============================================================
// Variational Quantum Model
// ============================================================

class VariationalClassifier {
    constructor(seed = CONFIG.seed) {
        const random = new RandomGenerator(seed);

        this.parameters = [
            random.between(-0.1, 0.1),
            random.between(-0.1, 0.1)
        ];

        this.history = [];
        this.trained = false;
    }

    static sigmoid(x) {
        x = Math.max(-30, Math.min(30, x));
        return 1 / (1 + Math.exp(-x));
    }

    forward(features, parameters = this.parameters) {
        const circuit = new QuantumState();

        // Data encoding.
        circuit.ry(0, Math.PI * features[0]);
        circuit.ry(1, Math.PI * features[1]);

        // Trainable rotations.
        circuit.ry(0, parameters[0]);
        circuit.ry(1, parameters[1]);

        // Entangling operation.
        circuit.cnot(0, 1);

        return circuit.measureZZ();
    }

    probability(features) {
        return VariationalClassifier.sigmoid(
            3 * this.forward(features)
        );
    }

    predict(features) {
        return Number(this.probability(features) >= 0.5);
    }

    objective(samples) {
        const epsilon = 1e-12;

        return samples.reduce((total, sample) => {
            const p = Math.max(
                epsilon,
                Math.min(1 - epsilon, this.probability(sample.features))
            );

            return total -
                sample.label * Math.log(p) -
                (1 - sample.label) * Math.log(1 - p);
        }, 0) / samples.length;
    }

    parameterShiftGradient(samples) {
        const gradient = [0, 0];

        for (const sample of samples) {
            const expectation = this.forward(sample.features);
            const p = VariationalClassifier.sigmoid(3 * expectation);

            const lossDerivative = 3 * (p - sample.label);

            for (let i = 0; i < 2; i++) {
                const original = this.parameters[i];

                this.parameters[i] = original + CONFIG.shift;
                const plus = this.forward(sample.features);

                this.parameters[i] = original - CONFIG.shift;
                const minus = this.forward(sample.features);

                this.parameters[i] = original;

                gradient[i] += lossDerivative * (plus - minus) / 2;
            }
        }

        return gradient.map(g => g / samples.length);
    }

    async train(samples, onEpoch = null) {
        QuantumDataset.validate(samples);

        for (let epoch = 0; epoch < CONFIG.epochs; epoch++) {
            const gradient = this.parameterShiftGradient(samples);

            this.parameters = this.parameters.map(
                (p, i) => p - CONFIG.learningRate * gradient[i]
            );

            const loss = this.objective(samples);

            if (!Number.isFinite(loss)) {
                throw new QMLError('Optimization produced invalid loss.');
            }

            this.history.push(loss);

            if (onEpoch && epoch % 25 === 0) {
                await onEpoch({
                    epoch,
                    loss,
                    parameters: [...this.parameters]
                });
            }
        }

        this.trained = true;
        return this;
    }

    evaluate(samples) {
        QuantumDataset.validate(samples);

        let correct = 0;

        for (const sample of samples) {
            if (this.predict(sample.features) === sample.label) {
                correct++;
            }
        }

        return Object.freeze({
            accuracy: correct / samples.length,
            loss: this.objective(samples),
            sampleCount: samples.length
        });
    }

    serialize() {
        return {
            version: 1,
            algorithm: 'two-qubit-variational-classifier',
            parameters: this.parameters,
            history: this.history,
            trained: this.trained
        };
    }

    async save(filename = CONFIG.modelFile) {
        const temporary = `${filename}.${crypto.randomUUID()}.tmp`;

        try {
            await fs.writeFile(
                temporary,
                JSON.stringify(this.serialize(), null, 2),
                { encoding: 'utf8', mode: 0o600, flag: 'wx' }
            );

            await fs.rename(temporary, filename);
        } catch (error) {
            await fs.rm(temporary, { force: true }).catch(() => {});
            throw new QMLError(`Model persistence failed: ${error.message}`);
        }
    }

    static async load(filename) {
        const payload = JSON.parse(
            await fs.readFile(filename, 'utf8')
        );

        if (payload.version !== 1 ||
            !Array.isArray(payload.parameters) ||
            payload.parameters.length !== 2 ||
            !payload.parameters.every(Number.isFinite)) {
            throw new QMLError('Invalid model artifact.');
        }

        const model = new VariationalClassifier();

        model.parameters = [...payload.parameters];
        model.history = payload.history;
        model.trained = payload.trained;

        return model;
    }
}


// ============================================================
// Event-Driven Experiment Runner
// ============================================================

class ExperimentRunner {
    constructor(model, dataset) {
        this.model = model;
        this.dataset = dataset;
        this.events = new Map();
    }

    on(event, callback) {
        if (!this.events.has(event)) {
            this.events.set(event, new Set());
        }

        this.events.get(event).add(callback);
    }

    emit(event, data) {
        for (const callback of this.events.get(event) || []) {
            callback(data);
        }
    }

    async execute() {
        this.emit('started', { timestamp: new Date().toISOString() });

        await this.model.train(this.dataset, async metrics => {
            this.emit('epoch', metrics);
        });

        const evaluation = this.model.evaluate(this.dataset);

        this.emit('completed', evaluation);

        return evaluation;
    }
}


// ============================================================
// Main
// ============================================================

async function main() {
    try {
        const dataset = QuantumDataset.createXOR();
        const model = new VariationalClassifier();

        const experiment = new ExperimentRunner(model, dataset);

        experiment.on('started', () => {
            console.log('QML experiment started.');
        });

        experiment.on('epoch', data => {
            console.log(
                `Epoch ${data.epoch}: loss=${data.loss.toFixed(6)}`
            );
        });

        experiment.on('completed', data => {
            console.log('Evaluation:', data);
        });

        await experiment.execute();

        console.log('\nPredictions:');

        for (const sample of dataset) {
            console.log({
                features: sample.features,
                actual: sample.label,
                predicted: model.predict(sample.features),
                probability: model.probability(sample.features)
            });
        }

        await model.save();

        const restored = await VariationalClassifier.load(
            CONFIG.modelFile
        );

        const metrics = restored.evaluate(dataset);

        if (!Number.isFinite(metrics.accuracy)) {
            throw new QMLError('Invalid restored model metrics.');
        }

        console.log('\nModel persistence verified.');

    } catch (error) {
        console.error(`${error.name}: ${error.message}`);
        process.exitCode = 1;
    }
}

main();
