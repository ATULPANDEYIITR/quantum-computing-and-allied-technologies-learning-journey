// 3. C++17
// File: pqc_fundamentals.cpp

#include <algorithm>
#include <cctype>
#include <exception>
#include <iomanip>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

struct Algorithm {
    string name;
    string family;
    string purpose;
    string standard;
    string quantumImpact;
    string notes;
};

const vector<Algorithm> ALGORITHMS = {
    {
        "ML-KEM",
        "Lattice-based",
        "Key encapsulation mechanism",
        "NIST FIPS 203",
        "Designed to resist known quantum attacks",
        "Post-quantum key establishment; formerly CRYSTALS-Kyber."
    },
    {
        "ML-DSA",
        "Lattice-based",
        "Digital signatures",
        "NIST FIPS 204",
        "Designed to resist known quantum attacks",
        "Post-quantum signatures; formerly CRYSTALS-Dilithium."
    },
    {
        "SLH-DSA",
        "Hash-based",
        "Digital signatures",
        "NIST FIPS 205",
        "Designed to resist known quantum attacks",
        "Stateless hash-based signatures; formerly SPHINCS+."
    },
    {
        "RSA",
        "Integer factorization",
        "Encryption and digital signatures",
        "Classical cryptography",
        "Vulnerable to sufficiently capable quantum computers",
        "Shor's algorithm threatens RSA factoring security."
    },
    {
        "ECDH",
        "Elliptic-curve cryptography",
        "Key agreement",
        "Classical cryptography",
        "Vulnerable to sufficiently capable quantum computers",
        "Shor's algorithm threatens elliptic-curve discrete logarithms."
    },
    {
        "ECDSA",
        "Elliptic-curve cryptography",
        "Digital signatures",
        "Classical cryptography",
        "Vulnerable to sufficiently capable quantum computers",
        "Requires migration to quantum-resistant signature schemes."
    },
    {
        "AES-256",
        "Symmetric cryptography",
        "Data encryption",
        "NIST FIPS 197",
        "Reduced effective security against idealized Grover search",
        "AES-256 provides a larger security margin against quantum search."
    },
    {
        "SHA-256",
        "Cryptographic hash",
        "Hashing and integrity verification",
        "NIST FIPS 180-4",
        "Reduced collision and preimage security margins",
        "Grover and quantum collision algorithms affect security analysis."
    }
};

string normalizeName(const string& name) {
    if (name.empty()) {
        throw invalid_argument("Algorithm name cannot be empty.");
    }

    if (name.length() > 40) {
        throw invalid_argument("Algorithm name is too long.");
    }

    string result = name;

    for (char& character : result) {
        unsigned char value = static_cast<unsigned char>(character);

        if (!isalnum(value) && character != '-') {
            throw invalid_argument("Invalid character in algorithm name.");
        }

        character = static_cast<char>(toupper(value));
    }

    return result;
}

map<string, Algorithm> buildIndex() {
    map<string, Algorithm> index;

    for (const auto& algorithm : ALGORITHMS) {
        index.emplace(algorithm.name, algorithm);
    }

    return index;
}

const map<string, Algorithm> INDEX = buildIndex();

const Algorithm& getAlgorithm(const string& name) {
    string normalized = normalizeName(name);

    auto iterator = INDEX.find(normalized);

    if (iterator == INDEX.end()) {
        throw invalid_argument(
            "Unknown algorithm: " + normalized +
            ". Use --list to see supported algorithms."
        );
    }

    return iterator->second;
}

void displayAlgorithm(const Algorithm& algorithm) {
    cout << "\n" << string(65, '=') << "\n";

    cout << "Algorithm       : " << algorithm.name << "\n";
    cout << "Family          : " << algorithm.family << "\n";
    cout << "Purpose         : " << algorithm.purpose << "\n";
    cout << "Standard        : " << algorithm.standard << "\n";
    cout << "Quantum impact  : " << algorithm.quantumImpact << "\n";
    cout << "Security notes  : " << algorithm.notes << "\n";

    cout << string(65, '=') << "\n";
}

void displayAll() {
    cout << "\nPOST-QUANTUM CRYPTOGRAPHY FUNDAMENTALS\n";
    cout << string(75, '-') << "\n";

    for (const auto& algorithm : ALGORITHMS) {
        cout << left
             << setw(13) << algorithm.name
             << setw(29) << algorithm.family
             << algorithm.purpose << "\n";
    }

    cout << string(75, '-') << "\n";
    cout << "Total algorithms: " << ALGORITHMS.size() << "\n";
}

int main(int argc, char* argv[]) {
    try {
        if (argc > 2) {
            throw invalid_argument(
                "Provide one algorithm name or --list."
            );
        }

        if (argc == 1) {
            cout << "Usage:\n";
            cout << "  ./pqc_fundamentals --list\n";
            cout << "  ./pqc_fundamentals ML-KEM\n";
            return 0;
        }

        string argument = argv[1];

        if (argument == "--list") {
            displayAll();
            return 0;
        }

        displayAlgorithm(getAlgorithm(argument));

        return 0;

    } catch (const exception& error) {
        cerr << "Error: " << error.what() << "\n";
        return 1;
    }
}
