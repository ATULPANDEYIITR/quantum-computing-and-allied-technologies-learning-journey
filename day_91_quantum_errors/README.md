# Quantum Errors: Bit-Flip and Phase-Flip Errors

## 1. Introduction

Quantum errors are unwanted changes to the state of a quantum system during computation, communication, or storage.

Unlike classical bits, quantum bits (qubits) can exist in superpositions of computational basis states. Their amplitudes and relative phases carry information. Quantum errors can therefore affect both the computational value and the relative phase of a quantum state.

Two fundamental quantum errors are:

- Bit-flip error.
- Phase-flip error.

These errors are represented using Pauli operators and form the foundation of quantum error-correction theory.

The implementations in this project model these errors, simulate stochastic noise, calculate error syndromes, perform recovery operations, and evaluate logical failures using three-qubit repetition codes.

## 2. Mathematical Foundation

### 2.1 Qubit representation

A pure single-qubit state is represented as:

\[
|\psi\rangle=\alpha|0\rangle+\beta|1\rangle
\]

where:

\[
\alpha,\beta\in\mathbb{C}
\]

and:

\[
|\alpha|^2+|\beta|^2=1
\]

The computational basis states are:

\[
|0\rangle=
\begin{bmatrix}
1\\0
\end{bmatrix}
\]

\[
|1\rangle=
\begin{bmatrix}
0\\1
\end{bmatrix}
\]

The probability of measuring zero is \(|\alpha|^2\), while the probability of measuring one is \(|\beta|^2\).

### 2.2 Pauli operators

Quantum errors are commonly represented using four Pauli operators.

| Operator | Matrix | Function |
|---|---|---|
| I | \(\begin{bmatrix}1&0\\0&1\end{bmatrix}\) | Identity |
| X | \(\begin{bmatrix}0&1\\1&0\end{bmatrix}\) | Bit flip |
| Z | \(\begin{bmatrix}1&0\\0&-1\end{bmatrix}\) | Phase flip |
| Y | \(\begin{bmatrix}0&-i\\i&0\end{bmatrix}\) | Combined bit and phase flip |

The identity operator introduces no error.

Pauli operators provide a convenient mathematical representation of common quantum error mechanisms.

## 3. Bit-Flip Errors

A bit-flip error exchanges the computational basis states.

The X operator acts as:

\[
X|0\rangle=|1\rangle
\]

\[
X|1\rangle=|0\rangle
\]

For a general qubit:

\[
X|\psi\rangle
=
\alpha|1\rangle+\beta|0\rangle
\]

This is analogous to a classical bit changing from zero to one or from one to zero.

### 3.1 Sources of bit-flip errors

Possible physical sources include:

- Unwanted transitions between energy levels.
- Imperfect control pulses.
- Environmental interactions.
- Hardware instability.
- Noise during quantum gate execution.

### 3.2 Three-qubit bit-flip repetition code

The bit-flip repetition code encodes one logical qubit into three physical qubits.

The logical basis states are:

\[
|0_L\rangle=|000\rangle
\]

\[
|1_L\rangle=|111\rangle
\]

An arbitrary logical state becomes:

\[
|\psi_L\rangle=
\alpha|000\rangle+\beta|111\rangle
\]

The code uses two stabilizer generators:

\[
S_1=Z_0Z_1
\]

\[
S_2=Z_1Z_2
\]

The stabilizers identify the location of a single bit-flip error without directly measuring the logical information.

### 3.3 Syndrome interpretation

| Syndrome | Interpretation | Recovery |
|---|---|---|
| 00 | No detectable bit-flip error | None |
| 10 | Error on qubit 0 | Apply X0 |
| 11 | Error on qubit 1 | Apply X1 |
| 01 | Error on qubit 2 | Apply X2 |

A syndrome is the collection of stabilizer measurement outcomes.

The recovery operation reverses the detected physical error.

### 3.4 Correction capability

The three-qubit bit-flip repetition code corrects any single physical X error.

It does not reliably correct arbitrary multiple bit-flip errors.

For example:

\[
X_0X_1|000\rangle=|110\rangle
\]

The resulting syndrome identifies a correction on qubit 1 under the single-error assumption. Applying that correction produces:

\[
|100\rangle
\]

This is not the original encoded state. It represents a logical failure.

## 4. Phase-Flip Errors

A phase-flip error changes the relative phase between computational basis components.

The Z operator acts as:

\[
Z|0\rangle=|0\rangle
\]

\[
Z|1\rangle=-|1\rangle
\]

For a general state:

\[
Z|\psi\rangle=
\alpha|0\rangle-\beta|1\rangle
\]

A phase-flip error does not exchange zero and one. Instead, it changes the sign of one computational basis component.

### 4.1 Why phase errors matter

Consider the superposition state:

\[
|+\rangle=
\frac{|0\rangle+|1\rangle}{\sqrt{2}}
\]

Applying Z gives:

\[
Z|+\rangle=
\frac{|0\rangle-|1\rangle}{\sqrt{2}}
=
|-\rangle
\]

The states \(|+\rangle\) and \(|-\rangle\) have identical computational-basis measurement probabilities.

Their relative phases are different.

Therefore, computational-basis measurement alone cannot reliably identify every phase-flip error.

### 4.2 Three-qubit phase-flip repetition code

The phase-flip repetition code uses the Hadamard-transformed computational basis.

The Hadamard operator is:

\[
H=\frac{1}{\sqrt{2}}
\begin{bmatrix}
1&1\\
1&-1
\end{bmatrix}
\]

Its important transformations are:

\[
H|0\rangle=|+\rangle
\]

\[
H|1\rangle=|-\rangle
\]

The logical states become:

\[
|0_L\rangle=|+++\rangle
\]

\[
|1_L\rangle=|---\rangle
\]

The phase-flip code uses stabilizers:

\[
S_1=X_0X_1
\]

\[
S_2=X_1X_2
\]

### 4.3 Phase-flip syndrome interpretation

| Syndrome | Error location | Recovery |
|---|---|---|
| 00 | No detectable phase-flip error | None |
| 10 | Qubit 0 | Z0 |
| 11 | Qubit 1 | Z1 |
| 01 | Qubit 2 | Z2 |

The phase-flip repetition code corrects one physical Z error.

## 5. Bit-Flip and Phase-Flip Distinctions

The two error types affect different properties of quantum information.

| Property | Bit flip | Phase flip |
|---|---|---|
| Pauli operator | X | Z |
| Primary effect | Exchanges basis states | Changes relative phase |
| Computational basis | Directly affected | Basis probabilities unchanged |
| Appropriate repetition code | Bit-flip code | Phase-flip code |
| Stabilizer generators | Z0Z1, Z1Z2 | X0X1, X1X2 |
| Recovery | X operation | Z operation |

These codes are related through the Hadamard transformation:

\[
HZH=X
\]

\[
HXH=Z
\]

This relationship explains why the two repetition codes have corresponding syndrome structures.

## 6. Combined Pauli Errors

The Y operator combines bit-flip and phase-flip components.

Its relationship to X and Z is:

\[
Y=iXZ
\]

The global phase factor does not affect observable measurement probabilities.

A Y error can therefore be treated as simultaneous X and Z error components for Pauli error tracking.

The project represents each physical qubit using two binary error indicators:

- X component.
- Z component.

| X component | Z component | Represented error |
|---|---|---|
| 0 | 0 | I |
| 1 | 0 | X |
| 0 | 1 | Z |
| 1 | 1 | Y |

The implementations use this representation to allow independent bit-flip and phase-flip correction.

A bit-flip repetition code corrects the X component, while a phase-flip repetition code corrects the Z component.

Applying both appropriate correction procedures can remove a single-qubit Y error in this idealized model.

## 7. Quantum Noise Channels

A quantum noise channel describes how a quantum state changes under environmental or operational noise.

### 7.1 Independent bit-flip and phase-flip probabilities

The simulation uses two probabilities:

- \(p_X\): probability of a bit-flip component.
- \(p_Z\): probability of a phase-flip component.

The probabilities are independently sampled.

The resulting Pauli error probabilities are:

\[
P(I)=(1-p_X)(1-p_Z)
\]

\[
P(X)=p_X(1-p_Z)
\]

\[
P(Z)=(1-p_X)p_Z
\]

\[
P(Y)=p_Xp_Z
\]

The combined probability of receiving a non-identity Pauli error is:

\[
P(E)=p_X+p_Z-p_Xp_Z
\]

This is a specific independent Pauli-channel model, not a universal representation of all quantum noise.

### 7.2 Noise simulation workflow

The implementations follow this sequence:

1. Initialize a three-qubit register.
2. Configure the bit-flip and phase-flip probabilities.
3. Generate random error components for each qubit.
4. Apply the resulting Pauli errors.
5. Record the error events.
6. Calculate the stabilizer syndrome.
7. Identify the most likely single-qubit error.
8. Apply the recovery operator.
9. Evaluate the residual logical error.
10. Update experiment statistics.

### 7.3 Monte Carlo simulation

Monte Carlo simulation estimates error-correction performance by repeating stochastic experiments.

The empirical logical failure rate is:

\[
P_{\text{logical}}=
\frac{N_{\text{failed experiments}}}
{N_{\text{total experiments}}}
\]

The result is an estimate based on the chosen noise model, code, and number of trials.

Increasing the number of experiments generally reduces statistical sampling uncertainty.

## 8. Quantum Error Detection and Correction

Error detection and error correction are separate operations.

**Error detection** determines whether the stabilizer measurements indicate an error.

**Error correction** applies a recovery operation based on the measured syndrome.

The standard workflow is:

<escape>Logical qubit
    |
    v
Encoding into three physical qubits
    |
    v
Quantum noise channel
    |
    v
Physical Pauli errors
    |
    v
Stabilizer measurements
    |
    v
Syndrome calculation
    |
    v
Error decoding
    |
    v
Recovery operation
    |
    v
Logical error assessment</escape>

### 8.1 Syndrome measurement

The syndrome contains information about the error without requiring direct measurement of the encoded logical state.

For the bit-flip code, the syndrome is:

\[
s=(e_0\oplus e_1,\ e_1\oplus e_2)
\]

where \(e_i\) indicates whether qubit \(i\) has an X component.

For the phase-flip code, the corresponding expression uses the Z components.

### 8.2 Recovery

The decoder maps a syndrome to a physical qubit.

The recovery operation applies the relevant Pauli operator to that qubit.

The implementations use a lookup mapping because the three-qubit repetition code has only four possible syndromes.

For larger quantum error-correction codes, decoding becomes a substantially more complex computational problem.

## 9. Python Implementation

The Python implementation provides a simulation-oriented domain model.

### Main components

| Component | Responsibility |
|---|---|
| `PauliError` | Represents I, X, Z, and Y |
| `CodeType` | Identifies the protected error type |
| `NoiseModel` | Validates noise probabilities |
| `QuantumRegister` | Maintains physical error components |
| `QuantumNoiseChannel` | Injects stochastic errors |
| `RepetitionCode` | Measures syndromes and performs recovery |
| `QuantumExperiment` | Executes and evaluates experiments |

### Implementation decisions

The implementation uses dataclasses for configuration and register modeling.

Enums prevent invalid error-type representations.

The random number generator supports reproducible experiments through a seed.

The syndrome decoder uses a constant-size dictionary, making lookup operations efficient.

Assertions verify:

- All three single-qubit bit-flip locations.
- All three single-qubit phase-flip locations.
- Combined X and Z correction.
- Failure under two bit-flip errors.
- Rejection of invalid noise probabilities.

The register stores error operators rather than complex quantum amplitudes. It is an error-tracking simulation, not a full quantum state-vector simulator.

## 10. JavaScript Implementation

The JavaScript implementation focuses on event-driven experiment execution.

### Main components

| Component | Responsibility |
|---|---|
| `QuantumRegister` | Tracks Pauli error components |
| `RandomGenerator` | Provides deterministic random sampling |
| `NoiseChannel` | Injects stochastic errors |
| `SyndromeDecoder` | Interprets stabilizer measurements |
| `QuantumExperiment` | Coordinates experiment execution |
| `QuantumPolicyEvaluator` | Evaluates noise thresholds |

### Event-driven behavior

The experiment class extends Node.js `EventEmitter`.

It emits three principal event types:

- `noise`: physical error events have been injected.
- `completed`: an experiment has finished.
- `experimentError`: execution has failed.

Asynchronous execution uses Promises and `async` functions.

Periodic event-loop yielding prevents long benchmark loops from monopolizing the execution thread.

The implementation uses deterministic pseudorandom sampling for repeatable testing.

The event system is useful for connecting experiment execution to monitoring, logging, and reporting services.

## 11. C++17 Implementation

The C++17 implementation emphasizes domain modeling, memory efficiency, and explicit state management.

### Main components

| Component | Responsibility |
|---|---|
| `NoiseConfiguration` | Validates noise parameters |
| `QuantumRegister` | Stores fixed-size error arrays |
| `NoiseChannel` | Applies stochastic Pauli errors |
| `Syndrome` | Represents stabilizer measurement results |
| `StabilizerDecoder` | Maps syndromes to recovery operations |
| `GovernanceEngine` | Coordinates experiment execution |
| `ExperimentStatistics` | Maintains benchmark statistics |

### Implementation decisions

The three-qubit register uses `std::array`, avoiding dynamic allocation for fixed-size physical registers.

The noise generator uses the C++ random-number library.

The decoder performs constant-time syndrome mapping.

Exceptions represent invalid configuration, invalid qubit positions, and runtime failures.

The benchmark executes repeated experiments and calculates the logical failure rate.

The implementation separates noise generation, error tracking, decoding, and reporting.

## 12. Java 17 Implementation

The Java implementation presents an enterprise-oriented experiment-management architecture.

### Main components

| Component | Responsibility |
|---|---|
| `NoisePolicy` | Immutable noise configuration |
| `QuantumRegister` | Physical error-state management |
| `ErrorEvent` | Immutable error-event representation |
| `ErrorCorrectionPolicy` | Common correction-policy interface |
| `RepetitionCorrectionPolicy` | Bit-flip and phase-flip decoding |
| `NoiseService` | Noise injection |
| `RecoveryService` | Recovery execution |
| `ExperimentService` | Experiment lifecycle management |
| `BenchmarkService` | Aggregate experiment evaluation |

### Domain modeling

Java records represent immutable experiment data and configuration.

Enums restrict status and error values to valid domain states.

The correction-policy interface separates the decoding strategy from experiment execution.

The experiment lifecycle contains:

- CREATED
- RUNNING
- COMPLETED
- FAILED

The status counters use `LongAdder` for concurrent reporting.

`CompletableFuture` and an executor service demonstrate asynchronous execution of independent experiments.

The implementation also uses defensive copies when exposing error-state arrays and immutable collections when returning experiment results.

The concurrency example demonstrates independent experiment execution. It does not model a physical quantum processor or guarantee hardware-level concurrency safety.

## 13. PostgreSQL Implementation

The SQL implementation models a relational quantum experiment-management system.

### 13.1 Database architecture

The database uses the `quantum_lab` schema.

Its principal relationships are:

<escape>Quantum Systems
       |
       v
   Experiments
       |
       +------ Noise Channels
       |
       +------ Correction Policies
       |
       +------ Physical Qubits
       |          |
       |          v
       |     Pauli Error Events
       |
       +------ Syndrome Measurements
       |          |
       |          v
       |     Correction Records
       |
       v
   Reporting Views</escape>

### 13.2 Database objects

| Object | Purpose |
|---|---|
| `quantum_systems` | Quantum hardware or simulation environments |
| `noise_channels` | Noise probabilities and channel configurations |
| `correction_policies` | Selected repetition-code policies |
| `experiments` | Experiment identity and lifecycle |
| `experiment_qubits` | Physical qubit error states |
| `pauli_error_events` | Individual injected errors |
| `syndrome_measurements` | Stabilizer measurement results |
| `correction_records` | Recovery decisions and logical failures |

### 13.3 Integrity enforcement

Primary keys uniquely identify records.

Foreign keys maintain experiment relationships.

Check constraints reject invalid probabilities, qubit positions, syndrome values, and inconsistent correction records.

Unique constraints prevent duplicate experiment references and repeated sequence numbers.

Indexes support retrieval by experiment, status, and event sequence.

The experiment lifecycle trigger prevents terminal experiments from being reopened.

### 13.4 Stored functions and procedures

The SQL implementation provides:

- `create_experiment`: creates an experiment and its three physical qubits.
- `apply_pauli_error`: records a valid Pauli error.
- `measure_syndrome`: calculates and stores stabilizer outcomes.
- `recover_experiment`: performs syndrome-based recovery.
- `complete_experiment`: verifies workflow completion.

The functions and procedures separate database operations into controlled stages.

The recovery procedure locks the experiment row during processing.

The completion procedure prevents experiments from completing when syndrome measurements remain unprocessed.

### 13.5 Reporting

The database includes reporting views for:

- Experiment details.
- Correction results.
- Logical failures.
- Recovery counts.
- Experiment eligibility.

Aggregation queries calculate observed logical failure rates by noise channel and correction policy.

The SQL sample data includes bit-flip, phase-flip, and multiple-error scenarios.

## 14. Important Edge Cases

### 14.1 No-error condition

When both syndrome bits are zero, the decoder does not apply a correction.

An unnecessary correction can introduce an error where none existed.

### 14.2 Two physical errors

The three-qubit repetition code assumes that at most one relevant error has occurred.

Two errors can produce a syndrome that resembles a different single-qubit error.

The decoder may therefore apply an incorrect recovery operation.

### 14.3 Combined X and Z errors

A Y error contains both error components.

Correcting only one component leaves the other component present.

Separate bit-flip and phase-flip recovery operations are required in the idealized model.

### 14.4 Error probabilities equal to one

A probability of one represents a deterministic error component on every independently sampled qubit.

This is valid mathematically but creates a particularly severe noise environment.

### 14.5 Syndrome ambiguity

Syndrome decoding depends on the assumed error model.

The most likely correction under a single-error assumption may not be the correct recovery when multiple errors have occurred.

### 14.6 Repeated correction

A recovery operation should be associated with a specific syndrome measurement.

Applying the same recovery twice can reverse the original correction.

The database therefore records processed syndrome measurements to prevent duplicate recovery operations.

## 15. Performance Considerations

The three-qubit repetition code has a small, fixed state representation.

| Operation | Time complexity |
|---|---|
| Pauli error application | \(O(1)\) |
| Syndrome calculation | \(O(1)\) |
| Syndrome decoding | \(O(1)\) |
| Recovery | \(O(1)\) |
| Single experiment | \(O(1)\) |
| N-experiment benchmark | \(O(N)\) |

The implementations are intentionally small because their purpose is to demonstrate error-correction mechanisms rather than simulate large quantum processors.

For larger systems, storing complete state vectors requires memory proportional to \(2^n\) for \(n\) qubits.

A density-matrix representation requires \(4^n\) complex entries.

This exponential growth makes full-state simulation expensive for large systems.

## 16. Security and Operational Considerations

Quantum experiment systems require reliable configuration, controlled execution, and trustworthy measurement records.

Important considerations include:

- Validate noise probabilities before experiment execution.
- Protect random seeds and experiment configuration from unauthorized modification.
- Maintain immutable experiment identifiers.
- Record error events and syndrome measurements.
- Prevent duplicate recovery operations.
- Separate experiment execution privileges from reporting privileges.
- Use database transactions for related experiment updates.
- Restrict direct access to physical error-state tables.
- Record failed experiments without silently changing their results.
- Preserve measurement provenance for reproducibility.

Random-number generators used in these simulations are suitable for reproducible scientific experimentation, not cryptographic key generation.

## 17. Limitations of the Implementations

The five source files implement an abstract Pauli error-tracking model.

They do not implement a complete quantum computer simulator.

Specifically:

1. They do not store complete complex quantum state vectors.
2. They do not simulate quantum entanglement amplitudes.
3. They do not execute physical quantum gates.
4. They do not model decoherence through general density matrices.
5. They do not simulate realistic hardware calibration.
6. They do not model correlated errors between physical qubits.
7. They do not implement repeated syndrome extraction with measurement noise.
8. They do not implement surface codes or fault-tolerant logical gates.

The three-qubit repetition codes illustrate correction of one selected Pauli error type. They cannot independently protect arbitrary quantum information against all error types.

In particular, protecting both bit-flip and phase-flip errors requires a suitable quantum error-correcting code, such as the nine-qubit Shor code or a more advanced stabilizer code.

## 18. Practical Significance

Bit-flip and phase-flip errors are fundamental concepts in quantum information science.

Their distinction explains why classical repetition strategies cannot simply be transferred to quantum computing without considering superposition and relative phase.

The implementations demonstrate how physical noise, stabilizer measurements, syndrome decoding, recovery operations, and logical failure evaluation fit together into a structured error-correction workflow.

The resulting architecture provides a foundation for understanding more advanced quantum error-correction systems, including CSS codes, Shor codes, surface codes, and fault-tolerant quantum computation.
