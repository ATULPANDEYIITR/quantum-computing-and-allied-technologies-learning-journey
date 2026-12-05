import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Random;
import java.util.Set;

/*
 * Surface Code Enterprise Quantum Error Correction Model
 *
 * Java 17 implementation of a toric-code processing architecture.
 *
 * Domain components:
 * - Lattice configuration
 * - Stabilizer measurements
 * - Pauli error channels
 * - Syndrome records
 * - Minimum-weight matching decoder
 * - Correction service
 * - Logical failure evaluation
 * - Experiment reporting
 */

public class SurfaceCodeEngine {

    enum Pauli {
        X, Z
    }

    enum ExperimentState {
        CREATED,
        RUNNING,
        COMPLETED,
        FAILED
    }

    record Edge(int destination, int qubit) {}

    record Syndrome(Pauli errorType, List<Integer> defects) {
        Syndrome {
            Objects.requireNonNull(errorType);
            defects = List.copyOf(defects);
        }
    }

    record RoundReport(
        int round,
        int xDefects,
        int zDefects,
        int corrections,
        boolean logicalFailure
    ) {}

    record MatchingResult(
        int cost,
        List<int[]> pairs
    ) {}

    static final class ConfigurationException
            extends RuntimeException {
        ConfigurationException(String message) {
            super(message);
        }
    }

    static final class DecodingException
            extends RuntimeException {
        DecodingException(String message) {
            super(message);
        }
    }

    static final class ToricLattice {
        private final int distance;
        private final int vertexCount;
        private final int qubitCount;

        private final List<Set<Integer>> xChecks =
                new ArrayList<>();

        private final List<Set<Integer>> zChecks =
                new ArrayList<>();

        private final Set<Integer> logicalX =
                new HashSet<>();

        private final Set<Integer> logicalZ =
                new HashSet<>();

        ToricLattice(int distance) {
            if (distance < 3 || distance > 15) {
                throw new ConfigurationException(
                    "Distance must be between 3 and 15."
                );
            }

            this.distance = distance;
            this.vertexCount = distance * distance;
            this.qubitCount = 2 * vertexCount;

            buildChecks();
            validateCommutation();

            for (int x = 0; x < distance; x++) {
                logicalX.add(horizontal(x, 0));
            }

            for (int y = 0; y < distance; y++) {
                logicalZ.add(vertical(0, y));
            }
        }

        private int vertex(int x, int y) {
            int wrappedX = Math.floorMod(x, distance);
            int wrappedY = Math.floorMod(y, distance);
            return wrappedY * distance + wrappedX;
        }

        private int horizontal(int x, int y) {
            return vertex(x, y);
        }

        private int vertical(int x, int y) {
            return vertex(x, y) + vertexCount;
        }

        private void buildChecks() {
            for (int y = 0; y < distance; y++) {
                for (int x = 0; x < distance; x++) {
                    Set<Integer> star = new HashSet<>();

                    Collections.addAll(
                        star,
                        horizontal(x, y),
                        horizontal(x - 1, y),
                        vertical(x, y),
                        vertical(x, y - 1)
                    );

                    xChecks.add(Set.copyOf(star));

                    Set<Integer> plaquette = new HashSet<>();

                    Collections.addAll(
                        plaquette,
                        horizontal(x, y),
                        horizontal(x, y + 1),
                        vertical(x, y),
                        vertical(x + 1, y)
                    );

                    zChecks.add(Set.copyOf(plaquette));
                }
            }
        }

        private void validateCommutation() {
            for (Set<Integer> xCheck : xChecks) {
                for (Set<Integer> zCheck : zChecks) {
                    long overlap = xCheck.stream()
                        .filter(zCheck::contains)
                        .count();

                    if (overlap % 2 != 0) {
                        throw new ConfigurationException(
                            "Stabilizer commutation violation."
                        );
                    }
                }
            }
        }

        int distance() {
            return distance;
        }

        int qubitCount() {
            return qubitCount;
        }

        int xStabilizerCount() {
            return xChecks.size();
        }

        int zStabilizerCount() {
            return zChecks.size();
        }

        Syndrome measureX(Set<Integer> zErrors) {
            return measure(zErrors, xChecks, Pauli.Z);
        }

        Syndrome measureZ(Set<Integer> xErrors) {
            return measure(xErrors, zChecks, Pauli.X);
        }

        private Syndrome measure(
                Set<Integer> errors,
                List<Set<Integer>> checks,
                Pauli type) {

            List<Integer> defects = new ArrayList<>();

            for (int i = 0; i < checks.size(); i++) {
                int parity = 0;

                for (int q : checks.get(i)) {
                    if (errors.contains(q)) {
                        parity ^= 1;
                    }
                }

                if (parity != 0) {
                    defects.add(i);
                }
            }

            return new Syndrome(type, defects);
        }

        private List<List<Edge>> buildGraph(Pauli type) {
            List<List<Edge>> graph = new ArrayList<>();

            for (int i = 0; i < vertexCount; i++) {
                graph.add(new ArrayList<>());
            }

            for (int y = 0; y < distance; y++) {
                for (int x = 0; x < distance; x++) {
                    int current = vertex(x, y);
                    int right = vertex(x + 1, y);
                    int down = vertex(x, y + 1);

                    int rightEdge = type == Pauli.Z
                        ? horizontal(x, y)
                        : vertical(x + 1, y);

                    int downEdge = type == Pauli.Z
                        ? vertical(x, y)
                        : horizontal(x, y + 1);

                    graph.get(current).add(
                        new Edge(right, rightEdge)
                    );

                    graph.get(right).add(
                        new Edge(current, rightEdge)
                    );

                    graph.get(current).add(
                        new Edge(down, downEdge)
                    );

                    graph.get(down).add(
                        new Edge(current, downEdge)
                    );
                }
            }

            return graph;
        }

        private List<Integer> shortestPath(
                int start,
                int target,
                List<List<Edge>> graph) {

            int[] parent = new int[vertexCount];
            int[] parentEdge = new int[vertexCount];

            java.util.Arrays.fill(parent, -1);
            java.util.Arrays.fill(parentEdge, -1);

            ArrayDeque<Integer> queue = new ArrayDeque<>();
            queue.add(start);
            parent[start] = start;

            while (!queue.isEmpty()) {
                int current = queue.removeFirst();

                if (current == target) {
                    break;
                }

                for (Edge edge : graph.get(current)) {
                    if (parent[edge.destination()] != -1) {
                        continue;
                    }

                    parent[edge.destination()] = current;
                    parentEdge[edge.destination()] = edge.qubit();

                    queue.addLast(edge.destination());
                }
            }

            if (parent[target] == -1) {
                throw new DecodingException(
                    "No path between syndrome defects."
                );
            }

            List<Integer> path = new ArrayList<>();
            int current = target;

            while (current != start) {
                path.add(parentEdge[current]);
                current = parent[current];
            }

            return path;
        }

        Set<Integer> decode(Syndrome syndrome) {
            List<Integer> defects = syndrome.defects();
            int n = defects.size();

            if (n == 0) {
                return new HashSet<>();
            }

            if (n % 2 != 0) {
                throw new DecodingException(
                    "Odd syndrome parity on periodic lattice."
                );
            }

            if (n > 62) {
                throw new DecodingException(
                    "Exact decoder supports at most 62 defects."
                );
            }

            List<List<Edge>> graph =
                    buildGraph(syndrome.errorType());

            int[][] costs = new int[n][n];

            Map<String, List<Integer>> paths =
                    new HashMap<>();

            for (int i = 0; i < n; i++) {
                for (int j = i + 1; j < n; j++) {
                    List<Integer> path = shortestPath(
                        defects.get(i),
                        defects.get(j),
                        graph
                    );

                    costs[i][j] = path.size();
                    costs[j][i] = path.size();

                    paths.put(i + ":" + j, path);
                }
            }

            Map<Long, MatchingResult> memo = new HashMap<>();

            long fullMask = (1L << n) - 1;

            MatchingResult result = match(
                costs, fullMask, memo
            );

            Set<Integer> correction = new HashSet<>();

            for (int[] pair : result.pairs()) {
                String key = pair[0] + ":" + pair[1];

                for (int q : paths.get(key)) {
                    if (!correction.add(q)) {
                        correction.remove(q);
                    }
                }
            }

            return correction;
        }

        private MatchingResult match(
                int[][] costs,
                long mask,
                Map<Long, MatchingResult> memo) {

            if (mask == 0) {
                return new MatchingResult(0, List.of());
            }

            if (memo.containsKey(mask)) {
                return memo.get(mask);
            }

            int n = costs.length;
            int first = Long.numberOfTrailingZeros(mask);

            long remaining = mask & ~(1L << first);

            MatchingResult best = new MatchingResult(
                Integer.MAX_VALUE,
                List.of()
            );

            for (int second = first + 1; second < n; second++) {
                long bit = 1L << second;

                if ((remaining & bit) == 0) {
                    continue;
                }

                MatchingResult sub = match(
                    costs,
                    remaining & ~bit,
                    memo
                );

                int candidateCost =
                    sub.cost() + costs[first][second];

                if (candidateCost < best.cost()) {
                    List<int[]> pairs =
                            new ArrayList<>(sub.pairs());

                    pairs.add(new int[]{first, second});

                    best = new MatchingResult(
                        candidateCost,
                        List.copyOf(pairs)
                    );
                }
            }

            memo.put(mask, best);
            return best;
        }

        void applyCorrection(
                Set<Integer> errors,
                Set<Integer> correction) {

            for (int q : correction) {
                if (!errors.add(q)) {
                    errors.remove(q);
                }
            }
        }

        boolean logicalFailure(
                Set<Integer> xErrors,
                Set<Integer> zErrors) {

            return oddIntersection(xErrors, logicalZ)
                || oddIntersection(zErrors, logicalX);
        }

        private boolean oddIntersection(
                Set<Integer> first,
                Set<Integer> second) {

            int parity = 0;

            for (int q : first) {
                if (second.contains(q)) {
                    parity ^= 1;
                }
            }

            return parity != 0;
        }
    }

    interface NoiseChannel {
        boolean occurs(Random random);
    }

    static final class IndependentPauliNoise
            implements NoiseChannel {

        private final double probability;

        IndependentPauliNoise(double probability) {
            if (!Double.isFinite(probability) ||
                    probability < 0 || probability > 1) {
                throw new ConfigurationException(
                    "Invalid noise probability."
                );
            }

            this.probability = probability;
        }

        @Override
        public boolean occurs(Random random) {
            return random.nextDouble() < probability;
        }
    }

    static final class ExperimentService {
        private final ToricLattice lattice;
        private final NoiseChannel channel;
        private final Random random;

        private ExperimentState state =
                ExperimentState.CREATED;

        ExperimentService(
                int distance,
                double probability,
                long seed) {

            lattice = new ToricLattice(distance);
            channel = new IndependentPauliNoise(probability);
            random = new Random(seed);
        }

        List<RoundReport> execute(int rounds) {
            if (rounds <= 0) {
                throw new ConfigurationException(
                    "Round count must be positive."
                );
            }

            if (state != ExperimentState.CREATED) {
                throw new IllegalStateException(
                    "Experiment can only execute once."
                );
            }

            state = ExperimentState.RUNNING;

            List<RoundReport> reports = new ArrayList<>();

            try {
                for (int round = 1; round <= rounds; round++) {
                    reports.add(executeRound(round));
                }

                state = ExperimentState.COMPLETED;

                return List.copyOf(reports);

            } catch (RuntimeException exception) {
                state = ExperimentState.FAILED;
                throw exception;
            }
        }

        private RoundReport executeRound(int round) {
            Set<Integer> xErrors = new HashSet<>();
            Set<Integer> zErrors = new HashSet<>();

            for (int q = 0; q < lattice.qubitCount(); q++) {
                if (channel.occurs(random)) {
                    xErrors.add(q);
                }

                if (channel.occurs(random)) {
                    zErrors.add(q);
                }
            }

            Syndrome xSyndrome = lattice.measureX(zErrors);
            Syndrome zSyndrome = lattice.measureZ(xErrors);

            Set<Integer> xCorrection =
                    lattice.decode(zSyndrome);

            Set<Integer> zCorrection =
                    lattice.decode(xSyndrome);

            lattice.applyCorrection(xErrors, xCorrection);
            lattice.applyCorrection(zErrors, zCorrection);

            return new RoundReport(
                round,
                xSyndrome.defects().size(),
                zSyndrome.defects().size(),
                xCorrection.size() + zCorrection.size(),
                lattice.logicalFailure(xErrors, zErrors)
            );
        }

        ExperimentState state() {
            return state;
        }

        ToricLattice lattice() {
            return lattice;
        }
    }

    private static void runTests() {
        ToricLattice lattice = new ToricLattice(3);

        if (lattice.qubitCount() != 18 ||
                lattice.xStabilizerCount() != 9 ||
                lattice.zStabilizerCount() != 9) {
            throw new AssertionError(
                "Lattice structure test failed."
            );
        }

        Set<Integer> xError = new HashSet<>();
        xError.add(0);

        Syndrome syndrome = lattice.measureZ(xError);

        if (syndrome.defects().size() != 2) {
            throw new AssertionError(
                "Syndrome extraction test failed."
            );
        }

        Set<Integer> correction = lattice.decode(syndrome);

        lattice.applyCorrection(xError, correction);

        if (lattice.logicalFailure(
                xError, new HashSet<>())) {
            throw new AssertionError(
                "Single-qubit correction failed."
            );
        }

        System.out.println("All Java 17 tests passed.");
    }

    public static void main(String[] args) {
        try {
            runTests();

            int distance = 3;
            int rounds = 5;
            double probability = 0.08;
            long seed = 42;

            ExperimentService experiment =
                new ExperimentService(
                    distance,
                    probability,
                    seed
                );

            ToricLattice lattice = experiment.lattice();

            System.out.println(
                "\nSURFACE CODE ENTERPRISE QEC ENGINE"
            );

            System.out.println(
                "Code distance: " + lattice.distance()
            );

            System.out.println(
                "Data qubits: " + lattice.qubitCount()
            );

            System.out.println(
                "X stabilizers: " +
                lattice.xStabilizerCount()
            );

            System.out.println(
                "Z stabilizers: " +
                lattice.zStabilizerCount()
            );

            System.out.println("Encoded logical qubits: 2");

            List<RoundReport> reports =
                experiment.execute(rounds);

            reports.forEach(System.out::println);

            long failures = reports.stream()
                .filter(RoundReport::logicalFailure)
                .count();

            System.out.println(
                "Logical failure rate: " +
                (double) failures / rounds
            );

            System.out.println(
                "Experiment state: " + experiment.state()
            );

        } catch (RuntimeException exception) {
            System.err.println(
                "QEC execution failed: " +
                exception.getMessage()
            );

            System.exit(1);
        }
    }
}
