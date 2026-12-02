#include <algorithm>
#include <array>
#include <cassert>
#include <cmath>
#include <complex>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <map>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * Three-Qubit Bit-Flip Quantum Error Correction
 *
 * State-vector representation:
 *   |psi> = sum(a[i] |i>)
 *
 * Logical codewords:
 *   |0L> = |000>
 *   |1L> = |111>
 *
 * Stabilizers:
 *   S1 = Z0 Z1
 *   S2 = Z1 Z2
 *
 * Corrects arbitrary single-qubit X errors.
 */

using Complex = std::complex<double>;
using State = std::array<Complex, 8>;

constexpr double EPSILON = 1e-9;
constexpr double INV_SQRT2 = 0.70710678118654752440;

enum class ErrorLocation {
    None,
    Qubit0,
    Qubit1,
    Qubit2,
    Multiple
};

struct LogicalState {
    Complex alpha;
    Complex beta;

    void validate() const {
        const double norm =
            std::norm(alpha) + std::norm(beta);

        if (!std::isfinite(norm) ||
            std::abs(norm - 1.0) > EPSILON) {
            throw std::invalid_argument(
                "Logical state must be normalized."
            );
        }
    }
};

struct Syndrome {
    int s1;
    int s2;

    bool operator==(const Syndrome& other) const {
        return s1 == other.s1 && s2 == other.s2;
    }
};

struct ExperimentResult {
    std::vector<int> physicalErrors;
    Syndrome syndrome;
    ErrorLocation detected;
    double fidelity;
    bool success;
};

class QuantumCircuit {
public:
    static void validate(const State& state) {
        double norm = 0;

        for (const auto& amplitude : state) {
            if (!std::isfinite(amplitude.real()) ||
                !std::isfinite(amplitude.imag())) {
                throw std::invalid_argument(
                    "Non-finite quantum amplitude."
                );
            }

            norm += std::norm(amplitude);
        }

        if (std::abs(norm - 1.0) > EPSILON) {
            throw std::invalid_argument(
                "Quantum state is not normalized."
            );
        }
    }

    static State encode(const LogicalState& logical) {
        logical.validate();

        State state{};

        state[0] = logical.alpha;
        state[7] = logical.beta;

        return state;
    }

    static State applyX(const State& state, int qubit) {
        validate(state);
        validateQubit(qubit);

        State output{};
        const int mask = 1 << (2 - qubit);

        for (int i = 0; i < 8; ++i) {
            output[i ^ mask] = state[i];
        }

        return output;
    }

    static State applyZ(const State& state, int qubit) {
        validate(state);
        validateQubit(qubit);

        State output = state;
        const int mask = 1 << (2 - qubit);

        for (int i = 0; i < 8; ++i) {
            if (i & mask) {
                output[i] *= -1.0;
            }
        }

        return output;
    }

    static State applyHadamard(
        const State& state,
        int qubit
    ) {
        validate(state);
        validateQubit(qubit);

        State output = state;
        const int mask = 1 << (2 - qubit);

        for (int i = 0; i < 8; ++i) {
            if ((i & mask) == 0) {
                const int j = i | mask;

                const Complex a = state[i];
                const Complex b = state[j];

                output[i] = (a + b) * INV_SQRT2;
                output[j] = (a - b) * INV_SQRT2;
            }
        }

        return output;
    }

    static State applyCNOT(
        const State& state,
        int control,
        int target
    ) {
        validate(state);
        validateQubit(control);
        validateQubit(target);

        if (control == target) {
            throw std::invalid_argument(
                "Control and target must differ."
            );
        }

        State output = state;

        const int controlMask = 1 << (2 - control);
        const int targetMask = 1 << (2 - target);

        for (int i = 0; i < 8; ++i) {
            if ((i & controlMask) &&
                !(i & targetMask)) {

                const int j = i | targetMask;

                output[i] = state[j];
                output[j] = state[i];
            }
        }

        return output;
    }

private:
    static void validateQubit(int qubit) {
        if (qubit < 0 || qubit > 2) {
            throw std::invalid_argument(
                "Qubit index must be between 0 and 2."
            );
        }
    }
};

class SyndromeDecoder {
public:
    static Syndrome extract(const State& state) {
        QuantumCircuit::validate(state);

        // The error-free code state must lie in one
        // simultaneous stabilizer eigenspace.
        std::map<std::pair<int, int>, double> sectors;

        for (int index = 0; index < 8; ++index) {
            const double probability = std::norm(state[index]);

            if (probability < EPSILON) {
                continue;
            }

            const int q0 = (index >> 2) & 1;
            const int q1 = (index >> 1) & 1;
            const int q2 = index & 1;

            sectors[{q0 ^ q1, q1 ^ q2}] += probability;
        }

        if (sectors.size() != 1) {
            throw std::runtime_error(
                "State spans multiple syndrome sectors. "
                "Measurement is required."
            );
        }

        const auto& key = sectors.begin()->first;

        return {key.first, key.second};
    }

    static ErrorLocation decode(const Syndrome& syndrome) {
        if (syndrome.s1 == 0 && syndrome.s2 == 0) {
            return ErrorLocation::None;
        }

        if (syndrome.s1 == 1 && syndrome.s2 == 0) {
            return ErrorLocation::Qubit0;
        }

        if (syndrome.s1 == 1 && syndrome.s2 == 1) {
            return ErrorLocation::Qubit1;
        }

        if (syndrome.s1 == 0 && syndrome.s2 == 1) {
            return ErrorLocation::Qubit2;
        }

        throw std::invalid_argument("Invalid syndrome.");
    }
};

class RecoveryEngine {
public:
    static State correct(
        const State& corrupted,
        ErrorLocation error
    ) {
        switch (error) {
            case ErrorLocation::None:
                return corrupted;

            case ErrorLocation::Qubit0:
                return QuantumCircuit::applyX(corrupted, 0);

            case ErrorLocation::Qubit1:
                return QuantumCircuit::applyX(corrupted, 1);

            case ErrorLocation::Qubit2:
                return QuantumCircuit::applyX(corrupted, 2);

            case ErrorLocation::Multiple:
                throw std::runtime_error(
                    "Multiple errors are not guaranteed correctable."
                );
        }

        throw std::runtime_error("Unknown recovery operation.");
    }

    static double fidelity(
        const LogicalState& original,
        const State& recovered
    ) {
        QuantumCircuit::validate(recovered);

        const Complex overlap =
            std::conj(original.alpha) * recovered[0] +
            std::conj(original.beta) * recovered[7];

        return std::norm(overlap);
    }
};

class ExperimentEngine {
private:
    std::mt19937 generator;

public:
    explicit ExperimentEngine(std::uint32_t seed = 2026)
        : generator(seed) {}

    ExperimentResult execute(
        const LogicalState& logical,
        const std::vector<int>& errors
    ) {
        std::vector<int> sortedErrors = errors;

        std::sort(
            sortedErrors.begin(),
            sortedErrors.end()
        );

        if (std::adjacent_find(
                sortedErrors.begin(),
                sortedErrors.end()
            ) != sortedErrors.end()) {
            throw std::invalid_argument(
                "Duplicate error location."
            );
        }

        State encoded = QuantumCircuit::encode(logical);
        State corrupted = encoded;

        for (int qubit : errors) {
            corrupted = QuantumCircuit::applyX(
                corrupted,
                qubit
            );
        }

        const Syndrome syndrome =
            SyndromeDecoder::extract(corrupted);

        const ErrorLocation detected =
            SyndromeDecoder::decode(syndrome);

        const State recovered =
            RecoveryEngine::correct(corrupted, detected);

        const double fidelity =
            RecoveryEngine::fidelity(logical, recovered);

        return {
            errors,
            syndrome,
            detected,
            fidelity,
            std::abs(fidelity - 1.0) < EPSILON
        };
    }

    double theoreticalFailureProbability(double p) const {
        if (p < 0 || p > 1) {
            throw std::invalid_argument(
                "Probability must be between zero and one."
            );
        }

        return 3 * p * p * (1 - p) + p * p * p;
    }

    double monteCarlo(
        const LogicalState& logical,
        double p,
        int trials
    ) {
        if (p < 0 || p > 1 || trials <= 0) {
            throw std::invalid_argument(
                "Invalid Monte Carlo parameters."
            );
        }

        std::bernoulli_distribution errorDistribution(p);

        int failures = 0;

        for (int i = 0; i < trials; ++i) {
            std::vector<int> errors;

            for (int qubit = 0; qubit < 3; ++qubit) {
                if (errorDistribution(generator)) {
                    errors.push_back(qubit);
                }
            }

            const auto result = execute(logical, errors);

            if (!result.success) {
                ++failures;
            }
        }

        return static_cast<double>(failures) / trials;
    }
};

std::string errorName(ErrorLocation error) {
    switch (error) {
        case ErrorLocation::None: return "No error";
        case ErrorLocation::Qubit0: return "Qubit 0";
        case ErrorLocation::Qubit1: return "Qubit 1";
        case ErrorLocation::Qubit2: return "Qubit 2";
        case ErrorLocation::Multiple: return "Multiple";
    }

    return "Unknown";
}

void printResult(const ExperimentResult& result) {
    std::cout << "Physical errors: ";

    if (result.physicalErrors.empty()) {
        std::cout << "None";
    } else {
        for (int qubit : result.physicalErrors) {
            std::cout << qubit << " ";
        }
    }

    std::cout << "\nSyndrome: "
              << result.syndrome.s1
              << result.syndrome.s2
              << "\nDetected: "
              << errorName(result.detected)
              << "\nFidelity: "
              << std::fixed
              << std::setprecision(6)
              << result.fidelity
              << "\nRecovery: "
              << (result.success ? "SUCCESS" : "FAILURE")
              << "\n";
}

int main() {
    try {
        LogicalState logical{
            Complex(INV_SQRT2, 0),
            Complex(INV_SQRT2, 0)
        };

        ExperimentEngine engine(2026);

        std::cout
            << "THREE-QUBIT BIT-FLIP QUANTUM ERROR CORRECTION\n"
            << "=============================================\n";

        const std::vector<std::vector<int>> scenarios = {
            {},
            {0},
            {1},
            {2},
            {0, 1},
            {0, 1, 2}
        };

        for (const auto& errors : scenarios) {
            std::cout << "\nExperiment\n";

            printResult(
                engine.execute(logical, errors)
            );
        }

        const double p = 0.05;

        std::cout << "\nMonte Carlo Analysis\n";
        std::cout << "Physical error probability: " << p << "\n";

        const double observed =
            engine.monteCarlo(logical, p, 10000);

        std::cout << "Observed failure probability: "
                  << observed << "\n";

        std::cout << "Theoretical failure probability: "
                  << engine.theoreticalFailureProbability(p)
                  << "\n";

        // Validate correction of each individual physical error.
        for (int qubit = 0; qubit < 3; ++qubit) {
            const auto result = engine.execute(
                logical,
                {qubit}
            );

            assert(result.success);
        }

        // Validate failure to correct a two-qubit error.
        const auto doubleError = engine.execute(
            logical,
            {0, 1}
        );

        assert(!doubleError.success);

        // Validate state-preserving operations.
        State encoded = QuantumCircuit::encode(logical);
        State transformed = QuantumCircuit::applyX(encoded, 0);

        QuantumCircuit::validate(transformed);

        std::cout << "\nAll C++17 validation checks passed.\n";

        return 0;
    }
    catch (const std::exception& error) {
        std::cerr << "Execution error: "
                  << error.what() << "\n";

        return 1;
    }
}
