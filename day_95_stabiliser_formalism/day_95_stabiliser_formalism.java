import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Random;
import java.util.Set;

/*
 * Stabilizer Formalism: Enterprise-style quantum circuit model.
 *
 * Java version: 17
 * Dependencies: None
 *
 * Architecture:
 * - Immutable Pauli value objects
 * - Binary symplectic algebra
 * - Stabilizer state aggregate
 * - Clifford gate service
 * - Measurement service
 * - Circuit execution and validation
 * - Reproducible experiments
 */

public class StabilizerFormalism {

    public enum Gate {
        H, S, SDG, CNOT
    }

    public static class StabilizerException extends RuntimeException {
        public StabilizerException(String message) {
            super(message);
        }
    }

    public record GateOperation(Gate gate, List<Integer> qubits) {
        public GateOperation {
            if (gate == null || qubits == null) {
                throw new StabilizerException("Invalid gate operation.");
            }

            qubits = List.copyOf(qubits);

            int expected = gate == Gate.CNOT ? 2 : 1;

            if (qubits.size() != expected) {
                throw new StabilizerException("Incorrect gate arity.");
            }
        }
    }

    public record MeasurementResult(
        int qubit,
        int outcome,
        boolean deterministic
    ) {}

    public static final class Pauli {
        private final int[] x;
        private final int[] z;
        private final int phase;

        public Pauli(int[] x, int[] z, int phase) {
            if (
                x == null ||
                z == null ||
                x.length == 0 ||
                x.length != z.length
            ) {
                throw new StabilizerException("Invalid Pauli dimensions.");
            }

            if (phase < 0 || phase > 3) {
                throw new StabilizerException("Invalid Pauli phase.");
            }

            this.x = x.clone();
            this.z = z.clone();
            this.phase = phase;

            for (int bit : this.x) {
                if (bit != 0 && bit != 1) {
                    throw new StabilizerException("X vector is not binary.");
                }
            }

            for (int bit : this.z) {
                if (bit != 0 && bit != 1) {
                    throw new StabilizerException("Z vector is not binary.");
                }
            }
        }

        public int size() {
            return x.length;
        }

        public int phase() {
            return phase;
        }

        public int[] x() {
            return x.clone();
        }

        public int[] z() {
            return z.clone();
        }

        public Pauli multiply(Pauli other) {
            check(other);

            int[] nx = new int[size()];
            int[] nz = new int[size()];

            int cross = 0;

            for (int i = 0; i < size(); i++) {
                cross += z[i] * other.x[i];
                nx[i] = x[i] ^ other.x[i];
                nz[i] = z[i] ^ other.z[i];
            }

            return new Pauli(
                nx,
                nz,
                (phase + other.phase + 2 * cross) % 4
            );
        }

        public int symplecticProduct(Pauli other) {
            check(other);

            int result = 0;

            for (int i = 0; i < size(); i++) {
                result ^= (
                    (x[i] & other.z[i]) ^
                    (z[i] & other.x[i])
                );
            }

            return result;
        }

        public boolean commutesWith(Pauli other) {
            return symplecticProduct(other) == 0;
        }

        private void check(Pauli other) {
            if (other == null || size() != other.size()) {
                throw new StabilizerException("Incompatible Pauli operators.");
            }
        }

        @Override
        public String toString() {
            StringBuilder result = new StringBuilder(
                new String[]{"+", "+i", "-", "-i"}[phase]
            );

            for (int i = 0; i < size(); i++) {
                if (x[i] == 0 && z[i] == 0) result.append("I");
                else if (x[i] == 1 && z[i] == 0) result.append("X");
                else if (x[i] == 0 && z[i] == 1) result.append("Z");
                else result.append("Y");
            }

            return result.toString();
        }
    }

    public static final class BinaryLinearAlgebra {

        private BinaryLinearAlgebra() {}

        public static int rank(int[][] input) {
            if (input.length == 0) return 0;

            int[][] matrix = Arrays.stream(input)
                .map(int[]::clone)
                .toArray(int[][]::new);

            int columns = matrix[0].length;

            for (int[] row : matrix) {
                if (row.length != columns) {
                    throw new StabilizerException(
                        "Matrix must be rectangular."
                    );
                }
            }

            int rank = 0;

            for (int col = 0; col < columns; col++) {
                int pivot = rank;

                while (
                    pivot < matrix.length &&
                    matrix[pivot][col] == 0
                ) {
                    pivot++;
                }

                if (pivot == matrix.length) continue;

                int[] temp = matrix[rank];
                matrix[rank] = matrix[pivot];
                matrix[pivot] = temp;

                for (int row = 0; row < matrix.length; row++) {
                    if (row != rank && matrix[row][col] == 1) {
                        for (int j = 0; j < columns; j++) {
                            matrix[row][j] ^= matrix[rank][j];
                        }
                    }
                }

                rank++;

                if (rank == matrix.length) break;
            }

            return rank;
        }
    }

    public static final class PauliFactory {

        private PauliFactory() {}

        public static Pauli identity(int n) {
            return new Pauli(new int[n], new int[n], 0);
        }

        public static Pauli single(int n, int q, String operator) {
            if (q < 0 || q >= n) {
                throw new StabilizerException("Invalid qubit index.");
            }

            int[] x = new int[n];
            int[] z = new int[n];

            int phase = 0;

            switch (operator) {
                case "I" -> {}
                case "X" -> x[q] = 1;
                case "Z" -> z[q] = 1;
                case "Y" -> {
                    x[q] = 1;
                    z[q] = 1;
                    phase = 1;
                }
                default -> throw new StabilizerException(
                    "Unsupported Pauli operator."
                );
            }

            return new Pauli(x, z, phase);
        }
    }

    public static final class StabilizerState {
        private final int n;
        private final Random random;
        private final List<Pauli> generators;

        public StabilizerState(int n, long seed) {
            if (n < 1 || n > 20) {
                throw new StabilizerException(
                    "Qubit count must be between 1 and 20."
                );
            }

            this.n = n;
            this.random = new Random(seed);
            this.generators = new ArrayList<>();

            for (int q = 0; q < n; q++) {
                generators.add(
                    PauliFactory.single(n, q, "Z")
                );
            }

            validate();
        }

        public void validate() {
            if (generators.size() != n) {
                throw new StabilizerException("Incorrect generator count.");
            }

            int[][] matrix = new int[n][2 * n];

            for (int i = 0; i < n; i++) {
                Pauli generator = generators.get(i);

                if (
                    generator.size() != n ||
                    (generator.phase() != 0 && generator.phase() != 2)
                ) {
                    throw new StabilizerException(
                        "Generators must be Hermitian."
                    );
                }

                System.arraycopy(generator.x(), 0, matrix[i], 0, n);
                System.arraycopy(generator.z(), 0, matrix[i], n, n);

                for (int j = i + 1; j < n; j++) {
                    if (!generator.commutesWith(generators.get(j))) {
                        throw new StabilizerException(
                            "Generators must commute."
                        );
                    }
                }
            }

            if (BinaryLinearAlgebra.rank(matrix) != n) {
                throw new StabilizerException(
                    "Generators must be independent."
                );
            }
        }

        private void conjugate(Pauli[] mapping) {
            List<Pauli> updated = new ArrayList<>();

            for (Pauli generator : generators) {
                Pauli result = new Pauli(
                    new int[n],
                    new int[n],
                    generator.phase()
                );

                int[] x = generator.x();
                int[] z = generator.z();

                for (int q = 0; q < n; q++) {
                    if (x[q] == 1) {
                        result = result.multiply(mapping[q]);
                    }
                }

                for (int q = 0; q < n; q++) {
                    if (z[q] == 1) {
                        result = result.multiply(mapping[n + q]);
                    }
                }

                updated.add(result);
            }

            generators.clear();
            generators.addAll(updated);
            validate();
        }

        public void applyH(int q) {
            checkQubit(q);

            Pauli[] mapping = new Pauli[2 * n];

            for (int i = 0; i < n; i++) {
                mapping[i] = PauliFactory.single(
                    n, i, i == q ? "Z" : "X"
                );

                mapping[n + i] = PauliFactory.single(
                    n, i, i == q ? "X" : "Z"
                );
            }

            conjugate(mapping);
        }

        public void applyS(int q, boolean inverse) {
            checkQubit(q);

            Pauli[] mapping = new Pauli[2 * n];

            for (int i = 0; i < n; i++) {
                mapping[i] = PauliFactory.single(
                    n, i, i == q ? "Y" : "X"
                );

                if (i == q && inverse) {
                    Pauli y = mapping[i];
                    mapping[i] = new Pauli(y.x(), y.z(), 3);
                }

                mapping[n + i] = PauliFactory.single(n, i, "Z");
            }

            conjugate(mapping);
        }

        public void applyCNOT(int control, int target) {
            checkQubit(control);
            checkQubit(target);

            if (control == target) {
                throw new StabilizerException(
                    "CNOT control and target must differ."
                );
            }

            Pauli[] mapping = new Pauli[2 * n];

            for (int i = 0; i < n; i++) {
                int[] x = new int[n];
                int[] z = new int[n];

                x[i] = 1;
                if (i == control) x[target] = 1;

                mapping[i] = new Pauli(x, new int[n], 0);

                z[i] = 1;
                if (i == target) z[control] = 1;

                mapping[n + i] = new Pauli(new int[n], z, 0);
            }

            conjugate(mapping);
        }

        private int deterministicOutcome(Pauli target) {
            int combinations = 1 << n;

            for (int mask = 0; mask < combinations; mask++) {
                Pauli product = PauliFactory.identity(n);

                for (int i = 0; i < n; i++) {
                    if ((mask & (1 << i)) != 0) {
                        product = product.multiply(generators.get(i));
                    }
                }

                if (
                    Arrays.equals(product.x(), target.x()) &&
                    Arrays.equals(product.z(), target.z())
                ) {
                    if (product.phase() == 0) return 0;
                    if (product.phase() == 2) return 1;
                }
            }

            throw new StabilizerException(
                "Unable to derive measurement eigenvalue."
            );
        }

        public MeasurementResult measureZ(int q) {
            checkQubit(q);

            Pauli observable = PauliFactory.single(n, q, "Z");

            int pivot = -1;

            for (int i = 0; i < n; i++) {
                if (!generators.get(i).commutesWith(observable)) {
                    pivot = i;
                    break;
                }
            }

            if (pivot == -1) {
                return new MeasurementResult(
                    q,
                    deterministicOutcome(observable),
                    true
                );
            }

            int outcome = random.nextInt(2);
            Pauli pivotGenerator = generators.get(pivot);

            for (int i = 0; i < n; i++) {
                if (
                    i != pivot &&
                    !generators.get(i).commutesWith(observable)
                ) {
                    generators.set(
                        i,
                        generators.get(i).multiply(pivotGenerator)
                    );
                }
            }

            generators.set(
                pivot,
                new Pauli(
                    observable.x(),
                    observable.z(),
                    outcome == 1 ? 2 : 0
                )
            );

            validate();

            return new MeasurementResult(q, outcome, false);
        }

        public List<String> describe() {
            return generators.stream()
                .map(Pauli::toString)
                .toList();
        }

        private void checkQubit(int q) {
            if (q < 0 || q >= n) {
                throw new StabilizerException("Invalid qubit index.");
            }
        }
    }

    public static final class CircuitService {
        private final StabilizerState state;
        private final List<GateOperation> operations = new ArrayList<>();

        public CircuitService(int n, long seed) {
            state = new StabilizerState(n, seed);
        }

        public void execute(GateOperation operation) {
            switch (operation.gate()) {
                case H -> state.applyH(operation.qubits().get(0));
                case S -> state.applyS(operation.qubits().get(0), false);
                case SDG -> state.applyS(operation.qubits().get(0), true);
                case CNOT -> state.applyCNOT(
                    operation.qubits().get(0),
                    operation.qubits().get(1)
                );
            }

            operations.add(operation);
        }

        public List<MeasurementResult> measureAll() {
            List<MeasurementResult> results = new ArrayList<>();

            for (int q = 0; q < state.describe().size(); q++) {
                results.add(state.measureZ(q));
            }

            return List.copyOf(results);
        }

        public StabilizerState state() {
            return state;
        }

        public List<GateOperation> operations() {
            return List.copyOf(operations);
        }
    }

    private static CircuitService bell(long seed) {
        CircuitService circuit = new CircuitService(2, seed);

        circuit.execute(new GateOperation(Gate.H, List.of(0)));
        circuit.execute(new GateOperation(Gate.CNOT, List.of(0, 1)));

        return circuit;
    }

    private static CircuitService ghz(long seed) {
        CircuitService circuit = new CircuitService(3, seed);

        circuit.execute(new GateOperation(Gate.H, List.of(0)));
        circuit.execute(new GateOperation(Gate.CNOT, List.of(0, 1)));
        circuit.execute(new GateOperation(Gate.CNOT, List.of(0, 2)));

        return circuit;
    }

    private static String outcome(List<MeasurementResult> results) {
        StringBuilder result = new StringBuilder();

        for (MeasurementResult measurement : results) {
            result.append(measurement.outcome());
        }

        return result.toString();
    }

    public static void main(String[] args) {
        try {
            System.out.println("STABILIZER FORMALISM");
            System.out.println("====================");

            Pauli x = PauliFactory.single(1, 0, "X");
            Pauli z = PauliFactory.single(1, 0, "Z");

            System.out.println(
                "X-Z symplectic product: " + x.symplecticProduct(z)
            );

            CircuitService bell = bell(42);

            System.out.println("\nBell generators:");
            bell.state().describe().forEach(System.out::println);

            Set<String> bellResults = new HashSet<>();

            for (int seed = 0; seed < 100; seed++) {
                bellResults.add(outcome(bell(seed).measureAll()));
            }

            if (!bellResults.equals(Set.of("00", "11"))) {
                throw new StabilizerException("Bell test failed.");
            }

            System.out.println("Bell outcomes: " + bellResults);

            Set<String> ghzResults = new HashSet<>();

            for (int seed = 0; seed < 100; seed++) {
                ghzResults.add(outcome(ghz(seed).measureAll()));
            }

            if (!ghzResults.equals(Set.of("000", "111"))) {
                throw new StabilizerException("GHZ test failed.");
            }

            System.out.println("GHZ outcomes: " + ghzResults);

            CircuitService phase = new CircuitService(1, 42);

            phase.execute(new GateOperation(Gate.H, List.of(0)));
            phase.execute(new GateOperation(Gate.S, List.of(0)));

            System.out.println(
                "H followed by S: " + phase.state().describe()
            );

            try {
                CircuitService invalid = new CircuitService(2, 42);

                invalid.execute(
                    new GateOperation(Gate.CNOT, List.of(0, 0))
                );
            } catch (StabilizerException error) {
                System.out.println(
                    "Expected validation error: " + error.getMessage()
                );
            }

            System.out.println("\nAll enterprise validation tests passed.");

        } catch (RuntimeException error) {
            System.err.println("Execution failed: " + error.getMessage());
            System.exit(1);
        }
    }
}
