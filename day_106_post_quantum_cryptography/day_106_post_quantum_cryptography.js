// 2. JAVASCRIPT
// File: pqc_fundamentals.js
// Compatible with Node.js

"use strict";

/**
 * Post-Quantum Cryptography Fundamentals Explorer.
 *
 * Provides educational information about classical and
 * post-quantum cryptographic algorithms.
 *
 * No cryptographic operations are performed.
 */

const ALGORITHMS = Object.freeze([
    {
        name: "ML-KEM",
        family: "Lattice-based",
        purpose: "Key encapsulation mechanism",
        standard: "NIST FIPS 203",
        quantumImpact: "Designed to resist known quantum attacks",
        notes: "Post-quantum key establishment; formerly CRYSTALS-Kyber."
    },
    {
        name: "ML-DSA",
        family: "Lattice-based",
        purpose: "Digital signatures",
        standard: "NIST FIPS 204",
        quantumImpact: "Designed to resist known quantum attacks",
        notes: "Post-quantum signatures; formerly CRYSTALS-Dilithium."
    },
    {
        name: "SLH-DSA",
        family: "Hash-based",
        purpose: "Digital signatures",
        standard: "NIST FIPS 205",
        quantumImpact: "Designed to resist known quantum attacks",
        notes: "Stateless hash-based signatures; formerly SPHINCS+."
    },
    {
        name: "RSA",
        family: "Integer factorization",
        purpose: "Encryption and digital signatures",
        standard: "Classical cryptography",
        quantumImpact: "Vulnerable to sufficiently capable quantum computers",
        notes: "Shor's algorithm threatens RSA factoring security."
    },
    {
        name: "ECDH",
        family: "Elliptic-curve cryptography",
        purpose: "Key agreement",
        standard: "Classical cryptography",
        quantumImpact: "Vulnerable to sufficiently capable quantum computers",
        notes: "Shor's algorithm threatens elliptic-curve discrete logarithms."
    },
    {
        name: "ECDSA",
        family: "Elliptic-curve cryptography",
        purpose: "Digital signatures",
        standard: "Classical cryptography",
        quantumImpact: "Vulnerable to sufficiently capable quantum computers",
        notes: "Requires migration to quantum-resistant signature schemes."
    },
    {
        name: "AES-256",
        family: "Symmetric cryptography",
        purpose: "Data encryption",
        standard: "NIST FIPS 197",
        quantumImpact: "Reduced effective security against idealized Grover search",
        notes: "AES-256 provides a larger security margin against quantum search."
    },
    {
        name: "SHA-256",
        family: "Cryptographic hash",
        purpose: "Hashing and integrity verification",
        standard: "NIST FIPS 180-4",
        quantumImpact: "Reduced collision and preimage security margins",
        notes: "Grover and quantum collision algorithms affect security analysis."
    }
]);

const INDEX = new Map(
    ALGORITHMS.map((algorithm) => [
        algorithm.name.toUpperCase(),
        algorithm
    ])
);

function validateName(name) {
    if (typeof name !== "string") {
        throw new TypeError("Algorithm name must be a string.");
    }

    const normalized = name.trim().toUpperCase();

    if (normalized.length === 0) {
        throw new Error("Algorithm name cannot be empty.");
    }

    if (normalized.length > 40) {
        throw new Error("Algorithm name is too long.");
    }

    return normalized;
}

function getAlgorithm(name) {
    const normalized = validateName(name);
    const algorithm = INDEX.get(normalized);

    if (!algorithm) {
        throw new Error(
            `Unknown algorithm: ${normalized}. Use --list to see supported algorithms.`
        );
    }

    return algorithm;
}

function displayAlgorithm(algorithm) {
    console.log("\n" + "=".repeat(65));
    console.log(`Algorithm       : ${algorithm.name}`);
    console.log(`Family          : ${algorithm.family}`);
    console.log(`Purpose         : ${algorithm.purpose}`);
    console.log(`Standard        : ${algorithm.standard}`);
    console.log(`Quantum impact  : ${algorithm.quantumImpact}`);
    console.log(`Security notes  : ${algorithm.notes}`);
    console.log("=".repeat(65));
}

function displayAll() {
    console.log("\nPOST-QUANTUM CRYPTOGRAPHY FUNDAMENTALS");
    console.log("-".repeat(75));

    for (const algorithm of ALGORITHMS) {
        console.log(
            `${algorithm.name.padEnd(12)} ` +
            `${algorithm.family.padEnd(28)} ` +
            `${algorithm.purpose}`
        );
    }

    console.log("-".repeat(75));
    console.log(`Total algorithms: ${ALGORITHMS.length}`);
}

function main() {
    const args = process.argv.slice(2);

    if (args.length > 1) {
        throw new Error("Provide one algorithm name or --list.");
    }

    if (args.includes("--list")) {
        displayAll();
        return;
    }

    if (args.length === 0) {
        console.log("Usage:");
        console.log("  node pqc_fundamentals.js --list");
        console.log("  node pqc_fundamentals.js ML-KEM");
        return;
    }

    displayAlgorithm(getAlgorithm(args[0]));
}

try {
    main();
} catch (error) {
    console.error(`Error: ${error.message}`);
    process.exitCode = 1;
}
