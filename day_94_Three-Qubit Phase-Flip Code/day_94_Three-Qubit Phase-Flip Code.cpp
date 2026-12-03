#include <algorithm>
#include <array>
#include <cmath>
#include <complex>
#include <iomanip>
#include <iostream>
#include <map>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

using Complex = std::complex<double>;

constexpr int QUBITS = 3;
constexpr int SIZE = 1 << QUBITS;
constexpr double EPSILON = 1e-10;

enum class ErrorType {
    None,
    PhaseFlip
};

struct Syndrome {
    int first;
    int second;

    Syndrome(int a, int b) : first(a), second(b) {
        if ((a != 0 && a != 1) ||
            (b != 0 && b != 1)) {
            throw std::invalid_argument("Invalid syndrome bits.");
        }
    }

    int errorPosition() const {
        static const std::map<std::pair<int, int>, int> decoder = {
            {{0, 0}, -1},
            {{1, 0}, 0},
            {{1, 1}, 1},
            {{0, 1}, 2}
        };

        return decoder.at({first, second});
    }

    std::string toString() const {
        return std::to_string(first) + std::to_string(second);
    }
};

class QuantumState {
private:
    std::array<Complex, SIZE> amplitudes{};

    static void validateQubit(int qubit) {
        if (qubit < 0 || qubit >= QUBITS) {
            throw std::out_of_range("Invalid qubit index.");
        }
    }

public:
    explicit QuantumState(
        const std::array<Complex, SIZE>& values
    ) : amplitudes(values) {
        normalize();
    }

    void normalize() {
        double normSquared = 0.0;

        for (const auto& amplitude : amplitudes) {
            normSquared += std::norm(amplitude);
        }

        if (normSquared < EPSILON) {
            throw std::runtime_error("Zero-norm quantum state.");
        }

        const double norm = std::sqrt(normSquared);

        for (auto& amplitude : amplitudes) {
            amplitude /= norm;
        }
    }

    void hadamard(int qubit) {
        validateQubit(qubit);

        const int mask = 1 << (2 - qubit);
        const double factor = 1.0 / std::sqrt(2.0);

        auto result = amplitudes;

        for (int i = 0; i < SIZE; ++i) {
            if ((i & mask) == 0) {
                const int j = i | mask;

                result[i] =
                    (amplitudes[i] + amplitudes[j]) * factor;

                result[j] =
                    (amplitudes[i] - amplitudes[j]) * factor;
            }
        }

        amplitudes = result;
    }

    void phaseFlip(int qubit) {
        validateQubit(qubit);

        const int mask = 1 << (2 - qubit);

        for (int i = 0; i < SIZE; ++i) {
            if (i & mask) {
                amplitudes[i] *= -1.0;
            }
        }
    }

    void cnot(int control, int target) {
        validateQubit(control);
        validateQubit(target);

        if (control == target) {
            throw std::invalid_argument(
                "Control and target must differ."
            );
        }

        const int controlMask = 1 << (2 - control);
        const int targetMask = 1 << (2 - target);

        std::array<Complex, SIZE> result{};

        for (int i = 0; i < SIZE; ++i) {
            const int destination =
                (i & controlMask) ? (i ^ targetMask) : i;

            result[destination] = amplitudes[i];
        }

        amplitudes = result;
    }

    double expectationXPair(int first, int second) const {
        validateQubit(first);
        validateQubit(second);

        if (first == second) {
            throw std::invalid_argument(
                "Stabilizer indices must differ."
            );
        }

        const int mask =
            (1 << (2 - first)) |
            (1 << (2 - second));

        Complex expectation = 0.0;

        for (int i = 0; i < SIZE; ++i) {
            expectation +=
                std::conj(amplitudes[i ^ mask]) * amplitudes[i];
        }

        return expectation.real();
    }

    int measureXPair(
        int first,
        int second,
        std::mt19937& engine
    ) {
        const double expectation =
            expectationXPair(first, second);

        const double probabilityNegative =
            std::clamp((1.0 - expectation) / 2.0, 0.0, 1.0);

        std::bernoulli_distribution distribution(
            probabilityNegative
        );

        const int outcome = distribution(engine);
        const int eigenvalue = outcome ? -1 : 1;

        const int mask =
            (1 << (2 - first)) |
            (1 << (2 - second));

        std::array<Complex, SIZE> result{};

        for (int i = 0; i < SIZE; ++i) {
            result[i] = (
                amplitudes[i] +
                eigenvalue * amplitudes[i ^ mask]
            ) / 2.0;
        }

        amplitudes = result;
        normalize();

        return outcome;
    }

    double fidelity(const QuantumState& reference) const {
        Complex overlap = 0.0;

        for (int i = 0; i < SIZE; ++i) {
            overlap +=
                std::conj(reference.amplitudes[i]) * amplitudes[i];
        }

        return std::min(1.0, std::norm(overlap));
    }
};

class PhaseFlipCode {
private:
    std::mt19937 engine;

public:
    explicit PhaseFlipCode(unsigned int seed = 2026)
        : engine(seed) {}

    QuantumState encode(Complex alpha, Complex beta) {
        const double norm = std::sqrt(
            std::norm(alpha) + std::norm(beta)
        );

        if (norm < EPSILON) {
            throw std::invalid_argument(
                "Logical state cannot be zero."
            );
        }

        alpha /= norm;
        beta /= norm;

        std::array<Complex, SIZE> initial{};

        initial[0] = alpha;
        initial[7] = beta;

        QuantumState state(initial);

        for (int qubit = 0; qubit < QUBITS; ++qubit) {
            state.hadamard(qubit);
        }

        return state;
    }

    Syndrome extractSyndrome(QuantumState& state) {
        const int first = state.measureXPair(0, 1, engine);
        const int second = state.measureXPair(1, 2, engine);

        return Syndrome(first, second);
    }

    int recover(QuantumState& state, const Syndrome& syndrome) {
        const int error = syndrome.errorPosition();

        if (error >= 0) {
            state.phaseFlip(error);
        }

        return error;
    }

    int correct(QuantumState& state, Syndrome& syndrome) {
        syndrome = extractSyndrome(state);
        return recover(state, syndrome);
    }

    std::vector<int> injectIndependentNoise(
        QuantumState& state,
        double probability
    ) {
        if (probability < 0.0 || probability > 1.0) {
            throw std::invalid_argument(
                "Invalid noise probability."
            );
        }

        std::vector<int> errors;
        std::bernoulli_distribution distribution(probability);

        for (int qubit = 0; qubit < QUBITS; ++qubit) {
            if (distribution(engine)) {
                state.phaseFlip(qubit);
                errors.push_back(qubit);
            }
        }

        return errors;
    }
};

struct ExperimentReport {
    int trials = 0;
    int correctable = 0;
    int uncorrectable = 0;

    double successRate() const {
        return trials == 0
            ? 0.0
            : static_cast<double>(correctable) / trials;
    }
};

class ExperimentRunner {
private:
    PhaseFlipCode code;
    double probability;

public:
    ExperimentRunner(double p, unsigned int seed)
        : code(seed), probability(p) {
        if (p < 0.0 || p > 1.0) {
            throw std::invalid_argument("Invalid probability.");
        }
    }

    ExperimentReport run(int trials) {
        if (trials <= 0) {
            throw std::invalid_argument(
                "Trials must be positive."
            );
        }

        const QuantumState reference = code.encode(
            Complex(1.0 / std::sqrt(2.0), 0),
            Complex(0, 1.0 / std::sqrt(2.0))
        );

        ExperimentReport report;
        report.trials = trials;

        for (int i = 0; i < trials; ++i) {
            QuantumState noisy = reference;

            const auto errors =
                code.injectIndependentNoise(noisy, probability);

            Syndrome syndrome(0, 0);
            code.correct(noisy, syndrome);

            const double fidelity = noisy.fidelity(reference);

            if (errors.size() <= 1 &&
                std::abs(fidelity - 1.0) < 1e-8) {
                ++report.correctable;
            } else {
                ++report.uncorrectable;
            }
        }

        return report;
    }
};

void demonstrateSingleErrors() {
    std::cout << "\nSINGLE-QUBIT ERROR TESTS\n";

    PhaseFlipCode code(100);
    const auto reference = code.encode(
        Complex(0.6, 0.2),
        Complex(0.4, std::sqrt(0.56))
    );

    for (int qubit = 0; qubit < QUBITS; ++qubit) {
        QuantumState corrupted = reference;
        corrupted.phaseFlip(qubit);

        Syndrome syndrome(0, 0);
        const int correction = code.correct(
            corrupted, syndrome
        );

        const double fidelity = corrupted.fidelity(reference);

        std::cout
            << "Error Z" << qubit
            << " | Syndrome " << syndrome.toString()
            << " | Correction Z" << correction
            << " | Fidelity " << fidelity << '\n';

        if (std::abs(fidelity - 1.0) > EPSILON) {
            throw std::runtime_error(
                "Single-error correction failed."
            );
        }
    }
}

void demonstrateDoubleError() {
    std::cout << "\nDOUBLE-ERROR TEST\n";

    PhaseFlipCode code(200);

    const auto reference = code.encode(
        Complex(1.0 / std::sqrt(2.0), 0),
        Complex(1.0 / std::sqrt(2.0), 0)
    );

    QuantumState corrupted = reference;

    corrupted.phaseFlip(0);
    corrupted.phaseFlip(1);

    Syndrome syndrome(0, 0);
    const int correction = code.correct(
        corrupted, syndrome
    );

    std::cout
        << "Injected errors: Z0 and Z1\n"
        << "Syndrome: " << syndrome.toString() << '\n'
        << "Correction position: " << correction << '\n'
        << "Fidelity: " << corrupted.fidelity(reference) << '\n';
}

void demonstrateNoise() {
    std::cout << "\nSTOCHASTIC NOISE EXPERIMENT\n";

    constexpr double probability = 0.1;
    constexpr int trials = 10000;

    ExperimentRunner runner(probability, 2026);
    const auto report = runner.run(trials);

    const double theoretical =
        std::pow(1.0 - probability, 3) +
        3.0 * probability *
        std::pow(1.0 - probability, 2);

    std::cout << std::fixed << std::setprecision(6)
              << "Trials: " << report.trials << '\n'
              << "Correctable: " << report.correctable << '\n'
              << "Uncorrectable: " << report.uncorrectable << '\n'
              << "Observed success rate: "
              << report.successRate() << '\n'
              << "Theoretical success probability: "
              << theoretical << '\n';
}

int main() {
    try {
        std::cout
            << "THREE-QUBIT PHASE-FLIP QUANTUM ERROR CORRECTION\n"
            << "================================================\n";

        demonstrateSingleErrors();
        demonstrateDoubleError();
        demonstrateNoise();

        std::cout << "\nAll single-error checks passed.\n";

        return 0;
    }
    catch (const std::exception& exception) {
        std::cerr << "Execution failed: "
                  << exception.what() << '\n';

        return 1;
    }
}
