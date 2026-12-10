"use strict";

/*
 * Classical Cryptography and Public-Key Encryption
 *
 * Implements:
 * 1. Caesar cipher
 * 2. Affine cipher
 * 3. Vigenere cipher
 * 4. RSA public-key encryption
 * 5. Modular arithmetic
 * 6. Key validation
 * 7. Event-driven cryptographic workflows
 * 8. Asynchronous encryption service
 * 9. Error handling and automated tests
 *
 * Runtime: Node.js 18+
 *
 * SECURITY:
 * Textbook RSA and classical ciphers are educational only.
 * This implementation must not protect real confidential data.
 */

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");
const assert = require("node:assert/strict");

// ============================================================
// ERRORS
// ============================================================

class CryptoError extends Error {
    constructor(message) {
        super(message);
        this.name = "CryptoError";
    }
}

class ValidationError extends CryptoError {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class KeyError extends CryptoError {
    constructor(message) {
        super(message);
        this.name = "KeyError";
    }
}

class EncryptionError extends CryptoError {
    constructor(message) {
        super(message);
        this.name = "EncryptionError";
    }
}

// ============================================================
// VALIDATION
// ============================================================

function requireInteger(value, name) {
    if (!Number.isSafeInteger(value)) {
        throw new ValidationError(`${name} must be a safe integer.`);
    }
}

function validateText(text) {
    if (typeof text !== "string" || text.length === 0) {
        throw new ValidationError("Text cannot be empty.");
    }

    if (!/^[\x00-\x7F]+$/.test(text)) {
        throw new ValidationError("Only ASCII is supported.");
    }
}

function validateKey(key) {
    if (typeof key !== "string" || !/^[a-zA-Z]+$/.test(key)) {
        throw new ValidationError(
            "Key must contain ASCII alphabetic characters."
        );
    }
}

// ============================================================
// NUMBER THEORY
// ============================================================

class NumberTheory {

    static gcd(a, b) {
        requireInteger(a, "a");
        requireInteger(b, "b");

        a = Math.abs(a);
        b = Math.abs(b);

        while (b !== 0) {
            [a, b] = [b, a % b];
        }

        return a;
    }

    static extendedGcd(a, b) {
        if (b === 0) {
            return { gcd: a, x: 1, y: 0 };
        }

        const result = NumberTheory.extendedGcd(b, a % b);

        return {
            gcd: result.gcd,
            x: result.y,
            y: result.x - Math.floor(a / b) * result.y
        };
    }

    static modInverse(a, modulus) {
        const result = NumberTheory.extendedGcd(
            ((a % modulus) + modulus) % modulus,
            modulus
        );

        if (result.gcd !== 1) {
            throw new ValidationError(
                "Modular inverse does not exist."
            );
        }

        return ((result.x % modulus) + modulus) % modulus;
    }

    static modPow(base, exponent, modulus) {
        if (
            typeof base !== "bigint" ||
            typeof exponent !== "bigint" ||
            typeof modulus !== "bigint" ||
            exponent < 0n ||
            modulus <= 0n
        ) {
            throw new ValidationError(
                "Invalid modular exponentiation parameters."
            );
        }

        let result = 1n;
        base = ((base % modulus) + modulus) % modulus;

        while (exponent > 0n) {
            if (exponent & 1n) {
                result = (result * base) % modulus;
            }

            base = (base * base) % modulus;
            exponent >>= 1n;
        }

        return result;
    }
}

// ============================================================
// CLASSICAL CIPHERS
// ============================================================

class ClassicalCipher {

    static caesar(text, shift, decrypt = false) {
        validateText(text);
        requireInteger(shift, "shift");

        if (decrypt) {
            shift = -shift;
        }

        shift = ((shift % 26) + 26) % 26;

        return [...text].map(char => {
            const code = char.charCodeAt(0);

            if (code >= 65 && code <= 90) {
                return String.fromCharCode(
                    65 + ((code - 65 + shift) % 26)
                );
            }

            if (code >= 97 && code <= 122) {
                return String.fromCharCode(
                    97 + ((code - 97 + shift) % 26)
                );
            }

            return char;
        }).join("");
    }

    static affine(text, a, b, decrypt = false) {
        validateText(text);
        requireInteger(a, "a");
        requireInteger(b, "b");

        if (NumberTheory.gcd(a, 26) !== 1) {
            throw new ValidationError(
                "Affine multiplier must be coprime with 26."
            );
        }

        const inverse = decrypt
            ? NumberTheory.modInverse(a, 26)
            : null;

        return [...text].map(char => {
            const code = char.charCodeAt(0);

            if (!/[a-zA-Z]/.test(char)) {
                return char;
            }

            const base = code >= 65 && code <= 90 ? 65 : 97;
            const value = code - base;

            const transformed = decrypt
                ? inverse * (value - b)
                : a * value + b;

            return String.fromCharCode(
                base + ((transformed % 26 + 26) % 26)
            );
        }).join("");
    }

    static vigenere(text, key, decrypt = false) {
        validateText(text);
        validateKey(key);

        const normalizedKey = key.toUpperCase();
        let keyPosition = 0;

        return [...text].map(char => {
            if (!/[a-zA-Z]/.test(char)) {
                return char;
            }

            const base = char === char.toUpperCase() ? 65 : 97;

            let shift =
                normalizedKey.charCodeAt(
                    keyPosition % normalizedKey.length
                ) - 65;

            if (decrypt) {
                shift = -shift;
            }

            keyPosition++;

            const value = char.charCodeAt(0) - base;

            return String.fromCharCode(
                base + ((value + shift + 26) % 26)
            );
        }).join("");
    }
}

// ============================================================
// RSA KEY TYPES
// ============================================================

class RSAPublicKey {
    constructor(e, n) {
        if (e <= 1n || n <= 2n) {
            throw new KeyError("Invalid public key.");
        }

        this.e = e;
        this.n = n;

        Object.freeze(this);
    }
}

class RSAPrivateKey {
    constructor(d, n) {
        if (d <= 1n || n <= 2n) {
            throw new KeyError("Invalid private key.");
        }

        this.d = d;
        this.n = n;

        Object.freeze(this);
    }
}

// ============================================================
// EDUCATIONAL RSA
// ============================================================

class EducationalRSA {

    static generateKeyPair(p, q, e = 17n) {
        if (
            typeof p !== "bigint" ||
            typeof q !== "bigint" ||
            typeof e !== "bigint"
        ) {
            throw new KeyError("RSA parameters must be BigInt.");
        }

        if (p === q || !this.isPrime(p) || !this.isPrime(q)) {
            throw new KeyError(
                "RSA factors must be distinct primes."
            );
        }

        const n = p * q;
        const phi = (p - 1n) * (q - 1n);

        if (e <= 1n || e >= phi) {
            throw new KeyError("Invalid public exponent.");
        }

        if (NumberTheory.gcd(Number(e), Number(phi)) !== 1) {
            throw new KeyError(
                "Public exponent must be coprime with phi."
            );
        }

        const d = BigInt(
            NumberTheory.modInverse(Number(e), Number(phi))
        );

        return Object.freeze({
            publicKey: new RSAPublicKey(e, n),
            privateKey: new RSAPrivateKey(d, n)
        });
    }

    static isPrime(number) {
        if (number < 2n) {
            return false;
        }

        if (number === 2n || number === 3n) {
            return true;
        }

        if (number % 2n === 0n) {
            return false;
        }

        for (
            let divisor = 3n;
            divisor * divisor <= number;
            divisor += 2n
        ) {
            if (number % divisor === 0n) {
                return false;
            }
        }

        return true;
    }

    static encrypt(message, publicKey) {
        validateText(message);

        const ciphertext = [];

        for (const character of message) {
            const value = BigInt(character.charCodeAt(0));

            if (value >= publicKey.n) {
                throw new EncryptionError(
                    "Plaintext value exceeds RSA modulus."
                );
            }

            ciphertext.push(
                Number(
                    NumberTheory.modPow(
                        value,
                        publicKey.e,
                        publicKey.n
                    )
                )
            );
        }

        return Object.freeze({
            algorithm: "RSA-EDUCATIONAL",
            modulus: publicKey.n.toString(),
            ciphertext: Object.freeze(ciphertext)
        });
    }

    static decrypt(envelope, privateKey) {
        if (
            envelope.algorithm !== "RSA-EDUCATIONAL" ||
            BigInt(envelope.modulus) !== privateKey.n
        ) {
            throw new CryptoError("Invalid RSA envelope.");
        }

        if (
            !Array.isArray(envelope.ciphertext) ||
            envelope.ciphertext.length === 0
        ) {
            throw new CryptoError("Invalid ciphertext.");
        }

        return envelope.ciphertext.map(value => {
            if (
                !Number.isSafeInteger(value) ||
                value < 0 ||
                BigInt(value) >= privateKey.n
            ) {
                throw new CryptoError(
                    "Ciphertext value outside valid range."
                );
            }

            const decrypted = Number(
                NumberTheory.modPow(
                    BigInt(value),
                    privateKey.d,
                    privateKey.n
                )
            );

            if (decrypted < 0 || decrypted > 127) {
                throw new CryptoError(
                    "Invalid decrypted ASCII value."
                );
            }

            return String.fromCharCode(decrypted);
        }).join("");
    }
}

// ============================================================
// EVENT-DRIVEN CRYPTOGRAPHIC SERVICE
// ============================================================

class CryptographyService extends EventEmitter {

    constructor(keyPair) {
        super();

        this.keyPair = keyPair;
        this.history = [];
    }

    async encrypt(message) {
        return this.execute("encrypt", async () => {
            const envelope = EducationalRSA.encrypt(
                message,
                this.keyPair.publicKey
            );

            this.history.push({
                operation: "encrypt",
                messageLength: message.length,
                timestamp: new Date().toISOString()
            });

            return envelope;
        });
    }

    async decrypt(envelope) {
        return this.execute("decrypt", async () => {
            const result = EducationalRSA.decrypt(
                envelope,
                this.keyPair.privateKey
            );

            this.history.push({
                operation: "decrypt",
                messageLength: result.length,
                timestamp: new Date().toISOString()
            });

            return result;
        });
    }

    async execute(operation, task) {
        this.emit("operationStarted", { operation });

        try {
            const result = await task();

            this.emit("operationCompleted", {
                operation,
                timestamp: new Date().toISOString()
            });

            return result;
        } catch (error) {
            this.emit("operationFailed", {
                operation,
                error: error.message
            });

            throw error;
        }
    }
}

// ============================================================
// PUBLIC KEY STORAGE
// ============================================================

async function savePublicKey(key, filename) {
    const data = JSON.stringify({
        e: key.e.toString(),
        n: key.n.toString()
    }, null, 2);

    await fs.writeFile(filename, data, {
        encoding: "utf8",
        mode: 0o600
    });
}

async function loadPublicKey(filename) {
    const data = JSON.parse(
        await fs.readFile(filename, "utf8")
    );

    return new RSAPublicKey(
        BigInt(data.e),
        BigInt(data.n)
    );
}

// ============================================================
// AUTOMATED TESTS
// ============================================================

async function runTests() {

    assert.equal(
        ClassicalCipher.caesar("HELLO", 3),
        "KHOOR"
    );

    assert.equal(
        ClassicalCipher.caesar("KHOOR", 3, true),
        "HELLO"
    );

    assert.equal(
        ClassicalCipher.affine("AFFINE", 5, 8, true),
        "AFFINE"
    );

    assert.equal(
        ClassicalCipher.vigenere(
            ClassicalCipher.vigenere(
                "ATTACK AT DAWN",
                "LEMON"
            ),
            "LEMON",
            true
        ),
        "ATTACK AT DAWN"
    );

    assert.throws(
        () => ClassicalCipher.affine("HELLO", 2, 3),
        ValidationError
    );

    assert.equal(
        NumberTheory.modInverse(17, 3120),
        2753
    );

    const pair = EducationalRSA.generateKeyPair(
        61n,
        53n
    );

    const envelope = EducationalRSA.encrypt(
        "HELLO RSA",
        pair.publicKey
    );

    assert.equal(
        EducationalRSA.decrypt(envelope, pair.privateKey),
        "HELLO RSA"
    );

    assert.throws(
        () => EducationalRSA.generateKeyPair(15n, 53n),
        KeyError
    );

    console.log("All JavaScript tests passed.");
}

// ============================================================
// APPLICATION
// ============================================================

async function main() {

    console.log("CLASSICAL CRYPTOGRAPHY");

    const message = "HELLO WORLD";

    console.log(
        "Caesar:",
        ClassicalCipher.caesar(message, 3)
    );

    console.log(
        "Affine:",
        ClassicalCipher.affine(message, 5, 8)
    );

    console.log(
        "Vigenere:",
        ClassicalCipher.vigenere(message, "SECRET")
    );

    console.log("\nPUBLIC-KEY CRYPTOGRAPHY");

    const pair = EducationalRSA.generateKeyPair(
        61n,
        53n
    );

    const service = new CryptographyService(pair);

    service.on("operationStarted", event => {
        console.log("Started:", event.operation);
    });

    service.on("operationCompleted", event => {
        console.log("Completed:", event.operation);
    });

    service.on("operationFailed", event => {
        console.error("Failed:", event.error);
    });

    const encrypted = await service.encrypt("HELLO RSA");
    const decrypted = await service.decrypt(encrypted);

    console.log("Public key:", {
        e: pair.publicKey.e.toString(),
        n: pair.publicKey.n.toString()
    });

    console.log("Ciphertext:", encrypted.ciphertext);
    console.log("Recovered:", decrypted);

    await savePublicKey(
        pair.publicKey,
        "rsa_public_key.json"
    );

    const loadedKey = await loadPublicKey(
        "rsa_public_key.json"
    );

    assert.equal(
        loadedKey.n,
        pair.publicKey.n
    );

    await runTests();

    console.log("\nSECURITY NOTICE");
    console.log(
        "Classical ciphers and textbook RSA are not production-safe."
    );
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
