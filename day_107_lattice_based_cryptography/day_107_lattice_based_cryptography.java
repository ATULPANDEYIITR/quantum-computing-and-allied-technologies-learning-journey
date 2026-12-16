/*
 * Lattice-Based Cryptography
 * Educational Regev-style Learning With Errors implementation.
 *
 * WARNING: This is a demonstration, not production cryptography.
 * Use standardized ML-KEM (FIPS 203) for production applications.
 */

import java.security.SecureRandom;
import java.util.Arrays;

public class LatticeCryptography {

    private static final int Q = 257;
    private static final int N = 8;
    private static final int M = 16;

    private static final SecureRandom RANDOM = new SecureRandom();

    private record PublicKey(int[][] a, int[] b) {}

    private record KeyPair(PublicKey publicKey, int[] privateKey) {}

    private record Ciphertext(int[] u, int v) {}

    private static int mod(int value) {
        return Math.floorMod(value, Q);
    }

    private static int randomInt(int bound) {
        if (bound <= 0) {
            throw new IllegalArgumentException("Invalid random bound.");
        }

        return RANDOM.nextInt(bound);
    }

    private static void validateVector(
        int[] vector,
        int expectedLength,
        String name
    ) {
        if (vector == null || vector.length != expectedLength) {
            throw new IllegalArgumentException(
                name + " must contain " + expectedLength + " elements."
            );
        }

        for (int value : vector) {
            if (value < 0 || value >= Q) {
                throw new IllegalArgumentException(
                    "Invalid value in " + name
                );
            }
        }
    }

    private static KeyPair keyGeneration() {
        int[][] a = new int[M][N];
        int[] b = new int[M];

        int[] secret = new int[N];
        int[] error = new int[M];

        for (int i = 0; i < M; i++) {
            for (int j = 0; j < N; j++) {
                a[i][j] = randomInt(Q);
            }

            error[i] = randomInt(3) - 1;
        }

        for (int j = 0; j < N; j++) {
            secret[j] = randomInt(2);
        }

        for (int i = 0; i < M; i++) {
            int sum = error[i];

            for (int j = 0; j < N; j++) {
                sum += a[i][j] * secret[j];
            }

            b[i] = mod(sum);
        }

        return new KeyPair(
            new PublicKey(a, b),
            secret
        );
    }

    private static Ciphertext encrypt(
        PublicKey publicKey,
        int message
    ) {
        if (message != 0 && message != 1) {
            throw new IllegalArgumentException(
                "Message must be binary."
            );
        }

        if (publicKey == null ||
            publicKey.a() == null ||
            publicKey.b() == null ||
            publicKey.a().length != M ||
            publicKey.b().length != M) {
            throw new IllegalArgumentException("Invalid public key.");
        }

        int[][] a = publicKey.a();
        int[] b = publicKey.b();

        for (int i = 0; i < M; i++) {
            if (a[i] == null || a[i].length != N) {
                throw new IllegalArgumentException(
                    "Invalid public matrix dimensions."
                );
            }

            validateVector(a[i], N, "Matrix row");
        }

        validateVector(b, M, "Public vector");

        int[] r = new int[M];

        for (int i = 0; i < M; i++) {
            r[i] = randomInt(2);
        }

        int[] u = new int[N];

        for (int j = 0; j < N; j++) {
            int sum = 0;

            for (int i = 0; i < M; i++) {
                sum += r[i] * a[i][j];
            }

            u[j] = mod(sum);
        }

        int v = 0;

        for (int i = 0; i < M; i++) {
            v += r[i] * b[i];
        }

        v = mod(v + message * (Q / 2));

        return new Ciphertext(u, v);
    }

    private static int decrypt(
        int[] privateKey,
        Ciphertext ciphertext
    ) {
        validateVector(privateKey, N, "Private key");

        if (ciphertext == null) {
            throw new IllegalArgumentException("Invalid ciphertext.");
        }

        int[] u = ciphertext.u();
        int v = ciphertext.v();

        validateVector(u, N, "Ciphertext vector");

        if (v < 0 || v >= Q) {
            throw new IllegalArgumentException(
                "Invalid ciphertext scalar."
            );
        }

        int product = 0;

        for (int i = 0; i < N; i++) {
            product += privateKey[i] * u[i];
        }

        int phase = mod(v - product);

        int distanceZero = Math.min(phase, Q - phase);

        int half = Q / 2;

        int distanceOne = Math.min(
            Math.abs(phase - half),
            Math.abs(Q - phase + half)
        );

        return distanceZero < distanceOne ? 0 : 1;
    }

    public static void main(String[] args) {
        try {
            System.out.println(
                "Lattice-Based Cryptography: LWE Demonstration"
            );

            System.out.println("-".repeat(50));

            KeyPair keys = keyGeneration();

            int message = 1;

            Ciphertext ciphertext = encrypt(
                keys.publicKey(),
                message
            );

            int recovered = decrypt(
                keys.privateKey(),
                ciphertext
            );

            System.out.println("Original message: " + message);

            System.out.println(
                "Encrypted vector: " +
                Arrays.toString(ciphertext.u())
            );

            System.out.println(
                "Encrypted scalar: " + ciphertext.v()
            );

            System.out.println(
                "Decrypted message: " + recovered
            );

            System.out.println(
                "Verification: " +
                (message == recovered ? "SUCCESS" : "FAILURE")
            );

            if (message != recovered) {
                System.exit(1);
            }

        } catch (IllegalArgumentException exception) {
            System.err.println("Error: " + exception.getMessage());
            System.exit(1);
        }
    }
}
