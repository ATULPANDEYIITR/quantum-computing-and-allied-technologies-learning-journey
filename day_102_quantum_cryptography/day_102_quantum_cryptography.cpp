#include <algorithm>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <random>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * Quantum Cryptography: BB84 Security and Key Distribution Engine
 *
 * C++17 implementation of:
 * - Quantum-state preparation model
 * - Random measurement bases
 * - Intercept-resend attack simulation
 * - Channel error injection
 * - Sifting and basis reconciliation
 * - QBER estimation
 * - Security policy evaluation
 * - Session state management
 * - Merge-like security decision: accept or abort key establishment
 *
 * The program is a classical educational model, not a quantum device.
 */

enum class Basis {
    Rectilinear,
    Diagonal
};

enum class SessionState {
    Created,
    Transmitting,
    Sifting,
    Verifying,
    Accepted,
    Aborted,
    Failed
};

enum class SecurityFailure {
    None,
    HighQBER,
    InsufficientSample,
    InsufficientKey,
    UnauthenticatedChannel
};

std::string toString(SessionState state) {
    switch (state) {
        case SessionState::Created: return "CREATED";
        case SessionState::Transmitting: return "TRANSMITTING";
        case SessionState::Sifting: return "SIFTING";
        case SessionState::Verifying: return "VERIFYING";
        case SessionState::Accepted: return "ACCEPTED";
        case SessionState::Aborted: return "ABORTED";
        case SessionState::Failed: return "FAILED";
    }

    throw std::logic_error("Unknown session state.");
}

std::string toString(SecurityFailure failure) {
    switch (failure) {
        case SecurityFailure::None: return "NONE";
        case SecurityFailure::HighQBER: return "HIGH_QBER";
        case SecurityFailure::InsufficientSample: return "INSUFFICIENT_SAMPLE";
        case SecurityFailure::InsufficientKey: return "INSUFFICIENT_KEY";
        case SecurityFailure::UnauthenticatedChannel:
            return "UNAUTHENTICATED_CHANNEL";
    }

    throw std::logic_error("Unknown security failure.");
}

struct ProtocolConfig {
    std::size_t transmissionCount = 10000;
    double channelNoise = 0.01;
    double eveProbability = 0.0;
    double qberThreshold = 0.11;
    double sampleFraction = 0.20;
    std::size_t minimumSample = 20;
    std::size_t minimumRemaining = 10;
    bool authenticatedChannel = true;
    std::uint32_t seed = 42;

    void validate() const {
        if (transmissionCount < 100 || transmissionCount > 1000000) {
            throw std::invalid_argument("Invalid transmission count.");
        }

        auto validProbability = [](double value) {
            return std::isfinite(value) && value >= 0.0 && value <= 1.0;
        };

        if (!validProbability(channelNoise) ||
            !validProbability(eveProbability) ||
            !validProbability(qberThreshold) ||
            !validProbability(sampleFraction)) {
            throw std::invalid_argument("Invalid probability parameter.");
        }

        if (sampleFraction == 0.0) {
            throw std::invalid_argument("Sample fraction cannot be zero.");
        }

        if (minimumSample < 10 || minimumRemaining == 0) {
            throw std::invalid_argument("Invalid minimum security parameters.");
        }
    }
};

struct Transmission {
    std::size_t index;
    int senderBit;
    Basis senderBasis;
    Basis receiverBasis;
    int receiverBit;
    bool intercepted;
};

struct SecurityDecision {
    bool eligible = false;
    SecurityFailure failure = SecurityFailure::None;
    double qber = 0.0;
    std::size_t sampleSize = 0;
    std::size_t errors = 0;
    std::size_t remainingBits = 0;
};

struct SessionReport {
    std::string sessionId;
    SessionState state;
    std::size_t transmitted = 0;
    std::size_t sifted = 0;
    std::size_t sampleSize = 0;
    std::size_t errors = 0;
    double qber = 0.0;
    std::size_t remainingBits = 0;
    std::size_t intercepted = 0;
    SecurityDecision decision;
};

class SecurityPolicy {
private:
    double threshold_;
    std::size_t minimumSample_;
    std::size_t minimumRemaining_;

public:
    SecurityPolicy(
        double threshold,
        std::size_t minimumSample,
        std::size_t minimumRemaining
    ) : threshold_(threshold),
        minimumSample_(minimumSample),
        minimumRemaining_(minimumRemaining) {

        if (!std::isfinite(threshold_) ||
            threshold_ < 0.0 || threshold_ > 1.0 ||
            minimumSample_ < 10 ||
            minimumRemaining_ == 0) {
            throw std::invalid_argument("Invalid security policy.");
        }
    }

    SecurityDecision evaluate(
        double qber,
        std::size_t sampleSize,
        std::size_t remainingBits,
        bool authenticated
    ) const {
        SecurityDecision result;

        result.qber = qber;
        result.sampleSize = sampleSize;
        result.remainingBits = remainingBits;

        if (!authenticated) {
            result.failure = SecurityFailure::UnauthenticatedChannel;
            return result;
        }

        if (sampleSize < minimumSample_) {
            result.failure = SecurityFailure::InsufficientSample;
            return result;
        }

        if (remainingBits < minimumRemaining_) {
            result.failure = SecurityFailure::InsufficientKey;
            return result;
        }

        if (qber > threshold_) {
            result.failure = SecurityFailure::HighQBER;
            return result;
        }

        result.eligible = true;
        result.failure = SecurityFailure::None;

        return result;
    }
};

class BB84Engine {
private:
    ProtocolConfig config_;
    SecurityPolicy policy_;
    std::mt19937 generator_;
    std::uniform_int_distribution<int> bitDistribution_{0, 1};
    std::uniform_real_distribution<double> probabilityDistribution_{0.0, 1.0};
    SessionState state_ = SessionState::Created;
    std::vector<Transmission> transmissions_;
    std::vector<std::size_t> siftedIndices_;

    std::string sessionId_;

    int randomBit() {
        return bitDistribution_(generator_);
    }

    Basis randomBasis() {
        return randomBit() == 0
            ? Basis::Rectilinear
            : Basis::Diagonal;
    }

    bool eventOccurs(double probability) {
        return probabilityDistribution_(generator_) < probability;
    }

    int measure(int bit, Basis prepared, Basis measured) {
        return prepared == measured ? bit : randomBit();
    }

    void transition(SessionState next) {
        bool valid = false;

        switch (state_) {
            case SessionState::Created:
                valid = next == SessionState::Transmitting;
                break;

            case SessionState::Transmitting:
                valid = next == SessionState::Sifting;
                break;

            case SessionState::Sifting:
                valid = next == SessionState::Verifying;
                break;

            case SessionState::Verifying:
                valid = next == SessionState::Accepted ||
                        next == SessionState::Aborted;
                break;

            default:
                valid = false;
        }

        if (!valid) {
            throw std::logic_error("Invalid protocol state transition.");
        }

        state_ = next;
    }

    void transmit() {
        transition(SessionState::Transmitting);

        transmissions_.reserve(config_.transmissionCount);

        for (std::size_t i = 0; i < config_.transmissionCount; ++i) {
            const int senderBit = randomBit();
            const Basis senderBasis = randomBasis();
            const Basis receiverBasis = randomBasis();

            int transmittedBit = senderBit;
            Basis transmittedBasis = senderBasis;
            bool intercepted = false;

            if (eventOccurs(config_.eveProbability)) {
                intercepted = true;

                const Basis eveBasis = randomBasis();

                transmittedBit = measure(
                    senderBit,
                    senderBasis,
                    eveBasis
                );

                transmittedBasis = eveBasis;
            }

            int receiverBit = measure(
                transmittedBit,
                transmittedBasis,
                receiverBasis
            );

            if (eventOccurs(config_.channelNoise)) {
                receiverBit ^= 1;
            }

            transmissions_.push_back({
                i,
                senderBit,
                senderBasis,
                receiverBasis,
                receiverBit,
                intercepted
            });
        }
    }

    void sift() {
        transition(SessionState::Sifting);

        for (std::size_t i = 0; i < transmissions_.size(); ++i) {
            const auto& transmission = transmissions_[i];

            if (transmission.senderBasis == transmission.receiverBasis) {
                siftedIndices_.push_back(i);
            }
        }

        if (siftedIndices_.size() <=
            config_.minimumSample + config_.minimumRemaining) {
            throw std::runtime_error("Insufficient sifted transmissions.");
        }
    }

    SessionReport verify() {
        transition(SessionState::Verifying);

        const std::size_t sampleSize = std::max(
            config_.minimumSample,
            static_cast<std::size_t>(
                std::ceil(
                    siftedIndices_.size() * config_.sampleFraction
                )
            )
        );

        if (sampleSize >= siftedIndices_.size()) {
            throw std::runtime_error("Insufficient undisclosed key bits.");
        }

        // Randomly select sample positions without replacement.
        std::vector<std::size_t> positions(siftedIndices_.size());

        std::iota(positions.begin(), positions.end(), 0);

        std::shuffle(
            positions.begin(),
            positions.end(),
            generator_
        );

        std::set<std::size_t> selected(
            positions.begin(),
            positions.begin() + static_cast<std::ptrdiff_t>(sampleSize)
        );

        std::size_t errors = 0;
        std::size_t intercepted = 0;

        for (const auto& transmission : transmissions_) {
            if (transmission.intercepted) {
                ++intercepted;
            }
        }

        for (std::size_t position : selected) {
            const auto& transmission =
                transmissions_[siftedIndices_[position]];

            if (transmission.senderBit != transmission.receiverBit) {
                ++errors;
            }
        }

        const double qber =
            static_cast<double>(errors) / sampleSize;

        const std::size_t remaining =
            siftedIndices_.size() - sampleSize;

        SecurityDecision decision = policy_.evaluate(
            qber,
            sampleSize,
            remaining,
            config_.authenticatedChannel
        );

        decision.errors = errors;

        transition(
            decision.eligible
                ? SessionState::Accepted
                : SessionState::Aborted
        );

        return {
            sessionId_,
            state_,
            transmissions_.size(),
            siftedIndices_.size(),
            sampleSize,
            errors,
            qber,
            decision.eligible ? remaining : 0,
            intercepted,
            decision
        };
    }

public:
    BB84Engine(
        ProtocolConfig config,
        SecurityPolicy policy
    )
        : config_(config),
          policy_(policy),
          generator_(config.seed),
          sessionId_("BB84-" + std::to_string(config.seed)) {

        config_.validate();
    }

    SessionReport execute() {
        if (state_ != SessionState::Created) {
            throw std::logic_error("Session cannot execute twice.");
        }

        try {
            transmit();
            sift();
            return verify();

        } catch (...) {
            state_ = SessionState::Failed;
            throw;
        }
    }
};

void printReport(const SessionReport& report) {
    std::cout << "\n========== BB84 SECURITY REPORT ==========\n";

    std::cout << "Session: " << report.sessionId << '\n';
    std::cout << "State: " << toString(report.state) << '\n';

    std::cout << "Transmitted bits: "
              << report.transmitted << '\n';

    std::cout << "Sifted bits: "
              << report.sifted << '\n';

    std::cout << "Verification sample: "
              << report.sampleSize << '\n';

    std::cout << "Errors: "
              << report.errors << '\n';

    std::cout << std::fixed << std::setprecision(4);

    std::cout << "QBER: "
              << report.qber * 100.0 << "%\n";

    std::cout << "Intercepted transmissions: "
              << report.intercepted << '\n';

    std::cout << "Usable demonstration bits: "
              << report.remainingBits << '\n';

    std::cout << "Security decision: "
              << toString(report.decision.failure) << '\n';

    std::cout << "==========================================\n";
}

void runTests() {
    SecurityPolicy policy(0.11, 20, 10);

    auto accepted = policy.evaluate(0.02, 100, 200, true);

    if (!accepted.eligible) {
        throw std::runtime_error("Clean-channel test failed.");
    }

    auto rejected = policy.evaluate(0.35, 100, 200, true);

    if (rejected.eligible ||
        rejected.failure != SecurityFailure::HighQBER) {
        throw std::runtime_error("High-QBER test failed.");
    }

    auto unauthenticated = policy.evaluate(0.0, 100, 200, false);

    if (unauthenticated.eligible) {
        throw std::runtime_error("Authentication test failed.");
    }

    ProtocolConfig config;
    config.transmissionCount = 10000;
    config.channelNoise = 0.0;
    config.eveProbability = 1.0;
    config.seed = 42;

    BB84Engine attack(config, policy);
    auto report = attack.execute();

    if (report.state != SessionState::Aborted ||
        report.qber < 0.10) {
        throw std::runtime_error("Intercept-resend test failed.");
    }

    std::cout << "All C++17 tests passed.\n";
}

int main(int argc, char* argv[]) {
    try {
        if (argc > 1 && std::string(argv[1]) == "--test") {
            runTests();
            return 0;
        }

        ProtocolConfig config;

        if (argc > 1) {
            config.transmissionCount =
                static_cast<std::size_t>(std::stoull(argv[1]));
        }

        if (argc > 2) {
            config.channelNoise = std::stod(argv[2]);
        }

        if (argc > 3) {
            config.eveProbability = std::stod(argv[3]);
        }

        config.validate();

        SecurityPolicy policy(
            config.qberThreshold,
            config.minimumSample,
            config.minimumRemaining
        );

        BB84Engine engine(config, policy);

        printReport(engine.execute());

        std::cout
            << "\nNote: Classical educational simulation only. "
            << "No finite-key security proof, authenticated "
            << "key exchange, error correction, or privacy "
            << "amplification is implemented.\n";

        return 0;

    } catch (const std::exception& error) {
        std::cerr << "ERROR: " << error.what() << '\n';
        return 1;
    }
}
