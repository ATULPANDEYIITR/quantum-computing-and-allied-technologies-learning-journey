import java.security.SecureRandom;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumSet;
import java.util.HashSet;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.function.Consumer;

/*
 * Quantum Cryptography: Enterprise BB84 Security Framework
 *
 * Java 17 implementation covering:
 * - Quantum Key Distribution concepts
 * - BB84 preparation and measurement
 * - Intercept-resend attacks
 * - Basis reconciliation
 * - QBER verification
 * - Security policy objects
 * - Explicit protocol state transitions
 * - Immutable domain records
 * - Event-driven audit records
 * - Enterprise security decisions
 *
 * This is a classical protocol simulation, not a quantum computer
 * implementation or a production QKD deployment.
 */

public class QuantumCryptographyEnterprise {

    enum Basis {
        RECTILINEAR,
        DIAGONAL
    }

    enum SessionState {
        CREATED,
        TRANSMITTING,
        SIFTING,
        VERIFYING,
        ACCEPTED,
        ABORTED,
        FAILED
    }

    enum FailureCode {
        NONE,
        QBER_EXCEEDED,
        INSUFFICIENT_SAMPLE,
        INSUFFICIENT_REMAINING_BITS,
        CLASSICAL_CHANNEL_NOT_AUTHENTICATED
    }

    enum ParticipantRole {
        SENDER,
        RECEIVER,
        EAVESDROPPER
    }

    static class ValidationException extends RuntimeException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class ProtocolException extends RuntimeException {
        ProtocolException(String message) {
            super(message);
        }
    }

    record ProtocolConfig(
        int transmissionCount,
        double channelNoise,
        double eavesdropperProbability,
        double sampleFraction,
        boolean authenticatedChannel
    ) {
        ProtocolConfig {
            if (transmissionCount < 100 ||
                transmissionCount > 1_000_000) {
                throw new ValidationException(
                    "Transmission count must be 100 to 1,000,000."
                );
            }

            validateProbability(channelNoise, "Channel noise");
            validateProbability(
                eavesdropperProbability,
                "Eavesdropper probability"
            );
            validateProbability(sampleFraction, "Sample fraction");

            if (sampleFraction == 0) {
                throw new ValidationException(
                    "Sample fraction must be positive."
                );
            }
        }
    }

    record SecurityPolicy(
        double maximumQber,
        int minimumSampleSize,
        int minimumRemainingBits,
        boolean requireAuthenticatedChannel
    ) {
        SecurityPolicy {
            validateProbability(maximumQber, "Maximum QBER");

            if (minimumSampleSize < 10 ||
                minimumRemainingBits < 1) {
                throw new ValidationException(
                    "Invalid minimum security requirements."
                );
            }
        }

        PolicyDecision evaluate(
            double qber,
            int sampleSize,
            int remainingBits,
            boolean authenticated
        ) {
            Set<FailureCode> failures =
                EnumSet.noneOf(FailureCode.class);

            if (qber > maximumQber) {
                failures.add(FailureCode.QBER_EXCEEDED);
            }

            if (sampleSize < minimumSampleSize) {
                failures.add(FailureCode.INSUFFICIENT_SAMPLE);
            }

            if (remainingBits < minimumRemainingBits) {
                failures.add(FailureCode.INSUFFICIENT_REMAINING_BITS);
            }

            if (requireAuthenticatedChannel && !authenticated) {
                failures.add(
                    FailureCode.CLASSICAL_CHANNEL_NOT_AUTHENTICATED
                );
            }

            return new PolicyDecision(
                failures.isEmpty(),
                Set.copyOf(failures)
            );
        }
    }

    record PolicyDecision(
        boolean eligible,
        Set<FailureCode> failures
    ) {
        PolicyDecision {
            failures = Set.copyOf(failures);
        }
    }

    record Participant(
        UUID id,
        String name,
        ParticipantRole role
    ) {
        Participant {
            Objects.requireNonNull(id);
            Objects.requireNonNull(role);

            if (name == null || name.isBlank()) {
                throw new ValidationException(
                    "Participant name cannot be blank."
                );
            }
        }
    }

    record Transmission(
        int position,
        int senderBit,
        Basis senderBasis,
        Basis receiverBasis,
        int receiverBit,
        boolean intercepted
    ) {
        Transmission {
            if (position < 0 ||
                (senderBit != 0 && senderBit != 1) ||
                (receiverBit != 0 && receiverBit != 1)) {
                throw new ValidationException(
                    "Invalid transmission data."
                );
            }

            Objects.requireNonNull(senderBasis);
            Objects.requireNonNull(receiverBasis);
        }
    }

    record AuditEvent(
        Instant timestamp,
        UUID sessionId,
        String eventType,
        String description
    ) {}

    record SessionReport(
        UUID sessionId,
        SessionState state,
        int transmittedBits,
        int siftedBits,
        int sampleSize,
        int errors,
        double qber,
        int demonstrationBits,
        PolicyDecision decision,
        List<String> warnings
    ) {
        SessionReport {
            warnings = List.copyOf(warnings);
        }
    }

    interface AuditListener {
        void onEvent(AuditEvent event);
    }

    static final class AuditService {
        private final List<AuditEvent> events =
            new CopyOnWriteArrayList<>();

        private final List<AuditListener> listeners =
            new CopyOnWriteArrayList<>();

        void subscribe(AuditListener listener) {
            listeners.add(Objects.requireNonNull(listener));
        }

        void publish(AuditEvent event) {
            events.add(event);

            for (AuditListener listener : listeners) {
                try {
                    listener.onEvent(event);
                } catch (RuntimeException exception) {
                    System.err.println(
                        "Audit listener failure: " +
                        exception.getMessage()
                    );
                }
            }
        }

        List<AuditEvent> getEvents() {
            return List.copyOf(events);
        }
    }

    static final class StateMachine {
        private SessionState current = SessionState.CREATED;

        private static final List<SessionState> TERMINAL =
            List.of(
                SessionState.ACCEPTED,
                SessionState.ABORTED,
                SessionState.FAILED
            );

        private static final java.util.Map<SessionState, Set<SessionState>>
            TRANSITIONS = java.util.Map.of(
                SessionState.CREATED,
                Set.of(SessionState.TRANSMITTING),

                SessionState.TRANSMITTING,
                Set.of(SessionState.SIFTING),

                SessionState.SIFTING,
                Set.of(SessionState.VERIFYING),

                SessionState.VERIFYING,
                Set.of(SessionState.ACCEPTED, SessionState.ABORTED),

                SessionState.ACCEPTED,
                Set.of(),

                SessionState.ABORTED,
                Set.of(),

                SessionState.FAILED,
                Set.of()
            );

        SessionState current() {
            return current;
        }

        void transition(SessionState next) {
            if (!TRANSITIONS.get(current).contains(next)) {
                throw new ProtocolException(
                    "Invalid transition: " + current + " -> " + next
                );
            }

            current = next;
        }

        void fail() {
            if (!TERMINAL.contains(current)) {
                current = SessionState.FAILED;
            }
        }
    }

    static final class BB84Session {
        private final UUID id = UUID.randomUUID();
        private final ProtocolConfig config;
        private final SecurityPolicy policy;
        private final SecureRandom random = new SecureRandom();
        private final StateMachine machine = new StateMachine();
        private final AuditService audit = new AuditService();

        private final Participant sender = new Participant(
            UUID.randomUUID(),
            "Alice",
            ParticipantRole.SENDER
        );

        private final Participant receiver = new Participant(
            UUID.randomUUID(),
            "Bob",
            ParticipantRole.RECEIVER
        );

        private final Participant eve = new Participant(
            UUID.randomUUID(),
            "Eve",
            ParticipantRole.EAVESDROPPER
        );

        private final List<Transmission> transmissions =
            new ArrayList<>();

        private final List<Transmission> sifted =
            new ArrayList<>();

        BB84Session(
            ProtocolConfig config,
            SecurityPolicy policy
        ) {
            this.config = Objects.requireNonNull(config);
            this.policy = Objects.requireNonNull(policy);
        }

        private int randomBit() {
            return random.nextInt(2);
        }

        private Basis randomBasis() {
            return randomBit() == 0
                ? Basis.RECTILINEAR
                : Basis.DIAGONAL;
        }

        private boolean event(double probability) {
            return random.nextDouble() < probability;
        }

        private int measure(
            int bit,
            Basis prepared,
            Basis measured
        ) {
            return prepared == measured ? bit : randomBit();
        }

        private void record(String type, String description) {
            audit.publish(new AuditEvent(
                Instant.now(),
                id,
                type,
                description
            ));
        }

        private void transmit() {
            machine.transition(SessionState.TRANSMITTING);

            record(
                "TRANSMISSION_STARTED",
                "Sender and receiver are preparing independent bases."
            );

            for (int index = 0;
                 index < config.transmissionCount();
                 index++) {

                int senderBit = randomBit();
                Basis senderBasis = randomBasis();
                Basis receiverBasis = randomBasis();

                int transmittedBit = senderBit;
                Basis transmittedBasis = senderBasis;

                boolean intercepted = event(
                    config.eavesdropperProbability()
                );

                if (intercepted) {
                    Basis eveBasis = randomBasis();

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

                if (event(config.channelNoise())) {
                    receiverBit ^= 1;
                }

                transmissions.add(new Transmission(
                    index,
                    senderBit,
                    senderBasis,
                    receiverBasis,
                    receiverBit,
                    intercepted
                ));
            }

            record(
                "TRANSMISSION_COMPLETED",
                transmissions.size() + " transmissions recorded."
            );
        }

        private void sift() {
            machine.transition(SessionState.SIFTING);

            for (Transmission transmission : transmissions) {
                if (transmission.senderBasis() ==
                    transmission.receiverBasis()) {
                    sifted.add(transmission);
                }
            }

            if (sifted.size() <=
                policy.minimumSampleSize() +
                policy.minimumRemainingBits()) {
                throw new ProtocolException(
                    "Insufficient matching-basis measurements."
                );
            }

            record(
                "SIFTING_COMPLETED",
                sifted.size() + " measurements retained."
            );
        }

        private SessionReport verify() {
            machine.transition(SessionState.VERIFYING);

            int sampleSize = Math.max(
                policy.minimumSampleSize(),
                (int) Math.ceil(
                    sifted.size() * config.sampleFraction()
                )
            );

            if (sampleSize >= sifted.size()) {
                throw new ProtocolException(
                    "Verification would expose the complete sifted key."
                );
            }

            List<Integer> indices = new ArrayList<>();

            for (int i = 0; i < sifted.size(); i++) {
                indices.add(i);
            }

            Collections.shuffle(indices, random);

            Set<Integer> selected = new HashSet<>(
                indices.subList(0, sampleSize)
            );

            int errors = 0;

            for (int index : selected) {
                Transmission transmission = sifted.get(index);

                if (transmission.senderBit() !=
                    transmission.receiverBit()) {
                    errors++;
                }
            }

            double qber = (double) errors / sampleSize;
            int remaining = sifted.size() - sampleSize;

            PolicyDecision decision = policy.evaluate(
                qber,
                sampleSize,
                remaining,
                config.authenticatedChannel()
            );

            machine.transition(
                decision.eligible()
                    ? SessionState.ACCEPTED
                    : SessionState.ABORTED
            );

            record(
                "QBER_VERIFIED",
                "QBER=" + qber +
                ", decision=" + decision.failures()
            );

            return new SessionReport(
                id,
                machine.current(),
                transmissions.size(),
                sifted.size(),
                sampleSize,
                errors,
                qber,
                decision.eligible() ? remaining : 0,
                decision,
                List.of(
                    "Classical simulation only.",
                    "No physical quantum states are generated.",
                    "No finite-key security analysis is implemented.",
                    "No information reconciliation or privacy amplification is implemented.",
                    "The retained bit count is not a certified secure key length."
                )
            );
        }

        SessionReport execute() {
            if (machine.current() != SessionState.CREATED) {
                throw new ProtocolException(
                    "Session has already been executed."
                );
            }

            try {
                transmit();
                sift();

                SessionReport report = verify();

                record(
                    "SESSION_COMPLETED",
                    report.state().name()
                );

                return report;

            } catch (RuntimeException exception) {
                machine.fail();

                record(
                    "SESSION_FAILED",
                    exception.getMessage()
                );

                throw exception;
            }
        }

        UUID id() {
            return id;
        }

        AuditService audit() {
            return audit;
        }
    }

    static final class Repository {
        private final java.util.Map<UUID, SessionReport> reports =
            new java.util.concurrent.ConcurrentHashMap<>();

        void save(SessionReport report) {
            SessionReport previous = reports.putIfAbsent(
                report.sessionId(),
                report
            );

            if (previous != null) {
                throw new ProtocolException(
                    "Duplicate session report."
                );
            }
        }

        List<SessionReport> findAll() {
            return List.copyOf(reports.values());
        }
    }

    static final class QuantumSecurityService {
        private final SecurityPolicy policy;
        private final Repository repository;

        QuantumSecurityService(
            SecurityPolicy policy,
            Repository repository
        ) {
            this.policy = Objects.requireNonNull(policy);
            this.repository = Objects.requireNonNull(repository);
        }

        SessionReport execute(ProtocolConfig config) {
            BB84Session session = new BB84Session(config, policy);

            session.audit().subscribe(event -> {
                System.out.println(
                    "[" + event.timestamp() + "] " +
                    event.eventType() + ": " +
                    event.description()
                );
            });

            SessionReport report = session.execute();
            repository.save(report);

            return report;
        }
    }

    private static void validateProbability(
        double value,
        String name
    ) {
        if (!Double.isFinite(value) ||
            value < 0 || value > 1) {
            throw new ValidationException(
                name + " must be between 0 and 1."
            );
        }
    }

    private static void runTests() {
        SecurityPolicy policy = new SecurityPolicy(
            0.11,
            20,
            10,
            true
        );

        PolicyDecision clean = policy.evaluate(
            0.01, 100, 200, true
        );

        if (!clean.eligible()) {
            throw new AssertionError("Clean-channel policy failed.");
        }

        PolicyDecision attack = policy.evaluate(
            0.35, 100, 200, true
        );

        if (attack.eligible()) {
            throw new AssertionError("High-QBER policy failed.");
        }

        PolicyDecision authentication = policy.evaluate(
            0.0, 100, 200, false
        );

        if (authentication.eligible()) {
            throw new AssertionError("Authentication policy failed.");
        }

        ProtocolConfig attackConfig = new ProtocolConfig(
            20_000,
            0.0,
            1.0,
            0.20,
            true
        );

        SessionReport report = new BB84Session(
            attackConfig,
            policy
        ).execute();

        if (report.state() != SessionState.ABORTED ||
            report.qber() < 0.10) {
            throw new AssertionError(
                "Intercept-resend simulation failed."
            );
        }

        System.out.println("All Java 17 tests passed.");
    }

    public static void main(String[] args) {
        try {
            if (args.length > 0 && args[0].equals("--test")) {
                runTests();
                return;
            }

            int bits = args.length > 0
                ? Integer.parseInt(args[0])
                : 10000;

            double noise = args.length > 1
                ? Double.parseDouble(args[1])
                : 0.01;

            double eve = args.length > 2
                ? Double.parseDouble(args[2])
                : 0.0;

            ProtocolConfig config = new ProtocolConfig(
                bits,
                noise,
                eve,
                0.20,
                true
            );

            SecurityPolicy policy = new SecurityPolicy(
                0.11,
                20,
                10,
                true
            );

            Repository repository = new Repository();

            QuantumSecurityService service =
                new QuantumSecurityService(policy, repository);

            SessionReport report = service.execute(config);

            System.out.println("\n========== ENTERPRISE REPORT ==========");
            System.out.println("Session: " + report.sessionId());
            System.out.println("State: " + report.state());
            System.out.println("Transmitted: " + report.transmittedBits());
            System.out.println("Sifted: " + report.siftedBits());
            System.out.println("Sample: " + report.sampleSize());
            System.out.println("Errors: " + report.errors());
            System.out.printf("QBER: %.4f%%%n", report.qber() * 100);
            System.out.println(
                "Demonstration bits: " + report.demonstrationBits()
            );
            System.out.println(
                "Security failures: " + report.decision().failures()
            );

            report.warnings().forEach(
                warning -> System.out.println("WARNING: " + warning)
            );

            System.out.println(
                "Persisted reports: " + repository.findAll().size()
            );

        } catch (Exception exception) {
            System.err.println(
                exception.getClass().getSimpleName() +
                ": " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
