import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Random;

/*
 * Three-Qubit Phase-Flip Quantum Error-Correction System.
 *
 * Java 17.
 *
 * Provides:
 * - Complex-amplitude state-vector simulation.
 * - Three-qubit logical encoding.
 * - Hadamard and Pauli-Z operations.
 * - Stabilizer measurements.
 * - Syndrome decoding.
 * - Recovery services.
 * - Noise experiments.
 * - Immutable domain records.
 * - Validation and failure handling.
 */

public class PhaseFlipCode {

    private static final int QUBITS = 3;
    private static final int SIZE = 8;
    private static final double EPSILON = 1e-10;

    enum MeasurementOutcome {
        POSITIVE(0, 1),
        NEGATIVE(1, -1);

        private final int bit;
        private final int eigenvalue;

        MeasurementOutcome(int bit, int eigenvalue) {
            this.bit = bit;
            this.eigenvalue = eigenvalue;
        }

        int bit() {
            return bit;
        }

        int eigenvalue() {
            return eigenvalue;
        }

        static MeasurementOutcome fromBit(int bit) {
            return bit == 0 ? POSITIVE : NEGATIVE;
        }
    }

    record Syndrome(int first, int second) {

        Syndrome {
            if ((first != 0 && first != 1) ||
                (second != 0 && second != 1)) {
                throw new IllegalArgumentException(
                    "Syndrome values must be binary."
                );
            }
        }

        Integer errorPosition() {
            return switch (first * 2 + second) {
                case 0 -> null;
                case 2 -> 0;
                case 3 -> 1;
                case 1 -> 2;
                default -> throw new IllegalStateException(
                    "Unrecognized syndrome."
                );
            };
        }

        String binary() {
            return "" + first + second;
        }
    }

    record CorrectionResult(
        Syndrome syndrome,
        Integer correctedQubit,
        double fidelity
    ) {}

    record TrialResult(
        List<Integer> physicalErrors,
        Syndrome syndrome,
        double fidelity,
        boolean success
    ) {
        TrialResult {
            physicalErrors = List.copyOf(physicalErrors);
        }
    }

    record ExperimentReport(
        int trials,
        int correctable,
        int uncorrectable,
        double theoreticalSuccess
    ) {
        double observedSuccess() {
            return trials == 0
                ? 0.0
                : (double) correctable / trials;
        }
    }

    static final class Complex {

        final double real;
        final double imaginary;

        Complex(double real, double imaginary) {
            this.real = real;
            this.imaginary = imaginary;
        }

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

        Complex multiply(Complex other) {
            return new Complex(
                real * other.real - imaginary * other.imaginary,
                real * other.imaginary + imaginary * other.real
            );
        }

        Complex scale(double value) {
            return new Complex(
                real * value,
                imaginary * value
            );
        }

        Complex conjugate() {
            return new Complex(real, -imaginary);
        }

        double magnitudeSquared() {
            return real * real + imaginary * imaginary;
        }

        @Override
        public String toString() {
            return String.format(
                "(%.5f, %.5f)", real, imaginary
            );
        }
    }

    static final class QuantumState {

        private Complex[] amplitudes;

        QuantumState(Complex[] values) {
            if (values == null || values.length != SIZE) {
                throw new IllegalArgumentException(
                    "Exactly eight amplitudes are required."
                );
            }

            amplitudes = values.clone();

            normalize();
        }

        private void validateQubit(int qubit) {
            if (qubit < 0 || qubit >= QUBITS) {
                throw new IllegalArgumentException(
                    "Qubit index must be 0, 1, or 2."
                );
            }
        }

        void normalize() {
            double normSquared = 0;

            for (Complex amplitude : amplitudes) {
                if (amplitude == null ||
                    !Double.isFinite(amplitude.real) ||
                    !Double.isFinite(amplitude.imaginary)) {
                    throw new IllegalArgumentException(
                        "Invalid complex amplitude."
                    );
                }

                normSquared += amplitude.magnitudeSquared();
            }

            if (normSquared < EPSILON) {
                throw new IllegalStateException(
                    "Cannot normalize zero-norm state."
                );
            }

            double norm = Math.sqrt(normSquared);

            for (int i = 0; i < SIZE; i++) {
                amplitudes[i] = amplitudes[i].scale(1.0 / norm);
            }
        }

        QuantumState copy() {
            return new QuantumState(amplitudes);
        }

        void hadamard(int qubit) {
            validateQubit(qubit);

            int mask = 1 << (2 - qubit);
            double factor = 1.0 / Math.sqrt(2.0);

            Complex[] result = amplitudes.clone();

            for (int i = 0; i < SIZE; i++) {
                if ((i & mask) == 0) {
                    int j = i | mask;

                    Complex a = amplitudes[i];
                    Complex b = amplitudes[j];

                    result[i] = a.add(b).scale(factor);
                    result[j] = a.subtract(b).scale(factor);
                }
            }

            amplitudes = result;
        }

        void phaseFlip(int qubit) {
            validateQubit(qubit);

            int mask = 1 << (2 - qubit);

            for (int i = 0; i < SIZE; i++) {
                if ((i & mask) != 0) {
                    amplitudes[i] = amplitudes[i].scale(-1);
                }
            }
        }

        void cnot(int control, int target) {
            validateQubit(control);
            validateQubit(target);

            if (control == target) {
                throw new IllegalArgumentException(
                    "Control and target must differ."
                );
            }

            int controlMask = 1 << (2 - control);
            int targetMask = 1 << (2 - target);

            Complex[] result = new Complex[SIZE];

            for (int i = 0; i < SIZE; i++) {
                int destination = (i & controlMask) != 0
                    ? i ^ targetMask
                    : i;

                result[destination] = amplitudes[i];
            }

            amplitudes = result;
        }

        double expectationXPair(int first, int second) {
            validateQubit(first);
            validateQubit(second);

            if (first == second) {
                throw new IllegalArgumentException(
                    "Stabilizer indices must differ."
                );
            }

            int mask =
                (1 << (2 - first)) |
                (1 << (2 - second));

            double expectation = 0;

            for (int i = 0; i < SIZE; i++) {
                Complex product = amplitudes[i ^ mask]
                    .conjugate()
                    .multiply(amplitudes[i]);

                expectation += product.real;
            }

            return expectation;
        }

        MeasurementOutcome measureXPair(
            int first,
            int second,
            Random random
        ) {
            double expectation = expectationXPair(first, second);

            double probabilityNegative = Math.max(
                0,
                Math.min(1, (1 - expectation) / 2)
            );

            int bit = random.nextDouble() < probabilityNegative
                ? 1 : 0;

            MeasurementOutcome outcome =
                MeasurementOutcome.fromBit(bit);

            int mask =
                (1 << (2 - first)) |
                (1 << (2 - second));

            Complex[] result = new Complex[SIZE];

            for (int i = 0; i < SIZE; i++) {
                result[i] = amplitudes[i]
                    .add(
                        amplitudes[i ^ mask].scale(
                            outcome.eigenvalue()
                        )
                    )
                    .scale(0.5);
            }

            amplitudes = result;
            normalize();

            return outcome;
        }

        double fidelity(QuantumState reference) {
            Complex overlap = new Complex(0, 0);

            for (int i = 0; i < SIZE; i++) {
                overlap = overlap.add(
                    reference.amplitudes[i]
                        .conjugate()
                        .multiply(amplitudes[i])
                );
            }

            return Math.min(1, overlap.magnitudeSquared());
        }
    }

    interface NoiseModel {
        List<Integer> apply(
            QuantumState state,
            double probability,
            Random random
        );
    }

    static final class IndependentPhaseNoise
        implements NoiseModel {

        @Override
        public List<Integer> apply(
            QuantumState state,
            double probability,
            Random random
        ) {
            validateProbability(probability);

            List<Integer> errors = new ArrayList<>();

            for (int qubit = 0; qubit < QUBITS; qubit++) {
                if (random.nextDouble() < probability) {
                    state.phaseFlip(qubit);
                    errors.add(qubit);
                }
            }

            return List.copyOf(errors);
        }
    }

    static final class EncodingService {

        QuantumState encode(Complex alpha, Complex beta) {
            double norm = Math.sqrt(
                alpha.magnitudeSquared() +
                beta.magnitudeSquared()
            );

            if (norm < EPSILON) {
                throw new IllegalArgumentException(
                    "Invalid logical input."
                );
            }

            Complex[] initial = new Complex[SIZE];

            for (int i = 0; i < SIZE; i++) {
                initial[i] = new Complex(0, 0);
            }

            initial[0] = alpha.scale(1.0 / norm);
            initial[7] = beta.scale(1.0 / norm);

            QuantumState state = new QuantumState(initial);

            for (int qubit = 0; qubit < QUBITS; qubit++) {
                state.hadamard(qubit);
            }

            return state;
        }
    }

    static final class RecoveryService {

        private final Random random;

        private static final Map<String, Integer> DECODER = Map.of(
            "10", 0,
            "11", 1,
            "01", 2
        );

        RecoveryService(long seed) {
            random = new Random(seed);
        }

        Syndrome extractSyndrome(QuantumState state) {
            int first = state.measureXPair(0, 1, random).bit();
            int second = state.measureXPair(1, 2, random).bit();

            return new Syndrome(first, second);
        }

        CorrectionResult recover(
            QuantumState state,
            QuantumState reference
        ) {
            Syndrome syndrome = extractSyndrome(state);

            Integer position;

            if ("00".equals(syndrome.binary())) {
                position = null;
            } else {
                position = DECODER.get(syndrome.binary());

                if (position == null) {
                    throw new IllegalStateException(
                        "No recovery operation exists for syndrome."
                    );
                }

                state.phaseFlip(position);
            }

            return new CorrectionResult(
                syndrome,
                position,
                state.fidelity(reference)
            );
        }
    }

    static final class ExperimentService {

        private final NoiseModel noiseModel =
            new IndependentPhaseNoise();

        private final EncodingService encoding =
            new EncodingService();

        private final RecoveryService recovery;

        ExperimentService(long seed) {
            recovery = new RecoveryService(seed);
        }

        ExperimentReport execute(
            double probability,
            int trials
        ) {
            validateProbability(probability);

            if (trials <= 0) {
                throw new IllegalArgumentException(
                    "Trial count must be positive."
                );
            }

            QuantumState reference = encoding.encode(
                new Complex(1 / Math.sqrt(2), 0),
                new Complex(0, 1 / Math.sqrt(2))
            );

            int correctable = 0;
            int uncorrectable = 0;

            for (int i = 0; i < trials; i++) {
                QuantumState noisy = reference.copy();

                List<Integer> errors = noiseModel.apply(
                    noisy, probability, randomSource
                );

                CorrectionResult result =
                    recovery.recover(noisy, reference);

                if (errors.size() <= 1 &&
                    Math.abs(result.fidelity() - 1.0) < 1e-8) {
                    correctable++;
                } else {
                    uncorrectable++;
                }
            }

            double theoretical =
                Math.pow(1 - probability, 3) +
                3 * probability * Math.pow(1 - probability, 2);

            return new ExperimentReport(
                trials,
                correctable,
                uncorrectable,
                theoretical
            );
        }

        private final Random randomSource = new Random(2026);
    }

    private static void validateProbability(double probability) {
        if (!Double.isFinite(probability) ||
            probability < 0 || probability > 1) {
            throw new IllegalArgumentException(
                "Probability must be between zero and one."
            );
        }
    }

    private static void demonstrateSingleErrors() {
        System.out.println("\nSINGLE-QUBIT PHASE ERRORS");

        EncodingService encoding = new EncodingService();

        QuantumState reference = encoding.encode(
            new Complex(0.6, 0.2),
            new Complex(0.4, Math.sqrt(0.56))
        );

        RecoveryService recovery = new RecoveryService(42);

        for (int qubit = 0; qubit < QUBITS; qubit++) {
            QuantumState noisy = reference.copy();

            noisy.phaseFlip(qubit);

            CorrectionResult result =
                recovery.recover(noisy, reference);

            System.out.printf(
                "Error Z%d | Syndrome %s | Correction %s | Fidelity %.6f%n",
                qubit,
                result.syndrome().binary(),
                result.correctedQubit() == null
                    ? "None"
                    : "Z" + result.correctedQubit(),
                result.fidelity()
            );

            if (Math.abs(result.fidelity() - 1) > EPSILON) {
                throw new IllegalStateException(
                    "Single-error correction failed."
                );
            }
        }
    }

    private static void demonstrateMultipleErrors() {
        System.out.println("\nDOUBLE PHASE-ERROR SCENARIO");

        EncodingService encoding = new EncodingService();

        QuantumState reference = encoding.encode(
            new Complex(1 / Math.sqrt(2), 0),
            new Complex(1 / Math.sqrt(2), 0)
        );

        QuantumState noisy = reference.copy();

        noisy.phaseFlip(0);
        noisy.phaseFlip(1);

        RecoveryService recovery = new RecoveryService(77);

        CorrectionResult result = recovery.recover(
            noisy, reference
        );

        System.out.println("Syndrome: " + result.syndrome().binary());
        System.out.println("Correction: " + result.correctedQubit());
        System.out.printf("Fidelity: %.6f%n", result.fidelity());
    }

    private static void demonstrateExperiment() {
        System.out.println("\nSTOCHASTIC EXPERIMENT");

        ExperimentService experiment = new ExperimentService(2026);

        ExperimentReport report = experiment.execute(
            0.1, 10000
        );

        System.out.println("Trials: " + report.trials());
        System.out.println("Correctable: " + report.correctable());
        System.out.println("Uncorrectable: " + report.uncorrectable());

        System.out.printf(
            "Observed success: %.6f%n",
            report.observedSuccess()
        );

        System.out.printf(
            "Theoretical success: %.6f%n",
            report.theoreticalSuccess()
        );
    }

    public static void main(String[] args) {
        try {
            System.out.println(
                "THREE-QUBIT PHASE-FLIP ERROR-CORRECTION SYSTEM"
            );

            demonstrateSingleErrors();
            demonstrateMultipleErrors();
            demonstrateExperiment();

            System.out.println(
                "\nAll single-error recovery tests passed."
            );

        } catch (RuntimeException exception) {
            System.err.println(
                "Execution failure: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
