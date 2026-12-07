#include <algorithm>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <map>
#include <numeric>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * C++17 Logical Qubit Governance and Merge-Eligibility Engine.
 *
 * Models:
 * - Physical and logical qubit resources.
 * - Repetition-code encoding.
 * - Physical noise and syndrome extraction.
 * - Error correction.
 * - Code distance and logical failure.
 * - Resource constraints.
 * - Monte Carlo benchmarking.
 *
 * Compile:
 * g++ -std=c++17 -O2 -Wall -Wextra -pedantic logical_qubits.cpp -o logical_qubits
 */

enum class QubitState {
    Zero,
    One
};

enum class CheckStatus {
    Pass,
    Fail,
    Unknown
};

struct PhysicalQubit {
    int id;
    QubitState state;
    double errorProbability;
    int errorCount = 0;

    void validate() const {
        if (id < 0) {
            throw std::invalid_argument("Negative physical qubit ID.");
        }

        if (errorProbability < 0.0 || errorProbability > 1.0) {
            throw std::invalid_argument("Invalid error probability.");
        }
    }
};

struct Syndrome {
    std::vector<int> bits;

    bool detected() const {
        return std::any_of(
            bits.begin(),
            bits.end(),
            [](int bit) { return bit != 0; }
        );
    }

    std::string toString() const {
        std::string result;

        for (int bit : bits) {
            result += std::to_string(bit);
        }

        return result;
    }
};

class LogicalQubit {
private:
    int id_;
    std::vector<PhysicalQubit> physical_;
    int corrections_ = 0;

public:
    LogicalQubit(
        int id,
        QubitState initialState,
        int distance,
        double errorProbability,
        int& nextPhysicalId
    ) : id_(id) {
        if (distance < 3 || distance % 2 == 0) {
            throw std::invalid_argument(
                "Code distance must be odd and at least 3."
            );
        }

        for (int i = 0; i < distance; ++i) {
            PhysicalQubit q{
                nextPhysicalId++,
                initialState,
                errorProbability,
                0
            };

            q.validate();
            physical_.push_back(q);
        }
    }

    int id() const {
        return id_;
    }

    int codeDistance() const {
        return static_cast<int>(physical_.size());
    }

    int correctableErrors() const {
        return (codeDistance() - 1) / 2;
    }

    int corrections() const {
        return corrections_;
    }

    const std::vector<PhysicalQubit>& physicalQubits() const {
        return physical_;
    }

    QubitState decode() const {
        int ones = 0;

        for (const auto& q : physical_) {
            if (q.state == QubitState::One) {
                ++ones;
            }
        }

        return ones > codeDistance() / 2
            ? QubitState::One
            : QubitState::Zero;
    }

    Syndrome extractSyndrome() const {
        Syndrome result;

        for (std::size_t i = 0; i + 1 < physical_.size(); ++i) {
            result.bits.push_back(
                physical_[i].state != physical_[i + 1].state
            );
        }

        return result;
    }

    int applyNoise(std::mt19937& engine) {
        int errors = 0;

        for (auto& q : physical_) {
            std::bernoulli_distribution noise(
                q.errorProbability
            );

            if (noise(engine)) {
                q.state = q.state == QubitState::Zero
                    ? QubitState::One
                    : QubitState::Zero;

                ++q.errorCount;
                ++errors;
            }
        }

        return errors;
    }

    int correctErrors() {
        const QubitState majority = decode();
        int corrections = 0;

        for (auto& q : physical_) {
            if (q.state != majority) {
                q.state = majority;
                ++corrections;
            }
        }

        corrections_ += corrections;
        return corrections;
    }

    bool isValidEncoding() const {
        const QubitState expected = decode();

        return std::all_of(
            physical_.begin(),
            physical_.end(),
            [expected](const PhysicalQubit& q) {
                return q.state == expected;
            }
        );
    }
};

class ResourceManager {
private:
    int maximumPhysicalQubits_;
    int nextPhysicalId_ = 0;
    int nextLogicalId_ = 0;
    std::map<int, LogicalQubit> logicalQubits_;

public:
    explicit ResourceManager(int maximumPhysicalQubits)
        : maximumPhysicalQubits_(maximumPhysicalQubits) {
        if (maximumPhysicalQubits < 3) {
            throw std::invalid_argument(
                "Physical capacity must be at least 3."
            );
        }
    }

    LogicalQubit& allocate(
        QubitState initial,
        int distance,
        double errorProbability
    ) {
        if (distance < 3 || distance % 2 == 0) {
            throw std::invalid_argument("Invalid code distance.");
        }

        int allocated = 0;

        for (const auto& entry : logicalQubits_) {
            allocated += entry.second.codeDistance();
        }

        if (allocated + distance > maximumPhysicalQubits_) {
            throw std::runtime_error(
                "Physical qubit capacity exceeded."
            );
        }

        const int id = nextLogicalId_++;

        auto [it, inserted] = logicalQubits_.emplace(
            std::piecewise_construct,
            std::forward_as_tuple(id),
            std::forward_as_tuple(
                id,
                initial,
                distance,
                errorProbability,
                nextPhysicalId_
            )
        );

        if (!inserted) {
            throw std::runtime_error("Allocation failed.");
        }

        return it->second;
    }

    std::size_t logicalCount() const {
        return logicalQubits_.size();
    }

    int physicalCount() const {
        int count = 0;

        for (const auto& entry : logicalQubits_) {
            count += entry.second.codeDistance();
        }

        return count;
    }

    double overheadRatio() const {
        if (logicalCount() == 0) return 0.0;

        return static_cast<double>(physicalCount()) /
               logicalCount();
    }

    double utilization() const {
        return static_cast<double>(physicalCount()) /
               maximumPhysicalQubits_;
    }
};

double binomialCoefficient(int n, int k) {
    double result = 1.0;

    for (int i = 1; i <= k; ++i) {
        result *= static_cast<double>(n - i + 1) / i;
    }

    return result;
}

double logicalErrorProbability(double p, int distance) {
    if (!std::isfinite(p) || p < 0.0 || p > 1.0) {
        throw std::invalid_argument("Invalid physical error rate.");
    }

    if (distance < 1 || distance % 2 == 0) {
        throw std::invalid_argument(
            "Distance must be positive and odd."
        );
    }

    const int threshold = distance / 2 + 1;
    double probability = 0.0;

    for (int errors = threshold; errors <= distance; ++errors) {
        probability +=
            binomialCoefficient(distance, errors) *
            std::pow(p, errors) *
            std::pow(1.0 - p, distance - errors);
    }

    return probability;
}

struct BenchmarkResult {
    int distance;
    std::uint64_t trials;
    std::uint64_t failures;
    double measuredRate;
    double theoreticalRate;
};

BenchmarkResult benchmark(
    double p,
    int distance,
    std::uint64_t trials,
    std::uint32_t seed
) {
    if (trials == 0) {
        throw std::invalid_argument("Trials must be positive.");
    }

    std::mt19937 engine(seed);
    std::bernoulli_distribution noise(p);

    const int threshold = distance / 2 + 1;
    std::uint64_t failures = 0;

    for (std::uint64_t trial = 0; trial < trials; ++trial) {
        int errors = 0;

        for (int i = 0; i < distance; ++i) {
            if (noise(engine)) ++errors;
        }

        if (errors >= threshold) ++failures;
    }

    return {
        distance,
        trials,
        failures,
        static_cast<double>(failures) / trials,
        logicalErrorProbability(p, distance)
    };
}

std::string stateName(QubitState state) {
    return state == QubitState::Zero ? "0" : "1";
}

void runTests() {
    if (std::abs(logicalErrorProbability(0.1, 3) - 0.028)
        > 1e-10) {
        throw std::runtime_error("Probability test failed.");
    }

    if (logicalErrorProbability(0.0, 5) != 0.0) {
        throw std::runtime_error("Zero-error test failed.");
    }

    int physicalId = 0;

    LogicalQubit logical(
        0,
        QubitState::Zero,
        3,
        0.0,
        physicalId
    );

    if (logical.codeDistance() != 3) {
        throw std::runtime_error("Encoding test failed.");
    }

    ResourceManager manager(10);
    manager.allocate(QubitState::Zero, 5, 0.01);

    if (manager.physicalCount() != 5) {
        throw std::runtime_error("Resource allocation failed.");
    }

    bool rejected = false;

    try {
        manager.allocate(QubitState::Zero, 7, 0.01);
    } catch (const std::runtime_error&) {
        rejected = true;
    }

    if (!rejected) {
        throw std::runtime_error("Capacity test failed.");
    }

    std::cout << "All C++17 tests passed.\n";
}

int main() {
    try {
        std::cout << std::fixed << std::setprecision(8);

        constexpr double physicalErrorRate = 0.01;

        std::cout
            << "PHYSICAL QUBITS VS LOGICAL QUBITS\n"
            << "=================================\n";

        ResourceManager manager(100);

        LogicalQubit& logical = manager.allocate(
            QubitState::Zero,
            5,
            physicalErrorRate
        );

        std::cout << "\n1. Resource allocation\n";
        std::cout << "Logical qubits: "
                  << manager.logicalCount() << '\n';
        std::cout << "Physical qubits: "
                  << manager.physicalCount() << '\n';
        std::cout << "Overhead ratio: "
                  << manager.overheadRatio() << '\n';
        std::cout << "Capacity utilization: "
                  << manager.utilization() * 100.0 << "%\n";

        std::mt19937 engine(42);

        std::cout << "\n2. Error correction cycles\n";

        for (int cycle = 1; cycle <= 5; ++cycle) {
            const QubitState before = logical.decode();

            const int errors = logical.applyNoise(engine);
            const Syndrome syndrome = logical.extractSyndrome();
            const int corrections = logical.correctErrors();

            const QubitState after = logical.decode();

            std::cout
                << "Cycle " << cycle
                << " | Errors: " << errors
                << " | Syndrome: " << syndrome.toString()
                << " | Detected: "
                << (syndrome.detected() ? "yes" : "no")
                << " | Corrections: " << corrections
                << " | State: " << stateName(after)
                << " | Preserved: "
                << (before == after ? "yes" : "no")
                << '\n';
        }

        std::cout << "\n3. Theoretical logical error rates\n";

        for (double p : {0.001, 0.01, 0.05, 0.1}) {
            std::cout << "\nPhysical error probability: "
                      << p << '\n';

            for (int distance : {3, 5, 7, 9}) {
                std::cout
                    << "Distance " << distance
                    << " | Logical error probability: "
                    << logicalErrorProbability(p, distance)
                    << '\n';
            }
        }

        std::cout << "\n4. Monte Carlo benchmarking\n";

        for (int distance : {3, 5, 7, 9}) {
            const BenchmarkResult result = benchmark(
                physicalErrorRate,
                distance,
                50000,
                static_cast<std::uint32_t>(distance)
            );

            std::cout
                << "Distance: " << result.distance
                << " | Trials: " << result.trials
                << " | Failures: " << result.failures
                << " | Measured: " << result.measuredRate
                << " | Theoretical: " << result.theoreticalRate
                << '\n';
        }

        std::cout << "\n5. Validation\n";
        runTests();

    } catch (const std::exception& error) {
        std::cerr << "Execution error: "
                  << error.what() << '\n';
        return 1;
    }

    return 0;
}
