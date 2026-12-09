#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * Quantum Error Correction Simulation
 *
 * Three-qubit bit-flip repetition code.
 *
 * Components:
 * 1. Logical-state encoding
 * 2. Physical noise channel
 * 3. Stabilizer measurements
 * 4. Syndrome decoding
 * 5. Correction engine
 * 6. Logical decoding
 * 7. Monte Carlo evaluation
 *
 * Compile:
 * g++ -std=c++17 -O2 -Wall -Wextra -pedantic qec.cpp -o qec
 */

namespace qec {

constexpr std::size_t QUBIT_COUNT = 3;

using Register = std::array<int, QUBIT_COUNT>;

enum class LogicalBit {
    Zero = 0,
    One = 1
};

enum class ErrorPosition {
    None = -1,
    Qubit0 = 0,
    Qubit1 = 1,
    Qubit2 = 2
};

struct Syndrome {
    int parity01;
    int parity12;
};

struct SimulationResult {
    LogicalBit original;
    Register encoded;
    Register noisy;
    Register corrected;
    Syndrome syndrome;
    std::vector<std::size_t> actualErrors;
    ErrorPosition correction;
    LogicalBit decoded;
    bool success;
};

struct ExperimentReport {
    std::uint64_t trials;
    std::uint64_t failures;
    std::uint64_t corrections;
    double physicalErrorRate;
    double observedLogicalErrorRate;
    double theoreticalLogicalErrorRate;
};

int toInt(LogicalBit bit) {
    return static_cast<int>(bit);
}

void validateBit(int bit) {
    if (bit != 0 && bit != 1) {
        throw std::invalid_argument("Bit must be zero or one.");
    }
}

void validateProbability(double probability) {
    if (!std::isfinite(probability) ||
        probability < 0.0 ||
        probability > 1.0) {
        throw std::invalid_argument(
            "Error probability must be between zero and one."
        );
    }
}

void validateTrials(std::uint64_t trials) {
    if (trials == 0) {
        throw std::invalid_argument("Trial count must be positive.");
    }
}

void validateRegister(const Register& qubits) {
    for (int bit : qubits) {
        validateBit(bit);
    }
}

class Encoder {
public:
    static Register encode(LogicalBit logical) {
        const int bit = toInt(logical);
        validateBit(bit);

        return {bit, bit, bit};
    }
};

class NoiseChannel {
private:
    std::mt19937_64 generator;
    std::uniform_real_distribution<double> distribution;

public:
    explicit NoiseChannel(std::uint64_t seed)
        : generator(seed),
          distribution(0.0, 1.0) {}

    std::vector<std::size_t> apply(
        Register& qubits,
        double probability
    ) {
        validateRegister(qubits);
        validateProbability(probability);

        std::vector<std::size_t> errors;

        for (std::size_t i = 0; i < QUBIT_COUNT; ++i) {
            if (distribution(generator) < probability) {
                qubits[i] ^= 1;
                errors.push_back(i);
            }
        }

        return errors;
    }
};

class Stabilizer {
public:
    /*
     * Z0Z1 and Z1Z2 parity checks.
     *
     * A zero syndrome indicates equal adjacent bits.
     */
    static Syndrome measure(const Register& qubits) {
        validateRegister(qubits);

        return {
            qubits[0] ^ qubits[1],
            qubits[1] ^ qubits[2]
        };
    }
};

class SyndromeDecoder {
public:
    static ErrorPosition identify(const Syndrome& syndrome) {
        if (syndrome.parity01 == 0 &&
            syndrome.parity12 == 0) {
            return ErrorPosition::None;
        }

        if (syndrome.parity01 == 1 &&
            syndrome.parity12 == 0) {
            return ErrorPosition::Qubit0;
        }

        if (syndrome.parity01 == 1 &&
            syndrome.parity12 == 1) {
            return ErrorPosition::Qubit1;
        }

        if (syndrome.parity01 == 0 &&
            syndrome.parity12 == 1) {
            return ErrorPosition::Qubit2;
        }

        throw std::invalid_argument("Invalid syndrome.");
    }
};

class CorrectionEngine {
public:
    static ErrorPosition correct(
        Register& qubits,
        const Syndrome& syndrome
    ) {
        validateRegister(qubits);

        const ErrorPosition position =
            SyndromeDecoder::identify(syndrome);

        const int index = static_cast<int>(position);

        if (index >= 0) {
            qubits[static_cast<std::size_t>(index)] ^= 1;
        }

        return position;
    }
};

class Decoder {
public:
    static LogicalBit decode(const Register& qubits) {
        validateRegister(qubits);

        const int ones = std::accumulate(
            qubits.begin(),
            qubits.end(),
            0
        );

        return ones >= 2
            ? LogicalBit::One
            : LogicalBit::Zero;
    }
};

class QECSystem {
private:
    NoiseChannel noise;

public:
    explicit QECSystem(std::uint64_t seed)
        : noise(seed) {}

    SimulationResult execute(
        LogicalBit logical,
        double probability
    ) {
        validateProbability(probability);

        Register encoded = Encoder::encode(logical);
        Register noisy = encoded;

        std::vector<std::size_t> errors =
            noise.apply(noisy, probability);

        const Syndrome syndrome =
            Stabilizer::measure(noisy);

        Register corrected = noisy;

        const ErrorPosition correction =
            CorrectionEngine::correct(
                corrected,
                syndrome
            );

        const LogicalBit decoded =
            Decoder::decode(corrected);

        return {
            logical,
            encoded,
            noisy,
            corrected,
            syndrome,
            errors,
            correction,
            decoded,
            decoded == logical
        };
    }
};

class ExperimentEngine {
public:
    static ExperimentReport run(
        std::uint64_t trials,
        double probability,
        std::uint64_t seed
    ) {
        validateTrials(trials);
        validateProbability(probability);

        QECSystem system(seed);

        std::uint64_t failures = 0;
        std::uint64_t corrections = 0;

        for (std::uint64_t i = 0; i < trials; ++i) {
            const auto result = system.execute(
                LogicalBit::Zero,
                probability
            );

            if (!result.success) {
                ++failures;
            }

            if (result.correction != ErrorPosition::None) {
                ++corrections;
            }
        }

        return {
            trials,
            failures,
            corrections,
            probability,
            static_cast<double>(failures) /
                static_cast<double>(trials),
            theoreticalErrorRate(probability)
        };
    }

    static double theoreticalErrorRate(double probability) {
        validateProbability(probability);

        return 3.0 * probability * probability
            - 2.0 * probability * probability * probability;
    }
};

std::string registerString(const Register& qubits) {
    std::string result;

    for (int bit : qubits) {
        result += std::to_string(bit);
    }

    return result;
}

std::string positionString(ErrorPosition position) {
    switch (position) {
        case ErrorPosition::None:
            return "None";
        case ErrorPosition::Qubit0:
            return "Qubit 0";
        case ErrorPosition::Qubit1:
            return "Qubit 1";
        case ErrorPosition::Qubit2:
            return "Qubit 2";
    }

    return "Invalid";
}

void printResult(const SimulationResult& result) {
    std::cout << "\nSingle simulation\n";
    std::cout << "--------------------------------\n";

    std::cout << "Encoded register: "
              << registerString(result.encoded) << '\n';

    std::cout << "Noisy register: "
              << registerString(result.noisy) << '\n';

    std::cout << "Actual errors: ";

    for (std::size_t position : result.actualErrors) {
        std::cout << position << ' ';
    }

    if (result.actualErrors.empty()) {
        std::cout << "None";
    }

    std::cout << '\n';

    std::cout << "Syndrome: ("
              << result.syndrome.parity01 << ", "
              << result.syndrome.parity12 << ")\n";

    std::cout << "Correction: "
              << positionString(result.correction) << '\n';

    std::cout << "Corrected register: "
              << registerString(result.corrected) << '\n';

    std::cout << "Decoded bit: "
              << toInt(result.decoded) << '\n';

    std::cout << "Success: "
              << std::boolalpha
              << result.success << '\n';
}

void printReport(const ExperimentReport& report) {
    std::cout << std::fixed << std::setprecision(6);

    std::cout << std::setw(12) << report.physicalErrorRate
              << std::setw(18) << report.observedLogicalErrorRate
              << std::setw(18) << report.theoreticalLogicalErrorRate
              << std::setw(15) << report.failures
              << '\n';
}

void runTests() {
    for (int position = 0; position < 3; ++position) {
        Register qubits = {0, 0, 0};
        qubits[static_cast<std::size_t>(position)] ^= 1;

        Syndrome syndrome = Stabilizer::measure(qubits);

        ErrorPosition identified =
            SyndromeDecoder::identify(syndrome);

        if (static_cast<int>(identified) != position) {
            throw std::runtime_error(
                "Single-error syndrome test failed."
            );
        }

        CorrectionEngine::correct(qubits, syndrome);

        if (qubits != Register{0, 0, 0}) {
            throw std::runtime_error(
                "Single-error correction test failed."
            );
        }
    }

    Register twoErrors = {1, 1, 0};

    const Syndrome syndrome = Stabilizer::measure(twoErrors);

    CorrectionEngine::correct(twoErrors, syndrome);

    if (Decoder::decode(twoErrors) != LogicalBit::One) {
        throw std::runtime_error(
            "Two-error limitation test failed."
        );
    }

    if (std::abs(
        ExperimentEngine::theoreticalErrorRate(0.1) - 0.028
    ) > 1e-12) {
        throw std::runtime_error(
            "Analytical probability test failed."
        );
    }

    QECSystem noNoise(42);

    const auto clean = noNoise.execute(
        LogicalBit::One,
        0.0
    );

    if (!clean.success) {
        throw std::runtime_error("Zero-noise test failed.");
    }

    QECSystem fullNoise(42);

    const auto corrupted = fullNoise.execute(
        LogicalBit::Zero,
        1.0
    );

    if (corrupted.success) {
        throw std::runtime_error("Full-noise test failed.");
    }

    std::cout << "All C++17 QEC tests passed.\n";
}

} // namespace qec

int main(int argc, char* argv[]) {
    try {
        std::uint64_t trials = 10000;
        double errorRate = 0.10;
        std::uint64_t seed = 42;

        if (argc > 1) {
            trials = std::stoull(argv[1]);
        }

        if (argc > 2) {
            errorRate = std::stod(argv[2]);
        }

        if (argc > 3) {
            seed = std::stoull(argv[3]);
        }

        if (argc > 4) {
            throw std::invalid_argument(
                "Usage: qec [trials] [error_rate] [seed]"
            );
        }

        qec::runTests();

        qec::QECSystem system(seed);

        const auto single = system.execute(
            qec::LogicalBit::Zero,
            errorRate
        );

        qec::printResult(single);

        std::cout << "\nMonte Carlo comparison\n";
        std::cout << "-----------------------------------------------------------\n";

        std::cout
            << std::setw(12) << "Physical"
            << std::setw(18) << "Observed"
            << std::setw(18) << "Theoretical"
            << std::setw(15) << "Failures"
            << '\n';

        const std::vector<double> probabilities = {
            0.001, 0.01, 0.05, 0.10, 0.15, 0.20, 0.30
        };

        for (std::size_t index = 0;
             index < probabilities.size();
             ++index) {
            const auto report = qec::ExperimentEngine::run(
                trials,
                probabilities[index],
                seed + index
            );

            qec::printReport(report);
        }

        return 0;

    } catch (const std::exception& exception) {
        std::cerr << "Simulation error: "
                  << exception.what() << '\n';

        return 1;
    }
}
