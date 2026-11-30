import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.Random;

/**
 * End-to-end Quantum Machine Learning application.
 *
 * Java 17 enterprise-oriented implementation.
 *
 * Includes:
 * - Domain records
 * - Dataset validation
 * - Two-qubit statevector simulation
 * - Quantum feature encoding
 * - Variational circuit
 * - Entanglement
 * - Measurement
 * - Parameter-shift optimization
 * - Evaluation
 * - Model artifact persistence
 */

public class QMLProject {

    private static final double PI = Math.PI;
    private static final double SHIFT = PI / 2.0;
    private static final double LEARNING_RATE = 0.08;
    private static final int EPOCHS = 150;

    // ========================================================
    // Domain Types
    // ========================================================

    enum ExperimentStatus {
        CREATED,
        RUNNING,
        COMPLETED,
        FAILED
    }

    enum QuantumGate {
        RY,
        CNOT
    }

    record Configuration(
            int qubits,
            int epochs,
            double learningRate,
            long seed
    ) {
        Configuration {
            if (qubits != 2 || epochs <= 0 || learningRate <= 0) {
                throw new IllegalArgumentException(
                        "Invalid QML configuration."
                );
            }
        }

        static Configuration defaults() {
            return new Configuration(2, EPOCHS, LEARNING_RATE, 42);
        }
    }

    record Sample(double x1, double x2, int label) {

        Sample {
            if (!Double.isFinite(x1) ||
                    !Double.isFinite(x2) ||
                    x1 < 0 || x1 > 1 ||
                    x2 < 0 || x2 > 1) {
                throw new IllegalArgumentException(
                        "Features must be normalized to [0,1]."
                );
            }

            if (label != 0 && label != 1) {
                throw new IllegalArgumentException(
                        "Label must be binary."
                );
            }
        }

        double[] features() {
            return new double[]{x1, x2};
        }
    }

    record Evaluation(
            double accuracy,
            double loss,
            int sampleCount
    ) {}

    // ========================================================
    // Dataset Service
    // ========================================================

    static final class DatasetService {

        static List<Sample> xor() {
            return List.of(
                    new Sample(0, 0, 0),
                    new Sample(0, 1, 1),
                    new Sample(1, 0, 1),
                    new Sample(1, 1, 0)
            );
        }

        static void validate(List<Sample> samples) {
            if (samples == null || samples.isEmpty()) {
                throw new IllegalArgumentException(
                        "Training dataset cannot be empty."
                );
            }

            samples.forEach(Objects::requireNonNull);
        }
    }

    // ========================================================
    // Complex Number
    // ========================================================

    record Complex(double real, double imaginary) {

        Complex add(Complex other) {
            return new Complex(
                    real + other.real,
                    imaginary + other.imaginary
            );
        }

        Complex subtract(Complex other) {
            return new Complex(
                    real - other.real,
                    imaginary - other.imaginary
            );
        }

        Complex multiply(double scalar) {
            return new Complex(
                    real * scalar,
                    imaginary * scalar
            );
        }

        double magnitudeSquared() {
            return real * real + imaginary * imaginary;
        }
    }

    // ========================================================
    // Statevector Quantum Simulator
    // ========================================================

    static final class QuantumState {

        private final Complex[] amplitudes = {
                new Complex(1, 0),
                new Complex(0, 0),
                new Complex(0, 0),
                new Complex(0, 0)
        };

        void ry(int qubit, double theta) {
            if (qubit < 0 || qubit > 1) {
                throw new IllegalArgumentException("Invalid qubit.");
            }

            double c = Math.cos(theta / 2);
            double s = Math.sin(theta / 2);
            int bit = 1 << qubit;

            for (int i = 0; i < 4; i++) {
                if ((i & bit) != 0) {
                    continue;
                }

                int j = i | bit;

                Complex a = amplitudes[i];
                Complex b = amplitudes[j];

                amplitudes[i] = a.multiply(c).subtract(b.multiply(s));
                amplitudes[j] = a.multiply(s).add(b.multiply(c));
            }
        }

        void cnot(int control, int target) {
            if (control == target ||
                    control < 0 || control > 1 ||
                    target < 0 || target > 1) {
                throw new IllegalArgumentException("Invalid CNOT.");
            }

            for (int i = 0; i < 4; i++) {
                if ((i & (1 << control)) != 0) {
                    int j = i ^ (1 << target);

                    if (i < j) {
                        Complex temp = amplitudes[i];
                        amplitudes[i] = amplitudes[j];
                        amplitudes[j] = temp;
                    }
                }
            }
        }

        double expectationZZ() {
            double[] eigenvalues = {1, -1, -1, 1};
            double result = 0;

            for (int i = 0; i < 4; i++) {
                result += eigenvalues[i]
                        * amplitudes[i].magnitudeSquared();
            }

            return result;
        }
    }

    // ========================================================
    // Model Interface
    // ========================================================

    interface QuantumModel {
        double probability(double[] features);
        int predict(double[] features);
        Evaluation evaluate(List<Sample> samples);
    }

    // ========================================================
    // Variational Classifier
    // ========================================================

    static final class VariationalClassifier implements QuantumModel {

        private final Configuration configuration;
        private final double[] parameters = new double[2];
        private final List<Double> lossHistory = new ArrayList<>();

        private ExperimentStatus status = ExperimentStatus.CREATED;

        VariationalClassifier(Configuration configuration) {
            this.configuration = configuration;

            Random random = new Random(configuration.seed());

            for (int i = 0; i < parameters.length; i++) {
                parameters[i] = random.nextDouble() * 0.2 - 0.1;
            }
        }

        private static double sigmoid(double value) {
            value = Math.max(-30, Math.min(30, value));
            return 1.0 / (1.0 + Math.exp(-value));
        }

        double forward(double[] features, double[] theta) {
            if (features == null || features.length != 2) {
                throw new IllegalArgumentException(
                        "Exactly two features are required."
                );
            }

            QuantumState circuit = new QuantumState();

            // Encode classical input.
            circuit.ry(0, PI * features[0]);
            circuit.ry(1, PI * features[1]);

            // Trainable quantum operations.
            circuit.ry(0, theta[0]);
            circuit.ry(1, theta[1]);

            // Entanglement.
            circuit.cnot(0, 1);

            return circuit.expectationZZ();
        }

        @Override
        public double probability(double[] features) {
            return sigmoid(3.0 * forward(features, parameters));
        }

        @Override
        public int predict(double[] features) {
            return probability(features) >= 0.5 ? 1 : 0;
        }

        private double calculateLoss(List<Sample> samples) {
            double total = 0;
            double epsilon = 1e-12;

            for (Sample sample : samples) {
                double p = Math.max(
                        epsilon,
                        Math.min(1 - epsilon,
                                probability(sample.features()))
                );

                total -= sample.label() * Math.log(p)
                        + (1 - sample.label()) * Math.log(1 - p);
            }

            return total / samples.size();
        }

        private double[] parameterShiftGradient(List<Sample> samples) {
            double[] gradient = new double[2];

            for (Sample sample : samples) {
                double[] features = sample.features();

                double expectation = forward(features, parameters);
                double p = sigmoid(3.0 * expectation);

                double lossDerivative = 3.0 * (p - sample.label());

                for (int i = 0; i < 2; i++) {
                    double original = parameters[i];

                    parameters[i] = original + SHIFT;
                    double plus = forward(features, parameters);

                    parameters[i] = original - SHIFT;
                    double minus = forward(features, parameters);

                    parameters[i] = original;

                    gradient[i] += lossDerivative * (plus - minus) / 2;
                }
            }

            for (int i = 0; i < 2; i++) {
                gradient[i] /= samples.size();
            }

            return gradient;
        }

        void train(List<Sample> samples) {
            DatasetService.validate(samples);

            if (status == ExperimentStatus.RUNNING) {
                throw new IllegalStateException(
                        "Training is already running."
                );
            }

            status = ExperimentStatus.RUNNING;

            try {
                for (int epoch = 0;
                     epoch < configuration.epochs();
                     epoch++) {

                    double[] gradient =
                            parameterShiftGradient(samples);

                    for (int i = 0; i < 2; i++) {
                        parameters[i] -=
                                configuration.learningRate() * gradient[i];
                    }

                    double loss = calculateLoss(samples);

                    if (!Double.isFinite(loss)) {
                        throw new ArithmeticException(
                                "Non-finite optimization loss."
                        );
                    }

                    lossHistory.add(loss);

                    if (epoch % 25 == 0 ||
                            epoch == configuration.epochs() - 1) {
                        System.out.printf(
                                "Epoch %d | Loss %.6f%n",
                                epoch, loss
                        );
                    }
                }

                status = ExperimentStatus.COMPLETED;

            } catch (RuntimeException exception) {
                status = ExperimentStatus.FAILED;
                throw exception;
            }
        }

        @Override
        public Evaluation evaluate(List<Sample> samples) {
            DatasetService.validate(samples);

            long correct = samples.stream()
                    .filter(s -> predict(s.features()) == s.label())
                    .count();

            return new Evaluation(
                    (double) correct / samples.size(),
                    calculateLoss(samples),
                    samples.size()
            );
        }

        void save(Path path) throws IOException {
            String content = String.format(
                    java.util.Locale.ROOT,
                    "QML_MODEL_V1%n%.17g%n%.17g%n",
                    parameters[0],
                    parameters[1]
            );

            Files.writeString(
                    path,
                    content,
                    StandardCharsets.UTF_8
            );
        }

        void load(Path path) throws IOException {
            List<String> lines = Files.readAllLines(path);

            if (lines.size() != 3 ||
                    !lines.get(0).equals("QML_MODEL_V1")) {
                throw new IllegalArgumentException(
                        "Invalid model artifact."
                );
            }

            double first = Double.parseDouble(lines.get(1));
            double second = Double.parseDouble(lines.get(2));

            if (!Double.isFinite(first) ||
                    !Double.isFinite(second)) {
                throw new IllegalArgumentException(
                        "Invalid model parameters."
                );
            }

            parameters[0] = first;
            parameters[1] = second;
        }

        ExperimentStatus status() {
            return status;
        }
    }

    // ========================================================
    // Experiment Service
    // ========================================================

    static final class ExperimentService {

        private final VariationalClassifier model;
        private final List<Sample> dataset;

        ExperimentService(
                VariationalClassifier model,
                List<Sample> dataset
        ) {
            this.model = Objects.requireNonNull(model);
            this.dataset = List.copyOf(dataset);
        }

        Evaluation execute() {
            model.train(dataset);
            return model.evaluate(dataset);
        }
    }

    // ========================================================
    // Application Entry Point
    // ========================================================

    public static void main(String[] args) {

        try {
            Configuration configuration = Configuration.defaults();

            List<Sample> dataset = DatasetService.xor();

            VariationalClassifier model =
                    new VariationalClassifier(configuration);

            ExperimentService experiment =
                    new ExperimentService(model, dataset);

            System.out.println("QUANTUM MACHINE LEARNING EXPERIMENT");

            Evaluation metrics = experiment.execute();

            System.out.println("\nEVALUATION");
            System.out.println("Accuracy: " + metrics.accuracy());
            System.out.println("Loss: " + metrics.loss());
            System.out.println("Samples: " + metrics.sampleCount());

            System.out.println("\nPREDICTIONS");

            for (Sample sample : dataset) {
                System.out.printf(
                        "[%.1f, %.1f] Actual=%d Predicted=%d Probability=%.5f%n",
                        sample.x1(),
                        sample.x2(),
                        sample.label(),
                        model.predict(sample.features()),
                        model.probability(sample.features())
                );
            }

            Path modelPath = Path.of("qml_model_java.txt");

            model.save(modelPath);

            VariationalClassifier restored =
                    new VariationalClassifier(configuration);

            restored.load(modelPath);

            Evaluation restoredMetrics =
                    restored.evaluate(dataset);

            if (Math.abs(
                    restoredMetrics.accuracy() - metrics.accuracy()
            ) > 1e-12) {
                throw new IllegalStateException(
                        "Model restoration mismatch."
                );
            }

            System.out.println("\nMODEL RESTORATION VERIFIED");
            System.out.println("Experiment status: " + model.status());

        } catch (Exception exception) {
            System.err.println(
                    "QML EXECUTION FAILED: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
