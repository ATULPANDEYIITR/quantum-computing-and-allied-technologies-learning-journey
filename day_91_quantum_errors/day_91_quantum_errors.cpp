#include <iostream>
#include <vector>
#include <array>
#include <string>
#include <random>
#include <stdexcept>
#include <algorithm>
#include <numeric>
#include <iomanip>
#include <cstdint>

using namespace std;

/*
 * QUANTUM ERRORS: BIT-FLIP AND PHASE-FLIP
 *
 * Three-qubit quantum error correction engine.
 *
 * Implements:
 * 1. Pauli operators I, X, Y, Z.
 * 2. Independent bit and phase noise.
 * 3. Stabilizer syndrome measurement.
 * 4. Majority-vote error correction.
 * 5. Logical failure detection.
 * 6. Monte Carlo benchmarking.
 *
 * C++17 standard library only.
 */

enum class Pauli {
    I,
    X,
    Y,
    Z
};

enum class CodeType {
    BIT_FLIP,
    PHASE_FLIP
};

string toString(Pauli p) {
    switch (p) {
        case Pauli::I: return "I";
        case Pauli::X: return "X";
        case Pauli::Y: return "Y";
        case Pauli::Z: return "Z";
    }

    throw logic_error("Unknown Pauli operator.");
}

string toString(CodeType code) {
    return code == CodeType::BIT_FLIP
        ? "BIT_FLIP"
        : "PHASE_FLIP";
}

struct NoiseConfiguration {
    double bitFlipProbability;
    double phaseFlipProbability;

    NoiseConfiguration(double px, double pz)
        : bitFlipProbability(px),
          phaseFlipProbability(pz) {

        validate(px);
        validate(pz);
    }

    static void validate(double probability) {
        if (probability < 0.0 ||
            probability > 1.0) {
            throw invalid_argument(
                "Noise probability must be between 0 and 1."
            );
        }
    }
};

class QuantumRegister {
private:
    array<bool, 3> xErrors{};
    array<bool, 3> zErrors{};

public:
    void apply(size_t qubit, Pauli error) {
        if (qubit >= 3) {
            throw out_of_range("Invalid qubit index.");
        }

        if (error == Pauli::X || error == Pauli::Y) {
            xErrors[qubit] = !xErrors[qubit];
        }

        if (error == Pauli::Z || error == Pauli::Y) {
            zErrors[qubit] = !zErrors[qubit];
        }
    }

    const array<bool, 3>& getXErrors() const {
        return xErrors;
    }

    const array<bool, 3>& getZErrors() const {
        return zErrors;
    }

    void correct(size_t qubit, CodeType code) {
        if (qubit >= 3) {
            throw out_of_range("Invalid correction index.");
        }

        if (code == CodeType::BIT_FLIP) {
            xErrors[qubit] = !xErrors[qubit];
        } else {
            zErrors[qubit] = !zErrors[qubit];
        }
    }

    bool hasLogicalError(CodeType code) const {
        const auto& errors =
            code == CodeType::BIT_FLIP
            ? xErrors
            : zErrors;

        const int parity = accumulate(
            errors.begin(),
            errors.end(),
            0
        );

        return parity % 2 != 0;
    }

    array<string, 3> describe() const {
        array<string, 3> result{};

        for (size_t i = 0; i < 3; ++i) {
            if (xErrors[i] && zErrors[i]) {
                result[i] = "Y";
            } else if (xErrors[i]) {
                result[i] = "X";
            } else if (zErrors[i]) {
                result[i] = "Z";
            } else {
                result[i] = "I";
            }
        }

        return result;
    }
};

struct Syndrome {
    int first;
    int second;

    bool empty() const {
        return first == 0 && second == 0;
    }

    string toString() const {
        return "(" + std::to_string(first) +
               ", " + std::to_string(second) + ")";
    }
};

class NoiseChannel {
private:
    NoiseConfiguration configuration;
    mt19937_64 generator;
    uniform_real_distribution<double> distribution;

public:
    NoiseChannel(
        NoiseConfiguration config,
        uint64_t seed = 2026
    )
        : configuration(config),
          generator(seed),
          distribution(0.0, 1.0) {}

    vector<pair<size_t, Pauli>> inject(
        QuantumRegister& reg
    ) {
        vector<pair<size_t, Pauli>> events;

        for (size_t i = 0; i < 3; ++i) {
            const bool x =
                distribution(generator) <
                configuration.bitFlipProbability;

            const bool z =
                distribution(generator) <
                configuration.phaseFlipProbability;

            Pauli error = Pauli::I;

            if (x && z) {
                error = Pauli::Y;
            } else if (x) {
                error = Pauli::X;
            } else if (z) {
                error = Pauli::Z;
            }

            reg.apply(i, error);

            if (error != Pauli::I) {
                events.emplace_back(i, error);
            }
        }

        return events;
    }
};

class StabilizerDecoder {
private:
    CodeType codeType;

public:
    explicit StabilizerDecoder(CodeType type)
        : codeType(type) {}

    Syndrome measure(
        const QuantumRegister& reg
    ) const {
        const auto& errors =
            codeType == CodeType::BIT_FLIP
            ? reg.getXErrors()
            : reg.getZErrors();

        return {
            static_cast<int>(errors[0] ^ errors[1]),
            static_cast<int>(errors[1] ^ errors[2])
        };
    }

    static int decode(const Syndrome& syndrome) {
        if (syndrome.first == 0 &&
            syndrome.second == 0) {
            return -1;
        }

        if (syndrome.first == 1 &&
            syndrome.second == 0) {
            return 0;
        }

        if (syndrome.first == 1 &&
            syndrome.second == 1) {
            return 1;
        }

        if (syndrome.first == 0 &&
            syndrome.second == 1) {
            return 2;
        }

        throw invalid_argument("Invalid syndrome.");
    }

    int recover(
        QuantumRegister& reg
    ) const {
        const Syndrome syndrome = measure(reg);

        const int qubit = decode(syndrome);

        if (qubit >= 0) {
            reg.correct(
                static_cast<size_t>(qubit),
                codeType
            );
        }

        return qubit;
    }
};

struct ExperimentStatistics {
    uint64_t total = 0;
    uint64_t detected = 0;
    uint64_t corrected = 0;
    uint64_t failures = 0;

    void report() const {
        cout << "\nEXPERIMENT STATISTICS\n";
        cout << "Total: " << total << '\n';
        cout << "Detected: " << detected << '\n';
        cout << "Corrected: " << corrected << '\n';
        cout << "Logical failures: " << failures << '\n';

        if (total > 0) {
            cout << fixed << setprecision(5)
                 << "Logical failure rate: "
                 << static_cast<double>(failures) / total
                 << '\n';
        }
    }
};

class GovernanceEngine {
private:
    NoiseChannel channel;
    ExperimentStatistics statistics;

public:
    explicit GovernanceEngine(
        NoiseConfiguration configuration
    )
        : channel(configuration) {}

    void execute(CodeType type, bool verbose = true) {
        QuantumRegister reg;

        const auto events = channel.inject(reg);

        StabilizerDecoder decoder(type);

        const Syndrome syndrome = decoder.measure(reg);

        const bool detected = !syndrome.empty();

        const int correctedQubit = decoder.recover(reg);

        const bool failed = reg.hasLogicalError(type);

        statistics.total++;

        if (detected) {
            statistics.detected++;
        }

        if (detected && !failed) {
            statistics.corrected++;
        }

        if (failed) {
            statistics.failures++;
        }

        if (verbose) {
            cout << "\nCode: " << toString(type) << '\n';

            cout << "Injected errors: ";

            if (events.empty()) {
                cout << "None";
            }

            for (const auto& event : events) {
                cout << "Q" << event.first
                     << "=" << toString(event.second)
                     << " ";
            }

            cout << "\nSyndrome: " << syndrome.toString();

            if (correctedQubit >= 0) {
                cout << "\nCorrected qubit: "
                     << correctedQubit;
            } else {
                cout << "\nNo correction required.";
            }

            cout << "\nResidual operators: ";

            for (const auto& error : reg.describe()) {
                cout << error << " ";
            }

            cout << "\nLogical failure: "
                 << (failed ? "YES" : "NO")
                 << '\n';
        }
    }

    void benchmark(
        CodeType type,
        uint64_t repetitions
    ) {
        if (repetitions == 0 ||
            repetitions > 10000000) {
            throw invalid_argument(
                "Benchmark repetitions outside allowed range."
            );
        }

        for (uint64_t i = 0; i < repetitions; ++i) {
            execute(type, false);
        }
    }

    const ExperimentStatistics& getStatistics() const {
        return statistics;
    }
};

void verifySingleErrorCorrection() {
    for (int qubit = 0; qubit < 3; ++qubit) {
        QuantumRegister reg;
        reg.apply(qubit, Pauli::X);

        StabilizerDecoder decoder(CodeType::BIT_FLIP);
        decoder.recover(reg);

        if (reg.hasLogicalError(CodeType::BIT_FLIP)) {
            throw runtime_error(
                "Single bit-flip correction failed."
            );
        }
    }

    for (int qubit = 0; qubit < 3; ++qubit) {
        QuantumRegister reg;
        reg.apply(qubit, Pauli::Z);

        StabilizerDecoder decoder(CodeType::PHASE_FLIP);
        decoder.recover(reg);

        if (reg.hasLogicalError(CodeType::PHASE_FLIP)) {
            throw runtime_error(
                "Single phase-flip correction failed."
            );
        }
    }

    cout << "Single-error correction tests passed.\n";
}

void demonstrateDoubleError() {
    QuantumRegister reg;

    reg.apply(0, Pauli::X);
    reg.apply(1, Pauli::X);

    StabilizerDecoder decoder(CodeType::BIT_FLIP);

    cout << "\nDOUBLE BIT-FLIP TEST\n";

    cout << "Initial errors: ";

    for (const auto& error : reg.describe()) {
        cout << error << " ";
    }

    cout << "\nSyndrome: "
         << decoder.measure(reg).toString();

    decoder.recover(reg);

    cout << "\nResidual errors: ";

    for (const auto& error : reg.describe()) {
        cout << error << " ";
    }

    cout << "\nLogical failure: "
         << (reg.hasLogicalError(CodeType::BIT_FLIP)
             ? "YES"
             : "NO")
         << '\n';
}

int main() {
    try {
        cout << "QUANTUM ERROR-CORRECTION ENGINE\n";

        verifySingleErrorCorrection();

        QuantumRegister basic;

        basic.apply(0, Pauli::X);
        basic.apply(1, Pauli::Z);
        basic.apply(2, Pauli::Y);

        cout << "\nCOMBINED PAULI ERRORS\n";

        for (const auto& error : basic.describe()) {
            cout << error << " ";
        }

        cout << '\n';

        demonstrateDoubleError();

        cout << "\nMONTE CARLO BIT-FLIP EXPERIMENT\n";

        NoiseConfiguration configuration(
            0.05,
            0.03
        );

        GovernanceEngine engine(configuration);

        engine.execute(CodeType::BIT_FLIP);
        engine.execute(CodeType::PHASE_FLIP);

        engine.benchmark(CodeType::BIT_FLIP, 10000);

        engine.getStatistics().report();

    } catch (const exception& error) {
        cerr << "Execution error: "
             << error.what() << '\n';

        return 1;
    }

    return 0;
}
