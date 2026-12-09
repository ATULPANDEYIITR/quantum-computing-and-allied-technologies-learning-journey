# Quantum Error Correction Simulation

## 1. Project Overview

This project implements a three-qubit quantum error correction (QEC) simulation using the bit-flip repetition code.

The objective is to demonstrate how information encoded across multiple physical qubits can protect a logical qubit against independent bit-flip errors.

The project covers:

- Logical qubit encoding.
- Physical qubit representation.
- Independent bit-flip noise.
- Stabilizer measurements.
- Error syndrome extraction.
- Syndrome decoding.
- Physical error correction.
- Logical qubit decoding.
- Monte Carlo simulation.
- Theoretical and observed error-rate comparison.
- Experiment management and database reporting.

Five independent implementations demonstrate the same underlying QEC principles through different engineering approaches:

| Implementation | Primary responsibility |
|---|---|
| Python | Repository-independent QEC simulation and experimental analysis |
| JavaScript | Event-driven simulation and asynchronous experiment execution |
| C++17 | Computationally efficient QEC simulation engine |
| Java 17 | Enterprise-oriented domain modeling and service architecture |
| PostgreSQL | Relational experiment management, validation and reporting |

## 2. Quantum Error Correction Fundamentals

Quantum systems are sensitive to environmental interactions, imperfect operations and measurement errors.

These disturbances can change the state of a qubit and reduce the reliability of quantum computation.

Quantum Error Correction uses additional physical qubits to encode information so that certain errors can be detected and corrected without directly measuring the logical information.

A logical qubit represents the protected information, while physical qubits are the individual quantum systems used to encode it.

This project implements a simplified computational-basis model of quantum error correction.

It focuses on bit-flip errors rather than complete quantum-state simulation.

## 3. Three-Qubit Repetition Code

The three-qubit repetition code encodes one logical qubit using three physical qubits.

The logical basis states are:

- Logical zero: |0_L> = |000>
- Logical one: |1_L> = |111>

The encoding operation duplicates the computational-basis value across three physical qubits.

For example:

| Logical input | Encoded register |
|---|---|
| 0 | 000 |
| 1 | 111 |

This encoding provides redundancy.

If one physical qubit experiences a bit flip, the other two qubits retain enough information to recover the original logical bit.

### 3.1 Bit-Flip Error

A bit-flip error is represented by the Pauli-X operator.

Its action is:

X|0> = |1>

X|1> = |0>

For example:

- Initial register: 000
- Error on qubit 0: 100
- Error on qubit 1: 010
- Error on qubit 2: 001

Each single-qubit error produces a different detectable pattern.

### 3.2 Independent Noise Model

The simulation assumes that each physical qubit independently experiences a bit-flip error with probability p.

The probability of no error on a physical qubit is:

P(no error) = 1 - p

For three physical qubits, the probability of exactly one error is:

P(one error) = 3p(1-p)^2

The probability of exactly two errors is:

P(two errors) = 3p²(1-p)

The probability of three errors is:

P(three errors) = p³

This independent noise model allows controlled experiments at different physical error rates.

## 4. Stabilizer Measurements

The three-qubit repetition code uses two stabilizer generators:

- Z0Z1
- Z1Z2

Here, Z represents the Pauli-Z operator.

These stabilizers compare the computational-basis parity of adjacent physical qubits.

For the computational-basis representation:

- Equal adjacent bits produce parity 0.
- Different adjacent bits produce parity 1.

The two measurements form a syndrome:

S = (s01, s12)

The syndrome identifies the location of a single bit-flip error.

### 4.1 Syndrome Mapping

| Syndrome | Interpretation | Correction |
|---|---|---|
| 00 | No detectable error | None |
| 10 | Error on qubit 0 | Apply X0 |
| 11 | Error on qubit 1 | Apply X1 |
| 01 | Error on qubit 2 | Apply X2 |

The syndrome contains information about the error location rather than the original logical bit.

This distinction is essential because error detection must preserve the encoded information.

### 4.2 Example

Consider an encoded logical zero:

000

Suppose qubit 1 experiences a bit flip:

010

The stabilizer measurements produce:

- Z0Z1 parity: 1
- Z1Z2 parity: 1

The syndrome is:

11

The syndrome decoder identifies qubit 1 as the affected physical qubit.

Applying an X correction to qubit 1 produces:

000

The original logical information is recovered.

## 5. Error Correction Mechanism

The simulation follows a defined sequence.

Plain-text workflow:

Logical input
    |
    v
Three-qubit encoding
    |
    v
Independent physical noise
    |
    v
Stabilizer measurements
    |
    v
Syndrome extraction
    |
    v
Syndrome decoding
    |
    v
Physical correction
    |
    v
Logical decoding
    |
    v
Success or logical failure

The correction process uses the syndrome-to-qubit mapping.

When the syndrome is 00, the correction engine leaves the register unchanged.

For other syndromes, the identified physical qubit is flipped again.

The resulting register is decoded through majority voting.

## 6. Majority Voting and Logical Decoding

The logical decoder determines the encoded value by examining the three physical bits.

The decision rule is:

- Two or three ones represent logical one.
- Zero or one one represents logical zero.

Mathematically:

Logical output = 1 when the number of ones is at least 2.

Otherwise:

Logical output = 0.

For example:

| Corrected register | Decoded value |
|---|---|
| 000 | 0 |
| 001 | 0 |
| 010 | 0 |
| 100 | 0 |
| 011 | 1 |
| 101 | 1 |
| 110 | 1 |
| 111 | 1 |

Majority voting is suitable for this repetition-code model.

It does not constitute a general-purpose quantum decoder.

## 7. Logical Error Probability

The three-qubit repetition code corrects one bit-flip error.

It cannot reliably correct two or three simultaneous bit-flip errors.

A logical failure occurs when at least two physical qubits experience errors.

The theoretical logical error probability is:

P_L = 3p²(1-p) + p³

Expanding:

P_L = 3p² - 2p³

Where:

- P_L is the logical bit-flip error probability.
- p is the independent physical bit-flip probability.

### 7.1 Physical and Logical Error Comparison

| Physical error probability | Theoretical logical error probability |
|---:|---:|
| 0.001 | 0.000003 |
| 0.01 | 0.000298 |
| 0.05 | 0.007250 |
| 0.10 | 0.028000 |
| 0.15 | 0.060750 |
| 0.20 | 0.104000 |
| 0.30 | 0.216000 |

For physical error probabilities below 0.5, the repetition code reduces the logical bit-flip error probability under the assumed independent noise model.

At p = 0.5, the logical error probability is also 0.5.

Above that point, the repetition code does not provide an improvement under this model.

## 8. Monte Carlo Simulation

The Monte Carlo experiment evaluates the correction system through repeated independent trials.

Each trial performs:

1. Logical encoding.
2. Physical noise generation.
3. Stabilizer measurement.
4. Syndrome decoding.
5. Physical correction.
6. Logical decoding.
7. Success evaluation.

The experiment records:

- Number of trials.
- Physical error probability.
- Number of logical failures.
- Number of correction operations.
- Observed logical error probability.
- Theoretical logical error probability.

The observed logical error probability is:

Observed logical error rate = Logical failures / Total trials

The theoretical result provides a reference for evaluating the simulation.

The two values may differ because Monte Carlo experiments use a finite number of randomly generated trials.

Larger trial counts generally reduce sampling variation.

A fixed random seed supports reproducibility within the same implementation and random-number generator.

Random sequences are not guaranteed to match across different programming languages.

## 9. Python Implementation

The Python implementation provides an object-oriented simulation model.

### Main components

| Component | Responsibility |
|---|---|
| `LogicalBit` | Defines valid logical input states |
| `Syndrome` | Represents stabilizer measurement outcomes |
| `SimulationResult` | Stores the result of one execution |
| `ThreeQubitRepetitionCode` | Implements encoding, noise, correction and decoding |
| `MonteCarloExperiment` | Executes repeated experiments |
| `ExperimentReport` | Stores statistical results |
| `QECTests` | Validates core simulation behavior |

### Important mechanisms

The implementation uses dataclasses for structured experimental results and immutable syndrome information.

The `random.Random` generator supports reproducible noise experiments.

The correction mechanism uses a dictionary mapping syndrome pairs to physical qubit positions.

Input validation prevents invalid probabilities, malformed registers and invalid logical bits.

The built-in tests cover:

- Encoding both logical states.
- Correction of errors on all three physical qubits.
- Two-error failure behavior.
- Zero-noise behavior.
- Maximum-noise behavior.
- Invalid probability handling.
- Invalid register handling.
- Reproducible experiments.

The script also calculates theoretical logical error probabilities for comparison with observed experimental results.

## 10. JavaScript Implementation

The JavaScript implementation emphasizes event-driven execution and asynchronous experiment processing.

### Main components

| Component | Responsibility |
|---|---|
| `SeededRandom` | Generates reproducible random values |
| `QuantumRegister` | Manages physical qubit states |
| `NoiseChannel` | Applies physical bit-flip noise |
| `StabilizerMeasurement` | Measures stabilizer parity |
| `CorrectionEngine` | Applies syndrome-directed correction |
| `QECController` | Coordinates one simulation |
| `ExperimentRunner` | Executes asynchronous experiments |

### Event-driven architecture

The implementation uses Node.js `EventEmitter`.

Important events include:

- `correction`: Emitted when a physical correction is applied.
- `completed`: Emitted when a simulation trial finishes.
- `progress`: Emitted after an experiment batch completes.

This separation allows monitoring and reporting to operate independently of the underlying correction logic.

### Asynchronous execution

Experiments are divided into batches.

The execution loop yields control to the Node.js event loop between batches.

This avoids holding the event loop continuously during a large simulation.

The implementation also uses immutable result objects and validates input before executing noise operations.

The generated UUID identifies individual simulation results.

## 11. C++17 Implementation

The C++ implementation provides a structured simulation engine using standard-library components.

### Main components

| Component | Responsibility |
|---|---|
| `Encoder` | Creates logical three-qubit registers |
| `NoiseChannel` | Applies random bit-flip errors |
| `Stabilizer` | Calculates parity measurements |
| `SyndromeDecoder` | Identifies physical error positions |
| `CorrectionEngine` | Applies physical corrections |
| `Decoder` | Performs majority decoding |
| `QECSystem` | Coordinates individual simulations |
| `ExperimentEngine` | Performs Monte Carlo evaluation |

### Engineering characteristics

The physical register uses `std::array<int, 3>` because the number of qubits is fixed.

This avoids dynamic allocation for the core register representation.

The random-number generator uses `std::mt19937_64` with an explicitly supplied seed.

Enums represent logical states and correction positions.

Structures store simulation and experiment results.

Exceptions handle invalid inputs and simulation failures.

The implementation uses a deterministic test routine to validate syndrome mapping and correction behavior.

The core operations have constant time complexity because the register contains exactly three physical qubits.

## 12. Java 17 Implementation

The Java implementation uses enterprise-oriented domain modeling.

It separates physical state management, noise generation, stabilizer measurement, correction policy and experiment execution.

### Main components

| Component | Responsibility |
|---|---|
| `LogicalBit` | Defines valid logical states |
| `QubitRegister` | Immutable physical register |
| `NoiseConfiguration` | Defines the physical error probability |
| `IndependentBitFlipChannel` | Applies physical noise |
| `StabilizerService` | Calculates the syndrome |
| `MajorityVotePolicy` | Maps syndrome values to correction decisions |
| `CorrectionService` | Applies correction operations |
| `QECService` | Coordinates one trial |
| `ExperimentService` | Manages repeated trials |

### Domain modeling

Java records represent immutable data structures such as:

- `Syndrome`
- `QubitRegister`
- `NoiseConfiguration`
- `NoiseResult`
- `CorrectionDecision`
- `TrialResult`
- `ExperimentReport`

The `NoiseChannel` and `CorrectionPolicy` interfaces provide separation between mechanisms and policies.

Custom exceptions distinguish validation problems from simulation failures.

The service architecture allows individual simulation responsibilities to be tested independently.

## 13. PostgreSQL Implementation

The PostgreSQL implementation models QEC experiments as relational data.

The database separates experiment configuration, individual trials, physical errors, stabilizer measurements and correction events.

### 13.1 Relational Model

Plain-text relationship diagram:

Experiments
    |
    | 1:N
    v
Trials
    |
    | 1:N
    +----------------------+
    |                      |
    v                      v
Stabilizer Measurements   Error Events
    |
    |
    +----------------------+
                           |
                           v
                       Corrections

### 13.2 Database Tables

| Table | Purpose |
|---|---|
| `qec.experiments` | Stores experiment configurations and execution status |
| `qec.trials` | Stores individual simulation outcomes |
| `qec.stabilizer_measurements` | Stores the two stabilizer measurement results |
| `qec.error_events` | Records physical bit-flip events |
| `qec.corrections` | Records applied physical corrections |

### 13.3 Database Functions

| Function | Purpose |
|---|---|
| `qec.decode_syndrome()` | Maps syndrome values to correction positions |
| `qec.logical_error_probability()` | Calculates the theoretical logical error probability |
| `qec.decode_register()` | Decodes a three-bit register |
| `qec.validate_trial()` | Checks trial consistency |
| `qec.run_trial()` | Executes one simulation trial |

### 13.4 Stored Procedure

`qec.run_experiment()` processes the requested number of trials.

It manages experiment state transitions:

CREATED -> RUNNING -> COMPLETED

The procedure performs the individual trial operations within the caller's transaction.

If an execution error occurs, the transaction can be rolled back to prevent partially committed experiment results.

### 13.5 Integrity Enforcement

The database uses:

- Primary keys.
- Foreign keys.
- Unique constraints.
- Check constraints.
- PL/pgSQL functions.
- Validation triggers.
- Automatic event-recording triggers.

The trial validation trigger checks:

- Logical encoding consistency.
- Syndrome correctness.
- Correction position.
- Actual error count.
- Corrected register consistency.
- Logical decoding.
- Success status.

### 13.6 Reporting Views

| View | Purpose |
|---|---|
| `qec.experiment_summary` | Reports experiment-level performance |
| `qec.syndrome_distribution` | Groups trials by syndrome |
| `qec.correction_effectiveness` | Evaluates correction outcomes |

The indexes support experiment-specific trial retrieval, failure analysis and experiment-status queries.

## 14. Important Error-Correction Limitations

The three-qubit repetition code is a simplified quantum error-correction model.

It is important to distinguish its demonstrated capabilities from those of a complete quantum error-correction system.

### 14.1 Bit-Flip Errors

The implemented code corrects one bit-flip error.

The correction is based on the Pauli-X operator.

### 14.2 Phase-Flip Errors

The code does not independently correct phase-flip errors.

A phase flip is represented by the Pauli-Z operator.

For a general quantum state:

|ψ> = α|0> + β|1>

A phase flip changes it to:

α|0> - β|1>

The computational-basis representation used in this project cannot represent this relative phase.

### 14.3 Two Physical Errors

The code cannot reliably correct two simultaneous bit-flip errors.

For example:

000 -> 110

The syndrome for this state is 01.

The decoder identifies qubit 2 as the apparent error location.

Applying another bit flip produces:

111

The resulting logical state is incorrect.

This illustrates why syndrome decoding must be interpreted in the context of the code's error-correction capability.

### 14.4 Quantum-State Simulation

The implementations use classical binary representations of computational-basis states.

They do not implement:

- Complex probability amplitudes.
- Quantum superposition.
- Entanglement.
- Density matrices.
- General quantum measurement.
- Decoherence.
- Phase-flip correction.
- Gate-level quantum circuit execution.
- Fault-tolerant logical operations.

Consequently, these programs are educational simulations of a basic QEC mechanism rather than complete quantum-computing simulators.

## 15. Performance Considerations

The three-qubit register has fixed size.

Encoding, syndrome measurement, correction and decoding therefore operate in constant time.

For N independent simulation trials:

- Time complexity: O(N)
- Physical register space per trial: O(1)
- Total retained experiment results: O(N), if every trial is stored

The in-memory implementations aggregate trial results without retaining every intermediate register.

The JavaScript implementation processes experiments in batches.

The PostgreSQL implementation stores individual trials and their associated events, which supports detailed reporting but increases storage consumption.

For larger experiments, batch insertion and partitioning may improve database performance.

## 16. Security and Reproducibility

The simulation uses random-number generators intended for reproducible experimentation.

The generators are not cryptographically secure.

A fixed seed supports repeatable experiments within the same implementation.

For reproducibility, an experiment should record:

- Logical input.
- Physical error probability.
- Trial count.
- Random seed.
- Implementation version.
- Execution timestamp.
- Observed logical failure count.

The PostgreSQL implementation retains the random seed as metadata. Its built-in `random()` function is not initialized from that metadata, so the SQL simulation does not guarantee seed-based reproducibility.

Production quantum experiments require additional controls for device calibration, measurement reliability, error correlations and experimental provenance.

## 17. Practical Interpretation

The primary result of the simulation is the relationship between physical and logical error probabilities.

The repetition code demonstrates how redundancy and syndrome-based correction can reduce the effect of independent physical bit-flip errors.

The theoretical model also demonstrates an important limitation: increasing the number of physical qubits does not automatically guarantee reliable computation.

The correction capability depends on the code structure, noise assumptions and number of errors that can be detected and corrected.

A complete quantum error-correction architecture must address both bit-flip and phase-flip errors, measurement errors, correlated noise and faults during correction operations.
