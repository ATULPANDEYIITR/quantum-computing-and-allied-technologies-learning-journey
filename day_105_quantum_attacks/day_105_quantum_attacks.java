/*
 * Quantum Attacks: Shor's Algorithm and Cryptographic Threat Assessment
 *
 * Java 17 implementation.
 *
 * Educational classical simulation of Shor's order-finding
 * and factor-extraction workflow.
 *
 * BigInteger provides exact arithmetic without integer overflow.
 */

import java.math.BigInteger;
import java.util.Objects;

public final class QuantumThreatAssessment {

    private static final BigInteger TWO = BigInteger.TWO;
    private static final BigInteger MAX_MODULUS =
            BigInteger.valueOf(1_000_000_000L);

    private static final int MAX_PERIOD_ITERATIONS = 1_000_000;
    private static final int MAX_BASE_ATTEMPTS = 64;

    private record Factorization(
            BigInteger p,
            BigInteger q,
            BigInteger period
    ) {}

    private record ThreatReport(
            BigInteger modulus,
            BigInteger publicExponent,
            Factorization factorization,
            BigInteger phi,
            BigInteger privateExponent,
            String status
    ) {}

    private QuantumThreatAssessment() {}

    private static BigInteger gcd(BigInteger a, BigInteger b) {
        return a.gcd(b);
    }

    private static BigInteger modularPower(
            BigInteger base,
            BigInteger exponent,
            BigInteger modulus
    ) {
        if (
                modulus.signum() <= 0 ||
                exponent.signum() < 0
        ) {
            throw new IllegalArgumentException(
                    "Invalid modular exponentiation parameters."
            );
        }

        return base.modPow(exponent, modulus);
    }

    private static BigInteger findOrder(
            BigInteger base,
            BigInteger modulus
    ) {
        BigInteger value = BigInteger.ONE;

        for (int exponent = 1;
             exponent <= MAX_PERIOD_ITERATIONS;
             exponent++) {

            value = value.multiply(base).mod(modulus);

            if (value.equals(BigInteger.ONE)) {
                return BigInteger.valueOf(exponent);
            }
        }

        return null;
    }

    private static Factorization extractFactors(
            BigInteger base,
            BigInteger period,
            BigInteger modulus
    ) {
        if (
                period == null ||
                period.signum() <= 0 ||
                period.testBit(0)
        ) {
            return null;
        }

        BigInteger halfPower = modularPower(
                base,
                period.divide(TWO),
                modulus
        );

        if (halfPower.equals(modulus.subtract(BigInteger.ONE))) {
            return null;
        }

        BigInteger factorA = gcd(
                halfPower.subtract(BigInteger.ONE).abs(),
                modulus
        );

        BigInteger factorB = gcd(
                halfPower.add(BigInteger.ONE),
                modulus
        );

        for (BigInteger factor : new BigInteger[]{factorA, factorB}) {
            if (
                    factor.compareTo(BigInteger.ONE) > 0 &&
                    factor.compareTo(modulus) < 0 &&
                    modulus.mod(factor).equals(BigInteger.ZERO)
            ) {
                return new Factorization(
                        factor,
                        modulus.divide(factor),
                        period
                );
            }
        }

        return null;
    }

    private static Factorization factorModulus(BigInteger modulus) {
        if (modulus.compareTo(BigInteger.valueOf(4)) < 0) {
            throw new IllegalArgumentException(
                    "Modulus must be at least 4."
            );
        }

        if (!modulus.testBit(0)) {
            return new Factorization(
                    TWO,
                    modulus.divide(TWO),
                    null
            );
        }

        for (int candidate = 2;
             candidate <= MAX_BASE_ATTEMPTS + 1;
             candidate++) {

            BigInteger base = BigInteger.valueOf(candidate);

            if (base.compareTo(modulus) >= 0) {
                break;
            }

            BigInteger common = gcd(base, modulus);

            if (
                    common.compareTo(BigInteger.ONE) > 0 &&
                    common.compareTo(modulus) < 0
            ) {
                return new Factorization(
                        common,
                        modulus.divide(common),
                        null
                );
            }

            if (!common.equals(BigInteger.ONE)) {
                continue;
            }

            BigInteger period = findOrder(base, modulus);

            if (period == null) {
                continue;
            }

            Factorization result = extractFactors(
                    base,
                    period,
                    modulus
            );

            if (result != null) {
                BigInteger p = result.p();
                BigInteger q = result.q();

                return new Factorization(
                        p.min(q),
                        p.max(q),
                        period
                );
            }
        }

        return new Factorization(null, null, null);
    }

    private static ThreatReport assessThreat(
            BigInteger modulus,
            BigInteger publicExponent
    ) {
        Objects.requireNonNull(modulus);
        Objects.requireNonNull(publicExponent);

        if (
                modulus.compareTo(BigInteger.valueOf(4)) < 0 ||
                modulus.compareTo(MAX_MODULUS) > 0
        ) {
            throw new IllegalArgumentException(
                    "Modulus must be between 4 and 1,000,000,000."
            );
        }

        if (
                publicExponent.compareTo(BigInteger.ONE) <= 0 ||
                publicExponent.compareTo(modulus) >= 0 ||
                !publicExponent.testBit(0)
        ) {
            throw new IllegalArgumentException(
                    "Public exponent must be odd and satisfy 1 < e < N."
            );
        }

        Factorization factors = factorModulus(modulus);

        if (factors.p() == null || factors.q() == null) {
            return new ThreatReport(
                    modulus,
                    publicExponent,
                    factors,
                    null,
                    null,
                    "NOT_FACTORED"
            );
        }

        BigInteger p = factors.p();
        BigInteger q = factors.q();

        if (
                p.equals(q) ||
                !p.multiply(q).equals(modulus)
        ) {
            throw new ArithmeticException(
                    "Factorization validation failed."
            );
        }

        BigInteger phi = p.subtract(BigInteger.ONE)
                .multiply(q.subtract(BigInteger.ONE));

        BigInteger privateExponent = null;

        if (publicExponent.gcd(phi).equals(BigInteger.ONE)) {
            privateExponent = publicExponent.modInverse(phi);
        }

        String status = privateExponent == null
                ? "INVALID_RSA_PARAMETERS"
                : "RSA_KEY_COMPROMISED";

        return new ThreatReport(
                modulus,
                publicExponent,
                factors,
                phi,
                privateExponent,
                status
        );
    }

    private static void printReport(ThreatReport report) {
        System.out.println("\n" + "=".repeat(60));
        System.out.println("QUANTUM CRYPTOGRAPHIC THREAT ASSESSMENT");
        System.out.println("=".repeat(60));

        System.out.println("RSA modulus (N):       " + report.modulus());
        System.out.println("Public exponent (e):   " + report.publicExponent());
        System.out.println("Assessment status:     " + report.status());

        Factorization factors = report.factorization();

        if (factors.p() != null) {
            System.out.println("Factor p:              " + factors.p());
            System.out.println("Factor q:              " + factors.q());
            System.out.println("Euler totient:         " + report.phi());
        }

        if (factors.period() != null) {
            System.out.println("Multiplicative order:  " + factors.period());
        }

        if (report.privateExponent() != null) {
            System.out.println(
                    "Private exponent (d):  " + report.privateExponent()
            );
        }

        System.out.println("\nSECURITY RECOMMENDATIONS");
        System.out.println("1. Inventory RSA and public-key cryptographic systems.");
        System.out.println("2. Assess harvest-now, decrypt-later exposure.");
        System.out.println("3. Plan migration to standardized post-quantum cryptography.");
        System.out.println("4. Evaluate ML-KEM and ML-DSA.");
        System.out.println("5. Implement cryptographic agility.");
        System.out.println("6. This classical simulation is not a quantum security test.");

        System.out.println("=".repeat(60));
    }

    public static void main(String[] args) {
        BigInteger modulus = BigInteger.valueOf(15);
        BigInteger publicExponent = BigInteger.valueOf(3);

        try {
            for (int i = 0; i < args.length; i++) {
                if (i + 1 >= args.length) {
                    throw new IllegalArgumentException(
                            "Missing argument value."
                    );
                }

                String option = args[i];
                String value = args[++i];

                BigInteger parsed;

                try {
                    if (!value.matches("[0-9]+")) {
                        throw new NumberFormatException();
                    }

                    parsed = new BigInteger(value);

                } catch (NumberFormatException exception) {
                    throw new IllegalArgumentException(
                            "Invalid non-negative integer: " + value
                    );
                }

                if (option.equals("--modulus")) {
                    modulus = parsed;
                } else if (option.equals("--exponent")) {
                    publicExponent = parsed;
                } else {
                    throw new IllegalArgumentException(
                            "Unknown argument: " + option
                    );
                }
            }

            ThreatReport report = assessThreat(
                    modulus,
                    publicExponent
            );

            printReport(report);

        } catch (Exception exception) {
            System.err.println("Error: " + exception.getMessage());
            System.exit(1);
        }
    }
}
