"use strict";

/*
 * Quantum Attacks: Shor's Algorithm and Cryptographic Threat Assessment
 *
 * Educational classical simulation of Shor's order-finding
 * and factor-extraction workflow.
 *
 * Requires Node.js 18 or later.
 * Uses BigInt to avoid integer precision errors.
 */

const MAX_MODULUS = 1000000000n;
const MAX_PERIOD_ITERATIONS = 1000000;
const MAX_BASE_ATTEMPTS = 64;

function gcd(a, b) {
    a = a < 0n ? -a : a;
    b = b < 0n ? -b : b;

    while (b !== 0n) {
        [a, b] = [b, a % b];
    }

    return a;
}

function modularPower(base, exponent, modulus) {
    if (modulus <= 0n || exponent < 0n) {
        throw new Error("Invalid modular exponentiation parameters.");
    }

    let result = 1n;
    base %= modulus;

    while (exponent > 0n) {
        if (exponent % 2n === 1n) {
            result = (result * base) % modulus;
        }

        base = (base * base) % modulus;
        exponent /= 2n;
    }

    return result;
}

function findOrder(base, modulus) {
    let value = 1n;

    for (let exponent = 1; exponent <= MAX_PERIOD_ITERATIONS; exponent++) {
        value = (value * base) % modulus;

        if (value === 1n) {
            return BigInt(exponent);
        }
    }

    return null;
}

function modularInverse(value, modulus) {
    let oldR = value;
    let r = modulus;
    let oldS = 1n;
    let s = 0n;

    while (r !== 0n) {
        const quotient = oldR / r;

        [oldR, r] = [r, oldR - quotient * r];
        [oldS, s] = [s, oldS - quotient * s];
    }

    if (oldR !== 1n) {
        return null;
    }

    return ((oldS % modulus) + modulus) % modulus;
}

function extractFactors(base, period, modulus) {
    if (period === null || period <= 0n || period % 2n !== 0n) {
        return null;
    }

    const halfPower = modularPower(
        base,
        period / 2n,
        modulus
    );

    if (halfPower === modulus - 1n) {
        return null;
    }

    const factorA = gcd(halfPower - 1n, modulus);
    const factorB = gcd(halfPower + 1n, modulus);

    for (const factor of [factorA, factorB]) {
        if (factor > 1n && factor < modulus && modulus % factor === 0n) {
            return {
                p: factor,
                q: modulus / factor
            };
        }
    }

    return null;
}

function factorModulus(modulus) {
    if (modulus < 4n) {
        throw new Error("Modulus must be at least 4.");
    }

    if (modulus % 2n === 0n) {
        return {
            p: 2n,
            q: modulus / 2n,
            period: null
        };
    }

    for (
        let base = 2n;
        base < modulus && base <= BigInt(MAX_BASE_ATTEMPTS + 1);
        base++
    ) {
        const common = gcd(base, modulus);

        if (common > 1n && common < modulus) {
            return {
                p: common,
                q: modulus / common,
                period: null
            };
        }

        if (common !== 1n) {
            continue;
        }

        const period = findOrder(base, modulus);

        if (period === null) {
            continue;
        }

        const factors = extractFactors(base, period, modulus);

        if (factors !== null) {
            return {
                p: factors.p < factors.q ? factors.p : factors.q,
                q: factors.p < factors.q ? factors.q : factors.p,
                period
            };
        }
    }

    return {
        p: null,
        q: null,
        period: null
    };
}

function assessThreat(modulus, publicExponent) {
    if (modulus < 4n || modulus > MAX_MODULUS) {
        throw new Error(
            `Modulus must be between 4 and ${MAX_MODULUS}.`
        );
    }

    if (
        publicExponent <= 1n ||
        publicExponent >= modulus ||
        publicExponent % 2n === 0n
    ) {
        throw new Error("Public exponent must be odd and satisfy 1 < e < N.");
    }

    const result = factorModulus(modulus);

    if (result.p === null) {
        return {
            modulus,
            publicExponent,
            ...result,
            phi: null,
            privateExponent: null,
            status: "NOT_FACTORED"
        };
    }

    if (
        result.p * result.q !== modulus ||
        result.p === result.q
    ) {
        throw new Error("Factorization validation failed.");
    }

    const phi = (result.p - 1n) * (result.q - 1n);
    const privateExponent = modularInverse(publicExponent, phi);

    return {
        modulus,
        publicExponent,
        ...result,
        phi,
        privateExponent,
        status: privateExponent === null
            ? "INVALID_RSA_PARAMETERS"
            : "RSA_KEY_COMPROMISED"
    };
}

function printReport(report) {
    console.log("\n" + "=".repeat(60));
    console.log("QUANTUM CRYPTOGRAPHIC THREAT ASSESSMENT");
    console.log("=".repeat(60));

    console.log(`RSA modulus (N):       ${report.modulus}`);
    console.log(`Public exponent (e):   ${report.publicExponent}`);
    console.log(`Assessment status:     ${report.status}`);

    if (report.p !== null) {
        console.log(`Factor p:              ${report.p}`);
        console.log(`Factor q:              ${report.q}`);
        console.log(`Euler totient:         ${report.phi}`);
    }

    if (report.period !== null) {
        console.log(`Multiplicative order:  ${report.period}`);
    }

    if (report.privateExponent !== null) {
        console.log(`Private exponent (d):  ${report.privateExponent}`);
    }

    console.log("\nSECURITY RECOMMENDATIONS");
    console.log("1. Inventory RSA and other public-key cryptographic systems.");
    console.log("2. Assess harvest-now, decrypt-later exposure.");
    console.log("3. Plan migration to standardized post-quantum cryptography.");
    console.log("4. Evaluate ML-KEM and ML-DSA.");
    console.log("5. Implement cryptographic agility.");
    console.log("6. Do not treat this classical simulation as a quantum");
    console.log("   security test or evidence of quantum resistance.");

    console.log("=".repeat(60));
}

function main() {
    const argumentsList = process.argv.slice(2);

    let modulus = 15n;
    let exponent = 3n;

    try {
        for (let index = 0; index < argumentsList.length; index++) {
            const argument = argumentsList[index];

            if (argument === "--modulus" && index + 1 < argumentsList.length) {
                modulus = BigInt(argumentsList[++index]);
            } else if (
                argument === "--exponent" &&
                index + 1 < argumentsList.length
            ) {
                exponent = BigInt(argumentsList[++index]);
            } else {
                throw new Error(`Unknown or incomplete argument: ${argument}`);
            }
        }

        const report = assessThreat(modulus, exponent);
        printReport(report);

    } catch (error) {
        console.error(`Error: ${error.message}`);
        process.exitCode = 1;
    }
}

if (require.main === module) {
    main();
}

module.exports = {
    gcd,
    modularPower,
    findOrder,
    modularInverse,
    extractFactors,
    factorModulus,
    assessThreat
};
