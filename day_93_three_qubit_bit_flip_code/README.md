# Three-Qubit Bit-Flip Quantum Error Correction

## Technical Scope

This project implements the three-qubit bit-flip quantum error-correcting code using five complementary technical perspectives:

- Python: State-vector simulation and automated testing.
- JavaScript: Event-driven quantum simulation and asynchronous experiment execution.
- C++17: Efficient fixed-size state-vector operations and syndrome decoding.
- Java 17: An enterprise-oriented model using immutable domain objects and dedicated services.
- PostgreSQL: Relational storage, experiment management, integrity constraints, and analytical reporting.

The central objective is to encode one logical qubit into three physical qubits and recover the logical information when any one physical qubit experiences a Pauli-X error.

The implementations distinguish quantum-state representation, physical errors, syndrome measurements, error identification, recovery operations, and logical-state fidelity.

## Quantum Information Fundamentals

### Logical quantum state

An arbitrary normalized single-qubit pure state is represented as:

    |psi> = alpha|0> + beta|1>

where:

- `alpha` is the complex amplitude of the zero state.
- `beta` is the complex amplitude of the one state.
- `|alpha|² + |beta|² = 1`.

The computational-basis measurement probabilities are:

- Probability of zero: `|alpha|²`.
- Probability of one: `|beta|²`.

The three-qubit bit-flip code encodes this state as:

    |0_L> = |000>
    |1_L> = |111>

    |psi_L> = alpha|000> + beta|111>

The encoded state occupies an eight-dimensional Hilbert space because three two-level quantum systems have `2³ = 8` computational basis states.

Only two of these basis states are occupied by the ideal encoded logical state.

### State-vector representation

A general three-qubit state is:

    |psi> = a0|000> + a1|001> + ... + a7|111>

Its state vector is:

    [a0, a1, a2, a3, a4, a5, a6, a7]

The amplitudes are complex numbers satisfying:

    Sum(|ai|²) = 1

The implementations use a consistent indexing convention:

| Qubit | Binary position | Integer mask |
|---|---|---|
| Qubit 0 | Most significant bit | 4 |
| Qubit 1 | Middle bit | 2 |
| Qubit 2 | Least significant bit | 1 |

This convention is important because an incorrect bit ordering produces incorrect gate operations and syndrome decoding.

## Encoding Mechanism

The encoding circuit starts with an arbitrary logical qubit and two auxiliary qubits initialized to zero.

Initial state:

    (alpha|0> + beta|1>)|00>

The circuit applies two controlled-X operations:

    CNOT(0, 1)
    CNOT(0, 2)

The resulting state is:

    alpha|000> + beta|111>

The first qubit acts as the control for both operations.

The encoding process does not independently measure or copy an unknown quantum state. It creates entanglement between the physical qubits.

This distinction is essential because arbitrary unknown quantum states cannot be cloned.

## Pauli Operators

The implementations support the principal single-qubit Pauli operations.

| Operator | Matrix | Effect |
|---|---|---|
| Identity I | [[1,0],[0,1]] | No change |
| Pauli-X | [[0,1],[1,0]] | Bit flip |
| Pauli-Z | [[1,0],[0,-1]] | Phase flip |
| Hadamard H | 1/sqrt(2) × [[1,1],[1,-1]] | Basis transformation |

The bit-flip code is designed to correct Pauli-X errors.

For an individual physical qubit:

    X0(alpha|000> + beta|111>)
      = alpha|100> + beta|011>

    X1(alpha|000> + beta|111>)
      = alpha|010> + beta|101>

    X2(alpha|000> + beta|111>)
      = alpha|001> + beta|110>

The three error operators produce distinguishable error subspaces.

Pauli-Z and arbitrary phase errors are not generally corrected by this code.

## Stabilizer Formalism

### Stabilizer generators

The code uses two stabilizer generators:

    S1 = Z0Z1
    S2 = Z1Z2

Each generator measures the parity relationship between two physical qubits.

For the logical codewords:

    S1|000> = +|000>
    S2|000> = +|000>

    S1|111> = +|111>
    S2|111> = +|111>

The encoded logical state therefore belongs to the simultaneous positive eigenspace of both stabilizers.

The stabilizer measurements reveal physical error information without directly measuring the encoded logical computational-basis value.

### Syndrome calculation

The syndrome is represented by two binary values:

    Syndrome = (s1, s2)

The first bit corresponds to the eigenvalue of `S1`.

The second bit corresponds to the eigenvalue of `S2`.

An eigenvalue of +1 is represented by zero, and an eigenvalue of -1 is represented by one.

For a computational-basis state `|q0q1q2>`:

    s1 = q0 XOR q1
    s2 = q1 XOR q2

The syndrome table is:

| Physical error | S1 | S2 | Syndrome |
|---|---:|---:|---|
| No error | 0 | 0 | 00 |
| X0 | 1 | 0 | 10 |
| X1 | 1 | 1 | 11 |
| X2 | 0 | 1 | 01 |

Every correctable single-qubit bit-flip error produces a unique nonzero syndrome.

### Syndrome extraction versus decoding

These are different operations.

Syndrome extraction determines the measured stabilizer eigenvalues.

Syndrome decoding interprets the resulting binary values and identifies the likely physical error location.

For example:

    Syndrome = 11

    Decoded error = X1

The decoder does not directly inspect or reconstruct the original quantum state. It uses the measured stabilizer information and a predefined error-correction rule.

## Recovery Operations

Once an error has been identified, the recovery service applies the corresponding Pauli-X operation.

| Syndrome | Recovery |
|---|---|
| 00 | Identity |
| 10 | X0 |
| 11 | X1 |
| 01 | X2 |

For a single physical error:

    X0 X0 = I

    X1 X1 = I

    X2 X2 = I

The original logical state is therefore recovered.

The implementations separate the recovery mechanism from syndrome extraction and decoding. This design makes it possible to test each stage independently.

## Single-Error and Multiple-Error Behavior

### Single-qubit errors

The code corrects any one of the following errors:

- A bit flip on physical qubit zero.
- A bit flip on physical qubit one.
- A bit flip on physical qubit two.

The correction works for an arbitrary logical superposition because both logical components remain associated with the same physical error operator.

### Two-qubit errors

The code does not guarantee correction of two simultaneous bit flips.

For example:

    X0X1(alpha|000> + beta|111>)

The resulting syndrome is identical to the syndrome produced by an error on qubit two.

The decoder therefore applies `X2`.

The remaining error is equivalent to:

    X0X1X2

This operation maps:

    alpha|000> + beta|111>

to:

    alpha|111> + beta|000>

The recovered state is logically different from the original state in general.

This illustrates why a nonzero syndrome does not always prove that the decoder has identified the actual physical error.

The three-qubit repetition code has distance three. It can correct one arbitrary bit-flip error and detect up to two bit-flip errors under the standard code assumptions.

## Logical Fidelity

Fidelity measures the agreement between the original logical state and the recovered logical state.

For pure states:

    F = |<psi|psi_recovered>|²

The implementations calculate the logical overlap using the recovered amplitudes associated with `|000>` and `|111>`.

For a correctly recovered logical state:

    F = 1

For the equal superposition state:

    |psi> = (|0> + |1>)/sqrt(2)

A two-qubit error followed by ordinary single-error decoding produces an orthogonal logical state:

    |psi_recovered> = (|0> - |1>)/sqrt(2)

Its fidelity with the original state is zero.

Fidelity is a state-quality measure, not a guarantee that the correction procedure can identify every possible error.

## Physical Error Model

The Monte Carlo experiments use an independent bit-flip model.

Each physical qubit experiences an X error with probability `p`.

The probability of exactly zero errors is:

    P(0) = (1-p)³

The probability of exactly one error is:

    P(1) = 3p(1-p)²

The probability of two or more errors is:

    P(failure) = 3p²(1-p) + p³

Therefore:

    P(logical failure) = 3p² - 2p³

The physical error probability and logical failure probability are different quantities.

For sufficiently small physical error probability, the repetition code reduces the logical failure probability.

For example, at `p = 0.05`:

    P(logical failure)
      = 3(0.05)² - 2(0.05)³
      = 0.00725

This calculation assumes independent errors and ideal encoding, syndrome extraction, decoding, and recovery.

It does not include measurement errors, gate errors, correlated noise, leakage, or environmental decoherence.

## Python Implementation

### Architecture

The Python program uses the following components:

| Component | Responsibility |
|---|---|
| `QuantumState` | Stores and validates logical amplitudes |
| `ExperimentResult` | Stores the experiment outcome |
| `ThreeQubitBitFlipCode` | Implements encoding and quantum gates |
| `PauliError` | Represents Pauli error categories |
| `ErrorLocation` | Represents decoded error locations |
| `BitFlipCodeTests` | Validates important operations |

### Important mechanisms

The state-vector representation uses an eight-element list of complex numbers.

The `encode()` method constructs the logical codeword.

The `apply_x()` method uses bitwise XOR on basis-state indices to implement a Pauli-X operation.

The `apply_z()` method changes the sign of amplitudes associated with basis states containing a one at the selected qubit position.

The `apply_hadamard_single()` method transforms amplitude pairs associated with the selected qubit.

The `apply_controlled_x()` method performs conditional basis-state exchanges.

The syndrome calculation groups amplitudes according to stabilizer eigenvalues.

The deterministic syndrome operation rejects states containing multiple syndrome sectors. Such states require an actual measurement rather than silently choosing one outcome.

The experiment method combines encoding, physical errors, syndrome extraction, decoding, recovery, and fidelity calculation.

### Validation

The program checks:

- Logical-state normalization.
- Physical-state normalization.
- Finite complex amplitudes.
- Valid qubit indices.
- Unique error locations.
- Valid physical error probabilities.
- Positive Monte Carlo trial counts.
- Expected recovery outcomes.

### Execution

Run:

    python three_qubit_bit_flip.py

The script uses only the Python standard library.

It also executes unit tests through `unittest`.

## JavaScript Implementation

### Event-driven architecture

The JavaScript implementation uses Node.js and the `EventEmitter` class.

The simulator emits two important event categories:

| Event | Purpose |
|---|---|
| `syndrome` | Reports a measured syndrome |
| `experiment` | Reports a completed correction experiment |

This separates the simulation engine from monitoring and reporting logic.

### Complex amplitude representation

JavaScript does not provide a built-in complex-number primitive.

The `Complex` class implements:

- Addition.
- Subtraction.
- Multiplication.
- Conjugation.
- Scaling.
- Squared magnitude.

The simulator stores eight complex amplitudes in an array.

### Random number generation

`RandomSource` implements a seeded xorshift32 generator.

A fixed seed makes the experiments reproducible.

This generator is intended for simulation and testing, not cryptographic applications.

### Asynchronous processing

The `runBatch()` method uses asynchronous iteration and `setImmediate()`.

This yields control to the Node.js event loop between experiments.

The experiment calculations remain synchronous, but batch execution does not monopolize the event loop for the entire batch.

### Failure handling

The implementation uses `QuantumValidationError` for invalid states, qubit indices, error locations, and experiment parameters.

It validates input arrays before executing operations.

The command-line entry point catches execution failures and sets a nonzero process exit code.

### Execution

Run:

    node three_qubit_bit_flip.js

The implementation requires Node.js 18 or newer and does not require npm packages.

## C++17 Implementation

### Fixed-size state representation

The C++ implementation uses:

    std::array<std::complex<double>, 8>

This provides a fixed-size representation for the three-qubit state vector.

Compared with a dynamically allocated container, a fixed-size array offers predictable storage and avoids dynamic allocation for ordinary gate operations.

### Domain components

| Component | Responsibility |
|---|---|
| `LogicalState` | Validates the logical input |
| `QuantumCircuit` | Implements encoding and gates |
| `Syndrome` | Stores stabilizer measurement results |
| `SyndromeDecoder` | Maps syndromes to error locations |
| `RecoveryEngine` | Applies recovery and computes fidelity |
| `ExperimentEngine` | Executes experiments and Monte Carlo trials |

### Bitwise gate implementation

The Pauli-X operation uses:

    index XOR mask

The mask identifies the selected qubit's binary position.

This avoids explicitly constructing an 8 × 8 matrix for each operation.

The controlled-X implementation exchanges amplitudes between basis states whose control bit is one and target bit is zero.

### Standard-library algorithms

The program uses:

- `std::array` for fixed-size state storage.
- `std::complex` for amplitudes.
- `std::map` for syndrome-sector aggregation.
- `std::sort` for validating error locations.
- `std::adjacent_find` for detecting duplicate errors.
- `std::mt19937` for reproducible random experiments.
- `std::bernoulli_distribution` for physical error sampling.

### Execution

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic three_qubit_bit_flip.cpp -o bit_flip

Run:

    ./bit_flip

The program has no external library dependencies.

## Java 17 Implementation

### Enterprise-oriented design

The Java implementation separates quantum operations, experiment execution, error decoding, and recovery.

This makes the individual components independently testable and reduces coupling between the mathematical operations and the experiment workflow.

### Domain types

Java records provide immutable representations for:

- `Complex`
- `LogicalState`
- `Syndrome`
- `ExperimentResult`

Enums represent error locations and experiment states.

The state-vector class uses defensive copying to prevent callers from modifying internal amplitudes.

### Service architecture

| Service | Responsibility |
|---|---|
| `QuantumGateService` | Encoding and quantum gate operations |
| `SyndromeService` | Syndrome extraction and decoding |
| `RecoveryService` | Recovery and fidelity calculations |
| `ExperimentService` | Experiment orchestration |
| `MonteCarloService` | Statistical evaluation |

### State transitions

The experiment workflow uses explicit statuses:

    ENCODED
       |
       v
    CORRUPTED
       |
       v
    SYNDROME_EXTRACTED
       |
       v
    RECOVERED or FAILED

An experiment without a physical error can move directly from encoding to syndrome extraction.

The status model distinguishes the experimental workflow from the mathematical quantum state.

### Execution

Compile:

    javac ThreeQubitBitFlipCode.java

Run:

    java ThreeQubitBitFlipCode

The program requires Java 17 and uses no third-party dependencies.

## PostgreSQL Implementation

### Database architecture

The relational model records the configuration and execution history of quantum error-correction experiments.

The database does not perform complex-valued quantum state-vector calculations. Those operations are implemented in the four programming-language programs.

PostgreSQL stores the experiment inputs, physical error locations, syndrome measurements, recovery decisions, and reported fidelity values.

### Entity relationships

    quantum_codes
        |
        +---- physical_qubits
        |
        +---- stabilizers
        |
        +---- experiments
                  |
                  +---- logical_states
                  |
                  +---- physical_errors
                  |
                  +---- syndrome_measurements
                  |
                  +---- recovery_decisions

### Main tables

| Table | Purpose |
|---|---|
| `quantum_codes` | Defines the error-correcting code |
| `logical_states` | Stores normalized logical amplitudes |
| `physical_qubits` | Identifies the physical qubits |
| `stabilizers` | Defines the stabilizer generators |
| `experiments` | Stores experiment metadata and outcomes |
| `physical_errors` | Records physical bit-flip events |
| `syndrome_measurements` | Stores measured syndrome bits |
| `recovery_decisions` | Records decoding and recovery decisions |

### Data integrity

Primary keys identify individual records.

Foreign keys maintain relationships between code configurations, physical qubits, logical states, and experiments.

Check constraints enforce:

- Valid physical qubit indices.
- Normalized logical states.
- Valid error probabilities.
- Binary syndrome values.
- Valid fidelity ranges.
- Supported recovery operations.

Unique constraints prevent duplicate error records for the same physical qubit within an experiment.

### Workflow processing

The `create_experiment()` procedure creates an experiment and transitions it into the encoded state.

The `process_experiment()` procedure:

1. Locks the experiment row.
2. Validates its workflow state.
3. Decodes the supplied syndrome.
4. Counts recorded physical errors.
5. Stores the syndrome measurement.
6. Creates the recovery decision.

The state-transition trigger prevents invalid experiment-status changes.

The workflow uses transactions to preserve consistency when multiple related records are created.

### Analytical reporting

The SQL implementation provides:

- Experiment retrieval.
- Syndrome decoding validation.
- Recovery verification.
- Fidelity aggregation.
- Error-count analysis.
- Status-based reporting.
- Theoretical logical failure calculations.
- CTE-based probability comparisons.

The `experiment_recovery_report` view combines experiment records with error, syndrome, and recovery information.

The `bit_flip_failure_probability()` function calculates the theoretical logical failure probability under an independent physical bit-flip model.

### Execution

Execute the SQL script using PostgreSQL:

    psql -U postgres -d quantum_database -f three_qubit_bit_flip.sql

The target database must exist before execution.

The script creates the `quantum_lab` schema and its associated objects.

## Complexity Analysis

Let `n` represent the number of physical qubits and `D = 2^n` represent the state-vector dimension.

For the three-qubit implementation:

    n = 3
    D = 8

| Operation | Complexity |
|---|---|
| State normalization | O(2^n) |
| Encoding | O(2^n) |
| Pauli-X | O(2^n) |
| Pauli-Z | O(2^n) |
| Hadamard | O(2^n) |
| Controlled-X | O(2^n) |
| Syndrome extraction | O(2^n) |
| Syndrome decoding | O(1) |
| Recovery | O(2^n) |
| Logical fidelity | O(1) |
| T Monte Carlo experiments | O(T × 2^n) |

The three-qubit system is small enough for direct state-vector simulation.

A full state-vector simulator becomes expensive as the number of qubits increases because the state-vector size grows exponentially.

For larger systems, sparse-state representations, tensor-network methods, stabilizer simulation, and specialized quantum simulation techniques can reduce computational requirements for suitable circuit families.

## Quantum Error-Correction Limitations

The three-qubit bit-flip code is a specialized repetition code.

Its primary purpose is to correct bit-flip errors.

It does not independently correct arbitrary quantum noise.

An arbitrary single-qubit error can be expressed as a linear combination of Pauli operators:

    E = aI + bX + cY + dZ

The bit-flip code does not distinguish and correct every component of this general error model.

In particular, phase-flip errors require a different encoding basis.

A phase-flip repetition code can be constructed by applying Hadamard transformations to the physical qubits of a bit-flip repetition code.

A full quantum error-correcting code capable of correcting arbitrary single-qubit errors requires protection against both bit-flip and phase-flip error components.

### Measurement limitations

The Python, C++, and Java deterministic syndrome implementations accept states contained in a single syndrome sector.

They deliberately reject states spanning multiple syndrome sectors.

A real quantum measurement must project the state into an observed syndrome sector according to its probability distribution.

The JavaScript implementation demonstrates probabilistic syndrome measurement.

None of these educational simulations models a complete noisy measurement apparatus.

### Operational limitations

The simulations assume ideal recovery operations.

They do not model:

- Imperfect physical gates.
- Noisy ancilla qubits.
- Faulty syndrome measurements.
- Qubit leakage.
- Correlated physical errors.
- Decoherence during gate execution.
- Real hardware connectivity constraints.
- Fault-tolerant repeated measurement protocols.

The theoretical failure calculation is therefore an idealized reference model rather than a complete hardware-performance prediction.

## Security, Reliability, and Data Integrity

Quantum error correction and cybersecurity address different problems.

Quantum error correction protects quantum information against specified physical errors.

Cryptographic integrity protects digital information against unauthorized modification.

The PostgreSQL implementation uses relational integrity constraints, controlled workflow transitions, and transactional processing to maintain the reliability of experiment records.

For production experiment management:

- Database access should use least-privilege roles.
- Experiment records should have controlled update permissions.
- Measurement provenance should be retained.
- Experiment identifiers should be stable.
- Failed experiments should remain distinguishable from incomplete experiments.
- Recovery decisions should be auditable.
- Database credentials should not be embedded in application source files.

The simulation's deterministic random-number generators are intended for reproducible testing and must not be used as cryptographic random-number generators.

## Technical Distinctions

| Concept | Meaning |
|---|---|
| Logical qubit | Quantum information being protected |
| Physical qubit | Hardware-level quantum system |
| Encoding | Mapping logical information into a larger quantum system |
| Entanglement | Quantum correlation between physical qubits |
| Pauli-X error | Computational-basis bit flip |
| Stabilizer | Operator defining the code space |
| Syndrome | Measurement outcome identifying an error subspace |
| Syndrome decoder | Mapping from syndrome to a recovery decision |
| Recovery | Operation intended to reverse an identified error |
| Logical fidelity | Agreement between original and recovered logical states |
| Code distance | Minimum weight of a nontrivial logical Pauli operator |
| Monte Carlo simulation | Repeated randomized experiments used to estimate statistical behavior |

The three-qubit bit-flip code demonstrates how encoding, stabilizer measurements, syndrome decoding, and recovery work together to protect a logical quantum state against one physical bit-flip error.
