"use strict";

/**
 * Quantum-Safe Security Migration Assessment.
 * Compatible with modern Node.js.
 */

const QUANTUM_VULNERABLE = new Set([
    "RSA-2048",
    "RSA-3072",
    "ECDSA-P256",
    "ECC-P384",
    "ECDH-P256"
]);

const EXPOSURE_SCORES = Object.freeze({
    INTERNET: 30,
    INTERNAL: 20,
    ISOLATED: 10
});

const VALID_SENSITIVITY = new Set([
    "LOW",
    "MEDIUM",
    "HIGH",
    "CRITICAL"
]);

const ASSETS = [
    {
        id: "CRYPTO-001",
        name: "External TLS Gateway",
        algorithm: "RSA-2048",
        type: "KEY_EXCHANGE",
        sensitivity: "HIGH",
        lifetime: 15,
        exposure: "INTERNET",
        complexity: 3,
        replacementAvailable: true
    },
    {
        id: "CRYPTO-002",
        name: "Digital Signing Service",
        algorithm: "ECDSA-P256",
        type: "SIGNATURE",
        sensitivity: "CRITICAL",
        lifetime: 20,
        exposure: "INTERNET",
        complexity: 4,
        replacementAvailable: true
    },
    {
        id: "CRYPTO-003",
        name: "Database Encryption",
        algorithm: "AES-256",
        type: "ENCRYPTION",
        sensitivity: "HIGH",
        lifetime: 15,
        exposure: "INTERNAL",
        complexity: 2,
        replacementAvailable: true
    },
    {
        id: "CRYPTO-004",
        name: "Document Integrity",
        algorithm: "SHA-256",
        type: "HASH",
        sensitivity: "MEDIUM",
        lifetime: 5,
        exposure: "INTERNAL",
        complexity: 1,
        replacementAvailable: true
    },
    {
        id: "CRYPTO-005",
        name: "Legacy VPN",
        algorithm: "RSA-3072",
        type: "KEY_EXCHANGE",
        sensitivity: "HIGH",
        lifetime: 10,
        exposure: "INTERNET",
        complexity: 5,
        replacementAvailable: true
    },
    {
        id: "CRYPTO-006",
        name: "Offline Archive",
        algorithm: "ECC-P384",
        type: "KEY_EXCHANGE",
        sensitivity: "CRITICAL",
        lifetime: 25,
        exposure: "ISOLATED",
        complexity: 4,
        replacementAvailable: true
    }
];

function validateAsset(asset) {
    if (!asset.id || !asset.name || !asset.algorithm) {
        throw new Error("Asset identification fields are required.");
    }

    if (!Number.isInteger(asset.lifetime) || asset.lifetime < 0) {
        throw new Error("Lifetime must be a non-negative integer.");
    }

    if (
        !Number.isInteger(asset.complexity) ||
        asset.complexity < 1 ||
        asset.complexity > 5
    ) {
        throw new Error("Complexity must be between 1 and 5.");
    }

    if (!(asset.exposure in EXPOSURE_SCORES)) {
        throw new Error("Invalid exposure classification.");
    }

    if (!VALID_SENSITIVITY.has(asset.sensitivity)) {
        throw new Error("Invalid sensitivity classification.");
    }
}

function isQuantumVulnerable(asset) {
    return QUANTUM_VULNERABLE.has(asset.algorithm.toUpperCase());
}

function calculatePriority(asset) {
    if (!isQuantumVulnerable(asset)) {
        return 0;
    }

    const score =
        40 +
        Math.min(asset.lifetime, 20) * 2 +
        EXPOSURE_SCORES[asset.exposure] +
        (asset.replacementAvailable ? 10 : 0) -
        asset.complexity * 3;

    return Math.max(0, Math.min(100, score));
}

function requiresHndlProtection(asset) {
    return (
        ["HIGH", "CRITICAL"].includes(asset.sensitivity) &&
        asset.lifetime >= 5
    );
}

function recommendReplacement(asset) {
    const algorithm = asset.algorithm.toUpperCase();

    if (
        ["RSA-2048", "RSA-3072", "ECDSA-P256", "ECC-P384", "ECDH-P256"]
            .includes(algorithm)
    ) {
        return asset.type === "SIGNATURE"
            ? "ML-DSA (FIPS 204) or SLH-DSA (FIPS 205)"
            : "ML-KEM (FIPS 203), with hybrid transition where appropriate";
    }

    if (algorithm.startsWith("AES")) {
        return "Retain AES-256 and review key management";
    }

    if (algorithm.startsWith("SHA")) {
        return "Retain SHA-256 and assess hash security requirements";
    }

    return "Perform cryptographic assessment before replacement";
}

function assessAsset(asset) {
    validateAsset(asset);

    return {
        ...asset,
        quantumVulnerable: isQuantumVulnerable(asset),
        hndlRisk: requiresHndlProtection(asset),
        priority: calculatePriority(asset),
        recommendation: recommendReplacement(asset)
    };
}

function main() {
    const results = ASSETS
        .map(assessAsset)
        .sort((a, b) => b.priority - a.priority);

    console.log("QUANTUM-SAFE SECURITY MIGRATION ASSESSMENT");
    console.log("=".repeat(80));

    for (const result of results) {
        console.log(`\nAsset: ${result.name}`);
        console.log(`ID: ${result.id}`);
        console.log(`Algorithm: ${result.algorithm}`);
        console.log(`Quantum vulnerable: ${result.quantumVulnerable}`);
        console.log(`HNDL risk: ${result.hndlRisk}`);
        console.log(`Migration priority: ${result.priority}/100`);
        console.log(`Recommendation: ${result.recommendation}`);
    }

    const vulnerable = results.filter(
        asset => asset.quantumVulnerable
    ).length;

    const hndl = results.filter(
        asset => asset.hndlRisk
    ).length;

    console.log("\n" + "=".repeat(80));
    console.log("ASSESSMENT SUMMARY");
    console.log(`Total assets: ${results.length}`);
    console.log(`Quantum-vulnerable assets: ${vulnerable}`);
    console.log(`Assets with HNDL risk: ${hndl}`);

    console.log("\nMIGRATION STRATEGY");
    console.log("1. Discover cryptographic assets.");
    console.log("2. Classify algorithms and information sensitivity.");
    console.log("3. Prioritize vulnerable public-key systems.");
    console.log("4. Deploy approved post-quantum algorithms.");
    console.log("5. Test hybrid interoperability.");
    console.log("6. Monitor and periodically reassess.");
}

try {
    main();
} catch (error) {
    console.error(`Assessment failed: ${error.message}`);
    process.exitCode = 1;
}
