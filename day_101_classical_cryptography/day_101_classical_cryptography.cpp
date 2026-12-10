#include <algorithm>
#include <cstdint>
#include <exception>
#include <iostream>
#include <map>
#include <numeric>
#include <optional>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

/*
 * Classical Cryptography and Public-Key Encryption
 *
 * C++17 repository-style cryptographic governance is not used here.
 * This program implements a cryptographic processing engine with:
 *
 * - Caesar cipher
 * - Affine cipher
 * - Vigenere cipher
 * - RSA key validation
 * - RSA encryption and decryption
 * - Extended Euclidean algorithm
 * - Modular exponentiation
 * - Encryption envelopes
 * - Cryptographic operation state management
 * - Validation and automated tests
 *
 * RSA parameters are deliberately small and educational.
 * This program does not provide production cryptographic security.
 */

using namespace std;

using u64 = uint64_t;
using i64 = int64_t;

// ============================================================
// EXCEPTIONS
// ============================================================

class CryptoException : public runtime_error {
public:
    explicit CryptoException(const string& message)
        : runtime_error(message) {}
};

class ValidationException : public CryptoException {
public:
    explicit ValidationException(const string& message)
        : CryptoException(message) {}
};

class KeyException : public CryptoException {
public:
    explicit KeyException(const string& message)
        : CryptoException(message) {}
};

// ============================================================
// ENUMERATIONS
// ============================================================

enum class CipherAlgorithm {
    Caesar,
    Affine,
    Vigenere,
    RSA
};

enum class OperationState {
    Created,
    Validated,
    Encrypted,
    Decrypted,
    Failed
};

// ============================================================
// INPUT VALIDATION
// ============================================================

void validateText(const string& text) {
    if (text.empty()) {
        throw ValidationException("Text cannot be empty.");
    }

    for (unsigned char character : text) {
        if (character > 127) {
            throw ValidationException(
                "Only ASCII characters are supported."
            );
        }
    }
}

void validateAlphabeticKey(const string& key) {
    if (key.empty()) {
        throw ValidationException("Key cannot be empty.");
    }

    for (unsigned char character : key) {
        if (!(
            (character >= 'A' && character <= 'Z') ||
            (character >= 'a' && character <= 'z')
        )) {
            throw ValidationException(
                "Key must contain alphabetic characters."
            );
        }
    }
}

// ============================================================
// NUMBER THEORY
// ============================================================

struct ExtendedGCDResult {
    i64 gcd;
    i64 x;
    i64 y;
};

i64 gcdValue(i64 a, i64 b) {
    while (b != 0) {
        i64 remainder = a % b;
        a = b;
        b = remainder;
    }

    return a < 0 ? -a : a;
}

ExtendedGCDResult extendedGCD(i64 a, i64 b) {
    if (b == 0) {
        return {a, 1, 0};
    }

    auto result = extendedGCD(b, a % b);

    return {
        result.gcd,
        result.y,
        result.x - (a / b) * result.y
    };
}

i64 modularInverse(i64 a, i64 modulus) {
    if (modulus <= 1) {
        throw ValidationException("Invalid modulus.");
    }

    auto result = extendedGCD(
        ((a % modulus) + modulus) % modulus,
        modulus
    );

    if (result.gcd != 1) {
        throw ValidationException(
            "Modular inverse does not exist."
        );
    }

    return ((result.x % modulus) + modulus) % modulus;
}

// __int128 prevents intermediate multiplication overflow
// for the supported unsigned 64-bit modular arithmetic.
u64 modularExponentiation(
    u64 base,
    u64 exponent,
    u64 modulus
) {
    if (modulus == 0) {
        throw ValidationException("Modulus cannot be zero.");
    }

    u64 result = 1;
    base %= modulus;

    while (exponent > 0) {
        if (exponent & 1ULL) {
            result = static_cast<u64>(
                (static_cast<unsigned __int128>(result) * base)
                % modulus
            );
        }

        base = static_cast<u64>(
            (static_cast<unsigned __int128>(base) * base)
            % modulus
        );

        exponent >>= 1;
    }

    return result;
}

// ============================================================
// CLASSICAL CRYPTOGRAPHY
// ============================================================

class ClassicalCipher {

    static char transformCharacter(
        char character,
        int shift
    ) {
        if (character >= 'A' && character <= 'Z') {
            return static_cast<char>(
                'A' + ((character - 'A' + shift + 260) % 26)
            );
        }

        if (character >= 'a' && character <= 'z') {
            return static_cast<char>(
                'a' + ((character - 'a' + shift + 260) % 26)
            );
        }

        return character;
    }

public:

    static string caesar(
        const string& text,
        int shift,
        bool decrypt = false
    ) {
        validateText(text);

        shift %= 26;

        if (decrypt) {
            shift = -shift;
        }

        string result = text;

        for (char& character : result) {
            character = transformCharacter(character, shift);
        }

        return result;
    }

    static string affine(
        const string& text,
        int a,
        int b,
        bool decrypt = false
    ) {
        validateText(text);

        if (gcdValue(a, 26) != 1) {
            throw ValidationException(
                "Affine multiplier must be coprime with 26."
            );
        }

        int inverse = decrypt
            ? static_cast<int>(modularInverse(a, 26))
            : 0;

        string result = text;

        for (char& character : result) {
            if (
                (character >= 'A' && character <= 'Z') ||
                (character >= 'a' && character <= 'z')
            ) {
                int base = character >= 'A' &&
                           character <= 'Z' ? 'A' : 'a';

                int value = character - base;

                int transformed = decrypt
                    ? inverse * (value - b)
                    : a * value + b;

                transformed = (
                    (transformed % 26) + 26
                ) % 26;

                character = static_cast<char>(
                    base + transformed
                );
            }
        }

        return result;
    }

    static string vigenere(
        const string& text,
        const string& key,
        bool decrypt = false
    ) {
        validateText(text);
        validateAlphabeticKey(key);

        string result;
        result.reserve(text.size());

        size_t keyPosition = 0;

        for (char character : text) {
            bool upper = character >= 'A' && character <= 'Z';
            bool lower = character >= 'a' && character <= 'z';

            if (!upper && !lower) {
                result.push_back(character);
                continue;
            }

            char keyCharacter = key[
                keyPosition % key.size()
            ];

            int shift = (
                keyCharacter >= 'a' && keyCharacter <= 'z'
            )
                ? keyCharacter - 'a'
                : keyCharacter - 'A';

            if (decrypt) {
                shift = -shift;
            }

            int base = upper ? 'A' : 'a';

            int value = (
                character - base + shift + 26
            ) % 26;

            result.push_back(
                static_cast<char>(base + value)
            );

            ++keyPosition;
        }

        return result;
    }
};

// ============================================================
// RSA DOMAIN TYPES
// ============================================================

struct PublicKey {
    u64 e;
    u64 n;
};

struct PrivateKey {
    u64 d;
    u64 n;
};

struct RSAKeyPair {
    PublicKey publicKey;
    PrivateKey privateKey;
};

struct RSAEnvelope {
    string algorithm;
    vector<u64> ciphertext;
    u64 modulus;
};

// ============================================================
// EDUCATIONAL RSA ENGINE
// ============================================================

class RSAEngine {

    static bool isPrime(u64 number) {
        if (number < 2) {
            return false;
        }

        if (number == 2 || number == 3) {
            return true;
        }

        if (number % 2 == 0) {
            return false;
        }

        for (
            u64 divisor = 3;
            divisor <= number / divisor;
            divisor += 2
        ) {
            if (number % divisor == 0) {
                return false;
            }
        }

        return true;
    }

public:

    static RSAKeyPair generateKeys(
        u64 p,
        u64 q,
        u64 e = 17
    ) {
        if (p == q || !isPrime(p) || !isPrime(q)) {
            throw KeyException(
                "RSA factors must be distinct primes."
            );
        }

        if (
            p > numeric_limits<u64>::max() / q
        ) {
            throw KeyException("RSA modulus overflow.");
        }

        u64 n = p * q;

        u64 phi = (p - 1) * (q - 1);

        if (e <= 1 || e >= phi) {
            throw KeyException(
                "Public exponent is outside valid range."
            );
        }

        if (gcdValue(
            static_cast<i64>(e),
            static_cast<i64>(phi)
        ) != 1) {
            throw KeyException(
                "Public exponent must be coprime with phi."
            );
        }

        i64 d = modularInverse(
            static_cast<i64>(e),
            static_cast<i64>(phi)
        );

        return {
            {e, n},
            {static_cast<u64>(d), n}
        };
    }

    static RSAEnvelope encrypt(
        const string& message,
        const PublicKey& key
    ) {
        validateText(message);

        if (key.n <= 127 || key.e <= 1) {
            throw CryptoException("Invalid RSA public key.");
        }

        RSAEnvelope envelope;
        envelope.algorithm = "RSA-EDUCATIONAL";
        envelope.modulus = key.n;

        envelope.ciphertext.reserve(message.size());

        for (unsigned char character : message) {
            if (character >= key.n) {
                throw CryptoException(
                    "Plaintext exceeds RSA modulus."
                );
            }

            envelope.ciphertext.push_back(
                modularExponentiation(
                    character,
                    key.e,
                    key.n
                )
            );
        }

        return envelope;
    }

    static string decrypt(
        const RSAEnvelope& envelope,
        const PrivateKey& key
    ) {
        if (
            envelope.algorithm != "RSA-EDUCATIONAL" ||
            envelope.modulus != key.n ||
            key.n <= 127
        ) {
            throw CryptoException("Invalid RSA envelope.");
        }

        if (envelope.ciphertext.empty()) {
            throw CryptoException("Empty ciphertext.");
        }

        string result;
        result.reserve(envelope.ciphertext.size());

        for (u64 value : envelope.ciphertext) {
            if (value >= key.n) {
                throw CryptoException(
                    "Ciphertext value outside valid range."
                );
            }

            u64 decrypted = modularExponentiation(
                value,
                key.d,
                key.n
            );

            if (decrypted > 127) {
                throw CryptoException(
                    "Invalid decrypted ASCII character."
                );
            }

            result.push_back(static_cast<char>(decrypted));
        }

        return result;
    }
};

// ============================================================
// CRYPTOGRAPHIC OPERATION MANAGEMENT
// ============================================================

struct OperationRecord {
    string identifier;
    CipherAlgorithm algorithm;
    OperationState state;
    string message;
};

class CryptographyManager {

private:
    unordered_map<string, OperationRecord> operations;

public:

    void registerOperation(
        const string& id,
        CipherAlgorithm algorithm
    ) {
        if (id.empty() || operations.count(id)) {
            throw ValidationException(
                "Operation identifier is empty or duplicated."
            );
        }

        operations.emplace(
            id,
            OperationRecord{
                id,
                algorithm,
                OperationState::Created,
                "Operation created."
            }
        );
    }

    void transition(
        const string& id,
        OperationState nextState,
        const string& message
    ) {
        auto iterator = operations.find(id);

        if (iterator == operations.end()) {
            throw ValidationException(
                "Unknown operation identifier."
            );
        }

        OperationState current = iterator->second.state;

        bool valid =
            (current == OperationState::Created &&
             (nextState == OperationState::Validated ||
              nextState == OperationState::Failed)) ||

            (current == OperationState::Validated &&
             (nextState == OperationState::Encrypted ||
              nextState == OperationState::Decrypted ||
              nextState == OperationState::Failed));

        if (!valid) {
            throw ValidationException(
                "Invalid operation state transition."
            );
        }

        iterator->second.state = nextState;
        iterator->second.message = message;
    }

    optional<OperationRecord> find(
        const string& id
    ) const {
        auto iterator = operations.find(id);

        if (iterator == operations.end()) {
            return nullopt;
        }

        return iterator->second;
    }

    size_t size() const {
        return operations.size();
    }
};

// ============================================================
// TEST SUITE
// ============================================================

void runTests() {

    if (ClassicalCipher::caesar("HELLO", 3) != "KHOOR") {
        throw runtime_error("Caesar test failed.");
    }

    if (
        ClassicalCipher::caesar("KHOOR", 3, true) != "HELLO"
    ) {
        throw runtime_error("Caesar decryption failed.");
    }

    string affine = ClassicalCipher::affine(
        "AFFINE",
        5,
        8
    );

    if (
        ClassicalCipher::affine(
            affine,
            5,
            8,
            true
        ) != "AFFINE"
    ) {
        throw runtime_error("Affine test failed.");
    }

    string encrypted = ClassicalCipher::vigenere(
        "ATTACK AT DAWN",
        "LEMON"
    );

    if (
        ClassicalCipher::vigenere(
            encrypted,
            "LEMON",
            true
        ) != "ATTACK AT DAWN"
    ) {
        throw runtime_error("Vigenere test failed.");
    }

    RSAKeyPair keys = RSAEngine::generateKeys(61, 53);

    RSAEnvelope envelope = RSAEngine::encrypt(
        "HELLO RSA",
        keys.publicKey
    );

    if (
        RSAEngine::decrypt(
            envelope,
            keys.privateKey
        ) != "HELLO RSA"
    ) {
        throw runtime_error("RSA test failed.");
    }

    if (modularInverse(17, 3120) != 2753) {
        throw runtime_error("Modular inverse test failed.");
    }

    bool rejected = false;

    try {
        RSAEngine::generateKeys(15, 53);
    } catch (const KeyException&) {
        rejected = true;
    }

    if (!rejected) {
        throw runtime_error("Invalid prime test failed.");
    }

    cout << "All C++17 tests passed.\n";
}

// ============================================================
// APPLICATION
// ============================================================

int main() {

    try {

        cout << "CLASSICAL CRYPTOGRAPHY\n";

        string message = "HELLO WORLD";

        cout << "Caesar: "
             << ClassicalCipher::caesar(message, 3)
             << '\n';

        cout << "Affine: "
             << ClassicalCipher::affine(message, 5, 8)
             << '\n';

        cout << "Vigenere: "
             << ClassicalCipher::vigenere(message, "SECRET")
             << '\n';

        cout << "\nPUBLIC-KEY CRYPTOGRAPHY\n";

        RSAKeyPair keys = RSAEngine::generateKeys(
            61,
            53
        );

        string plaintext = "HELLO RSA";

        RSAEnvelope encrypted = RSAEngine::encrypt(
            plaintext,
            keys.publicKey
        );

        string decrypted = RSAEngine::decrypt(
            encrypted,
            keys.privateKey
        );

        cout << "Public exponent: "
             << keys.publicKey.e << '\n';

        cout << "Modulus: "
             << keys.publicKey.n << '\n';

        cout << "Ciphertext: ";

        for (u64 value : encrypted.ciphertext) {
            cout << value << ' ';
        }

        cout << "\nRecovered: " << decrypted << '\n';

        CryptographyManager manager;

        manager.registerOperation(
            "RSA-001",
            CipherAlgorithm::RSA
        );

        manager.transition(
            "RSA-001",
            OperationState::Validated,
            "Key and message validated."
        );

        manager.transition(
            "RSA-001",
            OperationState::Encrypted,
            "Encryption completed."
        );

        auto record = manager.find("RSA-001");

        if (record.has_value()) {
            cout << "Operation state: "
                 << record->message << '\n';
        }

        runTests();

        cout << "\nSECURITY NOTICE\n"
             << "Educational RSA is not suitable for real-world "
             << "confidentiality.\n";

    } catch (const exception& error) {

        cerr << "Cryptographic failure: "
             << error.what() << '\n';

        return 1;
    }

    return 0;
}
