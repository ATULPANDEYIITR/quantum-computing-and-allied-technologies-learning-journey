# Stabilizer Formalism: Mathematical Framework

## 1. Mathematical foundations

Stabilizer formalism is a mathematical framework for representing and manipulating quantum states through groups of Pauli operators. It provides an efficient representation for quantum systems whose states and operations remain within the stabilizer framework.

The formalism is particularly useful for Clifford quantum circuits, quantum error correction, entanglement analysis, and fault-tolerant quantum computation.

Instead of storing all complex amplitudes of a quantum state, the method stores a set of independent commuting Pauli operators that uniquely identifies a pure stabilizer state.

For an n-qubit system, a pure stabilizer state requires n independent commuting stabilizer generators.

### Pauli operators

The single-qubit Pauli operators are:

| Operator | Matrix | Description |
|---|---|---|
| I | Identity | Leaves the qubit unchanged |
| X | Bit flip | Exchanges computational basis states |
| Y | Bit and phase flip | Combines bit and phase transformations |
| Z | Phase flip | Changes the relative phase |

The Pauli group contains products of these operators and the global phases \(1,-1,i,-i\).

For an n-qubit system, a Pauli operator can be represented as:

\[
P(x,z)=i^rX^xZ^z
\]

where:

- \(x\) is an n-dimensional binary vector.
- \(z\) is an n-dimensional binary vector.
- \(r\) is an integer modulo four.
- \(X^x\) represents the tensor product of X operators selected by x.
- \(Z^z\) represents the tensor product of Z operators selected by z.

The convention in all five implementations is that X operators precede Z operators.

A Y operator has the representation:

\[
Y=iXZ
\]

This convention is important because Pauli multiplication is not generally commutative.

## 2. Binary symplectic representation

The binary symplectic representation converts Pauli algebra into operations on binary vectors.

Each Pauli operator is represented by:

\[
(x_1,\ldots,x_n,z_1,\ldots,z_n)
\]

Two Pauli operators \(P(x,z)\) and \(P(u,v)\) commute precisely when their symplectic inner product is zero:

\[
\langle(x,z),(u,v)\rangle
=
x\cdot v+z\cdot u
\pmod 2
\]

Therefore:

\[
P_1P_2=P_2P_1
\]

when:

\[
\langle(x,z),(u,v)\rangle=0
\]

When the result is one, the operators anticommute.

The binary symplectic representation makes commutation testing efficient. Its computational cost is linear in the number of qubits.

### Pauli multiplication

For the selected operator convention:

\[
P(x,z)P(u,v)
=
i^{r+s+2(z\cdot u)}
X^{x\oplus u}Z^{z\oplus v}
\]

The phase correction accounts for the exchange of Z and X operators.

Ignoring this correction produces incorrect signs in stabilizer generators and measurement results.

## 3. Stabilizer groups

A stabilizer group is an abelian subgroup of the n-qubit Pauli group that does not contain negative identity.

A stabilizer state is a simultaneous eigenstate of every operator in its stabilizer group.

For a generator \(g_i\):

\[
g_i|\psi\rangle=|\psi\rangle
\]

A pure n-qubit stabilizer state has n independent generators:

\[
S=\langle g_1,g_2,\ldots,g_n\rangle
\]

The generators must satisfy:

1. Every generator is Hermitian.
2. Every pair of generators commutes.
3. The binary generator vectors are linearly independent.
4. The number of generators equals the number of qubits.

The stabilizer projector is:

\[
|\psi\rangle\langle\psi|
=
\frac{1}{2^n}
\prod_{i=1}^{n}(I+g_i)
\]

This relationship connects the generator representation with the corresponding quantum-state density matrix.

### Computational basis state

The all-zero state is stabilized by:

\[
Z_0,Z_1,\ldots,Z_{n-1}
\]

Each generator has a positive eigenvalue.

The Python, JavaScript, C++17, and Java 17 implementations initialize their states using these generators.

## 4. Clifford operations

Clifford operations map Pauli operators to Pauli operators under conjugation.

For a Clifford operator \(U\):

\[
P'=UPU^\dagger
\]

Consequently, applying a Clifford gate to a stabilizer state requires transforming its generators rather than calculating a complete state vector.

The implementations support three important single- and two-qubit gate families.

### Hadamard gate

The Hadamard transformation exchanges X and Z:

\[
HXH=Z
\]

\[
HZH=X
\]

It also transforms:

\[
HYH=-Y
\]

The corresponding binary transformation exchanges the X and Z components of the selected qubit, with the required phase correction.

### Phase gate

The S gate is:

\[
S=
\begin{pmatrix}
1&0\\
0&i
\end{pmatrix}
\]

Its conjugation rules are:

\[
SXS^\dagger=Y
\]

\[
SZS^\dagger=Z
\]

The inverse phase gate is:

\[
S^\dagger XS=-Y
\]

\[
S^\dagger ZS=Z
\]

The phase correction is essential when a transformed generator contains both X and Z components.

### Controlled-NOT gate

CNOT has a control qubit and a target qubit.

Its conjugation rules are:

\[
X_c\rightarrow X_cX_t
\]

\[
Z_c\rightarrow Z_c
\]

\[
X_t\rightarrow X_t
\]

\[
Z_t\rightarrow Z_cZ_t
\]

CNOT is important because it creates entanglement when applied to an appropriate superposition.

All gate implementations reject invalid qubit indices and prohibit identical control and target indices.

## 5. Measurement

Computational-basis measurement corresponds to measuring the observable \(Z_q\).

There are two cases.

### Deterministic measurement

If the measured observable commutes with every stabilizer generator, the measurement outcome is already determined by the stabilizer group.

The implementation searches for a product of generators equal to either:

\[
+Z_q
\]

or:

\[
-Z_q
\]

The corresponding measurement outcomes are zero and one.

The product must include the correct Pauli phase.

### Probabilistic measurement

If at least one stabilizer generator anticommutes with the measurement observable, the outcome is probabilistic.

The simulator selects a generator that anticommutes with the observable.

It then:

1. Samples a binary measurement outcome.
2. Multiplies other anticommuting generators by the selected pivot generator.
3. Replaces the pivot generator with the measured observable.
4. Assigns the appropriate positive or negative phase.
5. Validates the resulting stabilizer group.

The updated generator set represents the post-measurement quantum state.

This is a projective measurement update, not merely a random output operation.

## 6. Bell state

The Bell state is a two-qubit entangled state:

\[
|\Phi^+\rangle=
\frac{|00\rangle+|11\rangle}{\sqrt{2}}
\]

Its stabilizer generators are:

\[
g_1=X_0X_1
\]

\[
g_2=Z_0Z_1
\]

The corresponding binary vectors are:

| Generator | X vector | Z vector |
|---|---|---|
| \(X_0X_1\) | 11 | 00 |
| \(Z_0Z_1\) | 00 | 11 |

Both generators commute, and their binary vectors are independent.

The circuit preparation is:

\[
|00\rangle
\xrightarrow{H_0}
\frac{|00\rangle+|10\rangle}{\sqrt{2}}
\]

\[
\xrightarrow{CNOT_{0,1}}
|\Phi^+\rangle
\]

Measuring both qubits produces correlated outcomes:

\[
00\quad\text{or}\quad11
\]

The four source implementations test this property using multiple random seeds.

## 7. GHZ state

The three-qubit Greenberger-Horne-Zeilinger state is:

\[
|GHZ\rangle=
\frac{|000\rangle+|111\rangle}{\sqrt{2}}
\]

Its stabilizer generators are:

\[
g_1=X_0X_1X_2
\]

\[
g_2=Z_0Z_1
\]

\[
g_3=Z_0Z_2
\]

The generators are independent and pairwise commuting.

The preparation circuit applies:

1. Hadamard to qubit zero.
2. CNOT from qubit zero to qubit one.
3. CNOT from qubit zero to qubit two.

Measurement produces either:

\[
000
\]

or:

\[
111
\]

The implementations use these correlations as integration tests for entanglement and measurement updates.

## 8. Implementation architecture

The five source files provide different engineering perspectives on the same mathematical framework.

| Deliverable | Primary responsibility |
|---|---|
| Python | Mathematical modeling and simulation |
| JavaScript | Event-driven circuit execution |
| C++17 | Efficient state and gate processing |
| Java 17 | Structured quantum-domain services |
| PostgreSQL | Persistent circuit and stabilizer data |

### Python implementation

The Python script uses immutable `Pauli` dataclasses and a mutable `StabilizerState` aggregate.

The main responsibilities are separated into:

- Pauli construction and multiplication.
- Symplectic commutation.
- Binary Gaussian elimination.
- Clifford conjugation.
- Stabilizer validation.
- Measurement.
- Circuit orchestration.

The `QuantumCircuit` class provides the circuit-facing interface.

Python's `random.Random` permits reproducible measurement experiments through explicit seeds.

The implementation uses standard-library functionality and requires no external quantum computing packages.

### JavaScript implementation

The JavaScript implementation uses immutable Pauli objects and an event-driven circuit service.

The `EventEmitter` class publishes gate-execution and measurement events.

A consumer can observe state transitions without changing the underlying mathematical representation.

The pseudorandom generator is implemented with xorshift32 so that experiments are reproducible across runs using the same seed and execution sequence.

The circuit engine validates gate arity and qubit indices before updating its state.

### C++17 implementation

The C++ implementation emphasizes explicit data structures, value semantics, STL containers, and exception-based validation.

Binary vectors use `std::vector<int>`.

The `StabilizerState` class owns the generator collection and measurement random engine.

The circuit wrapper provides a compact gate-execution interface.

The implementation also uses binary Gaussian elimination for independence validation.

### Java 17 implementation

The Java implementation separates mathematical objects from circuit services.

Its domain model includes:

- `Pauli`
- `Gate`
- `GateOperation`
- `MeasurementResult`
- `BinaryLinearAlgebra`
- `StabilizerState`
- `CircuitService`

The `GateOperation` record provides immutable operation descriptions.

The service layer centralizes circuit execution, and the state object controls generator updates.

The use of immutable Pauli objects prevents accidental modification of binary vectors after construction.

### PostgreSQL implementation

The SQL implementation represents circuits and their mathematical properties relationally.

Its main entities are:

| Table | Purpose |
|---|---|
| `circuits` | Circuit metadata and execution state |
| `circuit_gates` | Ordered Clifford gate operations |
| `stabilizer_generators` | Binary symplectic generators |
| `measurements` | Measurement observations |

The database uses foreign keys, uniqueness constraints, check constraints, and triggers to protect relational integrity.

The `symplectic_product` function evaluates the commutation relationship between two Pauli operators.

The `generator_commutation` view exposes pairwise generator relationships.

The `circuit_validation` view identifies generator-count errors and anticommuting generator pairs.

The `measurement_statistics` view aggregates measurement observations.

The registration and measurement procedures demonstrate transaction-aware database operations.

The database records mathematical structures and experimental observations. It does not independently execute Clifford conjugation or perform complete quantum-state measurement simulation.

## 9. Binary independence and validation

The binary generator matrix is constructed as:

\[
G=
\begin{bmatrix}
x_1&z_1\\
x_2&z_2\\
\vdots&\vdots\\
x_n&z_n
\end{bmatrix}
\]

A pure stabilizer state requires:

\[
\operatorname{rank}_{GF(2)}(G)=n
\]

Gaussian elimination over the finite field \(GF(2)\) uses XOR instead of ordinary subtraction.

This is implemented in all four programming-language implementations.

Validation checks include:

- Binary vector dimensions.
- Valid phase values.
- Hermiticity.
- Pairwise commutation.
- Generator independence.
- Correct generator count.
- Valid qubit indices.
- Valid CNOT operands.

These conditions prevent invalid mathematical states from entering subsequent circuit operations.

## 10. Computational complexity

Let n represent the number of qubits.

| Operation | Implementation complexity |
|---|---|
| Pauli construction | O(n) |
| Pauli multiplication | O(n) |
| Symplectic product | O(n) |
| Pairwise generator validation | O(n³) |
| Binary Gaussian elimination | O(n³) |
| Clifford gate transformation | O(n²) |
| Deterministic measurement search | O(2ⁿ × n²) |
| Probabilistic measurement update | O(n²) |

The deterministic measurement implementation enumerates generator subsets to identify the stabilizer product corresponding to the observable.

This is an intentionally straightforward method for small systems. A production simulator should use binary linear-system solving over \(GF(2)\), reducing the deterministic measurement computation to polynomial time.

The source implementations impose a 20-qubit upper bound to constrain exponential subset enumeration and memory consumption.

The stabilizer representation is substantially more compact than a full state-vector representation for large Clifford-only systems.

## 11. Practical limitations

The implementations have deliberately defined boundaries.

- They support pure stabilizer states.
- They support Clifford operations.
- They support computational-basis measurements.
- They do not implement arbitrary non-Clifford gates.
- They do not implement a general complex-amplitude state-vector simulator.
- They do not implement mixed-state stabilizer decompositions.
- They do not implement a complete quantum error-correction decoder.
- They do not simulate physical noise channels.

Non-Clifford operations such as the T gate generally take a stabilizer state outside the stabilizer-state representation.

Such operations require an extended computational method, such as stabilizer decomposition or state-vector simulation.

The implementations also do not model hardware connectivity, gate durations, physical decoherence, or device calibration.

## 12. Security, reliability, and engineering considerations

Quantum simulation software requires mathematical integrity as well as ordinary software reliability.

Important controls include:

- Validate every binary vector before accepting it.
- Reject dimension mismatches.
- Preserve phase information during operator multiplication.
- Validate stabilizer commutation after every Clifford operation.
- Prevent invalid gate operands.
- Use reproducible random seeds during testing.
- Separate simulation results from physical hardware measurements.
- Protect stored experimental records against unauthorized modification.
- Use transactions when inserting related circuit and measurement records.
- Avoid treating database commutation validation as proof of generator independence.

The random generators in these examples are intended for reproducible mathematical experiments, not cryptographic randomness.

Database constraints enforce local integrity conditions. Full mathematical independence validation and phase-aware state evolution remain responsibilities of the simulation engine.

## 13. Execution and verification

| Source file | Execution |
|---|---|
| Python | `python stabilizer.py` |
| JavaScript | `node stabilizer.js` |
| C++17 | `g++ -std=c++17 -O2 stabilizer.cpp -o stabilizer` |
| Java 17 | `javac StabilizerFormalism.java` followed by `java StabilizerFormalism` |
| PostgreSQL | Execute the SQL script using a PostgreSQL client |

The implementations verify:

- Pauli anticommutation.
- Binary symplectic products.
- Stabilizer generator independence.
- Clifford gate transformations.
- Bell-state measurement correlations.
- GHZ-state measurement correlations.
- Phase-gate transformations.
- Invalid CNOT rejection.
- Invalid Pauli representation rejection.

The expected Bell-state measurement results are `00` and `11`.

The expected GHZ-state measurement results are `000` and `111`.

These checks establish consistency of the implemented mathematical operations for the tested circuits.
