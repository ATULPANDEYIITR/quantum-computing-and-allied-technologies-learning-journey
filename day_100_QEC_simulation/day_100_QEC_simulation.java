import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Random;
import java.util.TreeMap;

/**
 * Quantum Error Correction Simulation
 *
 * Enterprise-oriented three-qubit bit-flip repetition code.
 *
 * Implements:
 * - Immutable physical register representations
 * - Logical qubit encoding
 * - Configurable noise channels
 * - Stabilizer measurement
 * - Syndrome decoding
 * - Correction policy
 * - Simulation services
 * - Experiment aggregation
 * - Validation and custom exceptions
 *
 * Java 17
 *
 * Compile: javac QECApplication.java
 * Run: java QECApplication
 */
public class QECApplication {

    private static final int QUBIT_COUNT = 3;

    enum LogicalBit {
        ZERO(0),
        ONE(1);

        private final int value;

        LogicalBit(int value) {
            this.value = value;
        }

        int value() {
            return value;
        }

        static LogicalBit fromInt(int value) {
            return switch (value) {
                case 0 -> ZERO;
                case 1 -> ONE;
                default -> throw new ValidationException(
                    "Logical bit must be 0 or 1."
                );
            };
        }
    }

    enum CorrectionPosition {
        NONE(-1),
        QUBIT_0(0),
        QUBIT_1(1),
        QUBIT_2(2);

        private final int index;

        CorrectionPosition(int index) {
            this.index = index;
        }

        int index() {
            return index;
        }
    }

    static class QECException extends RuntimeException {
        QECException(String message) {
            super(message);
        }
    }

    static class ValidationException extends QECException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class SimulationException extends QECException {
        SimulationException(String message) {
            super(message);
        }
    }

    record Syndrome(int parity01, int parity12) {
        Syndrome {
            if (!isBit(parity01) || !isBit(parity12)) {
                throw new ValidationException(
                    "Syndrome components must be binary."
                );
            }
        }
    }

    record QubitRegister(List<Integer> qubits) {
        QubitRegister {
            Objects.requireNonNull(qubits, "Qubit register is required.");

            if (qubits.size() != QUBIT_COUNT) {
                throw new ValidationException(
                    "Exactly three physical qubits are required."
                );
            }

            for (Integer bit : qubits) {
                if (bit == null || !isBit(bit)) {
                    throw new ValidationException(
                        "Invalid physical qubit."
                    );
                }
            }

            qubits = List.copyOf(qubits);
        }

        static QubitRegister encode(LogicalBit logical) {
            return new QubitRegister(
                List.of(
                    logical.value(),
                    logical.value(),
                    logical.value()
                )
            );
        }

        QubitRegister flip(int position) {
            if (position < 0 || position >= QUBIT_COUNT) {
                throw new ValidationException(
                    "Invalid physical qubit position."
                );
            }

            List<Integer> changed = new ArrayList<>(qubits);
            changed.set(position, changed.get(position) ^ 1);

            return new QubitRegister(changed);
        }

        LogicalBit decode() {
            int ones = qubits.stream()
                .mapToInt(Integer::intValue)
                .sum();

            return LogicalBit.fromInt(ones >= 2 ? 1 : 0);
        }

        String binaryString() {
            return qubits.stream()
                .map(String::valueOf)
                .reduce("", String::concat);
        }
    }

    record NoiseConfiguration(double bitFlipProbability) {
        NoiseConfiguration {
            if (!Double.isFinite(bitFlipProbability)
                    || bitFlipProbability < 0.0
                    || bitFlipProbability > 1.0) {
                throw new ValidationException(
                    "Bit-flip probability must be between 0 and 1."
                );
            }
        }
    }

    record NoiseResult(
        QubitRegister register,
        List<Integer> flippedPositions
    ) {
        NoiseResult {
            Objects.requireNonNull(register);
            flippedPositions = List.copyOf(flippedPositions);
        }
    }

    record CorrectionDecision(
        Syndrome syndrome,
        CorrectionPosition position
    ) {
        CorrectionDecision {
            Objects.requireNonNull(syndrome);
            Objects.requireNonNull(position);
        }
    }

    record TrialResult(
        LogicalBit original,
        QubitRegister encoded,
        QubitRegister noisy,
        Syndrome syndrome,
        QubitRegister corrected,
        LogicalBit decoded,
        List<Integer> actualErrors,
        CorrectionPosition correction,
        boolean successful
    ) {
        TrialResult {
            actualErrors = List.copyOf(actualErrors);
        }
    }

    record ExperimentReport(
        long trials,
        long failures,
        long corrections,
        double physicalErrorRate,
        double observedLogicalErrorRate,
        double theoreticalLogicalErrorRate
    ) {}

    interface NoiseChannel {
        NoiseResult apply(
            QubitRegister register,
            NoiseConfiguration configuration
        );
    }

    interface CorrectionPolicy {
        CorrectionDecision evaluate(Syndrome syndrome);
    }

    static final class IndependentBitFlipChannel
            implements NoiseChannel {

        private final Random random;

        IndependentBitFlipChannel(long seed) {
            random = new Random(seed);
        }

        @Override
        public NoiseResult apply(
            QubitRegister register,
            NoiseConfiguration configuration
        ) {
            Objects.requireNonNull(register);
            Objects.requireNonNull(configuration);

            QubitRegister current = register;
            List<Integer> errors = new ArrayList<>();

            for (int i = 0; i < QUBIT_COUNT; i++) {
                if (random.nextDouble()
                        < configuration.bitFlipProbability()) {

                    current = current.flip(i);
                    errors.add(i);
                }
            }

            return new NoiseResult(current, errors);
        }
    }

    static final class StabilizerService {

        /**
         * Computational-basis measurements of Z0Z1 and Z1Z2.
         */
        Syndrome measure(QubitRegister register) {
            List<Integer> bits = register.qubits();

            return new Syndrome(
                bits.get(0) ^ bits.get(1),
                bits.get(1) ^ bits.get(2)
            );
        }
    }

    static final class MajorityVotePolicy
            implements CorrectionPolicy {

        private final Map<String, CorrectionPosition> mapping;

        MajorityVotePolicy() {
            Map<String, CorrectionPosition> rules =
                new TreeMap<>();

            rules.put("00", CorrectionPosition.NONE);
            rules.put("10", CorrectionPosition.QUBIT_0);
            rules.put("11", CorrectionPosition.QUBIT_1);
            rules.put("01", CorrectionPosition.QUBIT_2);

            mapping = Collections.unmodifiableMap(rules);
        }

        @Override
        public CorrectionDecision evaluate(Syndrome syndrome) {
            Objects.requireNonNull(syndrome);

            String key = ""
                + syndrome.parity01()
                + syndrome.parity12();

            CorrectionPosition position = mapping.get(key);

            if (position == null) {
                throw new SimulationException(
                    "No correction rule for syndrome " + key
                );
            }

            return new CorrectionDecision(syndrome, position);
        }
    }

    static final class CorrectionService {
        private final CorrectionPolicy policy;

        CorrectionService(CorrectionPolicy policy) {
            this.policy = Objects.requireNonNull(policy);
        }

        QubitRegister apply(
            QubitRegister register,
            CorrectionDecision decision
        ) {
            Objects.requireNonNull(register);
            Objects.requireNonNull(decision);

            int position = decision.position().index();

            if (position == -1) {
                return register;
            }

            return register.flip(position);
        }
    }

    static final class QECService {
        private final NoiseChannel noiseChannel;
        private final StabilizerService stabilizer;
        private final CorrectionService correction;

        QECService(
            NoiseChannel noiseChannel,
            StabilizerService stabilizer,
            CorrectionService correction
        ) {
            this.noiseChannel = Objects.requireNonNull(noiseChannel);
            this.stabilizer = Objects.requireNonNull(stabilizer);
            this.correction = Objects.requireNonNull(correction);
        }

        TrialResult execute(
            LogicalBit logical,
            NoiseConfiguration configuration
        ) {
            Objects.requireNonNull(logical);
            Objects.requireNonNull(configuration);

            QubitRegister encoded = QubitRegister.encode(logical);

            NoiseResult noise = noiseChannel.apply(
                encoded,
                configuration
            );

            Syndrome syndrome = stabilizer.measure(
                noise.register()
            );

            CorrectionDecision decision =
                new MajorityVotePolicy().evaluate(syndrome);

            QubitRegister corrected = correction.apply(
                noise.register(),
                decision
            );

            LogicalBit decoded = corrected.decode();

            return new TrialResult(
                logical,
                encoded,
                noise.register(),
                syndrome,
                corrected,
                decoded,
                noise.flippedPositions(),
                decision.position(),
                decoded == logical
            );
        }
    }

    static final class ExperimentService {
        private final QECService qecService;

        ExperimentService(QECService qecService) {
            this.qecService = Objects.requireNonNull(qecService);
        }

        ExperimentReport execute(
            long trials,
            NoiseConfiguration configuration,
            LogicalBit logical
        ) {
            if (trials <= 0) {
                throw new ValidationException(
                    "Trial count must be positive."
                );
            }

            long failures = 0;
            long corrections = 0;

            for (long i = 0; i < trials; i++) {
                TrialResult result = qecService.execute(
                    logical,
                    configuration
                );

                if (!result.successful()) {
                    failures++;
                }

                if (result.correction() != CorrectionPosition.NONE) {
                    corrections++;
                }
            }

            double probability =
                configuration.bitFlipProbability();

            return new ExperimentReport(
                trials,
                failures,
                corrections,
                probability,
                (double) failures / trials,
                theoreticalErrorRate(probability)
            );
        }
    }

    private static boolean isBit(int value) {
        return value == 0 || value == 1;
    }

    private static double theoreticalErrorRate(double probability) {
        if (!Double.isFinite(probability)
                || probability < 0.0
                || probability > 1.0) {
            throw new ValidationException(
                "Invalid probability."
            );
        }

        return 3.0 * probability * probability
            - 2.0 * probability * probability * probability;
    }

    private static QECService createService(long seed) {
        NoiseChannel channel =
            new IndependentBitFlipChannel(seed);

        StabilizerService stabilizer =
            new StabilizerService();

        CorrectionService correction =
            new CorrectionService(new MajorityVotePolicy());

        return new QECService(
            channel,
            stabilizer,
            correction
        );
    }

    private static void printTrial(TrialResult result) {
        System.out.println("\nSingle execution");
        System.out.println("-------------------------------");

        System.out.println(
            "Encoded register: " + result.encoded().binaryString()
        );

        System.out.println(
            "Noisy register: " + result.noisy().binaryString()
        );

        System.out.println(
            "Actual errors: " + result.actualErrors()
        );

        System.out.println(
            "Syndrome: " + result.syndrome()
        );

        System.out.println(
            "Correction: " + result.correction()
        );

        System.out.println(
            "Corrected register: " + result.corrected().binaryString()
        );

        System.out.println(
            "Decoded logical bit: " + result.decoded()
        );

        System.out.println(
            "Successful: " + result.successful()
        );
    }

    private static void printReport(ExperimentReport report) {
        System.out.printf(
            "%-14.3f %-18.6f %-18.6f %-12d%n",
            report.physicalErrorRate(),
            report.observedLogicalErrorRate(),
            report.theoreticalLogicalErrorRate(),
            report.failures()
        );
    }

    private static void runTests() {
        StabilizerService stabilizer = new StabilizerService();
        CorrectionService correction =
            new CorrectionService(new MajorityVotePolicy());

        for (int position = 0; position < 3; position++) {
            QubitRegister noisy =
                QubitRegister.encode(LogicalBit.ZERO).flip(position);

            Syndrome syndrome = stabilizer.measure(noisy);

            CorrectionDecision decision =
                new MajorityVotePolicy().evaluate(syndrome);

            QubitRegister corrected = correction.apply(
                noisy,
                decision
            );

            if (!corrected.equals(
                    QubitRegister.encode(LogicalBit.ZERO))) {
                throw new SimulationException(
                    "Single-error correction failed."
                );
            }
        }

        QubitRegister twoErrors =
            new QubitRegister(List.of(1, 1, 0));

        Syndrome syndrome = stabilizer.measure(twoErrors);

        CorrectionDecision decision =
            new MajorityVotePolicy().evaluate(syndrome);

        QubitRegister incorrectlyCorrected =
            correction.apply(twoErrors, decision);

        if (incorrectlyCorrected.decode() != LogicalBit.ONE) {
            throw new SimulationException(
                "Two-error limitation test failed."
            );
        }

        if (Math.abs(theoreticalErrorRate(0.1) - 0.028) > 1e-12) {
            throw new SimulationException(
                "Probability calculation failed."
            );
        }

        QECService zeroNoise = createService(42);

        TrialResult clean = zeroNoise.execute(
            LogicalBit.ONE,
            new NoiseConfiguration(0.0)
        );

        if (!clean.successful()) {
            throw new SimulationException(
                "Zero-noise test failed."
            );
        }

        System.out.println("All Java 17 QEC tests passed.");
    }

    public static void main(String[] args) {
        try {
            long trials = 10000;
            double errorRate = 0.10;
            long seed = 42;

            if (args.length > 0) {
                trials = Long.parseLong(args[0]);
            }

            if (args.length > 1) {
                errorRate = Double.parseDouble(args[1]);
            }

            if (args.length > 2) {
                seed = Long.parseLong(args[2]);
            }

            if (args.length > 3) {
                throw new ValidationException(
                    "Usage: java QECApplication [trials] [error_rate] [seed]"
                );
            }

            runTests();

            QECService service = createService(seed);

            TrialResult single = service.execute(
                LogicalBit.ZERO,
                new NoiseConfiguration(errorRate)
            );

            printTrial(single);

            ExperimentService experiment =
                new ExperimentService(service);

            System.out.println("\nMonte Carlo comparison");
            System.out.println(
                "--------------------------------------------------------------"
            );

            System.out.printf(
                "%-14s %-18s %-18s %-12s%n",
                "Physical",
                "Observed",
                "Theoretical",
                "Failures"
            );

            double[] rates = {
                0.001, 0.01, 0.05, 0.10, 0.15, 0.20, 0.30
            };

            for (int i = 0; i < rates.length; i++) {
                ExperimentService currentExperiment =
                    new ExperimentService(createService(seed + i));

                ExperimentReport report = currentExperiment.execute(
                    trials,
                    new NoiseConfiguration(rates[i]),
                    LogicalBit.ZERO
                );

                printReport(report);
            }

        } catch (NumberFormatException exception) {
            System.err.println(
                "Invalid numeric command-line argument: "
                    + exception.getMessage()
            );
            System.exit(1);

        } catch (QECException | IllegalArgumentException exception) {
            System.err.println(
                "QEC execution failed: " + exception.getMessage()
            );
            System.exit(1);
        }
    }
}
