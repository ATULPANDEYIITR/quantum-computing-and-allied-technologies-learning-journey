# Three-Qubit Phase-Flip Quantum Error-Correction Code

## 1. Introduction

The three-qubit phase-flip code is a quantum error-correction code designed to detect and correct an arbitrary single-qubit phase-flip error.

A phase-flip error is represented by the Pauli-Z operator:

\[
Z =
\begin{bmatrix}
1 & 0\\
0 & -1
\end{bmatrix}
\]

Its action on computational basis states is:

\[
Z|0\rangle=|0\rangle
\]

\[
Z|1\rangle=-|1\rangle
\]

For an arbitrary single-qubit state,

\[
|\psi\rangle=\alpha|0\rangle+\beta|1\rangle
\]

a phase-flip operation produces:

\[
Z|\psi\rangle=\alpha|0\rangle-\beta|1\rangle
\]

Unlike a bit-flip error, a phase-flip error changes the relative phase between computational basis components.

The three-qubit phase-flip code encodes one logical qubit into three physical qubits and corrects any single physical phase-flip error.

## 2. Mathematical Foundation

### 2.1 Logical encoding

The original logical state is:

\[
|\psi\rangle=\alpha|0\rangle+\beta|1\rangle
\]

where:

\[
|\alpha|^2+|\beta|^2=1
\]

The encoding transformation produces:

\[
|0_L\rangle=|+++\rangle
\]

\[
|1_L\rangle=|---\rangle
\]

Therefore:

\[
|\psi_L\rangle=
\alpha|+++\rangle+
\beta|---\rangle
\]

The single-qubit Hadamard operator transforms computational basis states into the X-basis states:

\[
H|0\rangle=|+\rangle
\]

\[
H|1\rangle=|-\rangle
\]

with:

\[
|+\rangle=\frac{|0\rangle+|1\rangle}{\sqrt{2}}
\]

\[
|-\rangle=\frac{|0\rangle-|1\rangle}{\sqrt{2}}
\]

The encoding can be implemented by first generating the computational-basis repetition state and then applying Hadamard gates to all three physical qubits.

The encoded state is:

\[
|\psi_L\rangle=
\frac{\alpha}{2\sqrt{2}}
\sum_{x\in\{0,1\}^3}|x\rangle
+
\frac{\beta}{2\sqrt{2}}
\sum_{x\in\{0,1\}^3}
(-1)^{x_0+x_1+x_2}|x\rangle
\]

### 2.2 Stabilizer operators

The code uses two stabilizer generators:

\[
S_1=X_0X_1
\]

\[
S_2=X_1X_2
\]

where \(X_i\) denotes the Pauli-X operator acting on physical qubit \(i\).

Both encoded logical states satisfy:

\[
S_1|\psi_L\rangle=|\psi_L\rangle
\]

\[
S_2|\psi_L\rangle=|\psi_L\rangle
\]

The stabilizer measurements determine whether a physical phase error has occurred without directly measuring the logical quantum information.

The stabilizer outcomes are eigenvalues:

- \(+1\): no detected violation.
- \(-1\): detected stabilizer violation.

The binary representation uses:

- 0 for eigenvalue \(+1\).
- 1 for eigenvalue \(-1\).

### 2.3 Syndrome decoding

The two stabilizer outcomes form a two-bit error syndrome.

| Physical condition | S1 | S2 | Syndrome |
|---|---:|---:|---|
| No error | +1 | +1 | 00 |
| Z on qubit 0 | -1 | +1 | 10 |
| Z on qubit 1 | -1 | -1 | 11 |
| Z on qubit 2 | +1 | -1 | 01 |

The syndrome identifies the physical qubit requiring correction.

The decoding function is:

\[
00\rightarrow I
\]

\[
10\rightarrow Z_0
\]

\[
11\rightarrow Z_1
\]

\[
01\rightarrow Z_2
\]

Here, \(I\) represents the identity operation, meaning no correction is necessary.

### 2.4 Recovery operation

After identifying the error position, the recovery operation applies the corresponding Pauli-Z operator.

For example, if the syndrome is 10:

\[
|\psi_{\text{corrupted}}\rangle=Z_0|\psi_L\rangle
\]

The recovery operation is:

\[
R=Z_0
\]

Since:

\[
Z_0Z_0=I
\]

the original logical state is restored:

\[
R|\psi_{\text{corrupted}}\rangle=|\psi_L\rangle
\]

The same principle applies to errors on physical qubits 1 and 2.

## 3. Error-Correction Architecture

The implementation follows this workflow:

    Logical Input
         |
         v
    State Normalization
         |
         v
    Three-Qubit Encoding
         |
         v
    Phase-Error Injection
         |
         v
    Stabilizer Measurement
         |
         v
    Syndrome Extraction
         |
         v
    Syndrome Decoding
         |
         v
    Recovery Operation
         |
         v
    Logical-State Fidelity Evaluation

The encoding, error injection, syndrome extraction, and recovery stages have distinct responsibilities.

| Component | Responsibility |
|---|---|
| Encoding | Distribute logical information across three physical qubits |
| Noise model | Introduce physical phase errors |
| Stabilizer measurement | Detect changes in stabilizer eigenvalues |
| Syndrome decoder | Identify the likely error location |
| Recovery | Reverse the identified physical error |
| Fidelity evaluation | Compare the recovered and reference states |

## 4. Python Implementation

### 4.1 Architecture

The Python implementation uses the standard library and represents a three-qubit pure state using eight complex probability amplitudes.

The state-vector representation is:

\[
|\Psi\rangle=\sum_{i=0}^{7}a_i|i\rangle
\]

Normalization requires:

\[
\sum_{i=0}^{7}|a_i|^2=1
\]

The `QuantumState` class implements the principal quantum operations.

Its methods include:

- `apply_hadamard()`
- `apply_z()`
- `apply_cnot()`
- `expectation_x_pair()`
- `measure_x_pair()`
- `fidelity()`

The `PhaseFlipCode` class coordinates encoding, error injection, syndrome extraction, and recovery.

### 4.2 Projective stabilizer measurement

The implementation uses the projectors:

\[
P_{\pm}=\frac{I\pm S}{2}
\]

For a stabilizer operator \(S\), the probability of obtaining the negative outcome is:

\[
P(-1)=\frac{1-\langle S\rangle}{2}
\]

The state is projected onto the measured eigenspace and renormalized.

This measurement approach preserves the encoded logical information because the stabilizer operators commute with the logical operators.

### 4.3 Error injection

The simulation applies Pauli-Z to a selected physical qubit.

For a state-vector index \(i\), the corresponding computational-basis bit determines whether the amplitude changes sign.

The implementation uses bit masks to avoid constructing full matrix representations of quantum gates.

### 4.4 Testing

The Python program includes:

- No-error testing.
- Three independent single-qubit phase-error tests.
- Multiple-error testing.
- Stochastic noise experiments.
- Invalid qubit-index testing.
- Invalid probability testing.
- State normalization assertions.
- Fidelity assertions.

The implementation verifies that all three single-qubit phase errors are corrected to unit fidelity.

## 5. JavaScript Implementation

### 5.1 Engineering design

The JavaScript implementation uses a different engineering structure based on event-driven experiment execution.

It introduces the following components:

| Component | Purpose |
|---|---|
| `Complex` | Complex-number arithmetic |
| `QuantumState` | State-vector and gate operations |
| `SeededRandom` | Reproducible random number generation |
| `PhaseFlipCode` | Encoding and syndrome operations |
| `Experiment` | Asynchronous noise experiments |

The implementation avoids external npm packages.

### 5.2 Complex arithmetic

JavaScript does not provide a native complex-number primitive.

The implementation therefore represents a complex number as:

\[
z=a+bi
\]

with two numerical properties:

- `re`: real component.
- `im`: imaginary component.

Complex multiplication follows:

\[
(a+bi)(c+di)=(ac-bd)+(ad+bc)i
\]

Conjugation is:

\[
z^*=a-bi
\]

The squared magnitude is:

\[
|z|^2=a^2+b^2
\]

These operations are sufficient for the state-vector simulator.

### 5.3 Asynchronous experiments

The `Experiment` class executes repeated noise experiments.

Its asynchronous method periodically yields control to the Node.js event loop.

This makes larger simulation runs more suitable for application environments that also process other events.

The seeded random-number generator makes experiment results reproducible for a fixed configuration.

### 5.4 Failure handling

The implementation validates:

- Qubit indices.
- Input-state dimensions.
- State normalization.
- Noise probabilities.
- Experiment trial counts.
- Syndrome validity.

An invalid operation raises a descriptive error rather than silently modifying the state.

## 6. C++17 Implementation

### 6.1 Domain architecture

The C++ implementation emphasizes explicit state management, deterministic interfaces, and compile-time-sized data structures.

The principal components are:

- `Syndrome`
- `QuantumState`
- `PhaseFlipCode`
- `ExperimentReport`
- `ExperimentRunner`

The quantum state uses:

`std::array<std::complex<double>, 8>`

A fixed-size array is appropriate because the simulation always operates on three physical qubits.

### 6.2 Gate implementation

The Hadamard transformation uses direct amplitude-pair updates.

For a target qubit, each amplitude is paired with the amplitude that differs only in that qubit's binary position.

The transformation is:

\[
\begin{bmatrix}
a'\\
b'
\end{bmatrix}
=
\frac{1}{\sqrt{2}}
\begin{bmatrix}
1&1\\
1&-1
\end{bmatrix}
\begin{bmatrix}
a\\
b
\end{bmatrix}
\]

The Pauli-Z transformation changes the sign of amplitudes whose computational-basis indices contain a 1 at the target position.

This avoids unnecessary matrix allocation.

### 6.3 Syndrome representation

The `Syndrome` structure validates binary measurement outcomes and maps them to the corresponding physical qubit.

The decoder uses a map containing the four possible syndrome values.

The identity outcome maps to -1 internally, indicating that no recovery operation is required.

### 6.4 Experiment reporting

`ExperimentRunner` evaluates repeated independent phase-noise trials.

It reports:

- Number of trials.
- Correctable events.
- Uncorrectable events.
- Observed correction success rate.
- Theoretical correction success probability.

The implementation uses the C++ standard library and does not require external quantum-computing dependencies.

## 7. Java 17 Implementation

### 7.1 Enterprise-oriented structure

The Java implementation separates quantum operations from experiment orchestration.

Its main services are:

| Service | Responsibility |
|---|---|
| `EncodingService` | Logical-state encoding |
| `RecoveryService` | Stabilizer measurement and recovery |
| `IndependentPhaseNoise` | Physical error injection |
| `ExperimentService` | Experiment execution and reporting |

This separation makes the implementation easier to extend and test.

### 7.2 Domain types

The implementation uses Java 17 records for immutable data structures:

- `Syndrome`
- `CorrectionResult`
- `TrialResult`
- `ExperimentReport`

The `MeasurementOutcome` enumeration represents stabilizer measurement results.

The `NoiseModel` interface separates the noise mechanism from the recovery service.

This allows different physical noise models to be implemented without changing the syndrome decoder.

### 7.3 State transitions

The experiment workflow consists of:

1. Encoding.
2. Physical noise injection.
3. Stabilizer measurement.
4. Syndrome interpretation.
5. Recovery.
6. Fidelity evaluation.

Each service has a defined responsibility, which reduces coupling between the quantum operations and experiment management.

### 7.4 Validation and exceptions

The Java implementation checks:

- Complex amplitude validity.
- State normalization.
- Physical qubit indices.
- Noise probability boundaries.
- Experiment trial counts.
- Syndrome values.
- Recovery mappings.

Invalid experiment configurations are rejected using standard Java exceptions.

## 8. PostgreSQL Implementation

### 8.1 Relational architecture

The PostgreSQL implementation models the operational lifecycle of a quantum error-correction experiment.

It does not perform the quantum calculations itself. Instead, it records the experiment configuration, physical error events, measurement outcomes, syndrome decisions, recovery operations, and evaluation results.

The relational model is:

    Code Configuration
          |
          v
       Experiment
          |
          +---- Physical Qubits
          |
          +---- Error Events
          |
          +---- Stabilizer Measurements
          |           |
          |           v
          |     Syndrome Decisions
          |           |
          |           v
          |     Recovery Operations
          |
          +---- Experiment Evaluations

### 8.2 Database entities

| Table | Purpose |
|---|---|
| `code_configurations` | Stores code parameters and stabilizer definitions |
| `experiments` | Stores logical inputs and experiment configuration |
| `physical_qubits` | Registers the three physical qubits |
| `error_events` | Records injected phase errors |
| `stabilizer_measurements` | Stores stabilizer measurement results |
| `syndrome_decisions` | Stores decoded error locations |
| `recovery_operations` | Records recovery decisions |
| `experiment_evaluations` | Stores fidelity and success information |

### 8.3 Integrity constraints

The database uses:

- Primary keys for record identification.
- Foreign keys for experiment relationships.
- Unique constraints to prevent duplicate physical qubits.
- Check constraints for valid indices.
- Check constraints for noise probabilities.
- Check constraints for syndrome-to-qubit mappings.
- Triggers for physical-qubit registration.
- Triggers for experiment state validation.

The syndrome decoding function implements the same mapping used by the three programming-language implementations.

### 8.4 Experiment states

The experiment lifecycle uses the following states:

| State | Meaning |
|---|---|
| `CREATED` | Experiment registered |
| `ENCODED` | Logical encoding completed |
| `NOISE_APPLIED` | Physical noise stage completed |
| `MEASURED` | Both stabilizers measured |
| `RECOVERED` | Recovery decision recorded |
| `COMPLETED` | Evaluation recorded |
| `FAILED` | Experiment terminated unsuccessfully |

The trigger prevents completed or failed experiments from being reopened through ordinary status updates.

### 8.5 Reporting

The database provides:

- Experiment retrieval.
- Stabilizer measurement retrieval.
- Syndrome validation.
- Physical error counting.
- Recovery eligibility evaluation.
- Aggregated fidelity reporting.
- Theoretical correction-probability calculations.

Indexes support experiment lookup, status filtering, measurement retrieval, and error-event analysis.

## 9. Correction Capability and Limitations

### 9.1 Single-error correction

The code corrects any one of the following:

\[
Z_0,\quad Z_1,\quad Z_2
\]

The correction works for arbitrary logical amplitudes, including complex amplitudes.

The logical information remains encoded throughout stabilizer measurement and recovery.

### 9.2 Multiple errors

The code is not guaranteed to correct two or three simultaneous phase-flip errors.

For example:

\[
Z_0Z_1
\]

produces the same syndrome as a single phase error on qubit 2:

\[
Z_0Z_1 \sim Z_2
\]

The equivalence is understood up to a logical operator on the encoded subspace.

Applying the decoder's suggested correction can therefore leave a logical phase error.

The syndrome identifies an error class, not necessarily the complete physical error history.

### 9.3 Logical operators

The logical Pauli operators can be represented as:

\[
X_L=Z_0Z_1Z_2
\]

\[
Z_L=X_0X_1X_2
\]

The logical X operator exchanges the encoded logical basis states.

The logical Z operator changes the relative phase between them.

These operators commute with the stabilizer generators and preserve the encoded subspace.

### 9.4 Error probability

Assume independent physical phase-flip errors with identical probability \(p\).

The probability of no physical errors is:

\[
P_0=(1-p)^3
\]

The probability of exactly one error is:

\[
P_1=3p(1-p)^2
\]

Therefore, the probability of a correctable event is:

\[
P_{\text{correctable}}=(1-p)^3+3p(1-p)^2
\]

Equivalently:

\[
P_{\text{correctable}}=1-3p^2+2p^3
\]

The probability of two or more physical errors is:

\[
P_{\text{uncorrectable}}=3p^2(1-p)+p^3
\]

For example, when:

\[
p=0.1
\]

the theoretical correctable probability is:

\[
P_{\text{correctable}}=0.972
\]

This probability describes successful correction under the assumed independent stochastic phase-error model. It is not a universal logical-fidelity guarantee for arbitrary quantum noise.

## 10. Computational Complexity

Let \(n\) represent the number of physical qubits.

A full state-vector simulator requires:

\[
O(2^n)
\]

memory.

A single-qubit gate or two-qubit stabilizer operation can be implemented in:

\[
O(2^n)
\]

time.

For the three-qubit code:

\[
2^3=8
\]

complex amplitudes are sufficient.

The implementation is deliberately small enough to inspect individual amplitudes and validate the mathematical transformations directly.

A state-vector simulator becomes expensive as the number of physical qubits increases because its memory requirement grows exponentially.

This implementation is intended for understanding and validating the three-qubit code rather than simulating large quantum processors.

## 11. Fidelity and Verification

The recovered quantum state is compared with the original encoded reference state.

For pure states:

\[
F=|\langle\psi_{\text{reference}}|
\psi_{\text{recovered}}\rangle|^2
\]

The expected outcomes are:

| Scenario | Expected fidelity |
|---|---:|
| No physical error | 1 |
| One phase error on qubit 0 | 1 |
| One phase error on qubit 1 | 1 |
| One phase error on qubit 2 | 1 |
| Two phase errors followed by ordinary single-error recovery | 0 |

The final row describes the specific double-error examples implemented in the source files. Other multi-error patterns can produce different residual logical states.

A fidelity of one indicates that the recovered pure state matches the reference state up to an irrelevant global phase.

## 12. Implementation Limitations

The five implementations use idealized pure-state quantum simulation.

They assume:

- Perfect gate operations.
- Perfect stabilizer measurements.
- Perfect syndrome decoding.
- Perfect recovery operations.
- Independent stochastic physical phase errors in the noise experiments.

They do not model:

- Measurement errors.
- Gate imperfections.
- Amplitude-damping noise.
- Depolarizing noise.
- Leakage outside the computational subspace.
- Correlated physical errors.
- Fault-tolerant recovery circuits.
- Quantum hardware connectivity.
- Environmental decoherence over time.

The simulation also uses classical state-vector storage and does not provide a physical quantum processor.

These assumptions isolate the mathematical behavior of the three-qubit phase-flip code and make its encoding, detection, and recovery mechanisms directly verifiable.
