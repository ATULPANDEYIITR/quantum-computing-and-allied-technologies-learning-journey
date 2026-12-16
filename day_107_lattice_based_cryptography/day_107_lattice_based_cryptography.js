"use strict";

/*
 * Lattice-Based Cryptography
 * Educational Regev-style Learning With Errors implementation.
 *
 * WARNING: This is not production-ready cryptography.
 * Use standardized ML-KEM (FIPS 203) in production.
 */

const crypto = require("node:crypto");

const Q = 257;
const N = 8;
const M = 16;

function randomInt(max) {
    if (!Number.isInteger(max) || max <= 0) {
        throw new Error("Invalid random integer range.");
    }

    const buffer = crypto.randomBytes(4);
    return buffer.readUInt32BE(0) % max;
}

function mod(value) {
    return ((value % Q) + Q) % Q;
}

function validateVector(vector, length, name) {
    if (!Array.isArray(vector) || vector.length !== length) {
        throw new Error(`${name} must contain ${length} elements.`);
    }

    for (const value of vector) {
        if (!Number.isSafeInteger(value) || value < 0 || value >= Q) {
            throw new Error(`Invalid value in ${name}.`);
        }
    }
}

function randomMatrix(rows, cols) {
    return Array.from(
        { length: rows },
        () => Array.from({ length: cols }, () => randomInt(Q))
    );
}

function randomError() {
    return randomInt(3) - 1;
}

function keyGeneration() {
    const a = randomMatrix(M, N);

    const secret = Array.from(
        { length: N },
        () => randomInt(2)
    );

    const error = Array.from(
        { length: M },
        randomError
    );

    const b = Array.from({ length: M }, (_, i) => {
        let sum = error[i];

        for (let j = 0; j < N; j++) {
            sum += a[i][j] * secret[j];
        }

        return mod(sum);
    });

    return {
        publicKey: { a, b },
        privateKey: secret
    };
}

function encrypt(publicKey, message) {
    if (message !== 0 && message !== 1) {
        throw new Error("Message must be binary.");
    }

    const { a, b } = publicKey;

    if (!Array.isArray(a) || a.length !== M ||
        !Array.isArray(b) || b.length !== M) {
        throw new Error("Invalid public key dimensions.");
    }

    for (const row of a) {
        validateVector(row, N, "Matrix row");
    }

    validateVector(b, M, "Public key vector");

    const r = Array.from(
        { length: M },
        () => randomInt(2)
    );

    const u = Array.from({ length: N }, (_, j) => {
        let sum = 0;

        for (let i = 0; i < M; i++) {
            sum += r[i] * a[i][j];
        }

        return mod(sum);
    });

    let v = 0;

    for (let i = 0; i < M; i++) {
        v += r[i] * b[i];
    }

    v = mod(v + message * Math.floor(Q / 2));

    return { u, v };
}

function decrypt(privateKey, ciphertext) {
    validateVector(privateKey, N, "Private key");

    if (!ciphertext || typeof ciphertext !== "object") {
        throw new Error("Invalid ciphertext.");
    }

    const { u, v } = ciphertext;

    validateVector(u, N, "Ciphertext vector");

    if (!Number.isSafeInteger(v) || v < 0 || v >= Q) {
        throw new Error("Invalid ciphertext scalar.");
    }

    let product = 0;

    for (let i = 0; i < N; i++) {
        product += privateKey[i] * u[i];
    }

    const phase = mod(v - product);

    const distanceZero = Math.min(phase, Q - phase);
    const distanceOne = Math.min(
        Math.abs(phase - Math.floor(Q / 2)),
        Math.abs(Q - phase + Math.floor(Q / 2))
    );

    return distanceZero < distanceOne ? 0 : 1;
}

function main() {
    console.log("Lattice-Based Cryptography: LWE Demonstration");
    console.log("-".repeat(50));

    const { publicKey, privateKey } = keyGeneration();

    const message = 1;
    const ciphertext = encrypt(publicKey, message);
    const recovered = decrypt(privateKey, ciphertext);

    console.log("Original message:", message);
    console.log("Encrypted vector:", ciphertext.u);
    console.log("Encrypted scalar:", ciphertext.v);
    console.log("Decrypted message:", recovered);

    console.log(
        "Verification:",
        recovered === message ? "SUCCESS" : "FAILURE"
    );
}

try {
    main();
} catch (error) {
    console.error("Cryptographic operation failed:", error.message);
    process.exitCode = 1;
}
