import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.OptionalInt;
import java.util.Random;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicReference;
import java.util.stream.IntStream;

/*
 * Threshold Theorem: Enterprise Quantum Error Governance
 *
 * Models fault-tolerance configurations, error budgets,
 * concatenation policies, experiments, and resource approval.
 *
 * Mathematical model:
 *
 *     p_(k+1) = A * p_k^2
 *
 *     p_threshold = 1 / A
 *
 * This implementation uses an illustrative recursive bound.
 * Actual quantum hardware thresholds depend on code construction,
 * decoding, circuits, noise assumptions, and fault-tolerant gates.
 */

public class QuantumThresholdEnterprise {

    enum NoiseModel {
        INDEPENDENT,
        CORRELATED,
        ERASURE,
        DEPOLARIZING
    }

    enum ExperimentState {
        CREATED,
        VALIDATED,
        RUNNING,
        COMPLETED,
        REJECTED,
        FAILED
    }

    enum ApprovalDecision {
        APPROVED,
        REJECTED,
        CONDITIONAL
    }

    record ErrorBudget(
        double physicalErrorRate,
        double targetLogicalErrorRate,
        double maximumResourceUnits
    ) {
        ErrorBudget {
            validateProbability(
                physicalErrorRate,
                "Physical error rate"
            );

            validateProbability(
                targetLogicalErrorRate,
                "Target logical error rate"
            );

            if (
                !Double.isFinite(maximumResourceUnits) ||
                maximumResourceUnits < 1
            ) {
                throw new DomainException(
                    "Maximum resource units must be positive."
                );
            }
        }
    }

    record CodeConfiguration(
        String name,
        double amplificationFactor,
        int distance,
        long physicalQubits,
        double overheadFactor,
        NoiseModel noiseModel
    ) {
        CodeConfiguration {
            if (name == null || name.isBlank()) {
                throw new DomainException(
                    "Code name is required."
                );
            }

            if (
                !Double.isFinite(amplificationFactor) ||
                amplificationFactor <= 0
            ) {
                throw new DomainException(
                    "Amplification factor must be positive."
                );
            }

            if (distance < 3 || distance % 2 == 0) {
                throw new DomainException(
                    "Code distance must be odd and at least 3."
                );
            }

            if (physicalQubits <= 0) {
                throw new DomainException(
                    "Physical qubit count must be positive."
                );
            }

            if (
                !Double.isFinite(overheadFactor) ||
                overheadFactor < 1
            ) {
                throw new DomainException(
                    "Overhead factor must be at least 1."
                );
            }

            Objects.requireNonNull(
                noiseModel,
                "Noise model is required."
            );
        }

        double threshold() {
            return 1.0 / amplificationFactor;
        }
    }

    record LevelMeasurement(
        int level,
        double logicalErrorRate
    ) {}

    record ThresholdReport(
        String codeName,
        double physicalErrorRate,
        double threshold,
        double logicalErrorRate,
        int concatenationLevels,
        long estimatedPhysicalQubits,
        boolean belowThreshold,
        boolean converged,
        List<LevelMeasurement> progression
    ) {
        ThresholdReport {
            progression = List.copyOf(progression);
        }
    }

    record GovernanceDecision(
        ApprovalDecision decision,
        String reason,
        ThresholdReport report
    ) {}

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static class ExperimentException extends RuntimeException {
        ExperimentException(String message) {
            super(message);
        }
    }

    static void validateProbability(
        double value,
        String label
    ) {
        if (
            !Double.isFinite(value) ||
            value < 0 ||
            value > 1
        ) {
            throw new DomainException(
                label + " must be between 0 and 1."
            );
        }
    }

    interface ThresholdPolicy {
        ThresholdReport evaluate(
            CodeConfiguration configuration,
            double physicalErrorRate,
            int levels
        );
    }

    static final class RecursiveThresholdPolicy
        implements ThresholdPolicy {

        @Override
        public ThresholdReport evaluate(
            CodeConfiguration configuration,
            double physicalErrorRate,
            int levels
        ) {

            Objects.requireNonNull(configuration);

            validateProbability(
                physicalErrorRate,
                "Physical error rate"
            );

            if (levels < 0 || levels > 30) {
                throw new DomainException(
                    "Levels must be between 0 and 30."
                );
            }

            double probability = physicalErrorRate;

            List<LevelMeasurement> progression =
                new ArrayList<>();

            progression.add(
                new LevelMeasurement(0, probability)
            );

            for (int level = 1; level <= levels; level++) {
                probability = Math.min(
                    1.0,
                    configuration.amplificationFactor()
                        * probability
                        * probability
                );

                progression.add(
                    new LevelMeasurement(
                        level,
                        probability
                    )
                );

                if (probability == 0) {
                    break;
                }
            }

            double threshold = configuration.threshold();

            boolean below =
                physicalErrorRate < threshold;

            boolean converged =
                below && probability < physicalErrorRate;

            double resources =
                configuration.physicalQubits()
                * Math.pow(
                    configuration.overheadFactor(),
                    levels
                );

            if (
                !Double.isFinite(resources) ||
                resources > Long.MAX_VALUE
            ) {
                throw new DomainException(
                    "Resource estimate exceeds supported range."
                );
            }

            return new ThresholdReport(
                configuration.name(),
                physicalErrorRate,
                threshold,
                probability,
                levels,
                (long) Math.ceil(resources),
                below,
                converged,
                progression
            );
        }
    }

    static final class ResourceGovernanceService {

        private final ThresholdPolicy policy;

        ResourceGovernanceService(ThresholdPolicy policy) {
            this.policy = Objects.requireNonNull(policy);
        }

        GovernanceDecision evaluate(
            CodeConfiguration configuration,
            ErrorBudget budget,
            int levels
        ) {

            ThresholdReport report = policy.evaluate(
                configuration,
                budget.physicalErrorRate(),
                levels
            );

            if (!report.belowThreshold()) {
                return new GovernanceDecision(
                    ApprovalDecision.REJECTED,
                    "Physical error rate does not satisfy the "
                        + "strict threshold condition.",
                    report
                );
            }

            if (!report.converged()) {
                return new GovernanceDecision(
                    ApprovalDecision.REJECTED,
                    "Logical error suppression was not demonstrated.",
                    report
                );
            }

            if (
                report.logicalErrorRate() >
                budget.targetLogicalErrorRate()
            ) {
                return new GovernanceDecision(
                    ApprovalDecision.REJECTED,
                    "Logical error rate exceeds the approved budget.",
                    report
                );
            }

            if (
                report.estimatedPhysicalQubits() >
                budget.maximumResourceUnits()
            ) {
                return new GovernanceDecision(
                    ApprovalDecision.REJECTED,
                    "Estimated physical resource usage exceeds budget.",
                    report
                );
            }

            if (
                configuration.noiseModel() ==
                NoiseModel.CORRELATED
            ) {
                return new GovernanceDecision(
                    ApprovalDecision.CONDITIONAL,
                    "Correlated noise requires a separately validated "
                        + "noise model.",
                    report
                );
            }

            return new GovernanceDecision(
                ApprovalDecision.APPROVED,
                "Threshold and resource requirements satisfied.",
                report
            );
        }
    }

    static final class Experiment {

        private final UUID id;
        private final CodeConfiguration configuration;
        private final ErrorBudget budget;
        private final AtomicReference<ExperimentState> state;

        private volatile GovernanceDecision decision;
        private volatile String failure;

        Experiment(
            CodeConfiguration configuration,
            ErrorBudget budget
        ) {
            this.id = UUID.randomUUID();
            this.configuration = configuration;
            this.budget = budget;

            this.state = new AtomicReference<>(
                ExperimentState.CREATED
            );
        }

        UUID id() {
            return id;
        }

        ExperimentState state() {
            return state.get();
        }

        boolean transition(
            ExperimentState expected,
            ExperimentState next
        ) {
            return state.compareAndSet(expected, next);
        }

        void setDecision(GovernanceDecision decision) {
            this.decision = decision;
        }

        GovernanceDecision decision() {
            return decision;
        }

        void fail(String message) {
            failure = message;
            state.set(ExperimentState.FAILED);
        }

        String failure() {
            return failure;
        }

        CodeConfiguration configuration() {
            return configuration;
        }

        ErrorBudget budget() {
            return budget;
        }
    }

    static final class ExperimentRegistry {

        private final Map<UUID, Experiment> experiments =
            new ConcurrentHashMap<>();

        void register(Experiment experiment) {
            if (
                experiments.putIfAbsent(
                    experiment.id(),
                    experiment
                ) != null
            ) {
                throw new ExperimentException(
                    "Duplicate experiment identifier."
                );
            }
        }

        Experiment find(UUID id) {
            Experiment experiment = experiments.get(id);

            if (experiment == null) {
                throw new ExperimentException(
                    "Experiment not found."
                );
            }

            return experiment;
        }

        List<Experiment> all() {
            return Collections.unmodifiableList(
                new ArrayList<>(experiments.values())
            );
        }
    }

    static final class ExperimentService {

        private final ResourceGovernanceService governance;
        private final ExperimentRegistry registry;

        ExperimentService(
            ResourceGovernanceService governance,
            ExperimentRegistry registry
        ) {
            this.governance = governance;
            this.registry = registry;
        }

        Experiment execute(
            CodeConfiguration configuration,
            ErrorBudget budget,
            int levels
        ) {

            Experiment experiment =
                new Experiment(configuration, budget);

            registry.register(experiment);

            try {
                if (
                    !experiment.transition(
                        ExperimentState.CREATED,
                        ExperimentState.VALIDATED
                    )
                ) {
                    throw new ExperimentException(
                        "Invalid validation transition."
                    );
                }

                if (
                    !experiment.transition(
                        ExperimentState.VALIDATED,
                        ExperimentState.RUNNING
                    )
                ) {
                    throw new ExperimentException(
                        "Invalid execution transition."
                    );
                }

                GovernanceDecision decision =
                    governance.evaluate(
                        configuration,
                        budget,
                        levels
                    );

                experiment.setDecision(decision);

                if (
                    decision.decision() ==
                    ApprovalDecision.REJECTED
                ) {
                    experiment.transition(
                        ExperimentState.RUNNING,
                        ExperimentState.REJECTED
                    );
                } else {
                    experiment.transition(
                        ExperimentState.RUNNING,
                        ExperimentState.COMPLETED
                    );
                }

                return experiment;

            } catch (RuntimeException exception) {
                experiment.fail(exception.getMessage());
                throw exception;
            }
        }
    }

    static final class MonteCarloService {

        record SimulationResult(
            int trials,
            int failures,
            double observedErrorRate,
            double theoreticalErrorRate
        ) {}

        SimulationResult run(
            double physicalErrorRate,
            int trials,
            long seed
        ) {

            validateProbability(
                physicalErrorRate,
                "Physical error rate"
            );

            if (trials < 1 || trials > 10_000_000) {
                throw new DomainException(
                    "Trials must be between 1 and 10000000."
                );
            }

            Random random = new Random(seed);

            int failures = (int) IntStream.range(
                0,
                trials
            ).filter(ignored -> {
                int errors = 0;

                for (int component = 0; component < 5; component++) {
                    if (random.nextDouble() < physicalErrorRate) {
                        errors++;
                    }
                }

                return errors >= 2;
            }).count();

            double theoretical =
                1.0
                - Math.pow(1.0 - physicalErrorRate, 5)
                - 5.0
                * physicalErrorRate
                * Math.pow(1.0 - physicalErrorRate, 4);

            return new SimulationResult(
                trials,
                failures,
                (double) failures / trials,
                theoretical
            );
        }
    }

    static OptionalInt findRequiredLevels(
        ThresholdPolicy policy,
        CodeConfiguration configuration,
        double physicalErrorRate,
        double targetErrorRate,
        int maximumLevels
    ) {

        validateProbability(
            targetErrorRate,
            "Target error rate"
        );

        for (int level = 0; level <= maximumLevels; level++) {
            ThresholdReport report = policy.evaluate(
                configuration,
                physicalErrorRate,
                level
            );

            if (
                report.belowThreshold() &&
                report.logicalErrorRate() <= targetErrorRate
            ) {
                return OptionalInt.of(level);
            }
        }

        return OptionalInt.empty();
    }

    public static void main(String[] args) {

        try {
            CodeConfiguration configuration =
                new CodeConfiguration(
                    "Enterprise Concatenated Code",
                    100.0,
                    3,
                    5,
                    5.0,
                    NoiseModel.INDEPENDENT
                );

            ErrorBudget budget = new ErrorBudget(
                0.001,
                1e-12,
                100000
            );

            ThresholdPolicy policy =
                new RecursiveThresholdPolicy();

            ResourceGovernanceService governance =
                new ResourceGovernanceService(policy);

            ExperimentRegistry registry =
                new ExperimentRegistry();

            ExperimentService service =
                new ExperimentService(
                    governance,
                    registry
                );

            Experiment experiment = service.execute(
                configuration,
                budget,
                3
            );

            System.out.println(
                "ENTERPRISE QUANTUM THRESHOLD GOVERNANCE"
            );

            System.out.println(
                "======================================="
            );

            System.out.println(
                "Experiment: " + experiment.id()
            );

            System.out.println(
                "State: " + experiment.state()
            );

            GovernanceDecision decision =
                experiment.decision();

            System.out.println(
                "Decision: " + decision.decision()
            );

            System.out.println(
                "Reason: " + decision.reason()
            );

            ThresholdReport report = decision.report();

            System.out.printf(
                "Threshold: %.8e%n",
                report.threshold()
            );

            System.out.printf(
                "Physical error: %.8e%n",
                report.physicalErrorRate()
            );

            System.out.printf(
                "Logical error: %.8e%n",
                report.logicalErrorRate()
            );

            System.out.println(
                "Physical qubits: "
                    + report.estimatedPhysicalQubits()
            );

            System.out.println("\nERROR PROGRESSION");

            report.progression().forEach(measurement ->
                System.out.printf(
                    "Level %d: %.8e%n",
                    measurement.level(),
                    measurement.logicalErrorRate()
                )
            );

            OptionalInt requiredLevels =
                findRequiredLevels(
                    policy,
                    configuration,
                    budget.physicalErrorRate(),
                    budget.targetLogicalErrorRate(),
                    30
                );

            System.out.println(
                "\nRequired levels: "
                    + (
                        requiredLevels.isPresent()
                            ? requiredLevels.getAsInt()
                            : "Not achievable"
                    )
            );

            MonteCarloService simulator =
                new MonteCarloService();

            MonteCarloService.SimulationResult simulation =
                simulator.run(
                    budget.physicalErrorRate(),
                    100000,
                    2026
                );

            System.out.println("\nMONTE CARLO VALIDATION");

            System.out.println(
                "Trials: " + simulation.trials()
            );

            System.out.println(
                "Failures: " + simulation.failures()
            );

            System.out.printf(
                "Observed: %.8e%n",
                simulation.observedErrorRate()
            );

            System.out.printf(
                "Theoretical: %.8e%n",
                simulation.theoreticalErrorRate()
            );

            System.out.println(
                "\nRegistered experiments: "
                    + registry.all().size()
            );

        } catch (DomainException | ExperimentException exception) {
            System.err.println(
                "Governance failure: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
