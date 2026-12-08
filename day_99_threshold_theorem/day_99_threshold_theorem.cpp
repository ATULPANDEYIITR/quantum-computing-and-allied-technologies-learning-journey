#include <algorithm>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * Threshold Theorem: Quantum Error Threshold Engine
 *
 * Implements:
 * 1. Quantum error-code domain modeling.
 * 2. Physical error threshold calculation.
 * 3. Recursive logical error suppression.
 * 4. Concatenation-level resource estimation.
 * 5. Monte Carlo correction experiments.
 * 6. Multi-code threshold comparison.
 * 7. Target logical error eligibility evaluation.
 *
 * Mathematical model:
 *
 *     p_(k+1) = A * p_k^2
 *
 *     p_th = 1 / A
 *
 * This is a simplified recursive bound, not a universal
 * hardware-specific quantum threshold.
 */

namespace quantum {

enum class NoiseType {
    Independent,
    Correlated,
    Erasure
};

enum class EvaluationStatus {
    BelowThreshold,
    AtThreshold,
    AboveThreshold
};

struct CodeConfiguration {
    std::string name;
    double amplification_factor;
    int distance;
    std::uint64_t physical_qubits;
    double overhead_factor;

    void validate() const {
        if (name.empty()) {
            throw std::invalid_argument(
                "Code name cannot be empty."
            );
        }

        if (
            !std::isfinite(amplification_factor) ||
            amplification_factor <= 0.0
        ) {
            throw std::invalid_argument(
                "Amplification factor must be positive."
            );
        }

        if (distance < 3 || distance % 2 == 0) {
            throw std::invalid_argument(
                "Code distance must be odd and at least 3."
            );
        }

        if (physical_qubits == 0) {
            throw std::invalid_argument(
                "Physical qubit count must be positive."
            );
        }

        if (
            !std::isfinite(overhead_factor) ||
            overhead_factor < 1.0
        ) {
            throw std::invalid_argument(
                "Overhead factor must be at least 1."
            );
        }
    }

    double threshold() const {
        return 1.0 / amplification_factor;
    }
};

struct LevelResult {
    int level;
    double logical_error_rate;
};

struct EvaluationResult {
    std::string code_name;
    double physical_error_rate;
    double threshold;
    double logical_error_rate;
    std::uint64_t estimated_physical_qubits;
    int levels;
    EvaluationStatus status;
    bool converged;
    std::vector<LevelResult> progression;
};

struct SimulationResult {
    std::uint64_t trials;
    std::uint64_t failures;
    double observed_error_rate;
    double theoretical_error_rate;
};

class RandomGenerator {
private:
    std::mt19937_64 engine;
    std::uniform_real_distribution<double> distribution;

public:
    explicit RandomGenerator(std::uint64_t seed)
        : engine(seed), distribution(0.0, 1.0) {}

    double next() {
        return distribution(engine);
    }
};

class ThresholdEngine {
private:
    CodeConfiguration configuration_;
    NoiseType noise_type_;

    static void validateProbability(
        double probability,
        const std::string& label
    ) {
        if (
            !std::isfinite(probability) ||
            probability < 0.0 ||
            probability > 1.0
        ) {
            throw std::invalid_argument(
                label + " must be between 0 and 1."
            );
        }
    }

    std::uint64_t estimateResources(int levels) const {
        long double estimate =
            configuration_.physical_qubits;

        for (int i = 0; i < levels; ++i) {
            estimate *= configuration_.overhead_factor;

            if (
                estimate >
                static_cast<long double>(
                    std::numeric_limits<std::uint64_t>::max()
                )
            ) {
                throw std::overflow_error(
                    "Physical resource estimate overflow."
                );
            }
        }

        return static_cast<std::uint64_t>(
            std::ceil(estimate)
        );
    }

public:
    explicit ThresholdEngine(
        CodeConfiguration configuration,
        NoiseType noise_type = NoiseType::Independent
    )
        : configuration_(std::move(configuration)),
          noise_type_(noise_type) {
        configuration_.validate();
    }

    EvaluationResult evaluate(
        double physical_error_rate,
        int levels
    ) const {

        validateProbability(
            physical_error_rate,
            "Physical error rate"
        );

        if (levels < 0 || levels > 30) {
            throw std::invalid_argument(
                "Levels must be between 0 and 30."
            );
        }

        const double threshold =
            configuration_.threshold();

        double probability = physical_error_rate;

        std::vector<LevelResult> progression;

        progression.push_back({
            0,
            probability
        });

        for (int level = 1; level <= levels; ++level) {
            probability =
                configuration_.amplification_factor *
                probability *
                probability;

            probability = std::min(1.0, probability);

            progression.push_back({
                level,
                probability
            });

            if (probability == 0.0) {
                break;
            }
        }

        EvaluationStatus status;

        if (physical_error_rate < threshold) {
            status = EvaluationStatus::BelowThreshold;
        } else if (physical_error_rate == threshold) {
            status = EvaluationStatus::AtThreshold;
        } else {
            status = EvaluationStatus::AboveThreshold;
        }

        const bool converged =
            status == EvaluationStatus::BelowThreshold &&
            probability < physical_error_rate;

        return {
            configuration_.name,
            physical_error_rate,
            threshold,
            probability,
            estimateResources(levels),
            levels,
            status,
            converged,
            progression
        };
    }

    int requiredLevels(
        double physical_error_rate,
        double target_error_rate,
        int maximum_levels = 30
    ) const {

        validateProbability(
            physical_error_rate,
            "Physical error rate"
        );

        validateProbability(
            target_error_rate,
            "Target error rate"
        );

        if (maximum_levels < 0 || maximum_levels > 30) {
            throw std::invalid_argument(
                "Invalid maximum levels."
            );
        }

        double probability = physical_error_rate;

        for (int level = 0; level <= maximum_levels; ++level) {
            if (probability <= target_error_rate) {
                return level;
            }

            probability = std::min(
                1.0,
                configuration_.amplification_factor *
                probability *
                probability
            );
        }

        return -1;
    }

    SimulationResult simulate(
        double physical_error_rate,
        std::uint64_t trials,
        std::uint64_t seed = 2026
    ) const {

        validateProbability(
            physical_error_rate,
            "Physical error rate"
        );

        if (trials == 0 || trials > 10000000) {
            throw std::invalid_argument(
                "Trials must be between 1 and 10000000."
            );
        }

        RandomGenerator random(seed);

        std::uint64_t failures = 0;

        // A five-component correction block fails when
        // two or more components experience independent errors.
        for (std::uint64_t trial = 0; trial < trials; ++trial) {
            int errors = 0;

            for (int component = 0; component < 5; ++component) {
                if (random.next() < physical_error_rate) {
                    ++errors;
                }
            }

            if (errors >= 2) {
                ++failures;
            }
        }

        const double q = physical_error_rate;

        const double theoretical =
            1.0 -
            std::pow(1.0 - q, 5) -
            5.0 * q * std::pow(1.0 - q, 4);

        return {
            trials,
            failures,
            static_cast<double>(failures) / trials,
            theoretical
        };
    }

    const CodeConfiguration& configuration() const {
        return configuration_;
    }
};

class ThresholdComparison {
private:
    std::vector<ThresholdEngine> engines_;

public:
    void add(const CodeConfiguration& configuration) {
        engines_.emplace_back(configuration);
    }

    std::vector<EvaluationResult> evaluateAll(
        double physical_error_rate,
        int levels
    ) const {

        std::vector<EvaluationResult> results;

        for (const auto& engine : engines_) {
            results.push_back(
                engine.evaluate(
                    physical_error_rate,
                    levels
                )
            );
        }

        std::sort(
            results.begin(),
            results.end(),
            [](const EvaluationResult& first,
               const EvaluationResult& second) {
                return first.logical_error_rate <
                       second.logical_error_rate;
            }
        );

        return results;
    }
};

std::string statusName(EvaluationStatus status) {
    switch (status) {
        case EvaluationStatus::BelowThreshold:
            return "BELOW_THRESHOLD";

        case EvaluationStatus::AtThreshold:
            return "AT_THRESHOLD";

        case EvaluationStatus::AboveThreshold:
            return "ABOVE_THRESHOLD";
    }

    return "UNKNOWN";
}

void printResult(const EvaluationResult& result) {
    std::cout << "\nCode: " << result.code_name << '\n';

    std::cout
        << "Physical error rate: "
        << result.physical_error_rate << '\n';

    std::cout
        << "Threshold: "
        << result.threshold << '\n';

    std::cout
        << "Status: "
        << statusName(result.status) << '\n';

    std::cout
        << "Logical error rate: "
        << result.logical_error_rate << '\n';

    std::cout
        << "Estimated physical qubits: "
        << result.estimated_physical_qubits << '\n';

    std::cout
        << "Converged: "
        << std::boolalpha
        << result.converged << '\n';

    std::cout << "\nError progression:\n";

    for (const auto& level : result.progression) {
        std::cout
            << "Level "
            << level.level
            << ": "
            << level.logical_error_rate
            << '\n';
    }
}

} // namespace quantum

int main() {
    try {
        using namespace quantum;

        std::cout << std::scientific
                  << std::setprecision(8);

        CodeConfiguration configuration{
            "Illustrative Concatenated Code",
            100.0,
            3,
            5,
            5.0
        };

        ThresholdEngine engine(configuration);

        const double physical_error_rate = 0.001;
        const double target_error_rate = 1e-12;
        const int levels = 3;

        const EvaluationResult result =
            engine.evaluate(
                physical_error_rate,
                levels
            );

        std::cout
            << "QUANTUM THRESHOLD THEOREM ENGINE\n"
            << "================================\n";

        printResult(result);

        const int required =
            engine.requiredLevels(
                physical_error_rate,
                target_error_rate
            );

        std::cout
            << "\nRequired levels for target "
            << target_error_rate
            << ": "
            << required
            << '\n';

        const SimulationResult simulation =
            engine.simulate(
                physical_error_rate,
                100000,
                2026
            );

        std::cout
            << "\nMONTE CARLO EXPERIMENT\n"
            << "======================\n";

        std::cout
            << "Trials: "
            << simulation.trials
            << '\n';

        std::cout
            << "Failures: "
            << simulation.failures
            << '\n';

        std::cout
            << "Observed error rate: "
            << simulation.observed_error_rate
            << '\n';

        std::cout
            << "Theoretical error rate: "
            << simulation.theoretical_error_rate
            << '\n';

        CodeConfiguration alternative{
            "Alternative Concatenated Construction",
            150.0,
            5,
            25,
            7.0
        };

        ThresholdComparison comparison;

        comparison.add(configuration);
        comparison.add(alternative);

        std::cout
            << "\nCODE CONSTRUCTION COMPARISON\n"
            << "============================\n";

        const auto comparisons =
            comparison.evaluateAll(
                physical_error_rate,
                levels
            );

        for (const auto& item : comparisons) {
            std::cout
                << item.code_name
                << " | Threshold: "
                << item.threshold
                << " | Logical error: "
                << item.logical_error_rate
                << '\n';
        }

        return 0;

    } catch (const std::exception& error) {
        std::cerr
            << "Execution error: "
            << error.what()
            << '\n';

        return 1;
    }
}
