"use strict";

/*
 * BB84 Quantum Key Distribution Simulator.
 * Requires Node.js 18 or later.
 * Uses Node.js crypto for random number generation.
 */

const crypto = require("node:crypto");

function randomBit() {
    return crypto.randomInt(0, 2);
}

function randomBasis() {
    return randomBit() === 0 ? "Z" : "X";
}

function measure(preparedBit, preparedBasis, measurementBasis) {
    if (preparedBasis === measurementBasis) {
        return preparedBit;
    }

    return randomBit();
}

function validateInput(rounds, eveProbability, sampleRate) {
    if (!Number.isSafeInteger(rounds) || rounds < 1 || rounds > 1000000) {
        throw new Error("Rounds must be an integer between 1 and 1000000.");
    }

    if (
        typeof eveProbability !== "number" ||
        !Number.isFinite(eveProbability) ||
        eveProbability < 0 ||
        eveProbability > 1
    ) {
        throw new Error("Eve probability must be between 0 and 1.");
    }

    if (
        typeof sampleRate !== "number" ||
        !Number.isFinite(sampleRate) ||
        sampleRate <= 0 ||
        sampleRate >= 1
    ) {
        throw new Error("Sample rate must be between 0 and 1.");
    }
}

function shuffle(array) {
    for (let i = array.length - 1; i > 0; i--) {
        const j = crypto.randomInt(0, i + 1);
        [array[i], array[j]] = [array[j], array[i]];
    }

    return array;
}

function simulateBB84(rounds, eveProbability, sampleRate) {
    validateInput(rounds, eveProbability, sampleRate);

    const aliceBits = Array.from(
        { length: rounds },
        randomBit
    );

    const aliceBases = Array.from(
        { length: rounds },
        randomBasis
    );

    const bobBases = Array.from(
        { length: rounds },
        randomBasis
    );

    const bobBits = [];
    let intercepted = 0;

    for (let i = 0; i < rounds; i++) {
        let bit = aliceBits[i];
        let basis = aliceBases[i];

        if (crypto.randomInt(0, 1000000000) <
            Math.floor(eveProbability * 1000000000)) {

            intercepted++;

            const eveBasis = randomBasis();
            const eveBit = measure(bit, basis, eveBasis);

            bit = eveBit;
            basis = eveBasis;
        }

        bobBits.push(measure(bit, basis, bobBases[i]));
    }

    const siftedPositions = [];

    for (let i = 0; i < rounds; i++) {
        if (aliceBases[i] === bobBases[i]) {
            siftedPositions.push(i);
        }
    }

    if (siftedPositions.length < 2) {
        throw new Error(
            "Insufficient matching bases. Increase transmission rounds."
        );
    }

    shuffle(siftedPositions);

    let sampleSize = Math.max(
        1,
        Math.floor(siftedPositions.length * sampleRate)
    );

    sampleSize = Math.min(
        sampleSize,
        siftedPositions.length - 1
    );

    const samplePositions = new Set(
        siftedPositions.slice(0, sampleSize)
    );

    let errors = 0;

    for (const position of samplePositions) {
        if (aliceBits[position] !== bobBits[position]) {
            errors++;
        }
    }

    const qber = errors / sampleSize;

    const remainingPositions = siftedPositions.filter(
        position => !samplePositions.has(position)
    );

    const aliceKey = remainingPositions
        .map(position => aliceBits[position])
        .join("");

    const bobKey = remainingPositions
        .map(position => bobBits[position])
        .join("");

    return {
        transmitted: rounds,
        intercepted,
        sifted: siftedPositions.length,
        sampleSize,
        errors,
        qber,
        secureStatus: qber < 0.11,
        aliceKey,
        bobKey
    };
}

function main() {
    const args = process.argv.slice(2);

    const options = {
        rounds: 1000,
        eve: 0,
        sampleRate: 0.20
    };

    for (let i = 0; i < args.length; i++) {
        const argument = args[i];

        if (argument === "--rounds") {
            options.rounds = Number(args[++i]);
        } else if (argument === "--eve") {
            options.eve = Number(args[++i]);
        } else if (argument === "--sample-rate") {
            options.sampleRate = Number(args[++i]);
        } else if (argument === "--help") {
            console.log(
                "Usage: node bb84.js [--rounds N] [--eve P] [--sample-rate P]"
            );
            return;
        } else {
            throw new Error(`Unknown argument: ${argument}`);
        }
    }

    const result = simulateBB84(
        options.rounds,
        options.eve,
        options.sampleRate
    );

    console.log("\n========== BB84 SIMULATION ==========");
    console.log(`Transmitted bits : ${result.transmitted}`);
    console.log(`Eve interceptions: ${result.intercepted}`);
    console.log(`Sifted bits      : ${result.sifted}`);
    console.log(`Tested bits      : ${result.sampleSize}`);
    console.log(`Detected errors  : ${result.errors}`);
    console.log(`QBER             : ${(result.qber * 100).toFixed(2)}%`);

    console.log(
        `Security status  : ${
            result.secureStatus ? "PASS (threshold check only)" :
            "FAIL (abort recommended)"
        }`
    );

    console.log("\nAlice's remaining key:", result.aliceKey);
    console.log("Bob's remaining key  :", result.bobKey);

    if (result.aliceKey !== result.bobKey) {
        console.log("WARNING: Remaining keys do not match.");
    }

    console.log("=====================================");
}

try {
    main();
} catch (error) {
    console.error("Error:", error.message);
    process.exitCode = 1;
}
