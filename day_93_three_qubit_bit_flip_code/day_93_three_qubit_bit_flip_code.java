import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

/*
 * Three-Qubit Bit-Flip Quantum Error Correction
 *
 * Java 17 implementation featuring:
 * - Immutable logical quantum states
 * - Complex state-vector amplitudes
 * - Quantum gate operations
 * - Stabilizer syndrome extraction
 * - Syndrome decoding
 * - Recovery services
 * - Experiment orchestration
 * - Monte Carlo evaluation
 * - Domain validation and custom exceptions
 */

public class ThreeQubitBitFlipCode {

    private static final double EPSILON = 1e-9;
    private static final int DIMENSION = 8;

    enum ErrorLocation {
        NONE,
        QUBIT_0,
        QUBIT_1,
        QUBIT_2
    }

    enum ExperimentStatus {
        ENCODED,
        CORRUPTED,
        SYNDROME_EXTRACTED,
        RECOVERED,
        FAILED
    }

    record Complex(double real, double imaginary) {

        Complex {
            if (!Double.isFinite(real) ||
                !Double.isFinite(imaginary)) {
                throw new QuantumException(
                    "Complex amplitudes must be finite."
                );
            }
        }

        static Complex zero() {
            return new Complex(0, 0);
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

        Complex conjugate() {
            return new Complex(real, -imaginary);
        }

        Complex scale(double factor) {
            return new Complex(
                real * factor,
                imaginary * factor
            );
        }

        double absSquared() {
            return real * real + imaginary * imaginary;
        }
    }

    static class QuantumException extends RuntimeException {
        QuantumException(String message) {
            super(message);
        }
    }

    record LogicalState(Complex alpha, Complex beta) {

        LogicalState {
            if (alpha == null || beta == null) {
                throw new QuantumException(
                    "Logical amplitudes cannot be null."
                );
            }

            double norm =
                alpha.absSquared() + beta.absSquared();

            if (Math.abs(norm - 1.0) > EPSILON) {
                throw new QuantumException(
                    "Logical state must be normalized."
                );
            }
        }
    }

    record Syndrome(int s1, int s2) {

        Syndrome {
            if ((s1 != 0 && s1 != 1) ||
                (s2 != 0 && s2 != 1)) {
                throw new QuantumException(
                    "Syndrome bits must be binary."
                );
            }
        }

        String binary() {
            return "" + s1 + s2;
        }
    }

    record ExperimentResult(
        List<Integer> physicalErrors,
        Syndrome syndrome,
        ErrorLocation detectedError,
        double fidelity,
        ExperimentStatus status
    ) {
        ExperimentResult {
            physicalErrors = List.copyOf(physicalErrors);
        }

        boolean successful() {
            return Math.abs(fidelity - 1.0) < EPSILON;
        }
    }

    static final class QuantumStateVector {

        private final Complex[] amplitudes;

        QuantumStateVector(Complex[] amplitudes) {
            if (amplitudes == null ||
                amplitudes.length != DIMENSION) {
                throw new QuantumException(
                    "Three-qubit state requires eight amplitudes."
                );
            }

            this.amplitudes = amplitudes.clone();

            validate();
        }

        static QuantumStateVector zero() {
            Complex[] amplitudes = new Complex[DIMENSION];

            Arrays.fill(amplitudes, Complex.zero());

            amplitudes[0] = new Complex(1, 0);

            return new QuantumStateVector(amplitudes);
        }

        Complex get(int index) {
            return amplitudes[index];
        }

        Complex[] copyAmplitudes() {
            return amplitudes.clone();
        }

        void validate() {
            double norm = 0;

            for (Complex amplitude : amplitudes) {
                if (amplitude == null) {
                    throw new QuantumException(
                        "Null quantum amplitude."
                    );
                }

                norm += amplitude.absSquared();
            }

            if (Math.abs(norm - 1.0) > EPSILON) {
                throw new QuantumException(
                    "State normalization failed: " + norm
                );
            }
        }

        double probability(int index) {
            return amplitudes[index].absSquared();
        }
    }

    static final class QuantumGateService {

        private static final double INV_SQRT2 =
            1.0 / Math.sqrt(2.0);

        QuantumStateVector encode(LogicalState logical) {
            Complex[] amplitudes = new Complex[DIMENSION];

            Arrays.fill(amplitudes, Complex.zero());

            amplitudes[0] = logical.alpha();
            amplitudes[7] = logical.beta();

            return new QuantumStateVector(amplitudes);
        }

        QuantumStateVector applyX(
            QuantumStateVector state,
            int qubit
        ) {
            validateQubit(qubit);

            Complex[] result = new Complex[DIMENSION];

            int mask = 1 << (2 - qubit);

            for (int i = 0; i < DIMENSION; i++) {
                result[i ^ mask] = state.get(i);
            }

            return new QuantumStateVector(result);
        }

        QuantumStateVector applyZ(
            QuantumStateVector state,
            int qubit
        ) {
            validateQubit(qubit);

            Complex[] result = state.copyAmplitudes();
            int mask = 1 << (2 - qubit);

            for (int i = 0; i < DIMENSION; i++) {
                if ((i & mask) != 0) {
                    result[i] = result[i].scale(-1);
                }
            }

            return new QuantumStateVector(result);
        }

        QuantumStateVector applyHadamard(
            QuantumStateVector state,
            int qubit
        ) {
            validateQubit(qubit);

            Complex[] original = state.copyAmplitudes();
            Complex[] result = original.clone();

            int mask = 1 << (2 - qubit);

            for (int i = 0; i < DIMENSION; i++) {
                if ((i & mask) == 0) {
                    int j = i | mask;

                    Complex a = original[i];
                    Complex b = original[j];

                    result[i] = a.add(b).scale(INV_SQRT2);
                    result[j] = a.subtract(b).scale(INV_SQRT2);
                }
            }

            return new QuantumStateVector(result);
        }

        QuantumStateVector applyCNOT(
            QuantumStateVector state,
            int control,
            int target
        ) {
            validateQubit(control);
            validateQubit(target);

            if (control == target) {
                throw new QuantumException(
                    "Control and target cannot be identical."
                );
            }

            int controlMask = 1 << (2 - control);
            int targetMask = 1 << (2 - target);

            Complex[] original = state.copyAmplitudes();
            Complex[] result = original.clone();

            for (int i = 0; i < DIMENSION; i++) {
                if ((i & controlMask) != 0 &&
                    (i & targetMask) == 0) {

                    int j = i | targetMask;

                    result[i] = original[j];
                    result[j] = original[i];
                }
            }

            return new QuantumStateVector(result);
        }

        private void validateQubit(int qubit) {
            if (qubit < 0 || qubit > 2) {
                throw new QuantumException(
                    "Qubit index must be 0, 1, or 2."
                );
            }
        }
    }

    static final class SyndromeService {

        private final Map<String, ErrorLocation> decoder;

        SyndromeService() {
            Map<String, ErrorLocation> mapping =
                new HashMap<>();

            mapping.put("00", ErrorLocation.NONE);
            mapping.put("10", ErrorLocation.QUBIT_0);
            mapping.put("11", ErrorLocation.QUBIT_1);
            mapping.put("01", ErrorLocation.QUBIT_2);

            decoder = Collections.unmodifiableMap(mapping);
        }

        Syndrome extract(QuantumStateVector state) {

            Map<String, Double> sectors = new HashMap<>();

            for (int i = 0; i < DIMENSION; i++) {
                double probability = state.probability(i);

                if (probability < EPSILON) {
                    continue;
                }

                int q0 = (i >> 2) & 1;
                int q1 = (i >> 1) & 1;
                int q2 = i & 1;

                String key =
                    "" + (q0 ^ q1) + (q1 ^ q2);

                sectors.merge(key, probability, Double::sum);
            }

            if (sectors.size() != 1) {
                throw new QuantumException(
                    "State contains multiple syndrome sectors. "
                    + "Projective measurement is required."
                );
            }

            String measured = sectors.keySet()
                .iterator()
                .next();

            return new Syndrome(
                measured.charAt(0) - '0',
                measured.charAt(1) - '0'
            );
        }

        ErrorLocation decode(Syndrome syndrome) {
            ErrorLocation result =
                decoder.get(syndrome.binary());

            if (result == null) {
                throw new QuantumException(
                    "Unknown syndrome."
                );
            }

            return result;
        }
    }

    static final class RecoveryService {

        private final QuantumGateService gates;

        RecoveryService(QuantumGateService gates) {
            this.gates = gates;
        }

        QuantumStateVector recover(
            QuantumStateVector corrupted,
            ErrorLocation error
        ) {
            return switch (error) {
                case NONE -> corrupted;
                case QUBIT_0 -> gates.applyX(corrupted, 0);
                case QUBIT_1 -> gates.applyX(corrupted, 1);
                case QUBIT_2 -> gates.applyX(corrupted, 2);
            };
        }

        double fidelity(
            LogicalState original,
            QuantumStateVector recovered
        ) {
            Complex overlap =
                original.alpha().conjugate()
                    .multiply(recovered.get(0))
                    .add(
                        original.beta().conjugate()
                            .multiply(recovered.get(7))
                    );

            return overlap.absSquared();
        }
    }

    static final class ExperimentService {

        private final QuantumGateService gates =
            new QuantumGateService();

        private final SyndromeService syndromes =
            new SyndromeService();

        private final RecoveryService recovery =
            new RecoveryService(gates);

        ExperimentResult execute(
            LogicalState logical,
            List<Integer> errors
        ) {
            if (errors == null) {
                throw new QuantumException(
                    "Error list cannot be null."
                );
            }

            if (errors.stream().distinct().count() != errors.size()) {
                throw new QuantumException(
                    "Duplicate physical error."
                );
            }

            if (errors.stream().anyMatch(
                q -> q == null || q < 0 || q > 2
            )) {
                throw new QuantumException(
                    "Invalid physical qubit."
                );
            }

            QuantumStateVector encoded = gates.encode(logical);

            ExperimentStatus status = ExperimentStatus.ENCODED;

            QuantumStateVector corrupted = encoded;

            for (int qubit : errors) {
                corrupted = gates.applyX(corrupted, qubit);
            }

            if (!errors.isEmpty()) {
                status = ExperimentStatus.CORRUPTED;
            }

            Syndrome syndrome = syndromes.extract(corrupted);

            status = ExperimentStatus.SYNDROME_EXTRACTED;

            ErrorLocation detected = syndromes.decode(syndrome);

            QuantumStateVector recovered =
                recovery.recover(corrupted, detected);

            double fidelity = recovery.fidelity(
                logical,
                recovered
            );

            status = Math.abs(fidelity - 1) < EPSILON
                ? ExperimentStatus.RECOVERED
                : ExperimentStatus.FAILED;

            return new ExperimentResult(
                errors,
                syndrome,
                detected,
                fidelity,
                status
            );
        }
    }

    static final class MonteCarloService {

        private final Random random;

        MonteCarloService(long seed) {
            random = new Random(seed);
        }

        Map<String, Double> evaluate(
            ExperimentService service,
            LogicalState logical,
            double errorProbability,
            int trials
        ) {
            if (errorProbability < 0 ||
                errorProbability > 1 ||
                trials <= 0) {
                throw new QuantumException(
                    "Invalid simulation parameters."
                );
            }

            int failures = 0;

            for (int i = 0; i < trials; i++) {
                List<Integer> errors = new ArrayList<>();

                for (int q = 0; q < 3; q++) {
                    if (random.nextDouble() < errorProbability) {
                        errors.add(q);
                    }
                }

                ExperimentResult result =
                    service.execute(logical, errors);

                if (!result.successful()) {
                    failures++;
                }
            }

            double theoretical =
                3 * errorProbability * errorProbability
                    * (1 - errorProbability)
                + Math.pow(errorProbability, 3);

            Map<String, Double> report = new HashMap<>();

            report.put("trials", (double) trials);
            report.put("failures", (double) failures);
            report.put(
                "observedFailureRate",
                (double) failures / trials
            );
            report.put("theoreticalFailureRate", theoretical);

            return report;
        }
    }

    private static LogicalState createTestState() {
        double amplitude = 1 / Math.sqrt(2);

        return new LogicalState(
            new Complex(amplitude, 0),
            new Complex(amplitude, 0)
        );
    }

    private static void printResult(ExperimentResult result) {
        System.out.println(
            "\nErrors: " + result.physicalErrors()
        );

        System.out.println(
            "Syndrome: " + result.syndrome().binary()
        );

        System.out.println(
            "Detected: " + result.detectedError()
        );

        System.out.printf(
            "Fidelity: %.6f%n",
            result.fidelity()
        );

        System.out.println(
            "Status: " + result.status()
        );
    }

    public static void main(String[] args) {

        try {
            LogicalState logical = createTestState();

            ExperimentService service =
                new ExperimentService();

            List<List<Integer>> scenarios = List.of(
                List.of(),
                List.of(0),
                List.of(1),
                List.of(2),
                List.of(0, 1),
                List.of(0, 1, 2)
            );

            System.out.println(
                "THREE-QUBIT BIT-FLIP ERROR CORRECTION"
            );

            for (List<Integer> errors : scenarios) {
                printResult(service.execute(logical, errors));
            }

            MonteCarloService monteCarlo =
                new MonteCarloService(2026);

            System.out.println("\nMonte Carlo evaluation:");

            Map<String, Double> report =
                monteCarlo.evaluate(
                    service,
                    logical,
                    0.05,
                    10000
                );

            report.forEach(
                (key, value) ->
                    System.out.println(key + ": " + value)
            );

            System.out.println("\nRunning Java validation tests:");

            for (int qubit = 0; qubit < 3; qubit++) {
                ExperimentResult result =
                    service.execute(logical, List.of(qubit));

                if (!result.successful()) {
                    throw new AssertionError(
                        "Single-qubit recovery failed."
                    );
                }
            }

            ExperimentResult doubleError =
                service.execute(logical, List.of(0, 1));

            if (doubleError.successful()) {
                throw new AssertionError(
                    "Double-error behavior is incorrect."
                );
            }

            System.out.println(
                "All Java 17 validation checks passed."
            );

        } catch (Exception exception) {
            System.err.println(
                "Execution failed: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
