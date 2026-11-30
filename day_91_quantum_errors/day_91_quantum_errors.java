import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Random;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.LongAdder;

/*
 * QUANTUM ERRORS: BIT-FLIP AND PHASE-FLIP
 *
 * Enterprise-oriented quantum error monitoring system.
 *
 * Java 17.
 *
 * Features:
 * - Immutable experiment configuration
 * - Explicit Pauli error domain model
 * - Quantum register management
 * - Bit-flip and phase-flip repetition codes
 * - Stabilizer syndrome decoding
 * - Recovery service
 * - Asynchronous experiment processing
 * - Experiment statistics
 * - Validation and failure handling
 */

public class QuantumErrorEnterprise {

    enum Pauli {
        I, X, Y, Z
    }

    enum CodeType {
        BIT_FLIP,
        PHASE_FLIP
    }

    enum ExperimentStatus {
        CREATED,
        RUNNING,
        COMPLETED,
        FAILED
    }

    static class QuantumException extends RuntimeException {
        QuantumException(String message) {
            super(message);
        }
    }

    record NoisePolicy(
        double bitFlipProbability,
        double phaseFlipProbability
    ) {
        NoisePolicy {
            validate(bitFlipProbability);
            validate(phaseFlipProbability);
        }

        private static void validate(double probability) {
            if (!Double.isFinite(probability) ||
                probability < 0 ||
                probability > 1) {
                throw new IllegalArgumentException(
                    "Invalid quantum noise probability."
                );
            }
        }
    }

    record Syndrome(int first, int second) {
        Syndrome {
            if ((first != 0 && first != 1) ||
                (second != 0 && second != 1)) {
                throw new IllegalArgumentException(
                    "Syndrome bits must be binary."
                );
            }
        }

        boolean isZero() {
            return first == 0 && second == 0;
        }
    }

    record ErrorEvent(
        int qubit,
        Pauli operator
    ) {
        ErrorEvent {
            if (qubit < 0 || qubit >= 3) {
                throw new IllegalArgumentException(
                    "Invalid qubit index."
                );
            }

            Objects.requireNonNull(operator);
        }
    }

    record ExperimentResult(
        String experimentId,
        CodeType codeType,
        List<ErrorEvent> events,
        Syndrome syndrome,
        Integer correctedQubit,
        List<Pauli> residualErrors,
        boolean logicalFailure
    ) {
        ExperimentResult {
            events = List.copyOf(events);
            residualErrors = List.copyOf(residualErrors);
        }
    }

    static class QuantumRegister {
        private final boolean[] x = new boolean[3];
        private final boolean[] z = new boolean[3];

        public synchronized void apply(
            int qubit,
            Pauli operator
        ) {
            if (qubit < 0 || qubit >= 3) {
                throw new IllegalArgumentException(
                    "Qubit must be between 0 and 2."
                );
            }

            Objects.requireNonNull(operator);

            if (operator == Pauli.X || operator == Pauli.Y) {
                x[qubit] = !x[qubit];
            }

            if (operator == Pauli.Z || operator == Pauli.Y) {
                z[qubit] = !z[qubit];
            }
        }

        synchronized boolean[] getErrors(CodeType type) {
            return (type == CodeType.BIT_FLIP ? x : z).clone();
        }

        synchronized void correct(int qubit, CodeType type) {
            if (qubit < 0 || qubit >= 3) {
                throw new IllegalArgumentException(
                    "Invalid correction position."
                );
            }

            if (type == CodeType.BIT_FLIP) {
                x[qubit] = !x[qubit];
            } else {
                z[qubit] = !z[qubit];
            }
        }

        synchronized List<Pauli> describe() {
            List<Pauli> result = new ArrayList<>();

            for (int i = 0; i < 3; i++) {
                if (x[i] && z[i]) {
                    result.add(Pauli.Y);
                } else if (x[i]) {
                    result.add(Pauli.X);
                } else if (z[i]) {
                    result.add(Pauli.Z);
                } else {
                    result.add(Pauli.I);
                }
            }

            return List.copyOf(result);
        }

        synchronized boolean hasLogicalError(CodeType type) {
            boolean[] errors = getErrors(type);

            int parity = 0;

            for (boolean error : errors) {
                if (error) {
                    parity++;
                }
            }

            return parity % 2 == 1;
        }
    }

    static class NoiseService {
        private final NoisePolicy policy;
        private final Random random;

        NoiseService(NoisePolicy policy, long seed) {
            this.policy = Objects.requireNonNull(policy);
            this.random = new Random(seed);
        }

        synchronized List<ErrorEvent> inject(
            QuantumRegister register
        ) {
            List<ErrorEvent> events = new ArrayList<>();

            for (int i = 0; i < 3; i++) {
                boolean x =
                    random.nextDouble() <
                    policy.bitFlipProbability();

                boolean z =
                    random.nextDouble() <
                    policy.phaseFlipProbability();

                Pauli operator;

                if (x && z) {
                    operator = Pauli.Y;
                } else if (x) {
                    operator = Pauli.X;
                } else if (z) {
                    operator = Pauli.Z;
                } else {
                    operator = Pauli.I;
                }

                register.apply(i, operator);

                if (operator != Pauli.I) {
                    events.add(new ErrorEvent(i, operator));
                }
            }

            return List.copyOf(events);
        }
    }

    interface ErrorCorrectionPolicy {
        Syndrome measure(QuantumRegister register);

        Integer decode(Syndrome syndrome);

        CodeType getCodeType();
    }

    static class RepetitionCorrectionPolicy
        implements ErrorCorrectionPolicy {

        private final CodeType codeType;

        RepetitionCorrectionPolicy(CodeType codeType) {
            this.codeType = Objects.requireNonNull(codeType);
        }

        @Override
        public Syndrome measure(QuantumRegister register) {
            boolean[] errors = register.getErrors(codeType);

            return new Syndrome(
                errors[0] ^ errors[1] ? 1 : 0,
                errors[1] ^ errors[2] ? 1 : 0
            );
        }

        @Override
        public Integer decode(Syndrome syndrome) {
            if (syndrome.first() == 0 &&
                syndrome.second() == 0) {
                return null;
            }

            if (syndrome.first() == 1 &&
                syndrome.second() == 0) {
                return 0;
            }

            if (syndrome.first() == 1 &&
                syndrome.second() == 1) {
                return 1;
            }

            return 2;
        }

        @Override
        public CodeType getCodeType() {
            return codeType;
        }
    }

    static class RecoveryService {

        public Integer recover(
            QuantumRegister register,
            ErrorCorrectionPolicy policy
        ) {
            Syndrome syndrome = policy.measure(register);

            Integer qubit = policy.decode(syndrome);

            if (qubit != null) {
                register.correct(
                    qubit,
                    policy.getCodeType()
                );
            }

            return qubit;
        }
    }

    static class ExperimentService {

        private final NoiseService noiseService;
        private final RecoveryService recoveryService;

        private final Map<ExperimentStatus, LongAdder> statusCounters =
            new EnumMap<>(ExperimentStatus.class);

        ExperimentService(NoisePolicy policy, long seed) {
            noiseService = new NoiseService(policy, seed);
            recoveryService = new RecoveryService();

            for (ExperimentStatus status : ExperimentStatus.values()) {
                statusCounters.put(status, new LongAdder());
            }
        }

        ExperimentResult execute(CodeType codeType) {
            statusCounters.get(ExperimentStatus.CREATED).increment();

            ExperimentStatus current = ExperimentStatus.RUNNING;
            statusCounters.get(current).increment();

            try {
                QuantumRegister register = new QuantumRegister();

                List<ErrorEvent> events =
                    noiseService.inject(register);

                ErrorCorrectionPolicy policy =
                    new RepetitionCorrectionPolicy(codeType);

                Syndrome syndrome = policy.measure(register);

                Integer correctedQubit =
                    recoveryService.recover(register, policy);

                boolean failure =
                    register.hasLogicalError(codeType);

                ExperimentResult result = new ExperimentResult(
                    UUID.randomUUID().toString(),
                    codeType,
                    events,
                    syndrome,
                    correctedQubit,
                    register.describe(),
                    failure
                );

                statusCounters.get(
                    ExperimentStatus.COMPLETED
                ).increment();

                return result;

            } catch (RuntimeException exception) {
                statusCounters.get(
                    ExperimentStatus.FAILED
                ).increment();

                throw new QuantumException(
                    "Experiment failed: " + exception.getMessage()
                );
            }
        }

        Map<ExperimentStatus, Long> getStatusReport() {
            Map<ExperimentStatus, Long> report =
                new EnumMap<>(ExperimentStatus.class);

            statusCounters.forEach(
                (status, count) -> report.put(
                    status,
                    count.sum()
                )
            );

            return Collections.unmodifiableMap(report);
        }
    }

    static class BenchmarkService {

        private final ExperimentService experimentService;

        BenchmarkService(ExperimentService experimentService) {
            this.experimentService = experimentService;
        }

        Map<String, Object> execute(
            CodeType type,
            int repetitions
        ) {
            if (repetitions <= 0 || repetitions > 1000000) {
                throw new IllegalArgumentException(
                    "Invalid benchmark repetitions."
                );
            }

            long failures = 0;
            long detected = 0;
            long corrected = 0;

            for (int i = 0; i < repetitions; i++) {
                ExperimentResult result =
                    experimentService.execute(type);

                if (!result.syndrome().isZero()) {
                    detected++;
                }

                if (!result.syndrome().isZero() &&
                    !result.logicalFailure()) {
                    corrected++;
                }

                if (result.logicalFailure()) {
                    failures++;
                }
            }

            Map<String, Object> report = new java.util.LinkedHashMap<>();

            report.put("experiments", repetitions);
            report.put("detected", detected);
            report.put("corrected", corrected);
            report.put("logicalFailures", failures);
            report.put(
                "logicalFailureRate",
                (double) failures / repetitions
            );

            return Collections.unmodifiableMap(report);
        }
    }

    static void verifyCorrection() {
        for (CodeType type : CodeType.values()) {
            for (int qubit = 0; qubit < 3; qubit++) {
                QuantumRegister register = new QuantumRegister();

                register.apply(
                    qubit,
                    type == CodeType.BIT_FLIP
                        ? Pauli.X
                        : Pauli.Z
                );

                ErrorCorrectionPolicy policy =
                    new RepetitionCorrectionPolicy(type);

                new RecoveryService().recover(register, policy);

                if (register.hasLogicalError(type)) {
                    throw new AssertionError(
                        "Single-error correction failed."
                    );
                }
            }
        }

        System.out.println("Single-error tests passed.");
    }

    static void demonstrateCombinedError() {
        QuantumRegister register = new QuantumRegister();

        register.apply(1, Pauli.Y);

        RecoveryService recovery = new RecoveryService();

        recovery.recover(
            register,
            new RepetitionCorrectionPolicy(CodeType.BIT_FLIP)
        );

        recovery.recover(
            register,
            new RepetitionCorrectionPolicy(CodeType.PHASE_FLIP)
        );

        if (!register.describe().equals(
            List.of(Pauli.I, Pauli.I, Pauli.I)
        )) {
            throw new AssertionError(
                "Combined Pauli correction failed."
            );
        }

        System.out.println("Combined X and Z correction passed.");
    }

    public static void main(String[] args) throws Exception {

        System.out.println("QUANTUM ERROR ENTERPRISE SYSTEM");

        verifyCorrection();
        demonstrateCombinedError();

        NoisePolicy policy = new NoisePolicy(
            0.05,
            0.03
        );

        ExperimentService service =
            new ExperimentService(policy, 2026);

        ExperimentResult result =
            service.execute(CodeType.BIT_FLIP);

        System.out.println("\nSINGLE EXPERIMENT");
        System.out.println(result);

        BenchmarkService benchmark =
            new BenchmarkService(service);

        System.out.println("\nBIT-FLIP BENCHMARK");

        System.out.println(
            benchmark.execute(CodeType.BIT_FLIP, 1000)
        );

        System.out.println("\nPHASE-FLIP BENCHMARK");

        System.out.println(
            benchmark.execute(CodeType.PHASE_FLIP, 1000)
        );

        // Independent experiments can execute concurrently.
        ExecutorService executor =
            Executors.newFixedThreadPool(2);

        try {
            CompletableFuture<ExperimentResult> bitFuture =
                CompletableFuture.supplyAsync(
                    () -> service.execute(CodeType.BIT_FLIP),
                    executor
                );

            CompletableFuture<ExperimentResult> phaseFuture =
                CompletableFuture.supplyAsync(
                    () -> service.execute(CodeType.PHASE_FLIP),
                    executor
                );

            CompletableFuture.allOf(
                bitFuture,
                phaseFuture
            ).join();

            System.out.println("\nCONCURRENT EXPERIMENTS");
            System.out.println(bitFuture.join());
            System.out.println(phaseFuture.join());

        } finally {
            executor.shutdown();

            if (!executor.awaitTermination(10, TimeUnit.SECONDS)) {
                executor.shutdownNow();
            }
        }

        System.out.println("\nEXPERIMENT LIFECYCLE REPORT");
        System.out.println(service.getStatusReport());
    }
}
