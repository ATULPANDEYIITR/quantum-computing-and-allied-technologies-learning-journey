#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <map>
#include <numeric>
#include <random>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * E91 Entanglement-Based Quantum Key Distribution Simulator.
 *
 * Features:
 * - Singlet-state correlations
 * - Random basis selection
 * - Key sifting
 * - CHSH Bell inequality estimation
 * - Sample-based QBER estimation
 *
 * Educational simulation only.
 */

namespace E91 {

constexpr double PI = 3.14159265358979323846;
constexpr double CLASSICAL_LIMIT = 2.0;
constexpr double QUANTUM_MAXIMUM = 2.8284271247461903;

const std::array<double, 2> ALICE_BASES = {0.0, 45.0};
const std::array<double, 3> BOB_BASES = {22.5, 67.5, 90.0};

struct Parameters {
    int rounds = 100000;
    double visibility = 1.0;
    double sampleFraction = 0.20;
    std::uint32_t seed = 42;
};

struct Measurement {
    int aliceBit;
    int bobBit;
};

struct BellStatistics {
    int count = 0;
    long long signedSum = 0;

    void add(const Measurement& measurement) {
        ++count;
        signedSum += (
            measurement.aliceBit == measurement.bobBit ? 1 : -1
        );
    }

    double expectation() const {
        if (count == 0) {
            throw std::runtime_error("Insufficient Bell-test observations.");
        }

        return static_cast<double>(signedSum) / count;
    }
};

struct Result {
    int keyRounds = 0;
    int bellRounds = 0;
    int sampleCount = 0;
    int sampleErrors = 0;
    int remainingErrors = 0;

    double qber = 0.0;
    double remainingQber = 0.0;
    double chsh = 0.0;

    bool bellViolation = false;
    bool bellAvailable = false;
    bool rawKeysMatch = false;

    std::vector<int> aliceRaw;
    std::vector<int> bobRaw;

    std::map<std::pair<double, double>, double> correlations;
};

void validate(const Parameters& p) {
    if (p.rounds < 100 || p.rounds > 10000000) {
        throw std::invalid_argument(
            "Rounds must be between 100 and 10000000."
        );
    }

    if (!std::isfinite(p.visibility) ||
        p.visibility < 0.0 || p.visibility > 1.0) {
        throw std::invalid_argument(
            "Visibility must be between 0 and 1."
        );
    }

    if (!std::isfinite(p.sampleFraction) ||
        p.sampleFraction < 0.05 || p.sampleFraction > 0.50) {
        throw std::invalid_argument(
            "Sample fraction must be between 0.05 and 0.50."
        );
    }
}

double correlation(
    double aliceAngle,
    double bobAngle,
    double visibility
) {
    const double difference = (aliceAngle - bobAngle) * PI / 180.0;

    return -visibility * std::cos(2.0 * difference);
}

Measurement measure(
    double aliceAngle,
    double bobAngle,
    double visibility,
    std::mt19937& generator,
    std::uniform_real_distribution<double>& distribution
) {
    const int aliceBit = static_cast<int>(distribution(generator) < 0.5);

    const double probabilityEqual =
        (1.0 + correlation(aliceAngle, bobAngle, visibility)) / 2.0;

    const int bobBit =
        distribution(generator) < probabilityEqual
            ? aliceBit
            : 1 - aliceBit;

    return {aliceBit, bobBit};
}

std::string bitsToString(const std::vector<int>& bits) {
    std::string result;
    result.reserve(bits.size());

    for (int bit : bits) {
        result.push_back(bit ? '1' : '0');
    }

    return result;
}

Result simulate(const Parameters& p) {
    validate(p);

    std::mt19937 generator(p.seed);
    std::uniform_real_distribution<double> distribution(0.0, 1.0);

    std::vector<Measurement> keyData;

    std::map<std::pair<double, double>, BellStatistics> bellData;

    const std::array<std::pair<double, double>, 4> settings = {{
        {0.0, 22.5},
        {0.0, 67.5},
        {45.0, 22.5},
        {45.0, 67.5}
    }};

    for (const auto& setting : settings) {
        bellData.emplace(setting, BellStatistics{});
    }

    for (int i = 0; i < p.rounds; ++i) {
        const double aliceAngle =
            ALICE_BASES[generator() % ALICE_BASES.size()];

        const double bobAngle =
            BOB_BASES[generator() % BOB_BASES.size()];

        const Measurement measurement = measure(
            aliceAngle,
            bobAngle,
            p.visibility,
            generator,
            distribution
        );

        if (aliceAngle == 0.0 && bobAngle == 90.0) {
            keyData.push_back(measurement);
        } else {
            bellData.at({aliceAngle, bobAngle}).add(measurement);
        }
    }

    Result result;

    result.keyRounds = static_cast<int>(keyData.size());
    result.bellRounds = p.rounds - result.keyRounds;

    result.bellAvailable = true;

    for (const auto& setting : settings) {
        const BellStatistics& stats = bellData.at(setting);

        if (stats.count == 0) {
            result.bellAvailable = false;
        } else {
            result.correlations[setting] = stats.expectation();
        }
    }

    if (result.bellAvailable) {
        const double e00 = result.correlations.at({0.0, 22.5});
        const double e01 = result.correlations.at({0.0, 67.5});
        const double e10 = result.correlations.at({45.0, 22.5});
        const double e11 = result.correlations.at({45.0, 67.5});

        result.chsh = std::abs(e00 - e01 + e10 + e11);
        result.bellViolation = result.chsh > CLASSICAL_LIMIT;
    }

    result.sampleCount = static_cast<int>(
        result.keyRounds * p.sampleFraction
    );

    std::vector<int> indices(result.keyRounds);
    std::iota(indices.begin(), indices.end(), 0);

    std::shuffle(indices.begin(), indices.end(), generator);

    std::set<int> sampleIndices(
        indices.begin(),
        indices.begin() + result.sampleCount
    );

    for (int i = 0; i < result.keyRounds; ++i) {
        const Measurement& m = keyData[i];

        if (sampleIndices.count(i)) {
            if (m.aliceBit != m.bobBit) {
                ++result.sampleErrors;
            }
        } else {
            result.aliceRaw.push_back(m.aliceBit);
            result.bobRaw.push_back(m.bobBit);
        }
    }

    for (std::size_t i = 0; i < result.aliceRaw.size(); ++i) {
        if (result.aliceRaw[i] != result.bobRaw[i]) {
            ++result.remainingErrors;
        }
    }

    result.qber = result.sampleCount
        ? static_cast<double>(result.sampleErrors) / result.sampleCount
        : -1.0;

    result.remainingQber = result.aliceRaw.empty()
        ? -1.0
        : static_cast<double>(result.remainingErrors) /
          result.aliceRaw.size();

    result.rawKeysMatch = result.aliceRaw == result.bobRaw;

    return result;
}

void printOptionalRate(double value) {
    if (value < 0.0) {
        std::cout << "null";
    } else {
        std::cout << value;
    }
}

void printResult(const Parameters& p, const Result& r) {
    std::cout << std::fixed << std::setprecision(6);

    std::cout << "{\n"
              << "  \"protocol\": \"E91\",\n"
              << "  \"parameters\": {\n"
              << "    \"rounds\": " << p.rounds << ",\n"
              << "    \"visibility\": " << p.visibility << ",\n"
              << "    \"sample_fraction\": " << p.sampleFraction << ",\n"
              << "    \"seed\": " << p.seed << "\n"
              << "  },\n"
              << "  \"statistics\": {\n"
              << "    \"key_rounds\": " << r.keyRounds << ",\n"
              << "    \"bell_test_rounds\": " << r.bellRounds << ",\n"
              << "    \"disclosed_key_sample\": " << r.sampleCount << ",\n"
              << "    \"remaining_raw_key_bits\": "
              << r.aliceRaw.size() << "\n"
              << "  },\n"
              << "  \"bell_test\": {\n"
              << "    \"chsh_value\": ";

    if (r.bellAvailable) {
        std::cout << r.chsh;
    } else {
        std::cout << "null";
    }

    std::cout << ",\n"
              << "    \"classical_limit\": 2.0,\n"
              << "    \"quantum_maximum\": " << QUANTUM_MAXIMUM << ",\n"
              << "    \"bell_inequality_violated\": "
              << (r.bellViolation ? "true" : "false") << ",\n"
              << "    \"correlations\": {\n";

    int index = 0;

    for (const auto& [setting, value] : r.correlations) {
        std::cout << "      \"A" << setting.first
                  << "_B" << setting.second << "\": " << value;

        if (++index < static_cast<int>(r.correlations.size())) {
            std::cout << ",";
        }

        std::cout << "\n";
    }

    std::cout << "    }\n"
              << "  },\n"
              << "  \"key_analysis\": {\n"
              << "    \"sample_errors\": " << r.sampleErrors << ",\n"
              << "    \"estimated_qber\": ";

    printOptionalRate(r.qber);

    std::cout << ",\n"
              << "    \"remaining_errors\": " << r.remainingErrors << ",\n"
              << "    \"remaining_qber\": ";

    printOptionalRate(r.remainingQber);

    std::cout << ",\n"
              << "    \"alice_raw_key\": \""
              << bitsToString(r.aliceRaw) << "\",\n"
              << "    \"bob_raw_key\": \""
              << bitsToString(r.bobRaw) << "\",\n"
              << "    \"raw_keys_match\": "
              << (r.rawKeysMatch ? "true" : "false") << "\n"
              << "  },\n"
              << "  \"security_notice\": "
              << "\"Educational simulation only. Error correction, "
              << "authentication, finite-key analysis and privacy "
              << "amplification are not implemented.\"\n"
              << "}\n";
}

} // namespace E91

int main(int argc, char* argv[]) {
    try {
        E91::Parameters parameters;

        if ((argc - 1) % 2 != 0) {
            throw std::invalid_argument(
                "Arguments must be supplied as flag-value pairs."
            );
        }

        for (int i = 1; i < argc; i += 2) {
            const std::string flag = argv[i];
            const std::string value = argv[i + 1];

            if (flag == "--rounds") {
                std::size_t pos = 0;
                long parsed = std::stol(value, &pos);

                if (pos != value.size() ||
                    parsed < 100 || parsed > 10000000) {
                    throw std::invalid_argument("Invalid rounds value.");
                }

                parameters.rounds = static_cast<int>(parsed);

            } else if (flag == "--visibility") {
                std::size_t pos = 0;
                parameters.visibility = std::stod(value, &pos);

                if (pos != value.size()) {
                    throw std::invalid_argument("Invalid visibility.");
                }

            } else if (flag == "--sample") {
                std::size_t pos = 0;
                parameters.sampleFraction = std::stod(value, &pos);

                if (pos != value.size()) {
                    throw std::invalid_argument("Invalid sample fraction.");
                }

            } else if (flag == "--seed") {
                std::size_t pos = 0;
                unsigned long long parsed = std::stoull(value, &pos);

                if (pos != value.size() ||
                    parsed > UINT32_MAX) {
                    throw std::invalid_argument("Invalid seed.");
                }

                parameters.seed = static_cast<std::uint32_t>(parsed);

            } else {
                throw std::invalid_argument("Unknown argument: " + flag);
            }
        }

        E91::Result result = E91::simulate(parameters);
        E91::printResult(parameters, result);

        return 0;

    } catch (const std::exception& error) {
        std::cerr << "Input error: " << error.what() << '\n';
        return 2;
    }
}
