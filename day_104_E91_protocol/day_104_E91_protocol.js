"use strict";

/**
 * E91 Entanglement-Based Quantum Key Distribution Simulator.
 *
 * Implements:
 * - Singlet-state measurement correlations
 * - Random measurement basis selection
 * - Key sifting
 * - CHSH Bell inequality testing
 * - Sample-based QBER estimation
 *
 * Educational simulator, not a complete secure QKD implementation.
 */

const ALICE_BASES = [0, 45];
const BOB_BASES = [22.5, 67.5, 90];

function validateParameters(rounds, visibility, sampleFraction, seed) {
    if (!Number.isSafeInteger(rounds) || rounds < 100 || rounds > 10000000) {
        throw new RangeError("Rounds must be an integer between 100 and 10000000.");
    }

    if (!Number.isFinite(visibility) || visibility < 0 || visibility > 1) {
        throw new RangeError("Visibility must be between 0 and 1.");
    }

    if (!Number.isFinite(sampleFraction) ||
        sampleFraction < 0.05 || sampleFraction > 0.50) {
        throw new RangeError("Sample fraction must be between 0.05 and 0.50.");
    }

    if (!Number.isSafeInteger(seed) || seed < 0 || seed > 0xFFFFFFFF) {
        throw new RangeError("Seed must be an unsigned 32-bit integer.");
    }
}

class SeededRandom {
    constructor(seed) {
        this.state = seed >>> 0;
    }

    next() {
        let x = this.state;

        x ^= x << 13;
        x ^= x >>> 17;
        x ^= x << 5;

        this.state = x >>> 0;

        return this.state / 0x100000000;
    }

    integer(maximum) {
        return Math.floor(this.next() * maximum);
    }

    choice(values) {
        return values[this.integer(values.length)];
    }

    shuffle(values) {
        for (let i = values.length - 1; i > 0; i--) {
            const j = this.integer(i + 1);
            [values[i], values[j]] = [values[j], values[i]];
        }

        return values;
    }
}

function correlation(aliceAngle, bobAngle, visibility) {
    const difference = (aliceAngle - bobAngle) * Math.PI / 180;

    return -visibility * Math.cos(2 * difference);
}

function measure(aliceAngle, bobAngle, visibility, rng) {
    const aliceBit = rng.integer(2);

    const probabilityEqual =
        (1 + correlation(aliceAngle, bobAngle, visibility)) / 2;

    const bobBit = rng.next() < probabilityEqual
        ? aliceBit
        : 1 - aliceBit;

    return [aliceBit, bobBit];
}

function calculateQber(errors, total) {
    return total === 0 ? null : errors / total;
}

function simulateE91({
    rounds = 100000,
    visibility = 1,
    sampleFraction = 0.20,
    seed = 42
} = {}) {
    validateParameters(rounds, visibility, sampleFraction, seed);

    const rng = new SeededRandom(seed);

    const keyRounds = [];
    const bellData = new Map();

    const settings = [
        [0, 22.5],
        [0, 67.5],
        [45, 22.5],
        [45, 67.5]
    ];

    for (const [aliceAngle, bobAngle] of settings) {
        bellData.set(
            `${aliceAngle}_${bobAngle}`,
            { count: 0, signedSum: 0 }
        );
    }

    for (let i = 0; i < rounds; i++) {
        const aliceAngle = rng.choice(ALICE_BASES);
        const bobAngle = rng.choice(BOB_BASES);

        const [aliceBit, bobBit] = measure(
            aliceAngle,
            bobAngle,
            visibility,
            rng
        );

        if (aliceAngle === 0 && bobAngle === 90) {
            keyRounds.push([aliceBit, bobBit]);
        } else {
            const entry = bellData.get(`${aliceAngle}_${bobAngle}`);

            entry.count++;
            entry.signedSum += aliceBit === bobBit ? 1 : -1;
        }
    }

    const correlations = {};
    const insufficientSettings = [];

    for (const [aliceAngle, bobAngle] of settings) {
        const name = `A${aliceAngle}_B${bobAngle}`;
        const entry = bellData.get(`${aliceAngle}_${bobAngle}`);

        if (entry.count === 0) {
            correlations[name] = null;
            insufficientSettings.push(name);
        } else {
            correlations[name] = entry.signedSum / entry.count;
        }
    }

    let chshValue = null;
    let bellViolation = false;

    if (insufficientSettings.length === 0) {
        const e00 = correlations.A0_B22.5;
        const e01 = correlations.A0_B67.5;
        const e10 = correlations.A45_B22.5;
        const e11 = correlations.A45_B67.5;

        chshValue = Math.abs(e00 - e01 + e10 + e11);
        bellViolation = chshValue > 2;
    }

    const keyCount = keyRounds.length;

    const sampleCount = Math.min(
        keyCount,
        Math.floor(keyCount * sampleFraction)
    );

    const indices = Array.from(
        { length: keyCount },
        (_, index) => index
    );

    rng.shuffle(indices);

    const sampleIndices = new Set(indices.slice(0, sampleCount));

    let sampleErrors = 0;

    const aliceRaw = [];
    const bobRaw = [];

    for (let i = 0; i < keyCount; i++) {
        const [aliceBit, bobBit] = keyRounds[i];

        if (sampleIndices.has(i)) {
            if (aliceBit !== bobBit) sampleErrors++;
        } else {
            aliceRaw.push(aliceBit);
            bobRaw.push(bobBit);
        }
    }

    let remainingErrors = 0;

    for (let i = 0; i < aliceRaw.length; i++) {
        if (aliceRaw[i] !== bobRaw[i]) remainingErrors++;
    }

    return {
        protocol: "E91",
        description: "Entanglement-based quantum key distribution",

        parameters: {
            rounds,
            visibility,
            sample_fraction: sampleFraction,
            seed
        },

        statistics: {
            total_rounds: rounds,
            key_rounds: keyCount,
            bell_test_rounds: rounds - keyCount,
            disclosed_key_sample: sampleCount,
            remaining_raw_key_bits: aliceRaw.length
        },

        bell_test: {
            correlations,
            chsh_value: chshValue,
            classical_limit: 2,
            quantum_maximum: 2 * Math.sqrt(2),
            bell_inequality_violated: bellViolation,
            insufficient_settings: insufficientSettings
        },

        key_analysis: {
            sample_errors: sampleErrors,
            estimated_qber: calculateQber(sampleErrors, sampleCount),
            remaining_errors: remainingErrors,
            remaining_qber: calculateQber(remainingErrors, aliceRaw.length),
            alice_raw_key: aliceRaw.join(""),
            bob_raw_key: bobRaw.join(""),
            raw_keys_match: aliceRaw.join("") === bobRaw.join("")
        },

        security_notice:
            "Educational simulation only. A Bell violation and QBER " +
            "estimate do not establish composable security. " +
            "Error correction, authentication, finite-key analysis, " +
            "and privacy amplification are not implemented."
    };
}

function main() {
    const args = process.argv.slice(2);

    const options = {
        rounds: 100000,
        visibility: 1,
        sampleFraction: 0.20,
        seed: 42
    };

    try {
        for (let i = 0; i < args.length; i++) {
            const flag = args[i];

            if (i + 1 >= args.length) {
                throw new Error(`Missing value for ${flag}`);
            }

            const value = args[++i];

            switch (flag) {
                case "--rounds":
                    options.rounds = Number(value);
                    break;

                case "--visibility":
                    options.visibility = Number(value);
                    break;

                case "--sample":
                    options.sampleFraction = Number(value);
                    break;

                case "--seed":
                    options.seed = Number(value);
                    break;

                default:
                    throw new Error(`Unknown argument: ${flag}`);
            }
        }

        console.log(JSON.stringify(simulateE91(options), null, 2));
    } catch (error) {
        console.error(`Input error: ${error.message}`);
        process.exitCode = 2;
    }
}

if (require.main === module) {
    main();
}

module.exports = { simulateE91 };
