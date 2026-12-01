import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Classical vs Quantum Error Correction
 *
 * Enterprise-oriented error correction framework.
 *
 * Implements:
 * - Classical repetition encoding and majority decoding.
 * - Quantum Pauli error representation.
 * - Stabilizer syndrome extraction models.
 * - Bit-flip and phase-flip recovery policies.
 * - CSS-style independent error-component correction.
 * - Experiment lifecycle and audit records.
 *
 * Java 17, no third-party dependencies.
 */
public class ErrorCorrectionEnterprise {

    // ========================================================
    // 1. DOMAIN ENUMERATIONS
    // ========================================================

    enum ErrorType {
        NONE, X, Y, Z
    }

    enum CodeType {
        CLASSICAL_REPETITION,
        QUANTUM_BIT_FLIP,
        QUANTUM_PHASE_FLIP,
        QUANTUM_CSS
    }

    enum ExperimentStatus {
        CREATED,
        RUNNING,
        COMPLETED,
        FAILED
    }

    enum RecoveryStatus {
        NO_ERROR,
        CORRECTED,
        UNCORRECTABLE
    }

    // ========================================================
    // 2. DOMAIN EXCEPTIONS
    // ========================================================

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static class PolicyViolationException extends RuntimeException {
        PolicyViolationException(String message) {
            super(message);
        }
    }

    // ========================================================
    // 3. IMMUTABLE DOMAIN RECORDS
    // ========================================================

    record Syndrome(int first, int second) {

        Syndrome {
            if ((first != 0 && first != 1) ||
                (second != 0 && second != 1)) {
                throw new DomainException("Syndrome bits must be binary.");
            }
        }

        boolean isZero() {
            return first == 0 && second == 0;
        }

        int errorPosition() {
            if (equals(new Syndrome(0, 0))) return -1;
            if (equals(new Syndrome(1, 0))) return 0;
            if (equals(new Syndrome(1, 1))) return 1;
            if (equals(new Syndrome(0, 1))) return 2;

            throw new DomainException("Invalid syndrome.");
        }
    }

    record PauliError(ErrorType type, int qubit) {

        PauliError {
            Objects.requireNonNull(type, "Error type is required.");

            if (qubit < 0 || qubit > 2) {
                throw new DomainException("Qubit must be 0, 1, or 2.");
            }
        }

        boolean hasBitComponent() {
            return type == ErrorType.X || type == ErrorType.Y;
        }

        boolean hasPhaseComponent() {
            return type == ErrorType.Z || type == ErrorType.Y;
        }
    }

    record CorrectionOperation(
        String operator,
        int qubit,
        Syndrome syndrome
    ) {}

    record RecoveryResult(
        RecoveryStatus status,
        Syndrome bitSyndrome,
        Syndrome phaseSyndrome,
        List<CorrectionOperation> operations,
        String explanation
    ) {

        RecoveryResult {
            operations = List.copyOf(operations);
            Objects.requireNonNull(status);
            Objects.requireNonNull(explanation);
        }
    }

    record ExperimentReport(
        long experimentId,
        CodeType code,
        PauliError error,
        RecoveryResult result,
        InstantWrapper timestamp
    ) {}

    record InstantWrapper(long epochMillis) {
        static InstantWrapper now() {
            return new InstantWrapper(System.currentTimeMillis());
        }
    }

    // ========================================================
    // 4. CLASSICAL CODE IMPLEMENTATION
    // ========================================================

    static final class ClassicalRepetitionCode {

        record Word(int first, int second, int third) {

            Word {
                validateBit(first);
                validateBit(second);
                validateBit(third);
            }

            int get(int index) {
                return switch (index) {
                    case 0 -> first;
                    case 1 -> second;
                    case 2 -> third;
                    default -> throw new DomainException(
                        "Invalid bit position."
                    );
                };
            }

            int[] toArray() {
                return new int[]{first, second, third};
            }

            String binary() {
                return "" + first + second + third;
            }

            static void validateBit(int bit) {
                if (bit != 0 && bit != 1) {
                    throw new DomainException("Bits must be binary.");
                }
            }
        }

        static Word encode(int logicalBit) {
            Word.validateBit(logicalBit);

            return new Word(
                logicalBit,
                logicalBit,
                logicalBit
            );
        }

        static Word introduceErrors(
            Word original,
            Set<Integer> positions
        ) {
            int[] bits = original.toArray();

            for (int position : positions) {
                if (position < 0 || position > 2) {
                    throw new DomainException("Invalid error position.");
                }

                bits[position] ^= 1;
            }

            return new Word(bits[0], bits[1], bits[2]);
        }

        static Syndrome syndrome(Word received) {
            return new Syndrome(
                received.first() ^ received.second(),
                received.second() ^ received.third()
            );
        }

        static Word decode(Word received) {
            int[] bits = received.toArray();
            Syndrome syndrome = syndrome(received);

            int errorPosition = syndrome.errorPosition();

            if (errorPosition >= 0) {
                bits[errorPosition] ^= 1;
            }

            return new Word(bits[0], bits[1], bits[2]);
        }

        static double successProbability(double p) {
            validateProbability(p);

            return Math.pow(1 - p, 3)
                + 3 * p * Math.pow(1 - p, 2);
        }
    }

    // ========================================================
    // 5. QUANTUM STABILIZER MODEL
    // ========================================================

    static final class StabilizerEngine {

        /*
         * Bit-flip code:
         * S1 = Z0 Z1
         * S2 = Z1 Z2
         */

        static Syndrome bitSyndrome(PauliError error) {
            if (!error.hasBitComponent()) {
                return new Syndrome(0, 0);
            }

            return switch (error.qubit()) {
                case 0 -> new Syndrome(1, 0);
                case 1 -> new Syndrome(1, 1);
                case 2 -> new Syndrome(0, 1);
                default -> throw new DomainException("Invalid qubit.");
            };
        }

        /*
         * Phase-flip code:
         * S1 = X0 X1
         * S2 = X1 X2
         */

        static Syndrome phaseSyndrome(PauliError error) {
            if (!error.hasPhaseComponent()) {
                return new Syndrome(0, 0);
            }

            return switch (error.qubit()) {
                case 0 -> new Syndrome(1, 0);
                case 1 -> new Syndrome(1, 1);
                case 2 -> new Syndrome(0, 1);
                default -> throw new DomainException("Invalid qubit.");
            };
        }
    }

    // ========================================================
    // 6. RECOVERY POLICY INTERFACE
    // ========================================================

    interface RecoveryPolicy {
        CodeType codeType();

        RecoveryResult evaluate(PauliError error);
    }

    // ========================================================
    // 7. QUANTUM RECOVERY SERVICE
    // ========================================================

    static final class QuantumRecoveryPolicy
        implements RecoveryPolicy {

        private final CodeType codeType;

        QuantumRecoveryPolicy(CodeType codeType) {
            if (codeType != CodeType.QUANTUM_BIT_FLIP &&
                codeType != CodeType.QUANTUM_PHASE_FLIP &&
                codeType != CodeType.QUANTUM_CSS) {
                throw new DomainException(
                    "Invalid quantum recovery policy."
                );
            }

            this.codeType = codeType;
        }

        @Override
        public CodeType codeType() {
            return codeType;
        }

        @Override
        public RecoveryResult evaluate(PauliError error) {

            Objects.requireNonNull(error);

            Syndrome bit = StabilizerEngine.bitSyndrome(error);
            Syndrome phase = StabilizerEngine.phaseSyndrome(error);

            if (error.type() == ErrorType.NONE) {
                return new RecoveryResult(
                    RecoveryStatus.NO_ERROR,
                    bit,
                    phase,
                    List.of(),
                    "No error detected."
                );
            }

            boolean hasBit = error.hasBitComponent();
            boolean hasPhase = error.hasPhaseComponent();

            if (codeType == CodeType.QUANTUM_BIT_FLIP && hasPhase) {
                return uncorrectable(bit, phase);
            }

            if (codeType == CodeType.QUANTUM_PHASE_FLIP && hasBit) {
                return uncorrectable(bit, phase);
            }

            List<CorrectionOperation> operations = new ArrayList<>();

            if (hasBit) {
                operations.add(new CorrectionOperation(
                    "X",
                    bit.errorPosition(),
                    bit
                ));
            }

            if (hasPhase) {
                operations.add(new CorrectionOperation(
                    "Z",
                    phase.errorPosition(),
                    phase
                ));
            }

            return new RecoveryResult(
                RecoveryStatus.CORRECTED,
                bit,
                phase,
                operations,
                "Correction determined from independent syndrome components."
            );
        }

        private RecoveryResult uncorrectable(
            Syndrome bit,
            Syndrome phase
        ) {
            return new RecoveryResult(
                RecoveryStatus.UNCORRECTABLE,
                bit,
                phase,
                List.of(),
                "Selected code cannot independently correct this error."
            );
        }
    }

    // ========================================================
    // 8. POLICY REGISTRY
    // ========================================================

    static final class PolicyRegistry {

        private final Map<CodeType, RecoveryPolicy> policies =
            new EnumMap<>(CodeType.class);

        PolicyRegistry() {
            register(new QuantumRecoveryPolicy(
                CodeType.QUANTUM_BIT_FLIP
            ));

            register(new QuantumRecoveryPolicy(
                CodeType.QUANTUM_PHASE_FLIP
            ));

            register(new QuantumRecoveryPolicy(
                CodeType.QUANTUM_CSS
            ));
        }

        void register(RecoveryPolicy policy) {
            Objects.requireNonNull(policy);

            if (policies.containsKey(policy.codeType())) {
                throw new PolicyViolationException(
                    "Policy already registered."
                );
            }

            policies.put(policy.codeType(), policy);
        }

        RecoveryPolicy get(CodeType type) {
            RecoveryPolicy policy = policies.get(type);

            if (policy == null) {
                throw new PolicyViolationException(
                    "No policy configured for " + type
                );
            }

            return policy;
        }
    }

    // ========================================================
    // 9. ENTERPRISE EXPERIMENT LIFECYCLE
    // ========================================================

    static final class Experiment {

        private final long id;
        private final CodeType code;
        private final PauliError error;

        private ExperimentStatus status = ExperimentStatus.CREATED;
        private RecoveryResult result;
        private String failure;

        Experiment(
            long id,
            CodeType code,
            PauliError error
        ) {
            this.id = id;
            this.code = Objects.requireNonNull(code);
            this.error = Objects.requireNonNull(error);
        }

        synchronized void start() {
            if (status != ExperimentStatus.CREATED) {
                throw new DomainException(
                    "Experiment cannot start from " + status
                );
            }

            status = ExperimentStatus.RUNNING;
        }

        synchronized void complete(RecoveryResult result) {
            if (status != ExperimentStatus.RUNNING) {
                throw new DomainException(
                    "Only running experiments can complete."
                );
            }

            this.result = Objects.requireNonNull(result);
            status = ExperimentStatus.COMPLETED;
        }

        synchronized void fail(String message) {
            if (status != ExperimentStatus.RUNNING) {
                throw new DomainException(
                    "Only running experiments can fail."
                );
            }

            failure = Objects.requireNonNull(message);
            status = ExperimentStatus.FAILED;
        }

        synchronized ExperimentStatus status() {
            return status;
        }

        synchronized Optional<RecoveryResult> result() {
            return Optional.ofNullable(result);
        }

        long id() {
            return id;
        }

        CodeType code() {
            return code;
        }

        PauliError error() {
            return error;
        }

        synchronized Optional<String> failure() {
            return Optional.ofNullable(failure);
        }
    }

    // ========================================================
    // 10. EXPERIMENT SERVICE
    // ========================================================

    static final class ExperimentService implements AutoCloseable {

        private final PolicyRegistry registry;
        private final AtomicLong sequence = new AtomicLong(1);
        private final ExecutorService executor;

        ExperimentService(PolicyRegistry registry, int workers) {
            if (workers < 1 || workers > 32) {
                throw new DomainException(
                    "Worker count must be between 1 and 32."
                );
            }

            this.registry = registry;

            this.executor = Executors.newFixedThreadPool(workers);
        }

        Experiment create(CodeType code, PauliError error) {
            return new Experiment(
                sequence.getAndIncrement(),
                code,
                error
            );
        }

        CompletableFuture<Experiment> execute(Experiment experiment) {
            Objects.requireNonNull(experiment);

            return CompletableFuture.supplyAsync(() -> {
                experiment.start();

                try {
                    RecoveryPolicy policy = registry.get(experiment.code());

                    RecoveryResult result =
                        policy.evaluate(experiment.error());

                    experiment.complete(result);

                    return experiment;

                } catch (RuntimeException exception) {
                    experiment.fail(exception.getMessage());
                    throw exception;
                }

            }, executor);
        }

        @Override
        public void close() {
            executor.shutdown();

            try {
                if (!executor.awaitTermination(10, TimeUnit.SECONDS)) {
                    executor.shutdownNow();
                }
            } catch (InterruptedException exception) {
                executor.shutdownNow();
                Thread.currentThread().interrupt();
            }
        }
    }

    // ========================================================
    // 11. BENCHMARKING AND AUDIT
    // ========================================================

    static final class AuditService {

        private final List<ExperimentReport> reports =
            new CopyOnWriteArrayList<>();

        void record(Experiment experiment) {
            RecoveryResult result = experiment.result()
                .orElseThrow(() -> new DomainException(
                    "Completed experiment has no result."
                ));

            reports.add(new ExperimentReport(
                experiment.id(),
                experiment.code(),
                experiment.error(),
                result,
                InstantWrapper.now()
            ));
        }

        List<ExperimentReport> reports() {
            return List.copyOf(reports);
        }

        Map<RecoveryStatus, Long> aggregate() {
            return reports.stream()
                .collect(Collectors.groupingBy(
                    report -> report.result().status(),
                    () -> new EnumMap<>(RecoveryStatus.class),
                    Collectors.counting()
                ));
        }
    }

    // ========================================================
    // 12. VALIDATION TESTS
    // ========================================================

    static void runTests() {

        var code = ClassicalRepetitionCode.class;

        var encoded = ClassicalRepetitionCode.encode(1);

        if (!encoded.binary().equals("111")) {
            throw new AssertionError("Classical encoding failed.");
        }

        for (int position = 0; position < 3; position++) {
            var received = ClassicalRepetitionCode.introduceErrors(
                encoded,
                Set.of(position)
            );

            var decoded = ClassicalRepetitionCode.decode(received);

            if (!decoded.binary().equals("111")) {
                throw new AssertionError("Single-error correction failed.");
            }
        }

        var bitPolicy = new QuantumRecoveryPolicy(
            CodeType.QUANTUM_BIT_FLIP
        );

        var phasePolicy = new QuantumRecoveryPolicy(
            CodeType.QUANTUM_PHASE_FLIP
        );

        var cssPolicy = new QuantumRecoveryPolicy(
            CodeType.QUANTUM_CSS
        );

        for (int qubit = 0; qubit < 3; qubit++) {
            if (bitPolicy.evaluate(
                new PauliError(ErrorType.X, qubit)
            ).status() != RecoveryStatus.CORRECTED) {
                throw new AssertionError("X correction failed.");
            }

            if (phasePolicy.evaluate(
                new PauliError(ErrorType.Z, qubit)
            ).status() != RecoveryStatus.CORRECTED) {
                throw new AssertionError("Z correction failed.");
            }

            if (cssPolicy.evaluate(
                new PauliError(ErrorType.Y, qubit)
            ).status() != RecoveryStatus.CORRECTED) {
                throw new AssertionError("Y correction failed.");
            }
        }

        if (bitPolicy.evaluate(
            new PauliError(ErrorType.Z, 0)
        ).status() != RecoveryStatus.UNCORRECTABLE) {
            throw new AssertionError("Policy rejection failed.");
        }

        if (Math.abs(
            ClassicalRepetitionCode.successProbability(0) - 1.0
        ) > 1e-9) {
            throw new AssertionError("Probability test failed.");
        }

        System.out.println("All Java 17 tests passed.");
    }

    // ========================================================
    // 13. APPLICATION ENTRY POINT
    // ========================================================

    public static void main(String[] args) {

        System.out.println("CLASSICAL VS QUANTUM ERROR CORRECTION");
        System.out.println("=".repeat(65));

        runTests();

        System.out.println("\nCLASSICAL REPETITION CODE");

        for (int position = 0; position < 3; position++) {
            var encoded = ClassicalRepetitionCode.encode(1);

            var received = ClassicalRepetitionCode.introduceErrors(
                encoded,
                Set.of(position)
            );

            var syndrome = ClassicalRepetitionCode.syndrome(received);
            var corrected = ClassicalRepetitionCode.decode(received);

            System.out.printf(
                "Received=%s Syndrome=%d%d Corrected=%s%n",
                received.binary(),
                syndrome.first(),
                syndrome.second(),
                corrected.binary()
            );
        }

        System.out.println("\nQUANTUM RECOVERY POLICIES");

        PolicyRegistry registry = new PolicyRegistry();

        AuditService audit = new AuditService();

        try (ExperimentService service =
                 new ExperimentService(registry, 3)) {

            List<CompletableFuture<Experiment>> futures =
                new ArrayList<>();

            for (int qubit = 0; qubit < 3; qubit++) {

                futures.add(service.execute(
                    service.create(
                        CodeType.QUANTUM_BIT_FLIP,
                        new PauliError(ErrorType.X, qubit)
                    )
                ));

                futures.add(service.execute(
                    service.create(
                        CodeType.QUANTUM_PHASE_FLIP,
                        new PauliError(ErrorType.Z, qubit)
                    )
                ));

                futures.add(service.execute(
                    service.create(
                        CodeType.QUANTUM_CSS,
                        new PauliError(ErrorType.Y, qubit)
                    )
                ));
            }

            CompletableFuture.allOf(
                futures.toArray(CompletableFuture[]::new)
            ).join();

            for (CompletableFuture<Experiment> future : futures) {
                Experiment experiment = future.join();

                audit.record(experiment);

                System.out.printf(
                    "Experiment=%d Code=%s Error=%s Qubit=%d Status=%s%n",
                    experiment.id(),
                    experiment.code(),
                    experiment.error().type(),
                    experiment.error().qubit(),
                    experiment.result().orElseThrow().status()
                );
            }
        }

        System.out.println("\nAUDIT AGGREGATION");

        audit.aggregate().forEach((status, count) ->
            System.out.println(status + ": " + count)
        );

        System.out.println("\nCLASSICAL SUCCESS PROBABILITY");

        for (double p : List.of(0.01, 0.05, 0.10, 0.20)) {
            System.out.printf(
                "p=%.2f success=%.6f%n",
                p,
                ClassicalRepetitionCode.successProbability(p)
            );
        }

        System.out.println("\nExecution completed.");
    }

    // ========================================================
    // 14. COMMON VALIDATION
    // ========================================================

    static void validateProbability(double probability) {
        if (!Double.isFinite(probability) ||
            probability < 0 ||
            probability > 1) {
            throw new DomainException(
                "Probability must be between zero and one."
            );
        }
    }
}
