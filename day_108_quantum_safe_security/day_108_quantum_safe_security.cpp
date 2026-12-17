#include <algorithm>
#include <cctype>
#include <iomanip>
#include <iostream>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

struct CryptoAsset {
    string id;
    string name;
    string algorithm;
    string type;
    string sensitivity;
    int lifetime;
    string exposure;
    int complexity;
    bool replacementAvailable;
};

struct Assessment {
    CryptoAsset asset;
    bool quantumVulnerable;
    bool hndlRisk;
    int priority;
    string recommendation;
};

const set<string> QUANTUM_VULNERABLE = {
    "RSA-2048",
    "RSA-3072",
    "ECDSA-P256",
    "ECC-P384",
    "ECDH-P256"
};

const set<string> VALID_SENSITIVITY = {
    "LOW", "MEDIUM", "HIGH", "CRITICAL"
};

const vector<CryptoAsset> ASSETS = {
    {
        "CRYPTO-001", "External TLS Gateway", "RSA-2048",
        "KEY_EXCHANGE", "HIGH", 15, "INTERNET", 3, true
    },
    {
        "CRYPTO-002", "Digital Signing Service", "ECDSA-P256",
        "SIGNATURE", "CRITICAL", 20, "INTERNET", 4, true
    },
    {
        "CRYPTO-003", "Database Encryption", "AES-256",
        "ENCRYPTION", "HIGH", 15, "INTERNAL", 2, true
    },
    {
        "CRYPTO-004", "Document Integrity", "SHA-256",
        "HASH", "MEDIUM", 5, "INTERNAL", 1, true
    },
    {
        "CRYPTO-005", "Legacy VPN", "RSA-3072",
        "KEY_EXCHANGE", "HIGH", 10, "INTERNET", 5, true
    },
    {
        "CRYPTO-006", "Offline Archive", "ECC-P384",
        "KEY_EXCHANGE", "CRITICAL", 25, "ISOLATED", 4, true
    }
};

string uppercase(string value) {
    transform(
        value.begin(),
        value.end(),
        value.begin(),
        [](unsigned char c) {
            return static_cast<char>(toupper(c));
        }
    );

    return value;
}

void validateAsset(const CryptoAsset& asset) {
    if (asset.id.empty() || asset.name.empty() ||
        asset.algorithm.empty()) {
        throw invalid_argument("Required asset fields are missing.");
    }

    if (asset.lifetime < 0) {
        throw invalid_argument("Lifetime cannot be negative.");
    }

    if (asset.complexity < 1 || asset.complexity > 5) {
        throw invalid_argument("Complexity must be between 1 and 5.");
    }

    if (
        asset.exposure != "INTERNET" &&
        asset.exposure != "INTERNAL" &&
        asset.exposure != "ISOLATED"
    ) {
        throw invalid_argument("Invalid exposure classification.");
    }

    if (!VALID_SENSITIVITY.count(asset.sensitivity)) {
        throw invalid_argument("Invalid sensitivity classification.");
    }
}

bool isQuantumVulnerable(const CryptoAsset& asset) {
    return QUANTUM_VULNERABLE.count(
        uppercase(asset.algorithm)
    ) > 0;
}

int exposureScore(const string& exposure) {
    if (exposure == "INTERNET") return 30;
    if (exposure == "INTERNAL") return 20;
    if (exposure == "ISOLATED") return 10;

    throw invalid_argument("Unknown exposure.");
}

int calculatePriority(const CryptoAsset& asset) {
    if (!isQuantumVulnerable(asset)) {
        return 0;
    }

    int score =
        40 +
        min(asset.lifetime, 20) * 2 +
        exposureScore(asset.exposure) +
        (asset.replacementAvailable ? 10 : 0) -
        asset.complexity * 3;

    return max(0, min(100, score));
}

bool requiresHndlProtection(const CryptoAsset& asset) {
    return (
        (asset.sensitivity == "HIGH" ||
         asset.sensitivity == "CRITICAL") &&
        asset.lifetime >= 5
    );
}

string recommendation(const CryptoAsset& asset) {
    string algorithm = uppercase(asset.algorithm);

    if (QUANTUM_VULNERABLE.count(algorithm)) {
        if (asset.type == "SIGNATURE") {
            return "ML-DSA (FIPS 204) or SLH-DSA (FIPS 205)";
        }

        return "ML-KEM (FIPS 203), hybrid transition where appropriate";
    }

    if (algorithm.rfind("AES", 0) == 0) {
        return "Retain AES-256; review key management";
    }

    if (algorithm.rfind("SHA", 0) == 0) {
        return "Retain SHA-256; assess hash security requirements";
    }

    return "Perform cryptographic assessment";
}

Assessment assess(const CryptoAsset& asset) {
    validateAsset(asset);

    return {
        asset,
        isQuantumVulnerable(asset),
        requiresHndlProtection(asset),
        calculatePriority(asset),
        recommendation(asset)
    };
}

int main() {
    try {
        vector<Assessment> results;

        for (const auto& asset : ASSETS) {
            results.push_back(assess(asset));
        }

        sort(
            results.begin(),
            results.end(),
            [](const Assessment& a, const Assessment& b) {
                return a.priority > b.priority;
            }
        );

        cout << "QUANTUM-SAFE SECURITY MIGRATION ASSESSMENT\n";
        cout << string(80, '=') << '\n';

        int vulnerableCount = 0;
        int hndlCount = 0;

        for (const auto& result : results) {
            const auto& asset = result.asset;

            cout << "\nAsset: " << asset.name << '\n';
            cout << "ID: " << asset.id << '\n';
            cout << "Algorithm: " << asset.algorithm << '\n';

            cout << "Quantum vulnerable: "
                 << (result.quantumVulnerable ? "YES" : "NO")
                 << '\n';

            cout << "HNDL risk: "
                 << (result.hndlRisk ? "YES" : "NO")
                 << '\n';

            cout << "Priority: "
                 << result.priority << "/100\n";

            cout << "Recommendation: "
                 << result.recommendation << '\n';

            vulnerableCount += result.quantumVulnerable;
            hndlCount += result.hndlRisk;
        }

        cout << "\n" << string(80, '=') << '\n';
        cout << "ASSESSMENT SUMMARY\n";
        cout << "Total assets: " << results.size() << '\n';
        cout << "Quantum-vulnerable assets: "
             << vulnerableCount << '\n';
        cout << "Assets with HNDL risk: " << hndlCount << '\n';

        cout << "\nMIGRATION STRATEGY\n";
        cout << "1. Discover cryptographic assets.\n";
        cout << "2. Classify algorithms and data sensitivity.\n";
        cout << "3. Prioritize vulnerable public-key systems.\n";
        cout << "4. Introduce approved post-quantum algorithms.\n";
        cout << "5. Validate hybrid deployments and interoperability.\n";
        cout << "6. Monitor cryptographic dependencies.\n";

        return 0;

    } catch (const exception& error) {
        cerr << "Assessment failed: " << error.what() << '\n';
        return 1;
    }
}
