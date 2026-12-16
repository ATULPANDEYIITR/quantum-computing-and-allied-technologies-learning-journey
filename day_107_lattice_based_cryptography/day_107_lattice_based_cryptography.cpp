/*
 * Lattice-Based Cryptography
 * Educational Regev-style Learning With Errors implementation.
 *
 * WARNING: Demonstration only. Not suitable for production.
 * Use standardized ML-KEM (FIPS 203) for production systems.
 */

#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <random>
#include <stdexcept>
#include <tuple>
#include <vector>

using namespace std;

constexpr int Q = 257;
constexpr int N = 8;
constexpr int M = 16;

using VectorN = array<int, N>;
using VectorM = array<int, M>;
using Matrix = array<VectorN, M>;

mt19937_64& secureGenerator() {
    static random_device rd;
    static mt19937_64 generator(
        (static_cast<uint64_t>(rd()) << 32) ^ rd()
    );
    return generator;
}

int randomInt(int minimum, int maximum) {
    if (minimum > maximum) {
        throw invalid_argument("Invalid random range.");
    }

    uniform_int_distribution<int> distribution(minimum, maximum);
    return distribution(secureGenerator());
}

int mod(int value) {
    return (value % Q + Q) % Q;
}

struct PublicKey {
    Matrix a;
    VectorM b;
};

struct Ciphertext {
    VectorN u;
    int v;
};

struct KeyPair {
    PublicKey publicKey;
    VectorN privateKey;
};

void validateVector(const VectorN& vector) {
    for (int value : vector) {
        if (value < 0 || value >= Q) {
            throw invalid_argument("Invalid vector element.");
        }
    }
}

KeyPair keyGeneration() {
    KeyPair keys{};

    VectorM error{};

    for (int i = 0; i < M; ++i) {
        for (int j = 0; j < N; ++j) {
            keys.publicKey.a[i][j] = randomInt(0, Q - 1);
        }

        error[i] = randomInt(-1, 1);
    }

    for (int j = 0; j < N; ++j) {
        keys.privateKey[j] = randomInt(0, 1);
    }

    for (int i = 0; i < M; ++i) {
        int sum = error[i];

        for (int j = 0; j < N; ++j) {
            sum += keys.publicKey.a[i][j] * keys.privateKey[j];
        }

        keys.publicKey.b[i] = mod(sum);
    }

    return keys;
}

Ciphertext encrypt(const PublicKey& publicKey, int message) {
    if (message != 0 && message != 1) {
        throw invalid_argument("Message must be binary.");
    }

    VectorM r{};

    for (int i = 0; i < M; ++i) {
        if (publicKey.b[i] < 0 || publicKey.b[i] >= Q) {
            throw invalid_argument("Invalid public key.");
        }

        r[i] = randomInt(0, 1);
    }

    Ciphertext ciphertext{};

    for (int j = 0; j < N; ++j) {
        int sum = 0;

        for (int i = 0; i < M; ++i) {
            if (publicKey.a[i][j] < 0 ||
                publicKey.a[i][j] >= Q) {
                throw invalid_argument("Invalid public matrix.");
            }

            sum += r[i] * publicKey.a[i][j];
        }

        ciphertext.u[j] = mod(sum);
    }

    int scalar = 0;

    for (int i = 0; i < M; ++i) {
        scalar += r[i] * publicKey.b[i];
    }

    ciphertext.v = mod(scalar + message * (Q / 2));

    return ciphertext;
}

int decrypt(
    const VectorN& privateKey,
    const Ciphertext& ciphertext
) {
    validateVector(privateKey);
    validateVector(ciphertext.u);

    if (ciphertext.v < 0 || ciphertext.v >= Q) {
        throw invalid_argument("Invalid ciphertext scalar.");
    }

    int product = 0;

    for (int i = 0; i < N; ++i) {
        product += privateKey[i] * ciphertext.u[i];
    }

    int phase = mod(ciphertext.v - product);

    int distanceZero = min(phase, Q - phase);

    int half = Q / 2;

    int distanceOne = min(
        abs(phase - half),
        abs(Q - phase + half)
    );

    return distanceZero < distanceOne ? 0 : 1;
}

int main() {
    try {
        cout << "Lattice-Based Cryptography: LWE Demonstration\n";
        cout << "--------------------------------------------------\n";

        KeyPair keys = keyGeneration();

        int message = 1;

        Ciphertext ciphertext = encrypt(
            keys.publicKey,
            message
        );

        int recovered = decrypt(
            keys.privateKey,
            ciphertext
        );

        cout << "Original message: " << message << '\n';

        cout << "Encrypted vector: ";

        for (int value : ciphertext.u) {
            cout << value << ' ';
        }

        cout << "\nEncrypted scalar: " << ciphertext.v << '\n';
        cout << "Decrypted message: " << recovered << '\n';

        cout << "Verification: "
             << (message == recovered ? "SUCCESS" : "FAILURE")
             << '\n';

        return message == recovered ? 0 : 1;

    } catch (const exception& error) {
        cerr << "Error: " << error.what() << '\n';
        return 1;
    }
}
