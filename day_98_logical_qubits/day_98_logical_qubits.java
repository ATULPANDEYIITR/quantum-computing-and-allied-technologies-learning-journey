import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Random;
import java.util.Set;

/*
 * Enterprise Logical Qubit Resource Governance System.
 *
 * Java 17 implementation featuring:
 * - Domain-specific records and enums.
 * - Physical and logical qubit entities.
 * - Encoding policies.
 * - Error detection and recovery services.
 * - Resource allocation controls.
 * - Logical error-rate evaluation.
 * - Immutable benchmark results.
 * - Enterprise validation and exception handling.
 *
 * Compile:
 * javac LogicalQubitEnterprise.java
 *
 * Run:
 * java LogicalQubitEnterprise
 */

public class LogicalQubitEnterprise {

    enum QubitState {
        ZERO, ONE
    }

    enum ErrorType {
        NONE, BIT_FLIP
    }

    enum SystemStatus {
        ALLOCATED,
        ENCODED,
        NOISY,
        CORRECTED,
        FAILED
    }

    record EncodingPolicy(
        int minimumDistance,
        int maximumDistance,
        int maximumPhysicalQubits,
        double physicalErrorRate
    ) {
        EncodingPolicy {
            if (minimumDistance < 3 ||
                minimumDistance % 2 == 0) {
                throw new IllegalArgumentException(
                    "Minimum distance must be odd and >= 3."
                );
            }

            if (maximumDistance < minimumDistance ||
                maximumDistance % 2 == 0) {
                throw new IllegalArgumentException(
                    "Invalid maximum code distance."
                );
            }

            if (maximumPhysicalQubits < minimumDistance) {
                throw new IllegalArgumentException(
                    "Insufficient physical capacity."
                );
            }

            if (!Double.isFinite(physicalErrorRate) ||
                physicalErrorRate < 0 ||
                physicalErrorRate > 1) {
                throw new IllegalArgumentException(
                    "Invalid physical error rate."
                );
            }
        }
    }

    record Syndrome(List<Integer> measurements) {
        Syndrome {
            measurements = List.copyOf(measurements);
        }

        boolean detected() {
            return measurements.stream().anyMatch(bit -> bit != 0);
        }

        @Override
        public String toString() {
            StringBuilder result = new StringBuilder();

            for (int bit : measurements) {
                result.append(bit);
            }

            return result.toString();
        }
    }

    record CycleResult(
        int logicalId,
        int introducedErrors,
        Syndrome syndrome,
        int corrections,
        QubitState originalState,
        QubitState finalState,
        boolean preserved
    ) {}

    record BenchmarkResult(
        int distance,
        long trials,
        long failures,
        double measuredProbability,
        double theoreticalProbability
    ) {}

    static final class QuantumException extends RuntimeException {
        QuantumException(String message) {
            super(message);
        }
    }

    static final class PhysicalQubit {
        private final int id;
        private final double errorProbability;

        private QubitState state;
        private ErrorType lastError = ErrorType.NONE;
        private int errorCount;

        PhysicalQubit(
            int id,
            QubitState state,
            double errorProbability
        ) {
            if (id < 0) {
                throw new IllegalArgumentException(
                    "Invalid physical qubit ID."
                );
            }

            this.id = id;
            this.state = Objects.requireNonNull(state);
            this.errorProbability = errorProbability;
        }

        boolean applyNoise(Random random) {
            if (random.nextDouble() < errorProbability) {
                state = state == QubitState.ZERO
                    ? QubitState.ONE
                    : QubitState.ZERO;

                lastError = ErrorType.BIT_FLIP;
                errorCount++;
                return true;
            }

            lastError = ErrorType.NONE;
            return false;
        }

        void setState(QubitState state) {
            this.state = state;
            this.lastError = ErrorType.NONE;
        }

        QubitState state() {
            return state;
        }

        int id() {
            return id;
        }

        int errorCount() {
            return errorCount;
        }
    }

    static final class LogicalQubit {
        private final int id;
        private final List<PhysicalQubit> physicalQubits;

        private int correctionCount;
        private SystemStatus status;

        LogicalQubit(
            int id,
            List<PhysicalQubit> physicalQubits
        ) {
            this.id = id;
            this.physicalQubits = new ArrayList<>(physicalQubits);
            this.status = SystemStatus.ENCODED;

            if (this.physicalQubits.size() < 3 ||
                this.physicalQubits.size() % 2 == 0) {
                throw new IllegalArgumentException(
                    "Invalid repetition-code size."
                );
            }
        }

        int id() {
            return id;
        }

        int codeDistance() {
            return physicalQubits.size();
        }

        int correctableErrors() {
            return (codeDistance() - 1) / 2;
        }

        SystemStatus status() {
            return status;
        }

        List<PhysicalQubit> physicalQubits() {
            return Collections.unmodifiableList(physicalQubits);
        }

        QubitState decode() {
            long ones = physicalQubits.stream()
                .filter(q -> q.state() == QubitState.ONE)
                .count();

            return ones > codeDistance() / 2
                ? QubitState.ONE
                : QubitState.ZERO;
        }

        Syndrome extractSyndrome() {
            List<Integer> bits = new ArrayList<>();

            for (int i = 0; i < physicalQubits.size() - 1; i++) {
                int parity =
                    physicalQubits.get(i).state() ==
                    physicalQubits.get(i + 1).state()
                    ? 0 : 1;

                bits.add(parity);
            }

            return new Syndrome(bits);
        }

        int applyNoise(Random random) {
            int errors = 0;

            for (PhysicalQubit qubit : physicalQubits) {
                if (qubit.applyNoise(random)) {
                    errors++;
                }
            }

            status = errors > 0
                ? SystemStatus.NOISY
                : SystemStatus.ENCODED;

            return errors;
        }

        int correct() {
            QubitState majority = decode();
            int corrections = 0;

            for (PhysicalQubit qubit : physicalQubits) {
                if (qubit.state() != majority) {
                    qubit.setState(majority);
                    corrections++;
                }
            }

            correctionCount += corrections;
            status = SystemStatus.CORRECTED;

            return corrections;
        }
    }

    interface LogicalQubitService {
        LogicalQubit encode(QubitState state, int distance);

        CycleResult executeCycle(int logicalId);
    }

    static final class QuantumRepository
        implements LogicalQubitService {

        private final EncodingPolicy policy;
        private final Random random;

        private final Map<Integer, LogicalQubit> logicalQubits =
            new HashMap<>();

        private int nextLogicalId;
        private int nextPhysicalId;
        private int physicalAllocation;

        QuantumRepository(
            EncodingPolicy policy,
            long seed
        ) {
            this.policy = Objects.requireNonNull(policy);
            this.random = new Random(seed);
        }

        @Override
        public LogicalQubit encode(
            QubitState state,
            int distance
        ) {
            Objects.requireNonNull(state);

            if (distance < policy.minimumDistance() ||
                distance > policy.maximumDistance() ||
                distance % 2 == 0) {
                throw new QuantumException(
                    "Code distance violates encoding policy."
                );
            }

            if (physicalAllocation + distance >
                policy.maximumPhysicalQubits()) {
                throw new QuantumException(
                    "Physical resource capacity exceeded."
                );
            }

            List<PhysicalQubit> physical = new ArrayList<>();

            for (int i = 0; i < distance; i++) {
                physical.add(
                    new PhysicalQubit(
                        nextPhysicalId++,
                        state,
                        policy.physicalErrorRate()
                    )
                );
            }

            LogicalQubit logical = new LogicalQubit(
                nextLogicalId++,
                physical
            );

            logicalQubits.put(logical.id(), logical);
            physicalAllocation += distance;

            return logical;
        }

        @Override
        public CycleResult executeCycle(int logicalId) {
            LogicalQubit logical = logicalQubits.get(logicalId);

            if (logical == null) {
                throw new QuantumException(
                    "Logical qubit does not exist."
                );
            }

            QubitState original = logical.decode();

            int errors = logical.applyNoise(random);
            Syndrome syndrome = logical.extractSyndrome();
            int corrections = logical.correct();

            QubitState finalState = logical.decode();
            boolean preserved = original == finalState;

            if (!preserved) {
                logical.status = SystemStatus.FAILED;
            }

            return new CycleResult(
                logicalId,
                errors,
                syndrome,
                corrections,
                original,
                finalState,
                preserved
            );
        }

        int logicalCount() {
            return logicalQubits.size();
        }

        int physicalCount() {
            return physicalAllocation;
        }

        double overheadRatio() {
            return logicalCount() == 0
                ? 0.0
                : (double) physicalCount() / logicalCount();
        }
    }

    static final class QuantumAnalytics {

        static double logicalErrorProbability(
            double p,
            int distance
        ) {
            if (!Double.isFinite(p) || p < 0 || p > 1) {
                throw new IllegalArgumentException(
                    "Invalid physical error probability."
                );
            }

            if (distance < 1 || distance % 2 == 0) {
                throw new IllegalArgumentException(
                    "Distance must be positive and odd."
                );
            }

            int threshold = distance / 2 + 1;
            double probability = 0;

            for (int errors = threshold;
                 errors <= distance;
                 errors++) {

                probability += binomial(distance, errors)
                    * Math.pow(p, errors)
                    * Math.pow(1 - p, distance - errors);
            }

            return probability;
        }

        private static double binomial(int n, int k) {
            double result = 1;

            for (int i = 1; i <= k; i++) {
                result *= (double) (n - i + 1) / i;
            }

            return result;
        }

        static BenchmarkResult benchmark(
            double p,
            int distance,
            long trials,
            long seed
        ) {
            if (trials <= 0) {
                throw new IllegalArgumentException(
                    "Trials must be positive."
                );
            }

            if (distance < 1 || distance % 2 == 0) {
                throw new IllegalArgumentException(
                    "Invalid code distance."
                );
            }

            Random random = new Random(seed);
            long failures = 0;
            int threshold = distance / 2 + 1;

            for (long trial = 0; trial < trials; trial++) {
                int errors = 0;

                for (int i = 0; i < distance; i++) {
                    if (random.nextDouble() < p) {
                        errors++;
                    }
                }

                if (errors >= threshold) {
                    failures++;
                }
            }

            return new BenchmarkResult(
                distance,
                trials,
                failures,
                (double) failures / trials,
                logicalErrorProbability(p, distance)
            );
        }
    }

    private static void runTests() {
        if (Math.abs(
            QuantumAnalytics.logicalErrorProbability(0.1, 3)
            - 0.028
        ) > 1e-10) {
            throw new AssertionError("Probability test failed.");
        }

        EncodingPolicy policy = new EncodingPolicy(
            3, 9, 20, 0.0
        );

        QuantumRepository repository =
            new QuantumRepository(policy, 42);

        LogicalQubit logical = repository.encode(
            QubitState.ZERO, 3
        );

        logical.physicalQubits.get(0).setState(QubitState.ONE);

        if (!logical.extractSyndrome().detected()) {
            throw new AssertionError("Syndrome test failed.");
        }

        logical.correct();

        if (logical.decode() != QubitState.ZERO) {
            throw new AssertionError("Correction test failed.");
        }

        boolean rejected = false;

        try {
            repository.encode(QubitState.ZERO, 4);
        } catch (QuantumException expected) {
            rejected = true;
        }

        if (!rejected) {
            throw new AssertionError("Invalid encoding accepted.");
        }

        System.out.println("All Java 17 tests passed.");
    }

    public static void main(String[] args) {
        try {
            EncodingPolicy policy = new EncodingPolicy(
                3,
                11,
                100,
                0.01
            );

            QuantumRepository repository =
                new QuantumRepository(policy, 42);

            System.out.println(
                "PHYSICAL QUBITS VS LOGICAL QUBITS"
            );

            LogicalQubit logical = repository.encode(
                QubitState.ZERO,
                5
            );

            System.out.println("\n1. Enterprise resource allocation");

            System.out.println(
                "Logical qubits: " + repository.logicalCount()
            );

            System.out.println(
                "Physical qubits: " + repository.physicalCount()
            );

            System.out.println(
                "Overhead ratio: " + repository.overheadRatio()
            );

            System.out.println(
                "Code distance: " + logical.codeDistance()
            );

            System.out.println(
                "Correctable errors: " + logical.correctableErrors()
            );

            System.out.println("\n2. Error-correction workflow");

            for (int cycle = 1; cycle <= 5; cycle++) {
                CycleResult result =
                    repository.executeCycle(logical.id());

                System.out.println(
                    "Cycle " + cycle +
                    " | Errors: " + result.introducedErrors() +
                    " | Syndrome: " + result.syndrome() +
                    " | Corrections: " + result.corrections() +
                    " | State preserved: " + result.preserved()
                );
            }

            System.out.println("\n3. Code-distance evaluation");

            for (double p : List.of(0.001, 0.01, 0.05, 0.1)) {
                System.out.println(
                    "\nPhysical error probability: " + p
                );

                for (int distance : List.of(3, 5, 7, 9)) {
                    System.out.printf(
                        "Distance %d: %.10f%n",
                        distance,
                        QuantumAnalytics.logicalErrorProbability(
                            p, distance
                        )
                    );
                }
            }

            System.out.println("\n4. Monte Carlo validation");

            for (int distance : List.of(3, 5, 7, 9)) {
                BenchmarkResult result =
                    QuantumAnalytics.benchmark(
                        0.01,
                        distance,
                        50000,
                        distance
                    );

                System.out.println(result);
            }

            System.out.println("\n5. Validation");

            runTests();

        } catch (Exception error) {
            System.err.println(
                "Enterprise execution failed: " +
                error.getMessage()
            );

            System.exitCode = 1;
        }
    }
}
