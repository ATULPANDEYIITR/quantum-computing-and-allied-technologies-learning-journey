#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <exception>
#include <iomanip>
#include <iostream>
#include <map>
#include <numeric>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

// ============================================================
// CLASSICAL VS QUANTUM ERROR CORRECTION
// C++17 GOVERNANCE AND RECOVERY ENGINE
// ============================================================

enum class ErrorType {
    None,
    X,
    Y,
    Z
};

enum class CodeType {
    ClassicalRepetition,
    QuantumBitFlip,
    QuantumPhaseFlip,
    QuantumCSS
};

enum class RecoveryStatus {
    NoError,
    Corrected,
    Uncorrectable
};

struct Syndrome {
    int first = 0;
    int second = 0;

    bool operator==(const Syndrome& other) const {
        return first == other.first &&
               second == other.second;
    }
};

struct PauliError {
    ErrorType type;
    int qubit;
};

struct RecoveryResult {
    RecoveryStatus status;
    Syndrome bitSyndrome;
    Syndrome phaseSyndrome;
    vector<string> operations;
    string explanation;
};

// ============================================================
// VALIDATION
// ============================================================

void validateProbability(double probability) {
    if (!isfinite(probability) ||
        probability < 0.0 ||
        probability > 1.0) {
        throw invalid_argument("Probability must be in [0,1].");
    }
}

void validateQubit(int qubit) {
    if (qubit < 0 || qubit > 2) {
        throw invalid_argument("Qubit must be 0, 1, or 2.");
    }
}

string errorName(ErrorType error) {
    switch (error) {
        case ErrorType::None: return "I";
        case ErrorType::X: return "X";
        case ErrorType::Y: return "Y";
        case ErrorType::Z: return "Z";
    }

    throw logic_error("Unknown error.");
}

// ============================================================
// CLASSICAL REPETITION CODE
// ============================================================

class ClassicalRepetitionCode {
public:
    using Word = array<int, 3>;

    static Word encode(int bit) {
        if (bit != 0 && bit != 1) {
            throw invalid_argument("Logical bit must be 0 or 1.");
        }

        return {bit, bit, bit};
    }

    static Word introduceErrors(
        const Word& original,
        const vector<int>& positions
    ) {
        validateWord(original);

        Word received = original;

        for (int position : positions) {
            if (position < 0 || position >= 3) {
                throw invalid_argument("Invalid error position.");
            }

            received[position] ^= 1;
        }

        return received;
    }

    static Syndrome calculateSyndrome(const Word& word) {
        validateWord(word);

        return {
            word[0] ^ word[1],
            word[1] ^ word[2]
        };
    }

    static RecoveryResult decode(const Word& received) {
        validateWord(received);

        Syndrome syndrome = calculateSyndrome(received);
        Word corrected = received;

        if (syndrome == Syndrome{1, 0}) {
            corrected[0] ^= 1;
        } else if (syndrome == Syndrome{1, 1}) {
            corrected[1] ^= 1;
        } else if (syndrome == Syndrome{0, 1}) {
            corrected[2] ^= 1;
        }

        bool noError = syndrome == Syndrome{0, 0};

        return {
            noError ? RecoveryStatus::NoError :
                      RecoveryStatus::Corrected,
            syndrome,
            {},
            {
                "Received: " + wordString(received),
                "Recovered: " + wordString(corrected)
            },
            "Majority-equivalent syndrome decoding."
        };
    }

    static double successProbability(double p) {
        validateProbability(p);

        return pow(1.0 - p, 3) +
               3.0 * p * pow(1.0 - p, 2);
    }

    static int decodeLogicalBit(const Word& word) {
        validateWord(word);

        return word[0];
    }

    static string wordString(const Word& word) {
        string output;

        for (int bit : word) {
            output += to_string(bit);
        }

        return output;
    }

private:
    static void validateWord(const Word& word) {
        for (int bit : word) {
            if (bit != 0 && bit != 1) {
                throw invalid_argument("Non-binary codeword.");
            }
        }
    }
};

// ============================================================
// QUANTUM ERROR CLASSIFICATION
// ============================================================

class PauliErrorModel {
public:
    static bool hasBitComponent(ErrorType type) {
        return type == ErrorType::X ||
               type == ErrorType::Y;
    }

    static bool hasPhaseComponent(ErrorType type) {
        return type == ErrorType::Z ||
               type == ErrorType::Y;
    }

    static void validate(const PauliError& error) {
        validateQubit(error.qubit);
    }
};

// ============================================================
// STABILIZER SYNDROME CALCULATION
// ============================================================

class StabilizerDecoder {
public:
    /*
     * Bit-flip code:
     * S1 = Z0 Z1
     * S2 = Z1 Z2
     *
     * These detect X components.
     */

    static Syndrome bitSyndrome(const PauliError& error) {
        PauliErrorModel::validate(error);

        if (!PauliErrorModel::hasBitComponent(error.type)) {
            return {0, 0};
        }

        if (error.qubit == 0) return {1, 0};
        if (error.qubit == 1) return {1, 1};

        return {0, 1};
    }

    /*
     * Phase-flip code:
     * S1 = X0 X1
     * S2 = X1 X2
     *
     * These detect Z components.
     */

    static Syndrome phaseSyndrome(const PauliError& error) {
        PauliErrorModel::validate(error);

        if (!PauliErrorModel::hasPhaseComponent(error.type)) {
            return {0, 0};
        }

        if (error.qubit == 0) return {1, 0};
        if (error.qubit == 1) return {1, 1};

        return {0, 1};
    }

    static int identifyQubit(const Syndrome& syndrome) {
        if (syndrome == Syndrome{0, 0}) return -1;
        if (syndrome == Syndrome{1, 0}) return 0;
        if (syndrome == Syndrome{1, 1}) return 1;
        if (syndrome == Syndrome{0, 1}) return 2;

        throw invalid_argument("Invalid syndrome.");
    }
};

// ============================================================
// CODE CAPABILITY AND RECOVERY ENGINE
// ============================================================

class QuantumRecoveryEngine {
public:
    explicit QuantumRecoveryEngine(CodeType code)
        : code_(code) {}

    RecoveryResult recover(const PauliError& error) const {
        PauliErrorModel::validate(error);

        Syndrome bit = StabilizerDecoder::bitSyndrome(error);
        Syndrome phase = StabilizerDecoder::phaseSyndrome(error);

        bool hasBit = PauliErrorModel::hasBitComponent(error.type);
        bool hasPhase = PauliErrorModel::hasPhaseComponent(error.type);

        if (error.type == ErrorType::None) {
            return {
                RecoveryStatus::NoError,
                bit,
                phase,
                {},
                "No physical Pauli error detected."
            };
        }

        vector<string> operations;

        switch (code_) {
            case CodeType::QuantumBitFlip:
                if (hasPhase) {
                    return failure(bit, phase);
                }

                operations.push_back(
                    "Apply X to qubit " +
                    to_string(StabilizerDecoder::identifyQubit(bit))
                );
                break;

            case CodeType::QuantumPhaseFlip:
                if (hasBit) {
                    return failure(bit, phase);
                }

                operations.push_back(
                    "Apply Z to qubit " +
                    to_string(StabilizerDecoder::identifyQubit(phase))
                );
                break;

            case CodeType::QuantumCSS:
                if (hasBit) {
                    operations.push_back(
                        "Apply X to qubit " +
                        to_string(StabilizerDecoder::identifyQubit(bit))
                    );
                }

                if (hasPhase) {
                    operations.push_back(
                        "Apply Z to qubit " +
                        to_string(StabilizerDecoder::identifyQubit(phase))
                    );
                }
                break;

            case CodeType::ClassicalRepetition:
                return failure(bit, phase);
        }

        return {
            RecoveryStatus::Corrected,
            bit,
            phase,
            operations,
            "Recovery selected from stabilizer syndrome information."
        };
    }

private:
    CodeType code_;

    static RecoveryResult failure(
        Syndrome bit,
        Syndrome phase
    ) {
        return {
            RecoveryStatus::Uncorrectable,
            bit,
            phase,
            {},
            "The selected code does not correct this error type."
        };
    }
};

// ============================================================
// EXPERIMENTAL NOISE MODEL
// ============================================================

class NoiseModel {
public:
    NoiseModel(double px, double py, double pz)
        : px_(px), py_(py), pz_(pz), generator_(42) {

        validateProbability(px);
        validateProbability(py);
        validateProbability(pz);

        if (px + py + pz > 1.0) {
            throw invalid_argument(
                "Total Pauli probability exceeds one."
            );
        }
    }

    PauliError sample(int qubit) {
        validateQubit(qubit);

        uniform_real_distribution<double> distribution(0.0, 1.0);
        double draw = distribution(generator_);

        if (draw < px_) {
            return {ErrorType::X, qubit};
        }

        if (draw < px_ + py_) {
            return {ErrorType::Y, qubit};
        }

        if (draw < px_ + py_ + pz_) {
            return {ErrorType::Z, qubit};
        }

        return {ErrorType::None, qubit};
    }

private:
    double px_;
    double py_;
    double pz_;
    mt19937 generator_;
};

// ============================================================
// BENCHMARKING
// ============================================================

struct Benchmark {
    size_t total = 0;
    size_t corrected = 0;
    size_t failed = 0;

    void record(RecoveryStatus status) {
        ++total;

        if (status == RecoveryStatus::Corrected ||
            status == RecoveryStatus::NoError) {
            ++corrected;
        } else {
            ++failed;
        }
    }

    double successRate() const {
        if (total == 0) return 0.0;

        return static_cast<double>(corrected) /
               static_cast<double>(total);
    }
};

// ============================================================
// OUTPUT UTILITIES
// ============================================================

string statusName(RecoveryStatus status) {
    switch (status) {
        case RecoveryStatus::NoError: return "NO_ERROR";
        case RecoveryStatus::Corrected: return "CORRECTED";
        case RecoveryStatus::Uncorrectable: return "UNCORRECTABLE";
    }

    return "UNKNOWN";
}

void printResult(
    const PauliError& error,
    const RecoveryResult& result
) {
    cout << "Error: " << errorName(error.type)
         << " on qubit " << error.qubit << '\n';

    cout << "Bit syndrome: "
         << result.bitSyndrome.first
         << result.bitSyndrome.second << '\n';

    cout << "Phase syndrome: "
         << result.phaseSyndrome.first
         << result.phaseSyndrome.second << '\n';

    cout << "Status: " << statusName(result.status) << '\n';

    for (const string& operation : result.operations) {
        cout << "  " << operation << '\n';
    }

    cout << "Explanation: " << result.explanation << "\n\n";
}

// ============================================================
// TESTS
// ============================================================

void runTests() {
    using Code = ClassicalRepetitionCode;

    if (Code::encode(0) != Code::Word{0, 0, 0}) {
        throw runtime_error("Classical encoding test failed.");
    }

    if (Code::encode(1) != Code::Word{1, 1, 1}) {
        throw runtime_error("Classical encoding test failed.");
    }

    for (int position = 0; position < 3; ++position) {
        auto encoded = Code::encode(1);

        auto received = Code::introduceErrors(
            encoded,
            {position}
        );

        auto decoded = Code::decode(received);

        if (Code::decodeLogicalBit(received) != 1 ||
            Code::decodeLogicalBit(
                Code::introduceErrors(
                    encoded,
                    {}
                )
            ) != 1 ||
            decoded.status != RecoveryStatus::Corrected) {
            throw runtime_error("Single-error test failed.");
        }
    }

    QuantumRecoveryEngine bitCode(CodeType::QuantumBitFlip);
    QuantumRecoveryEngine phaseCode(CodeType::QuantumPhaseFlip);
    QuantumRecoveryEngine cssCode(CodeType::QuantumCSS);

    for (int qubit = 0; qubit < 3; ++qubit) {
        auto xResult = bitCode.recover({ErrorType::X, qubit});
        auto zResult = phaseCode.recover({ErrorType::Z, qubit});
        auto yResult = cssCode.recover({ErrorType::Y, qubit});

        if (xResult.status != RecoveryStatus::Corrected ||
            zResult.status != RecoveryStatus::Corrected ||
            yResult.status != RecoveryStatus::Corrected) {
            throw runtime_error("Quantum correction test failed.");
        }
    }

    if (bitCode.recover({ErrorType::Z, 0}).status !=
        RecoveryStatus::Uncorrectable) {
        throw runtime_error("Bit-flip policy test failed.");
    }

    if (phaseCode.recover({ErrorType::X, 0}).status !=
        RecoveryStatus::Uncorrectable) {
        throw runtime_error("Phase-flip policy test failed.");
    }

    if (abs(Code::successProbability(0.0) - 1.0) > 1e-9) {
        throw runtime_error("Probability test failed.");
    }

    cout << "All C++17 tests passed.\n\n";
}

// ============================================================
// MAIN APPLICATION
// ============================================================

int main() {
    try {
        cout << "CLASSICAL VS QUANTUM ERROR CORRECTION\n";
        cout << string(65, '=') << "\n\n";

        runTests();

        cout << "CLASSICAL REPETITION CODE\n";
        cout << string(65, '-') << '\n';

        for (int bit = 0; bit <= 1; ++bit) {
            auto encoded = ClassicalRepetitionCode::encode(bit);

            for (int position = 0; position < 3; ++position) {
                auto received =
                    ClassicalRepetitionCode::introduceErrors(
                        encoded,
                        {position}
                    );

                auto result = ClassicalRepetitionCode::decode(received);

                cout << "Original=" << bit
                     << " Received="
                     << ClassicalRepetitionCode::wordString(received)
                     << " Syndrome="
                     << result.bitSyndrome.first
                     << result.bitSyndrome.second
                     << " Status="
                     << statusName(result.status)
                     << '\n';
            }
        }

        cout << "\nQUANTUM ERROR RECOVERY ENGINE\n";
        cout << string(65, '-') << '\n';

        QuantumRecoveryEngine bitCode(CodeType::QuantumBitFlip);
        QuantumRecoveryEngine phaseCode(CodeType::QuantumPhaseFlip);
        QuantumRecoveryEngine cssCode(CodeType::QuantumCSS);

        for (int qubit = 0; qubit < 3; ++qubit) {
            printResult(
                {ErrorType::X, qubit},
                bitCode.recover({ErrorType::X, qubit})
            );

            printResult(
                {ErrorType::Z, qubit},
                phaseCode.recover({ErrorType::Z, qubit})
            );

            printResult(
                {ErrorType::Y, qubit},
                cssCode.recover({ErrorType::Y, qubit})
            );
        }

        cout << "CLASSICAL ERROR PROBABILITY ANALYSIS\n";
        cout << string(65, '-') << '\n';

        for (double p : {0.01, 0.05, 0.10, 0.20, 0.30}) {
            cout << fixed << setprecision(5)
                 << "Physical error probability: " << p
                 << " | Logical success probability: "
                 << ClassicalRepetitionCode::successProbability(p)
                 << '\n';
        }

        cout << "\nQUANTUM PAULI NOISE EXPERIMENT\n";
        cout << string(65, '-') << '\n';

        NoiseModel noise(0.05, 0.02, 0.05);
        Benchmark benchmark;

        for (int i = 0; i < 1000; ++i) {
            int qubit = i % 3;
            PauliError error = noise.sample(qubit);

            RecoveryResult result = cssCode.recover(error);

            benchmark.record(result.status);
        }

        cout << "Experiments: " << benchmark.total << '\n';
        cout << "Accepted recovery outcomes: "
             << benchmark.corrected << '\n';
        cout << "Uncorrectable outcomes: "
             << benchmark.failed << '\n';
        cout << "Single-qubit policy acceptance rate: "
             << fixed << setprecision(4)
             << benchmark.successRate() * 100.0
             << "%\n";

        cout << "\nExecution completed.\n";

    } catch (const exception& error) {
        cerr << "Execution error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
