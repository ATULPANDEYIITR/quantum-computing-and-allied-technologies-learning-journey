#include <algorithm>
#include <array>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * End-to-end Quantum Machine Learning implementation.
 *
 * C++17 two-qubit variational quantum classifier.
 *
 * Components:
 * Dataset, statevector simulator, quantum gates,
 * entanglement, Pauli-Z measurement, parameter-shift
 * optimization, evaluation and prediction.
 */

namespace qml {

constexpr double PI = 3.14159265358979323846;
constexpr double SHIFT = PI / 2.0;
constexpr double LEARNING_RATE = 0.08;
constexpr int EPOCHS = 150;

using State = std::array<std::complex<double>, 4>;

struct Sample {
    std::array<double, 2> features;
    int label;
};

enum class Gate {
    RotationY,
    ControlledNot
};

struct Metrics {
    double accuracy;
    double loss;
    std::size_t samples;
};

// ------------------------------------------------------------
// Dataset
// ------------------------------------------------------------

class Dataset {
public:
    static std::vector<Sample> xorSamples() {
        return {
            {{0.0, 0.0}, 0},
            {{0.0, 1.0}, 1},
            {{1.0, 0.0}, 1},
            {{1.0, 1.0}, 0}
        };
    }

    static void validate(const std::vector<Sample>& samples) {
        if (samples.empty()) {
            throw std::invalid_argument("Dataset is empty.");
        }

        for (const auto& sample : samples) {
            if (sample.label != 0 && sample.label != 1) {
                throw std::invalid_argument("Invalid binary label.");
            }

            for (double x : sample.features) {
                if (!std::isfinite(x) || x < 0.0 || x > 1.0) {
                    throw std::invalid_argument(
                        "Features must be normalized to [0,1]."
                    );
                }
            }
        }
    }
};

// ------------------------------------------------------------
// Quantum Circuit
// ------------------------------------------------------------

class QuantumCircuit {
private:
    State state{};

public:
    QuantumCircuit() {
        state.fill({0.0, 0.0});
        state[0] = {1.0, 0.0};
    }

    void ry(int qubit, double theta) {
        if (qubit < 0 || qubit > 1) {
            throw std::invalid_argument("Invalid qubit.");
        }

        const double c = std::cos(theta / 2.0);
        const double s = std::sin(theta / 2.0);
        const int bit = 1 << qubit;

        for (int i = 0; i < 4; ++i) {
            if (i & bit) continue;

            const int j = i | bit;

            const auto a = state[i];
            const auto b = state[j];

            state[i] = c * a - s * b;
            state[j] = s * a + c * b;
        }
    }

    void cnot(int control, int target) {
        if (control == target ||
            control < 0 || control > 1 ||
            target < 0 || target > 1) {
            throw std::invalid_argument("Invalid CNOT.");
        }

        for (int i = 0; i < 4; ++i) {
            if (i & (1 << control)) {
                int j = i ^ (1 << target);

                if (i < j) {
                    std::swap(state[i], state[j]);
                }
            }
        }
    }

    double expectationZZ() const {
        const std::array<double, 4> eigenvalues{
            1.0, -1.0, -1.0, 1.0
        };

        double result = 0.0;

        for (int i = 0; i < 4; ++i) {
            result += eigenvalues[i] * std::norm(state[i]);
        }

        return result;
    }
};

// ------------------------------------------------------------
// Variational Quantum Classifier
// ------------------------------------------------------------

class QuantumClassifier {
private:
    std::array<double, 2> parameters;
    std::vector<double> history;

    static double sigmoid(double x) {
        x = std::clamp(x, -30.0, 30.0);
        return 1.0 / (1.0 + std::exp(-x));
    }

public:
    explicit QuantumClassifier(unsigned seed = 42) {
        std::mt19937 generator(seed);
        std::uniform_real_distribution<double> distribution(-0.1, 0.1);

        for (double& p : parameters) {
            p = distribution(generator);
        }
    }

    double forward(
        const std::array<double, 2>& features,
        const std::array<double, 2>& theta
    ) const {
        QuantumCircuit circuit;

        // Angle encoding.
        circuit.ry(0, PI * features[0]);
        circuit.ry(1, PI * features[1]);

        // Variational rotations.
        circuit.ry(0, theta[0]);
        circuit.ry(1, theta[1]);

        // Entanglement.
        circuit.cnot(0, 1);

        return circuit.expectationZZ();
    }

    double probability(const std::array<double, 2>& features) const {
        return sigmoid(3.0 * forward(features, parameters));
    }

    int predict(const std::array<double, 2>& features) const {
        return probability(features) >= 0.5 ? 1 : 0;
    }

    double loss(const std::vector<Sample>& samples) const {
        constexpr double epsilon = 1e-12;
        double total = 0.0;

        for (const auto& sample : samples) {
            const double p = std::clamp(
                probability(sample.features),
                epsilon,
                1.0 - epsilon
            );

            total -= sample.label * std::log(p)
                + (1 - sample.label) * std::log(1.0 - p);
        }

        return total / samples.size();
    }

    std::array<double, 2> calculateGradient(
        const std::vector<Sample>& samples
    ) {
        std::array<double, 2> gradient{0.0, 0.0};

        for (const auto& sample : samples) {
            const double z = forward(sample.features, parameters);
            const double p = sigmoid(3.0 * z);

            const double lossDerivative = 3.0 * (p - sample.label);

            for (int i = 0; i < 2; ++i) {
                const double original = parameters[i];

                parameters[i] = original + SHIFT;
                const double plus = forward(sample.features, parameters);

                parameters[i] = original - SHIFT;
                const double minus = forward(sample.features, parameters);

                parameters[i] = original;

                const double derivative = (plus - minus) / 2.0;

                gradient[i] += lossDerivative * derivative;
            }
        }

        for (double& g : gradient) {
            g /= samples.size();
        }

        return gradient;
    }

    void train(const std::vector<Sample>& samples) {
        Dataset::validate(samples);

        for (int epoch = 0; epoch < EPOCHS; ++epoch) {
            const auto gradient = calculateGradient(samples);

            for (int i = 0; i < 2; ++i) {
                parameters[i] -= LEARNING_RATE * gradient[i];
            }

            const double currentLoss = loss(samples);

            if (!std::isfinite(currentLoss)) {
                throw std::runtime_error("Optimization failed.");
            }

            history.push_back(currentLoss);

            if (epoch % 25 == 0 || epoch == EPOCHS - 1) {
                std::cout
                    << "Epoch " << epoch
                    << " | Loss " << std::fixed
                    << std::setprecision(6) << currentLoss
                    << '\n';
            }
        }
    }

    Metrics evaluate(const std::vector<Sample>& samples) const {
        Dataset::validate(samples);

        std::size_t correct = 0;

        for (const auto& sample : samples) {
            if (predict(sample.features) == sample.label) {
                ++correct;
            }
        }

        return {
            static_cast<double>(correct) / samples.size(),
            loss(samples),
            samples.size()
        };
    }

    void save(const std::string& filename) const {
        std::ofstream file(filename, std::ios::trunc);

        if (!file) {
            throw std::runtime_error("Unable to save model.");
        }

        file << std::setprecision(17)
             << "QML_MODEL_V1\n"
             << parameters[0] << '\n'
             << parameters[1] << '\n';

        if (!file.good()) {
            throw std::runtime_error("Model write failed.");
        }
    }

    void load(const std::string& filename) {
        std::ifstream file(filename);

        if (!file) {
            throw std::runtime_error("Unable to load model.");
        }

        std::string version;
        std::array<double, 2> loaded{};

        if (!(file >> version >> loaded[0] >> loaded[1]) ||
            version != "QML_MODEL_V1") {
            throw std::runtime_error("Invalid model artifact.");
        }

        for (double p : loaded) {
            if (!std::isfinite(p)) {
                throw std::runtime_error("Non-finite model parameter.");
            }
        }

        parameters = loaded;
    }
};

} // namespace qml

// ------------------------------------------------------------
// Application
// ------------------------------------------------------------

int main() {
    try {
        const auto samples = qml::Dataset::xorSamples();

        qml::QuantumClassifier model(42);

        std::cout << "QUANTUM MACHINE LEARNING EXPERIMENT\n\n";

        model.train(samples);

        const auto metrics = model.evaluate(samples);

        std::cout << "\nEVALUATION\n";
        std::cout << "Accuracy: " << metrics.accuracy << '\n';
        std::cout << "Loss: " << metrics.loss << '\n';
        std::cout << "Samples: " << metrics.samples << '\n';

        std::cout << "\nPREDICTIONS\n";

        for (const auto& sample : samples) {
            std::cout
                << sample.features[0] << ", "
                << sample.features[1]
                << " | Actual: " << sample.label
                << " | Predicted: " << model.predict(sample.features)
                << " | Probability: " << model.probability(sample.features)
                << '\n';
        }

        model.save("qml_model_cpp.txt");

        qml::QuantumClassifier restored;
        restored.load("qml_model_cpp.txt");

        const auto restoredMetrics = restored.evaluate(samples);

        if (restoredMetrics.accuracy != metrics.accuracy) {
            throw std::runtime_error("Model restoration mismatch.");
        }

        std::cout << "\nMODEL RESTORATION VERIFIED\n";

        return 0;

    } catch (const std::exception& error) {
        std::cerr << "QML ERROR: " << error.what() << '\n';
        return 1;
    }
}
