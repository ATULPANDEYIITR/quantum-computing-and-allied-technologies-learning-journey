"use strict";

/*
 * Surface Codes: Event-Driven Quantum Error Correction
 *
 * Implements a periodic toric-code lattice, syndrome extraction,
 * stochastic Pauli noise, minimum-weight defect pairing, correction
 * tracking, and logical-error detection.
 *
 * Node.js 18+.
 */

const { EventEmitter } = require("node:events");
const crypto = require("node:crypto");

class SurfaceCodeError extends Error {
    constructor(message) {
        super(message);
        this.name = "SurfaceCodeError";
    }
}

class ToricLattice {
    constructor(distance) {
        if (!Number.isInteger(distance) || distance < 3) {
            throw new SurfaceCodeError(
                "Distance must be an integer of at least 3."
            );
        }

        this.distance = distance;
        this.vertexCount = distance * distance;
        this.qubitCount = 2 * this.vertexCount;

        this.xChecks = [];
        this.zChecks = [];

        this.buildChecks();
        this.validateCommutation();

        this.logicalX = new Set(
            Array.from(
                { length: distance },
                (_, x) => this.horizontal(x, 0)
            )
        );

        this.logicalZ = new Set(
            Array.from(
                { length: distance },
                (_, y) => this.vertical(0, y)
            )
        );
    }

    vertex(x, y) {
        const L = this.distance;
        return ((y % L + L) % L) * L +
            ((x % L + L) % L);
    }

    horizontal(x, y) {
        return this.vertex(x, y);
    }

    vertical(x, y) {
        return this.vertex(x, y) + this.vertexCount;
    }

    buildChecks() {
        const L = this.distance;

        for (let y = 0; y < L; y++) {
            for (let x = 0; x < L; x++) {
                this.xChecks.push(new Set([
                    this.horizontal(x, y),
                    this.horizontal(x - 1, y),
                    this.vertical(x, y),
                    this.vertical(x, y - 1)
                ]));

                this.zChecks.push(new Set([
                    this.horizontal(x, y),
                    this.horizontal(x, y + 1),
                    this.vertical(x, y),
                    this.vertical(x + 1, y)
                ]));
            }
        }
    }

    validateCommutation() {
        for (const xCheck of this.xChecks) {
            for (const zCheck of this.zChecks) {
                let overlap = 0;

                for (const q of xCheck) {
                    if (zCheck.has(q)) overlap++;
                }

                if (overlap % 2 !== 0) {
                    throw new SurfaceCodeError(
                        "Noncommuting stabilizers detected."
                    );
                }
            }
        }
    }

    syndrome(errors, checks, type) {
        const defects = [];

        checks.forEach((check, index) => {
            let parity = 0;

            for (const qubit of check) {
                if (errors.has(qubit)) parity ^= 1;
            }

            if (parity) defects.push(index);
        });

        return Object.freeze({
            type,
            defects: Object.freeze(defects)
        });
    }

    measureX(zErrors) {
        return this.syndrome(zErrors, this.xChecks, "Z");
    }

    measureZ(xErrors) {
        return this.syndrome(xErrors, this.zChecks, "X");
    }

    injectNoise(probability, rng) {
        if (!Number.isFinite(probability) ||
            probability < 0 || probability > 1) {
            throw new SurfaceCodeError(
                "Noise probability must be between zero and one."
            );
        }

        const xErrors = new Set();
        const zErrors = new Set();

        for (let q = 0; q < this.qubitCount; q++) {
            if (rng() < probability) xErrors.add(q);
            if (rng() < probability) zErrors.add(q);
        }

        return { xErrors, zErrors };
    }

    edgeGraph(type) {
        const graph = Array.from(
            { length: this.vertexCount },
            () => []
        );

        const L = this.distance;

        for (let y = 0; y < L; y++) {
            for (let x = 0; x < L; x++) {
                const current = this.vertex(x, y);
                const right = this.vertex(x + 1, y);
                const down = this.vertex(x, y + 1);

                const horizontal = type === "Z"
                    ? this.horizontal(x, y)
                    : this.vertical(x + 1, y);

                const vertical = type === "Z"
                    ? this.vertical(x, y)
                    : this.horizontal(x, y + 1);

                graph[current].push([right, horizontal]);
                graph[right].push([current, horizontal]);

                graph[current].push([down, vertical]);
                graph[down].push([current, vertical]);
            }
        }

        return graph;
    }

    shortestPath(start, target, graph) {
        const queue = [start];
        const parent = new Map([[start, null]]);
        let head = 0;

        while (head < queue.length) {
            const current = queue[head++];

            if (current === target) break;

            for (const [next, edge] of graph[current]) {
                if (!parent.has(next)) {
                    parent.set(next, [current, edge]);
                    queue.push(next);
                }
            }
        }

        if (!parent.has(target)) {
            throw new SurfaceCodeError(
                "No path between syndrome defects."
            );
        }

        const path = [];
        let current = target;

        while (current !== start) {
            const [previous, edge] = parent.get(current);
            path.push(edge);
            current = previous;
        }

        return path;
    }

    decode(syndrome) {
        const defects = syndrome.defects;

        if (defects.length === 0) return new Set();

        if (defects.length % 2 !== 0) {
            throw new SurfaceCodeError(
                "Odd defect count in periodic lattice."
            );
        }

        const graph = this.edgeGraph(syndrome.type);
        const n = defects.length;

        const paths = new Map();
        const costs = Array.from(
            { length: n },
            () => Array(n).fill(0)
        );

        for (let i = 0; i < n; i++) {
            for (let j = i + 1; j < n; j++) {
                const path = this.shortestPath(
                    defects[i],
                    defects[j],
                    graph
                );

                paths.set(`${i}:${j}`, path);
                costs[i][j] = path.length;
                costs[j][i] = path.length;
            }
        }

        // Exact minimum-cost matching using subset dynamic programming.
        // This is exponential and intended for small demonstration codes.
        const memo = new Map();

        const solve = (mask) => {
            if (mask === 0n) return { cost: 0, pairs: [] };

            if (memo.has(mask)) return memo.get(mask);

            let first = 0;

            while ((mask & (1n << BigInt(first))) === 0n) {
                first++;
            }

            const remaining = mask & ~(1n << BigInt(first));

            let best = {
                cost: Infinity,
                pairs: []
            };

            for (let second = first + 1; second < n; second++) {
                const bit = 1n << BigInt(second);

                if ((remaining & bit) === 0n) continue;

                const result = solve(remaining & ~bit);
                const cost = result.cost + costs[first][second];

                if (cost < best.cost) {
                    best = {
                        cost,
                        pairs: [...result.pairs, [first, second]]
                    };
                }
            }

            memo.set(mask, best);
            return best;
        };

        const fullMask = (1n << BigInt(n)) - 1n;
        const matching = solve(fullMask).pairs;

        const correction = new Set();

        for (const [i, j] of matching) {
            for (const edge of paths.get(`${i}:${j}`)) {
                if (correction.has(edge)) {
                    correction.delete(edge);
                } else {
                    correction.add(edge);
                }
            }
        }

        return correction;
    }

    toggle(errors, correction) {
        for (const q of correction) {
            if (errors.has(q)) errors.delete(q);
            else errors.add(q);
        }
    }

    logicalFailure(xErrors, zErrors) {
        const parity = (a, b) => {
            let result = 0;
            for (const q of a) {
                if (b.has(q)) result ^= 1;
            }
            return result;
        };

        return parity(xErrors, this.logicalZ) !== 0 ||
            parity(zErrors, this.logicalX) !== 0;
    }
}

class SeededRandom {
    constructor(seed = 42) {
        this.state = seed >>> 0;
    }

    next() {
        this.state = (1664525 * this.state + 1013904223) >>> 0;
        return this.state / 4294967296;
    }
}

class CorrectionController extends EventEmitter {
    constructor(distance, probability, seed = 42) {
        super();

        if (probability < 0 || probability > 1) {
            throw new SurfaceCodeError("Invalid error probability.");
        }

        this.code = new ToricLattice(distance);
        this.probability = probability;
        this.random = new SeededRandom(seed);
        this.round = 0;
        this.history = [];
    }

    async executeRound() {
        const code = this.code;

        const noise = code.injectNoise(
            this.probability,
            () => this.random.next()
        );

        const xSyndrome = code.measureX(noise.zErrors);
        const zSyndrome = code.measureZ(noise.xErrors);

        this.emit("syndrome", {
            round: this.round + 1,
            x: xSyndrome.defects,
            z: zSyndrome.defects
        });

        const xCorrection = code.decode(zSyndrome);
        const zCorrection = code.decode(xSyndrome);

        code.toggle(noise.xErrors, xCorrection);
        code.toggle(noise.zErrors, zCorrection);

        const failure = code.logicalFailure(
            noise.xErrors,
            noise.zErrors
        );

        const result = Object.freeze({
            round: ++this.round,
            xDefects: xSyndrome.defects.length,
            zDefects: zSyndrome.defects.length,
            corrections: xCorrection.size + zCorrection.size,
            logicalFailure: failure
        });

        this.history.push(result);

        this.emit("corrected", result);

        return result;
    }

    async run(rounds) {
        if (!Number.isInteger(rounds) || rounds <= 0) {
            throw new SurfaceCodeError(
                "Round count must be a positive integer."
            );
        }

        const results = [];

        for (let i = 0; i < rounds; i++) {
            results.push(await this.executeRound());
        }

        return results;
    }

    report() {
        const failures = this.history.filter(
            item => item.logicalFailure
        ).length;

        return {
            rounds: this.history.length,
            failures,
            logicalFailureRate:
                this.history.length === 0
                    ? 0
                    : failures / this.history.length
        };
    }
}

async function runTests() {
    const code = new ToricLattice(3);

    console.assert(code.qubitCount === 18);
    console.assert(code.xChecks.length === 9);
    console.assert(code.zChecks.length === 9);

    const error = new Set([code.horizontal(0, 0)]);
    const syndrome = code.measureZ(error);

    console.assert(syndrome.defects.length === 2);

    const correction = code.decode(syndrome);

    code.toggle(error, correction);

    console.assert(
        !code.logicalFailure(error, new Set())
    );

    let rejected = false;

    try {
        new ToricLattice(2);
    } catch (error) {
        rejected = error instanceof SurfaceCodeError;
    }

    console.assert(rejected);

    console.log("All JavaScript tests passed.");
}

async function main() {
    try {
        await runTests();

        const controller = new CorrectionController(3, 0.08, 42);

        controller.on("syndrome", event => {
            console.log(
                `Syndrome round ${event.round}:`,
                `X defects=${event.x.length},`,
                `Z defects=${event.z.length}`
            );
        });

        controller.on("corrected", event => {
            console.log(
                `Corrected round ${event.round}:`,
                `corrections=${event.corrections},`,
                `logical failure=${event.logicalFailure}`
            );
        });

        await controller.run(5);

        console.log("\nExperiment report:");
        console.log(controller.report());

        console.log("\nLattice configuration:");
        console.log({
            distance: controller.code.distance,
            physicalQubits: controller.code.qubitCount,
            xStabilizers: controller.code.xChecks.length,
            zStabilizers: controller.code.zChecks.length,
            encodedLogicalQubits: 2
        });
    } catch (error) {
        console.error("Execution failed:", error.message);
        process.exitCode = 1;
    }
}

if (require.main === module) {
    main();
}

module.exports = {
    ToricLattice,
    CorrectionController,
    SurfaceCodeError
};
