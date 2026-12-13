/*
 * Quantum Attacks: Shor's Algorithm and Cryptographic Threat Assessment
 *
 * Standard: C++17
 *
 * Educational classical simulation of Shor's order-finding
 * and factor-extraction stages.
 *
 * The implementation uses unsigned __int128 for safe intermediate
 * multiplication within the configured modulus limit.
 */

#include <algorithm>
#include <cstdint>
#include <iostream>
#include <limits>
#include <optional>
#include <stdexcept>
#include <string>
#include <utility>

using namespace std;

using u64 = uint64_t;
using u128 = unsigned __int128;

constexpr u64 MAX_MODULUS = 1000000000ULL;
constexpr u64 MAX_PERIOD_ITERATIONS = 1000000ULL;
constexpr u64 MAX_BASE_ATTEMPTS = 64ULL;

struct Factorization {
    optional<u64> p;
    optional<u64> q;
    optional<u64> period;
};

struct ThreatReport {
    u64 modulus;
    u64 publicExponent;
    Factorization factors;
    optional<u64> phi;
    optional<u64> privateExponent;
    string status;
};

u64 gcdValue(u64 a, u64 b) {
    while (b != 0) {
        u64 remainder = a % b;
        a = b;
        b = remainder;
    }

    return a;
}

u64 modularMultiply(u64 a, u64 b, u64 modulus) {
    return static_cast<u64>(
        (static_cast<u128>(a) * b) % modulus
    );
}

u64 modularPower(u64 base, u64 exponent, u64 modulus) {
    if (modulus == 0) {
        throw invalid_argument("Modulus cannot be zero.");
    }

    u64 result = 1;
    base %= modulus;

    while (exponent > 0) {
        if (exponent & 1ULL) {
            result = modularMultiply(result, base, modulus);
        }

        base = modularMultiply(base, base, modulus);
        exponent >>= 1ULL;
    }

    return result;
}

optional<u64> findOrder(u64 base, u64 modulus) {
    u64 value = 1;

    for (u64 exponent = 1;
         exponent <= MAX_PERIOD_ITERATIONS;
         ++exponent) {

        value = modularMultiply(value, base, modulus);

        if (value == 1) {
            return exponent;
        }
    }

    return nullopt;
}

struct ExtendedGCD {
    __int128 gcd;
    __int128 x;
    __int128 y;
};

ExtendedGCD extendedGcd(__int128 a, __int128 b) {
    if (b == 0) {
        return {a, 1, 0};
    }

    ExtendedGCD result = extendedGcd(b, a % b);

    return {
        result.gcd,
        result.y,
        result.x - (a / b) * result.y
    };
}

optional<u64> modularInverse(u64 value, u64 modulus) {
    ExtendedGCD result = extendedGcd(value, modulus);

    if (result.gcd != 1) {
        return nullopt;
    }

    __int128 inverse = result.x % static_cast<__int128>(modulus);

    if (inverse < 0) {
        inverse += modulus;
    }

    return static_cast<u64>(inverse);
}

optional<pair<u64, u64>> extractFactors(
    u64 base,
    u64 period,
    u64 modulus
) {
    if (period == 0 || period % 2 != 0) {
        return nullopt;
    }

    u64 halfPower = modularPower(base, period / 2, modulus);

    if (halfPower == modulus - 1) {
        return nullopt;
    }

    u64 factorA = gcdValue(halfPower - 1, modulus);
    u64 factorB = gcdValue(halfPower + 1, modulus);

    for (u64 factor : {factorA, factorB}) {
        if (
            factor > 1 &&
            factor < modulus &&
            modulus % factor == 0
        ) {
            return make_pair(factor, modulus / factor);
        }
    }

    return nullopt;
}

Factorization factorModulus(u64 modulus) {
    if (modulus < 4) {
        throw invalid_argument("Modulus must be at least 4.");
    }

    if (modulus % 2 == 0) {
        return {2, modulus / 2, nullopt};
    }

    for (u64 base = 2;
         base < modulus && base <= MAX_BASE_ATTEMPTS + 1;
         ++base) {

        u64 common = gcdValue(base, modulus);

        if (common > 1 && common < modulus) {
            return {common, modulus / common, nullopt};
        }

        if (common != 1) {
            continue;
        }

        optional<u64> period = findOrder(base, modulus);

        if (!period.has_value()) {
            continue;
        }

        auto factors = extractFactors(base, *period, modulus);

        if (factors.has_value()) {
            return {
                min(factors->first, factors->second),
                max(factors->first, factors->second),
                period
            };
        }
    }

    return {nullopt, nullopt, nullopt};
}

ThreatReport assessThreat(u64 modulus, u64 publicExponent) {
    if (modulus < 4 || modulus > MAX_MODULUS) {
        throw invalid_argument("Modulus is outside the supported range.");
    }

    if (
        publicExponent <= 1 ||
        publicExponent >= modulus ||
        publicExponent % 2 == 0
    ) {
        throw invalid_argument("Public exponent must be odd and satisfy 1 < e < N.");
    }

    Factorization factors = factorModulus(modulus);

    if (!factors.p.has_value() || !factors.q.has_value()) {
        return {
            modulus,
            publicExponent,
            factors,
            nullopt,
            nullopt,
            "NOT_FACTORED"
        };
    }

    u64 p = *factors.p;
    u64 q = *factors.q;

    if (p == q || static_cast<u128>(p) * q != modulus) {
        throw runtime_error("Factorization validation failed.");
    }

    u64 phi = (p - 1) * (q - 1);
    optional<u64> privateExponent = modularInverse(publicExponent, phi);

    return {
        modulus,
        publicExponent,
        factors,
        phi,
        privateExponent,
        privateExponent.has_value()
            ? "RSA_KEY_COMPROMISED"
            : "INVALID_RSA_PARAMETERS"
    };
}

void printReport(const ThreatReport& report) {
    cout << "\n" << string(60, '=') << '\n';
    cout << "QUANTUM CRYPTOGRAPHIC THREAT ASSESSMENT\n";
    cout << string(60, '=') << '\n';

    cout << "RSA modulus (N):       " << report.modulus << '\n';
    cout << "Public exponent (e):   " << report.publicExponent << '\n';
    cout << "Assessment status:     " << report.status << '\n';

    if (report.factors.p.has_value()) {
        cout << "Factor p:              " << *report.factors.p << '\n';
        cout << "Factor q:              " << *report.factors.q << '\n';
        cout << "Euler totient:         " << *report.phi << '\n';
    }

    if (report.factors.period.has_value()) {
        cout << "Multiplicative order:  "
             << *report.factors.period << '\n';
    }

    if (report.privateExponent.has_value()) {
        cout << "Private exponent (d):  "
             << *report.privateExponent << '\n';
    }

    cout << "\nSECURITY RECOMMENDATIONS\n";
    cout << "1. Inventory RSA and public-key cryptographic systems.\n";
    cout << "2. Assess harvest-now, decrypt-later exposure.\n";
    cout << "3. Plan migration to standardized post-quantum cryptography.\n";
    cout << "4. Evaluate ML-KEM and ML-DSA.\n";
    cout << "5. Implement cryptographic agility.\n";
    cout << "6. This classical simulation is not a quantum security test.\n";

    cout << string(60, '=') << '\n';
}

int main(int argc, char* argv[]) {
    u64 modulus = 15;
    u64 publicExponent = 3;

    try {
        for (int i = 1; i < argc; ++i) {
            string argument = argv[i];

            if (i + 1 >= argc) {
                throw invalid_argument("Missing argument value.");
            }

            string value = argv[++i];

            size_t position = 0;
            unsigned long long parsed = stoull(value, &position);

            if (position != value.size() || value.empty() || value[0] == '-') {
                throw invalid_argument("Invalid unsigned integer.");
            }

            if (argument == "--modulus") {
                modulus = parsed;
            } else if (argument == "--exponent") {
                publicExponent = parsed;
            } else {
                throw invalid_argument("Unknown argument: " + argument);
            }
        }

        ThreatReport report = assessThreat(modulus, publicExponent);
        printReport(report);

    } catch (const exception& error) {
        cerr << "Error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
