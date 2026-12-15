// 4. JAVA 17
// File: PqcFundamentals.java

import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;

public final class PqcFundamentals {

    private PqcFundamentals() {
        // Prevent utility class instantiation.
    }

    record Algorithm(
        String name,
        String family,
        String purpose,
        String standard,
        String quantumImpact,
        String notes
    ) {}

    private static final Map<String, Algorithm> ALGORITHMS;

    static {
        Map<String, Algorithm> algorithms = new LinkedHashMap<>();

        add(algorithms, new Algorithm(
            "ML-KEM",
            "Lattice-based",
            "Key encapsulation mechanism",
            "NIST FIPS 203",
            "Designed to resist known quantum attacks",
            "Post-quantum key establishment; formerly CRYSTALS-Kyber."
        ));

        add(algorithms, new Algorithm(
            "ML-DSA",
            "Lattice-based",
            "Digital signatures",
            "NIST FIPS 204",
            "Designed to resist known quantum attacks",
            "Post-quantum signatures; formerly CRYSTALS-Dilithium."
        ));

        add(algorithms, new Algorithm(
            "SLH-DSA",
            "Hash-based",
            "Digital signatures",
            "NIST FIPS 205",
            "Designed to resist known quantum attacks",
            "Stateless hash-based signatures; formerly SPHINCS+."
        ));

        add(algorithms, new Algorithm(
            "RSA",
            "Integer factorization",
            "Encryption and digital signatures",
            "Classical cryptography",
            "Vulnerable to sufficiently capable quantum computers",
            "Shor's algorithm threatens RSA factoring security."
        ));

        add(algorithms, new Algorithm(
            "ECDH",
            "Elliptic-curve cryptography",
            "Key agreement",
            "Classical cryptography",
            "Vulnerable to sufficiently capable quantum computers",
            "Shor's algorithm threatens elliptic-curve discrete logarithms."
        ));

        add(algorithms, new Algorithm(
            "ECDSA",
            "Elliptic-curve cryptography",
            "Digital signatures",
            "Classical cryptography",
            "Vulnerable to sufficiently capable quantum computers",
            "Requires migration to quantum-resistant signature schemes."
        ));

        add(algorithms, new Algorithm(
            "AES-256",
            "Symmetric cryptography",
            "Data encryption",
            "NIST FIPS 197",
            "Reduced effective security against idealized Grover search",
            "AES-256 provides a larger security margin against quantum search."
        ));

        add(algorithms, new Algorithm(
            "SHA-256",
            "Cryptographic hash",
            "Hashing and integrity verification",
            "NIST FIPS 180-4",
            "Reduced collision and preimage security margins",
            "Grover and quantum collision algorithms affect security analysis."
        ));

        ALGORITHMS = Collections.unmodifiableMap(algorithms);
    }

    private static void add(
        Map<String, Algorithm> algorithms,
        Algorithm algorithm
    ) {
        algorithms.put(algorithm.name(), algorithm);
    }

    private static String validateName(String name) {
        if (name == null || name.isBlank()) {
            throw new IllegalArgumentException(
                "Algorithm name cannot be empty."
            );
        }

        String normalized = name.trim().toUpperCase();

        if (normalized.length() > 40) {
            throw new IllegalArgumentException(
                "Algorithm name is too long."
            );
        }

        if (!normalized.matches("[A-Z0-9-]+")) {
            throw new IllegalArgumentException(
                "Algorithm name contains invalid characters."
            );
        }

        return normalized;
    }

    private static Algorithm getAlgorithm(String name) {
        String normalized = validateName(name);

        Algorithm algorithm = ALGORITHMS.get(normalized);

        if (algorithm == null) {
            throw new IllegalArgumentException(
                "Unknown algorithm: " + normalized +
                ". Use --list to see supported algorithms."
            );
        }

        return algorithm;
    }

    private static void displayAlgorithm(Algorithm algorithm) {
        System.out.println("\n" + "=".repeat(65));

        System.out.println("Algorithm       : " + algorithm.name());
        System.out.println("Family          : " + algorithm.family());
        System.out.println("Purpose         : " + algorithm.purpose());
        System.out.println("Standard        : " + algorithm.standard());
        System.out.println("Quantum impact  : " + algorithm.quantumImpact());
        System.out.println("Security notes  : " + algorithm.notes());

        System.out.println("=".repeat(65));
    }

    private static void displayAll() {
        System.out.println("\nPOST-QUANTUM CRYPTOGRAPHY FUNDAMENTALS");
        System.out.println("-".repeat(75));

        for (Algorithm algorithm : ALGORITHMS.values()) {
            System.out.printf(
                "%-13s %-29s %s%n",
                algorithm.name(),
                algorithm.family(),
                algorithm.purpose()
            );
        }

        System.out.println("-".repeat(75));
        System.out.println(
            "Total algorithms: " + ALGORITHMS.size()
        );
    }

    public static void main(String[] args) {
        try {
            if (args.length > 1) {
                throw new IllegalArgumentException(
                    "Provide one algorithm name or --list."
                );
            }

            if (args.length == 0) {
                System.out.println("Usage:");
                System.out.println(
                    "  java PqcFundamentals --list"
                );
                System.out.println(
                    "  java PqcFundamentals ML-KEM"
                );
                return;
            }

            if (args[0].equals("--list")) {
                displayAll();
                return;
            }

            displayAlgorithm(getAlgorithm(args[0]));

        } catch (IllegalArgumentException error) {
            System.err.println("Error: " + error.getMessage());
            System.exit(1);
        }
    }
}
