"use strict";

/*
 * Stabilizer Formalism: Event-driven Clifford circuit engine.
 *
 * Runtime: Node.js 18+
 * Dependencies: Node.js standard library only.
 *
 * Representation:
 *     P(x,z) = i^phase X^x Z^z
 *
 * Features:
 * - Binary symplectic products
 * - Pauli multiplication
 * - Clifford conjugation
 * - Stabilizer independence and commutation validation
 * - Event-driven circuit execution
 * - Measurement and reproducible random outcomes
 * - Bell and GHZ state experiments
 */

const { EventEmitter } = require("node:events");

class StabilizerError extends Error {}

class Pauli {
    constructor(x, z, phase = 0) {
        if (
            !Array.isArray(x) ||
            !Array.isArray(z) ||
            x.length === 0 ||
            x.length !== z.length
        ) {
            throw new StabilizerError("Invalid Pauli dimensions.");
        }

        if (
            [...x, ...z].some(v => v !== 0 && v !== 1) ||
            !Number.isInteger(phase) ||
            phase < 0 ||
            phase > 3
        ) {
            throw new StabilizerError("Invalid Pauli representation.");
        }

        this.x = Object.freeze([...x]);
        this.z = Object.freeze([...z]);
        this.phase = phase;
        Object.freeze(this);
    }

    get n() {
        return this.x.length;
    }

    multiply(other) {
        this.check(other);

        let cross = 0;

        for (let i = 0; i < this.n; i++) {
            cross += this.z[i] * other.x[i];
        }

        return new Pauli(
            this.x.map((v, i) => v ^ other.x[i]),
            this.z.map((v, i) => v ^ other.z[i]),
            (this.phase + other.phase + 2 * cross) % 4
        );
    }

    symplecticProduct(other) {
        this.check(other);

        let value = 0;

        for (let i = 0; i < this.n; i++) {
            value ^= (
                (this.x[i] & other.z[i]) ^
                (this.z[i] & other.x[i])
            );
        }

        return value;
    }

    commutesWith(other) {
        return this.symplecticProduct(other) === 0;
    }

    check(other) {
        if (!(other instanceof Pauli) || this.n !== other.n) {
            throw new StabilizerError("Incompatible Pauli operators.");
        }
    }

    toString() {
        const symbols = [];

        for (let i = 0; i < this.n; i++) {
            const key = `${this.x[i]}${this.z[i]}`;

            symbols.push({
                "00": "I",
                "10": "X",
                "01": "Z",
                "11": "Y"
            }[key]);
        }

        return `${["+", "+i", "-", "-i"][this.phase]}${symbols.join("")}`;
    }
}

function identity(n) {
    return new Pauli(Array(n).fill(0), Array(n).fill(0));
}

function singlePauli(n, q, operator) {
    if (!Number.isInteger(q) || q < 0 || q >= n) {
        throw new StabilizerError("Qubit index is out of range.");
    }

    if (!["I", "X", "Y", "Z"].includes(operator)) {
        throw new StabilizerError("Unsupported Pauli operator.");
    }

    const x = Array(n).fill(0);
    const z = Array(n).fill(0);

    if (operator === "X" || operator === "Y") x[q] = 1;
    if (operator === "Z" || operator === "Y") z[q] = 1;

    return new Pauli(x, z, operator === "Y" ? 1 : 0);
}

function binaryRank(input) {
    const matrix = input.map(row => [...row]);

    if (!matrix.length) return 0;

    const columns = matrix[0].length;

    if (matrix.some(row => row.length !== columns)) {
        throw new StabilizerError("Matrix must be rectangular.");
    }

    let rank = 0;

    for (let col = 0; col < columns; col++) {
        let pivot = rank;

        while (
            pivot < matrix.length &&
            matrix[pivot][col] === 0
        ) {
            pivot++;
        }

        if (pivot === matrix.length) continue;

        [matrix[pivot], matrix[rank]] =
            [matrix[rank], matrix[pivot]];

        for (let row = 0; row < matrix.length; row++) {
            if (row !== rank && matrix[row][col]) {
                for (let j = 0; j < columns; j++) {
                    matrix[row][j] ^= matrix[rank][j];
                }
            }
        }

        rank++;

        if (rank === matrix.length) break;
    }

    return rank;
}

class StabilizerState {
    constructor(n, seed = 42) {
        if (!Number.isInteger(n) || n < 1 || n > 20) {
            throw new StabilizerError("Qubit count must be between 1 and 20.");
        }

        this.n = n;
        this.generators = Array.from(
            { length: n },
            (_, q) => singlePauli(n, q, "Z")
        );

        this.seed = seed >>> 0;
        this.validate();
    }

    randomBit() {
        // Deterministic xorshift32 pseudorandom generator.
        let x = this.seed;

        x ^= x << 13;
        x ^= x >>> 17;
        x ^= x << 5;

        this.seed = x >>> 0;
        return this.seed & 1;
    }

    validate() {
        if (this.generators.length !== this.n) {
            throw new StabilizerError("Incorrect generator count.");
        }

        for (let i = 0; i < this.n; i++) {
            const a = this.generators[i];

            if (a.n !== this.n || ![0, 2].includes(a.phase)) {
                throw new StabilizerError("Invalid Hermitian generator.");
            }

            for (let j = i + 1; j < this.n; j++) {
                if (!a.commutesWith(this.generators[j])) {
                    throw new StabilizerError("Generators do not commute.");
                }
            }
        }

        const matrix = this.generators.map(
            g => [...g.x, ...g.z]
        );

        if (binaryRank(matrix) !== this.n) {
            throw new StabilizerError("Dependent stabilizer generators.");
        }
    }

    conjugate(mapping) {
        const transformed = [];

        for (const generator of this.generators) {
            let result = new Pauli(
                Array(this.n).fill(0),
                Array(this.n).fill(0),
                generator.phase
            );

            for (let q = 0; q < this.n; q++) {
                if (generator.x[q]) {
                    result = result.multiply(mapping[q]);
                }
            }

            for (let q = 0; q < this.n; q++) {
                if (generator.z[q]) {
                    result = result.multiply(mapping[this.n + q]);
                }
            }

            transformed.push(result);
        }

        this.generators = transformed;
        this.validate();
    }

    applyH(q) {
        this.checkQubit(q);

        const mapping = [];

        for (let i = 0; i < this.n; i++) {
            mapping[i] = singlePauli(
                this.n, i, i === q ? "Z" : "X"
            );

            mapping[this.n + i] = singlePauli(
                this.n, i, i === q ? "X" : "Z"
            );
        }

        this.conjugate(mapping);
    }

    applyS(q, inverse = false) {
        this.checkQubit(q);

        const mapping = [];

        for (let i = 0; i < this.n; i++) {
            let image = singlePauli(
                this.n, i, i === q ? "Y" : "X"
            );

            if (i === q && inverse) {
                image = new Pauli(image.x, image.z, 3);
            }

            mapping[i] = image;
            mapping[this.n + i] = singlePauli(this.n, i, "Z");
        }

        this.conjugate(mapping);
    }

    applyCNOT(control, target) {
        this.checkQubit(control);
        this.checkQubit(target);

        if (control === target) {
            throw new StabilizerError("CNOT qubits must differ.");
        }

        const mapping = [];

        for (let i = 0; i < this.n; i++) {
            const x = Array(this.n).fill(0);
            x[i] = 1;

            if (i === control) x[target] = 1;

            mapping[i] = new Pauli(x, Array(this.n).fill(0));

            const z = Array(this.n).fill(0);
            z[i] = 1;

            if (i === target) z[control] = 1;

            mapping[this.n + i] = new Pauli(
                Array(this.n).fill(0), z
            );
        }

        this.conjugate(mapping);
    }

    checkQubit(q) {
        if (!Number.isInteger(q) || q < 0 || q >= this.n) {
            throw new StabilizerError("Invalid qubit index.");
        }
    }

    measureZ(q) {
        this.checkQubit(q);

        const observable = singlePauli(this.n, q, "Z");

        const pivot = this.generators.findIndex(
            g => !g.commutesWith(observable)
        );

        if (pivot === -1) {
            return this.deterministicMeasurement(observable);
        }

        const outcome = this.randomBit();
        const pivotGenerator = this.generators[pivot];

        this.generators = this.generators.map((g, i) => {
            if (i !== pivot && !g.commutesWith(observable)) {
                return g.multiply(pivotGenerator);
            }

            if (i === pivot) {
                return new Pauli(
                    observable.x,
                    observable.z,
                    outcome ? 2 : 0
                );
            }

            return g;
        });

        this.validate();
        return outcome;
    }

    deterministicMeasurement(target) {
        for (let mask = 0; mask < 2 ** this.n; mask++) {
            let product = identity(this.n);

            for (let i = 0; i < this.n; i++) {
                if (mask & (1 << i)) {
                    product = product.multiply(this.generators[i]);
                }
            }

            if (
                product.x.every((v, i) => v === target.x[i]) &&
                product.z.every((v, i) => v === target.z[i])
            ) {
                if (product.phase === 0) return 0;
                if (product.phase === 2) return 1;
            }
        }

        throw new StabilizerError("Measurement eigenvalue not found.");
    }

    snapshot() {
        return this.generators.map(g => g.toString());
    }
}

class Circuit extends EventEmitter {
    constructor(n, seed = 42) {
        super();

        this.state = new StabilizerState(n, seed);
        this.operations = [];
    }

    execute(operation) {
        if (!operation || typeof operation !== "object") {
            throw new StabilizerError("Invalid operation.");
        }

        const { gate, qubits } = operation;

        if (!Array.isArray(qubits)) {
            throw new StabilizerError("Qubits must be an array.");
        }

        switch (gate) {
            case "H":
                if (qubits.length !== 1) throw new StabilizerError("H needs one qubit.");
                this.state.applyH(qubits[0]);
                break;

            case "S":
                if (qubits.length !== 1) throw new StabilizerError("S needs one qubit.");
                this.state.applyS(qubits[0]);
                break;

            case "SDG":
                if (qubits.length !== 1) throw new StabilizerError("SDG needs one qubit.");
                this.state.applyS(qubits[0], true);
                break;

            case "CNOT":
                if (qubits.length !== 2) throw new StabilizerError("CNOT needs two qubits.");
                this.state.applyCNOT(...qubits);
                break;

            default:
                throw new StabilizerError(`Unsupported gate: ${gate}`);
        }

        const event = Object.freeze({
            gate,
            qubits: [...qubits],
            generators: this.state.snapshot()
        });

        this.operations.push(event);
        this.emit("gate", event);

        return this;
    }

    measureAll() {
        const outcomes = [];

        for (let q = 0; q < this.state.n; q++) {
            outcomes.push(this.state.measureZ(q));
        }

        const result = outcomes.join("");
        this.emit("measurement", result);

        return result;
    }
}

function buildBell(seed) {
    return new Circuit(2, seed)
        .execute({ gate: "H", qubits: [0] })
        .execute({ gate: "CNOT", qubits: [0, 1] });
}

function buildGHZ(seed) {
    return new Circuit(3, seed)
        .execute({ gate: "H", qubits: [0] })
        .execute({ gate: "CNOT", qubits: [0, 1] })
        .execute({ gate: "CNOT", qubits: [0, 2] });
}

async function runExperiments() {
    console.log("STABILIZER FORMALISM");
    console.log("====================");

    const bell = buildBell(42);

    bell.on("gate", event => {
        console.log(
            `Gate ${event.gate}: ${event.generators.join(", ")}`
        );
    });

    console.log("\nBell generators:", bell.state.snapshot());

    const bellResults = new Set();

    for (let seed = 0; seed < 100; seed++) {
        bellResults.add(buildBell(seed).measureAll());
    }

    console.log("Bell outcomes:", [...bellResults].sort());

    if (
        [...bellResults].some(
            result => result !== "00" && result !== "11"
        )
    ) {
        throw new StabilizerError("Bell correlation failure.");
    }

    const ghzResults = new Set();

    for (let seed = 0; seed < 100; seed++) {
        ghzResults.add(buildGHZ(seed).measureAll());
    }

    console.log("GHZ outcomes:", [...ghzResults].sort());

    if (
        [...ghzResults].some(
            result => result !== "000" && result !== "111"
        )
    ) {
        throw new StabilizerError("GHZ correlation failure.");
    }

    const state = new StabilizerState(1);
    state.applyH(0);
    state.applyS(0);

    console.log("H followed by S:", state.snapshot());

    const x = singlePauli(1, 0, "X");
    const z = singlePauli(1, 0, "Z");

    console.log("X-Z symplectic product:", x.symplecticProduct(z));

    try {
        new Circuit(2).execute({
            gate: "CNOT",
            qubits: [0, 0]
        });
    } catch (error) {
        console.log("Expected validation:", error.message);
    }

    console.log("\nAll experiments completed.");
}

runExperiments().catch(error => {
    console.error("Simulation failed:", error.message);
    process.exitCode = 1;
});
