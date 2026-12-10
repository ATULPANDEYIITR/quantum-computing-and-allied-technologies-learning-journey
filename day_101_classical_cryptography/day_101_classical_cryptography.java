import java.math.BigInteger;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

/*
 * Classical Cryptography and Public-Key Encryption
 *
 * Enterprise-oriented educational cryptographic system.
 *
 * Implements:
 * - Caesar cipher
 * - Affine cipher
 * - Vigenere cipher
 * - RSA public/private key model
 * - RSA encryption and decryption
 * - Modular arithmetic
 * - Key validation
 * - Reviewable cryptographic operation records
 * - Policy-based algorithm restrictions
 * - State transitions
 * - Automated validation tests
 *
 * Java version: 17
 *
 * SECURITY:
 * Textbook RSA and classical ciphers are not production-safe.
 * Use RSA-OAEP or modern authenticated encryption in production.
 */

public class Main {

    // ========================================================
    // DOMAIN EXCEPTIONS
    // ========================================================

    static class CryptographyException extends RuntimeException {
        CryptographyException(String message) {
            super(message);
        }
    }

    static class ValidationException extends CryptographyException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class KeyException extends CryptographyException {
        KeyException(String message) {
            super(message);
        }
    }

    static class PolicyException extends CryptographyException {
        PolicyException(String message) {
            super(message);
        }
    }

    // ========================================================
    // DOMAIN ENUMERATIONS
    // ========================================================

    enum Algorithm {
        CAESAR,
        AFFINE,
        VIGENERE,
        RSA
    }

    enum OperationStatus {
        CREATED,
        VALIDATED,
        ENCRYPTED,
        DECRYPTED,
        FAILED
    }

    enum SecurityClassification {
        EDUCATIONAL,
        PRODUCTION
    }

    // ========================================================
    // VALIDATION
    // ========================================================

    static final class InputValidator {

        private InputValidator() {}

        static String validateText(String text) {
            if (text == null || text.isEmpty()) {
                throw new ValidationException(
                    "Text cannot be null or empty."
                );
            }

            if (!text.matches("[\\x00-\\x7F]+")) {
                throw new ValidationException(
                    "Only ASCII characters are supported."
                );
            }

            return text;
        }

        static String validateAlphabeticKey(String key) {
            if (key == null || !key.matches("[a-zA-Z]+")) {
                throw new ValidationException(
                    "Key must contain ASCII letters."
                );
            }

            return key;
        }
    }

    // ========================================================
    // NUMBER THEORY SERVICE
    // ========================================================

    static final class NumberTheoryService {

        private NumberTheoryService() {}

        static BigInteger gcd(
            BigInteger a,
            BigInteger b
        ) {
            return a.gcd(b);
        }

        static BigInteger modularInverse(
            BigInteger value,
            BigInteger modulus
        ) {
            if (modulus.compareTo(BigInteger.ONE) <= 0) {
                throw new ValidationException(
                    "Invalid modulus."
                );
            }

            try {
                return value.mod(modulus).modInverse(modulus);
            } catch (ArithmeticException exception) {
                throw new ValidationException(
                    "Modular inverse does not exist."
                );
            }
        }

        static BigInteger modularExponentiation(
            BigInteger base,
            BigInteger exponent,
            BigInteger modulus
        ) {
            if (
                exponent.signum() < 0 ||
                modulus.signum() <= 0
            ) {
                throw new ValidationException(
                    "Invalid modular exponentiation parameters."
                );
            }

            return base.mod(modulus).modPow(
                exponent,
                modulus
            );
        }
    }

    // ========================================================
    // CLASSICAL CIPHER SERVICE
    // ========================================================

    static final class ClassicalCipherService {

        private ClassicalCipherService() {}

        static String caesar(
            String text,
            int shift,
            boolean decrypt
        ) {
            InputValidator.validateText(text);

            if (decrypt) {
                shift = -shift;
            }

            shift = Math.floorMod(shift, 26);

            StringBuilder result = new StringBuilder();

            for (char character : text.toCharArray()) {

                if (character >= 'A' && character <= 'Z') {
                    result.append(
                        (char) (
                            'A' +
                            Math.floorMod(
                                character - 'A' + shift,
                                26
                            )
                        )
                    );
                } else if (
                    character >= 'a' && character <= 'z'
                ) {
                    result.append(
                        (char) (
                            'a' +
                            Math.floorMod(
                                character - 'a' + shift,
                                26
                            )
                        )
                    );
                } else {
                    result.append(character);
                }
            }

            return result.toString();
        }

        static String affine(
            String text,
            int a,
            int b,
            boolean decrypt
        ) {
            InputValidator.validateText(text);

            BigInteger multiplier = BigInteger.valueOf(a);
            BigInteger modulus = BigInteger.valueOf(26);

            if (
                !NumberTheoryService.gcd(
                    multiplier,
                    modulus
                ).equals(BigInteger.ONE)
            ) {
                throw new ValidationException(
                    "Affine multiplier must be coprime with 26."
                );
            }

            int inverse = decrypt
                ? NumberTheoryService.modularInverse(
                    multiplier,
                    modulus
                ).intValueExact()
                : 0;

            StringBuilder result = new StringBuilder();

            for (char character : text.toCharArray()) {

                if (!Character.isLetter(character) ||
                    character > 127) {
                    result.append(character);
                    continue;
                }

                int base = Character.isUpperCase(character)
                    ? 'A'
                    : 'a';

                int value = character - base;

                int transformed = decrypt
                    ? inverse * (value - b)
                    : a * value + b;

                result.append(
                    (char) (
                        base + Math.floorMod(transformed, 26)
                    )
                );
            }

            return result.toString();
        }

        static String vigenere(
            String text,
            String key,
            boolean decrypt
        ) {
            InputValidator.validateText(text);
            InputValidator.validateAlphabeticKey(key);

            StringBuilder result = new StringBuilder();

            String normalizedKey = key.toUpperCase();
            int position = 0;

            for (char character : text.toCharArray()) {

                if (!Character.isLetter(character) ||
                    character > 127) {
                    result.append(character);
                    continue;
                }

                int base = Character.isUpperCase(character)
                    ? 'A'
                    : 'a';

                int shift = (
                    normalizedKey.charAt(
                        position % normalizedKey.length()
                    ) - 'A'
                );

                if (decrypt) {
                    shift = -shift;
                }

                int value = Math.floorMod(
                    character - base + shift,
                    26
                );

                result.append((char) (base + value));

                position++;
            }

            return result.toString();
        }
    }

    // ========================================================
    // IMMUTABLE RSA KEY TYPES
    // ========================================================

    record RSAPublicKey(
        BigInteger exponent,
        BigInteger modulus
    ) {
        RSAPublicKey {
            Objects.requireNonNull(exponent);
            Objects.requireNonNull(modulus);

            if (
                exponent.compareTo(BigInteger.ONE) <= 0 ||
                modulus.compareTo(BigInteger.TWO) <= 0
            ) {
                throw new KeyException("Invalid RSA public key.");
            }
        }
    }

    record RSAPrivateKey(
        BigInteger exponent,
        BigInteger modulus
    ) {
        RSAPrivateKey {
            Objects.requireNonNull(exponent);
            Objects.requireNonNull(modulus);

            if (
                exponent.compareTo(BigInteger.ONE) <= 0 ||
                modulus.compareTo(BigInteger.TWO) <= 0
            ) {
                throw new KeyException("Invalid RSA private key.");
            }
        }
    }

    record RSAKeyPair(
        RSAPublicKey publicKey,
        RSAPrivateKey privateKey
    ) {}

    record RSAEnvelope(
        String algorithm,
        BigInteger modulus,
        List<BigInteger> ciphertext
    ) {
        RSAEnvelope {
            Objects.requireNonNull(algorithm);
            Objects.requireNonNull(modulus);

            ciphertext = List.copyOf(ciphertext);

            if (ciphertext.isEmpty()) {
                throw new ValidationException(
                    "Ciphertext cannot be empty."
                );
            }
        }
    }

    // ========================================================
    // RSA KEY GENERATION
    // ========================================================

    static final class RSAKeyService {

        private RSAKeyService() {}

        static RSAKeyPair generate(
            BigInteger p,
            BigInteger q,
            BigInteger e
        ) {
            Objects.requireNonNull(p);
            Objects.requireNonNull(q);
            Objects.requireNonNull(e);

            if (p.equals(q)) {
                throw new KeyException(
                    "RSA factors must be distinct."
                );
            }

            if (
                !p.isProbablePrime(100) ||
                !q.isProbablePrime(100)
            ) {
                throw new KeyException(
                    "RSA factors must be prime."
                );
            }

            BigInteger n = p.multiply(q);

            BigInteger phi = p.subtract(BigInteger.ONE)
                .multiply(q.subtract(BigInteger.ONE));

            if (
                e.compareTo(BigInteger.ONE) <= 0 ||
                e.compareTo(phi) >= 0
            ) {
                throw new KeyException(
                    "Invalid public exponent."
                );
            }

            if (
                !NumberTheoryService.gcd(e, phi)
                    .equals(BigInteger.ONE)
            ) {
                throw new KeyException(
                    "Public exponent must be coprime with phi."
                );
            }

            BigInteger d = NumberTheoryService.modularInverse(
                e,
                phi
            );

            return new RSAKeyPair(
                new RSAPublicKey(e, n),
                new RSAPrivateKey(d, n)
            );
        }
    }

    // ========================================================
    // RSA CRYPTOGRAPHIC SERVICE
    // ========================================================

    static final class RSAService {

        private RSAService() {}

        static RSAEnvelope encrypt(
            String plaintext,
            RSAPublicKey key
        ) {
            InputValidator.validateText(plaintext);

            if (
                key.modulus().compareTo(
                    BigInteger.valueOf(127)
                ) <= 0
            ) {
                throw new EncryptionError(
                    "RSA modulus is too small."
                );
            }

            List<BigInteger> ciphertext = new ArrayList<>();

            for (char character : plaintext.toCharArray()) {

                BigInteger value = BigInteger.valueOf(character);

                if (value.compareTo(key.modulus()) >= 0) {
                    throw new CryptographyException(
                        "Plaintext value exceeds RSA modulus."
                    );
                }

                ciphertext.add(
                    NumberTheoryService.modularExponentiation(
                        value,
                        key.exponent(),
                        key.modulus()
                    )
                );
            }

            return new RSAEnvelope(
                "RSA-EDUCATIONAL",
                key.modulus(),
                ciphertext
            );
        }

        static String decrypt(
            RSAEnvelope envelope,
            RSAPrivateKey key
        ) {
            if (
                !envelope.algorithm().equals(
                    "RSA-EDUCATIONAL"
                ) ||
                !envelope.modulus().equals(key.modulus())
            ) {
                throw new CryptographyException(
                    "RSA envelope and private key mismatch."
                );
            }

            StringBuilder result = new StringBuilder();

            for (BigInteger value : envelope.ciphertext()) {

                if (
                    value.signum() < 0 ||
                    value.compareTo(key.modulus()) >= 0
                ) {
                    throw new CryptographyException(
                        "Invalid ciphertext value."
                    );
                }

                BigInteger decrypted =
                    NumberTheoryService.modularExponentiation(
                        value,
                        key.exponent(),
                        key.modulus()
                    );

                if (
                    decrypted.signum() < 0 ||
                    decrypted.compareTo(
                        BigInteger.valueOf(127)
                    ) > 0
                ) {
                    throw new CryptographyException(
                        "Invalid decrypted ASCII value."
                    );
                }

                result.append((char) decrypted.intValueExact());
            }

            return result.toString();
        }
    }

    // ========================================================
    // ENTERPRISE CRYPTOGRAPHIC POLICY
    // ========================================================

    record CryptographicPolicy(
        SecurityClassification classification,
        List<Algorithm> permittedAlgorithms,
        boolean requirePublicKeyEncryption
    ) {
        CryptographicPolicy {
            Objects.requireNonNull(classification);
            permittedAlgorithms = List.copyOf(
                permittedAlgorithms
            );

            if (permittedAlgorithms.isEmpty()) {
                throw new PolicyException(
                    "At least one algorithm must be permitted."
                );
            }

            if (
                classification == SecurityClassification.PRODUCTION &&
                permittedAlgorithms.stream().anyMatch(
                    algorithm ->
                        algorithm == Algorithm.CAESAR ||
                        algorithm == Algorithm.AFFINE ||
                        algorithm == Algorithm.VIGENERE ||
                        algorithm == Algorithm.RSA
                )
            ) {
                throw new PolicyException(
                    "Educational algorithms cannot be approved "
                    + "for production encryption."
                );
            }
        }

        void validate(Algorithm algorithm) {
            if (!permittedAlgorithms.contains(algorithm)) {
                throw new PolicyException(
                    "Algorithm is not permitted by policy."
                );
            }
        }
    }

    // ========================================================
    // CRYPTOGRAPHIC OPERATION RECORD
    // ========================================================

    record Operation(
        String identifier,
        Algorithm algorithm,
        OperationStatus status,
        String description
    ) {}

    // ========================================================
    // OPERATION MANAGEMENT SERVICE
    // ========================================================

    static final class OperationService {

        private final Map<String, Operation> operations =
            new HashMap<>();

        void register(
            String identifier,
            Algorithm algorithm
        ) {
            if (
                identifier == null ||
                identifier.isBlank() ||
                operations.containsKey(identifier)
            ) {
                throw new ValidationException(
                    "Invalid or duplicate operation identifier."
                );
            }

            operations.put(
                identifier,
                new Operation(
                    identifier,
                    algorithm,
                    OperationStatus.CREATED,
                    "Operation created."
                )
            );
        }

        void transition(
            String identifier,
            OperationStatus next,
            String description
        ) {
            Operation current = operations.get(identifier);

            if (current == null) {
                throw new ValidationException(
                    "Operation not found."
                );
            }

            boolean valid = switch (current.status()) {
                case CREATED ->
                    next == OperationStatus.VALIDATED ||
                    next == OperationStatus.FAILED;

                case VALIDATED ->
                    next == OperationStatus.ENCRYPTED ||
                    next == OperationStatus.DECRYPTED ||
                    next == OperationStatus.FAILED;

                default -> false;
            };

            if (!valid) {
                throw new ValidationException(
                    "Invalid operation state transition."
                );
            }

            operations.put(
                identifier,
                new Operation(
                    identifier,
                    current.algorithm(),
                    next,
                    description
                )
            );
        }

        Operation find(String identifier) {
            return operations.get(identifier);
        }

        int count() {
            return operations.size();
        }
    }

    // ========================================================
    // AUTOMATED TESTS
    // ========================================================

    static void runTests() {

        if (
            !ClassicalCipherService.caesar(
                "HELLO",
                3,
                false
            ).equals("KHOOR")
        ) {
            throw new AssertionError("Caesar encryption failed.");
        }

        if (
            !ClassicalCipherService.caesar(
                "KHOOR",
                3,
                true
            ).equals("HELLO")
        ) {
            throw new AssertionError("Caesar decryption failed.");
        }

        String affine = ClassicalCipherService.affine(
            "AFFINE",
            5,
            8,
            false
        );

        if (
            !ClassicalCipherService.affine(
                affine,
                5,
                8,
                true
            ).equals("AFFINE")
        ) {
            throw new AssertionError("Affine test failed.");
        }

        String vigenere = ClassicalCipherService.vigenere(
            "ATTACK AT DAWN",
            "LEMON",
            false
        );

        if (
            !ClassicalCipherService.vigenere(
                vigenere,
                "LEMON",
                true
            ).equals("ATTACK AT DAWN")
        ) {
            throw new AssertionError("Vigenere test failed.");
        }

        RSAKeyPair pair = RSAKeyService.generate(
            BigInteger.valueOf(61),
            BigInteger.valueOf(53),
            BigInteger.valueOf(17)
        );

        RSAEnvelope envelope = RSAService.encrypt(
            "HELLO RSA",
            pair.publicKey()
        );

        String recovered = RSAService.decrypt(
            envelope,
            pair.privateKey()
        );

        if (!recovered.equals("HELLO RSA")) {
            throw new AssertionError("RSA test failed.");
        }

        if (
            !NumberTheoryService.modularInverse(
                BigInteger.valueOf(17),
                BigInteger.valueOf(3120)
            ).equals(BigInteger.valueOf(2753))
        ) {
            throw new AssertionError(
                "Modular inverse test failed."
            );
        }

        boolean invalidKeyRejected = false;

        try {
            RSAKeyService.generate(
                BigInteger.valueOf(15),
                BigInteger.valueOf(53),
                BigInteger.valueOf(17)
            );
        } catch (KeyException exception) {
            invalidKeyRejected = true;
        }

        if (!invalidKeyRejected) {
            throw new AssertionError(
                "Invalid RSA key was accepted."
            );
        }

        System.out.println("All Java 17 tests passed.");
    }

    // ========================================================
    // APPLICATION ENTRY POINT
    // ========================================================

    public static void main(String[] args) {

        try {

            System.out.println("CLASSICAL CRYPTOGRAPHY");

            String message = "HELLO WORLD";

            System.out.println(
                "Caesar: " +
                ClassicalCipherService.caesar(
                    message,
                    3,
                    false
                )
            );

            System.out.println(
                "Affine: " +
                ClassicalCipherService.affine(
                    message,
                    5,
                    8,
                    false
                )
            );

            System.out.println(
                "Vigenere: " +
                ClassicalCipherService.vigenere(
                    message,
                    "SECRET",
                    false
                )
            );

            System.out.println("\nPUBLIC-KEY CRYPTOGRAPHY");

            RSAKeyPair keys = RSAKeyService.generate(
                BigInteger.valueOf(61),
                BigInteger.valueOf(53),
                BigInteger.valueOf(17)
            );

            String plaintext = "HELLO RSA";

            RSAEnvelope envelope = RSAService.encrypt(
                plaintext,
                keys.publicKey()
            );

            String recovered = RSAService.decrypt(
                envelope,
                keys.privateKey()
            );

            System.out.println(
                "Public exponent: " +
                keys.publicKey().exponent()
            );

            System.out.println(
                "Modulus: " +
                keys.publicKey().modulus()
            );

            System.out.println(
                "Ciphertext: " +
                envelope.ciphertext()
            );

            System.out.println("Recovered: " + recovered);

            CryptographicPolicy educationalPolicy =
                new CryptographicPolicy(
                    SecurityClassification.EDUCATIONAL,
                    List.of(
                        Algorithm.CAESAR,
                        Algorithm.AFFINE,
                        Algorithm.VIGENERE,
                        Algorithm.RSA
                    ),
                    true
                );

            educationalPolicy.validate(Algorithm.RSA);

            OperationService operationService =
                new OperationService();

            operationService.register(
                "CRYPTO-001",
                Algorithm.RSA
            );

            operationService.transition(
                "CRYPTO-001",
                OperationStatus.VALIDATED,
                "Key and message validated."
            );

            operationService.transition(
                "CRYPTO-001",
                OperationStatus.ENCRYPTED,
                "RSA encryption completed."
            );

            System.out.println(
                "Operation status: " +
                operationService.find("CRYPTO-001").status()
            );

            runTests();

            System.out.println("\nSECURITY NOTICE");

            System.out.println(
                "Educational ciphers and textbook RSA must not "
                + "be used for production confidentiality."
            );

        } catch (CryptographyException exception) {

            System.err.println(
                "Cryptographic failure: " +
                exception.getMessage()
            );

            System.exit(1);
        }
    }
}
