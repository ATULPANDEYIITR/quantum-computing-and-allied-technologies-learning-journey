# Classical vs Quantum Error Correction

## 1. Research Objective

Classical and quantum error correction address the same fundamental engineering problem: preserving information when physical systems are exposed to noise.

Their mechanisms differ because classical information and quantum information have different physical and mathematical properties.

A classical bit is represented by one of two distinguishable states:

- `0`
- `1`

A qubit can occupy a superposition of computational basis states:

\[
|\psi\rangle=\alpha|0\rangle+\beta|1\rangle
\]

where:

\[
|\alpha|^2+|\beta|^2=1
\]

The amplitudes are generally complex numbers. Their relative phase is physically significant.

Quantum error correction must protect both the computational information and the relative phase of the encoded state without directly measuring the unknown logical information.

The implementations compare these requirements through executable coding models, syndrome calculations, recovery policies, experiment management, and relational reporting.

## 2. Classical Error Correction

### 2.1 Repetition coding

The classical three-bit repetition code encodes one logical bit into three physical bits.

| Logical bit | Encoded codeword |
|---|---|
| 0 | 000 |
| 1 | 111 |

If one physical bit changes during transmission, majority decoding recovers the original logical bit.

For example:

| Original | Received | Corrected |
|---|---|---|
| 000 | 000 | 000 |
| 000 | 100 | 000 |
| 000 | 010 | 000 |
| 000 | 001 | 000 |
| 111 | 101 | 111 |

The code has minimum Hamming distance three.

The general relationship between minimum distance and error correction is:

\[
t=\left\lfloor\frac{d-1}{2}\right\rfloor
\]

where:

- \(d\) is minimum code distance.
- \(t\) is the maximum number of arbitrary independent symbol errors that can be corrected.

For this code:

\[
t=\left\lfloor\frac{3-1}{2}\right\rfloor=1
\]

### 2.2 Syndrome calculation

The parity-check equations are:

\[
s_1=b_1\oplus b_2
\]

\[
s_2=b_2\oplus b_3
\]

The resulting syndrome identifies the location of a single bit error.

| Syndrome | Error position |
|---|---|
| 00 | No error |
| 10 | First bit |
| 11 | Second bit |
| 01 | Third bit |

The decoder reverses the identified bit.

The syndrome contains information about the error pattern rather than requiring an exhaustive search of possible original messages.

### 2.3 Probability of successful correction

Assume independent physical bit-flip errors with probability \(p\).

The repetition code succeeds when zero or one physical bit is corrupted.

Therefore:

\[
P_{\text{success}}=(1-p)^3+3p(1-p)^2
\]

The logical failure probability is:

\[
P_{\text{failure}}=3p^2-2p^3
\]

The code improves reliability when the physical error probability is below the relevant crossover threshold.

For the three-bit repetition code, the improvement occurs for:

\[
p<0.5
\]

This is a property of the particular repetition code and noise model, not a universal threshold for all classical codes.

## 3. Why Quantum Error Correction Is Different

### 3.1 Superposition

A qubit can represent:

\[
|\psi\rangle=\alpha|0\rangle+\beta|1\rangle
\]

Unlike a classical bit, its information cannot be protected by simply making three independent copies of the unknown state.

The no-cloning theorem prevents the creation of arbitrary perfect copies of an unknown quantum state.

Quantum error correction instead distributes logical information across an entangled state of multiple physical qubits.

### 3.2 Measurement disturbance

A direct computational-basis measurement produces one classical outcome.

For:

\[
|\psi\rangle=\alpha|0\rangle+\beta|1\rangle
\]

measurement in the computational basis gives:

- Outcome 0 with probability \(|\alpha|^2\).
- Outcome 1 with probability \(|\beta|^2\).

The original superposition is generally destroyed by this measurement.

Consequently, quantum error correction cannot simply measure every physical qubit and perform majority voting.

Instead, it measures carefully selected observables called stabilizers.

### 3.3 Error types

Single-qubit Pauli errors provide a useful mathematical basis for understanding quantum noise.

| Operator | Effect | Error category |
|---|---|---|
| \(I\) | No change | Identity |
| \(X\) | Exchanges computational basis states | Bit flip |
| \(Z\) | Changes relative phase | Phase flip |
| \(Y\) | Combines bit and phase transformations | Combined Pauli error |

The Pauli operators are:

\[
X=
\begin{bmatrix}
0&1\\
1&0
\end{bmatrix}
\]

\[
Z=
\begin{bmatrix}
1&0\\
0&-1
\end{bmatrix}
\]

\[
Y=
\begin{bmatrix}
0&-i\\
i&0
\end{bmatrix}
\]

The relation:

\[
Y=iXZ
\]

shows why bit and phase errors must both be considered.

A quantum code that corrects only bit flips is not automatically capable of correcting phase flips.

## 4. Three-Qubit Quantum Bit-Flip Code

### 4.1 Logical encoding

The logical basis states are:

\[
|0_L\rangle=|000\rangle
\]

\[
|1_L\rangle=|111\rangle
\]

An arbitrary logical qubit is encoded as:

\[
|\psi_L\rangle=
\alpha|000\rangle+\beta|111\rangle
\]

The encoding distributes the logical amplitudes across three physical qubits.

It does not create three independent copies of the unknown quantum state.

### 4.2 Stabilizer operators

The code uses two stabilizer generators:

\[
S_1=Z_0Z_1
\]

\[
S_2=Z_1Z_2
\]

Both operators commute with the encoded logical state.

Their measurement produces syndrome information.

The syndrome identifies the location of a single physical bit-flip error.

| Error | First stabilizer | Second stabilizer |
|---|---|---|
| No error | +1 | +1 |
| \(X_0\) | -1 | +1 |
| \(X_1\) | -1 | -1 |
| \(X_2\) | +1 | -1 |

The implementations represent negative eigenvalues using binary syndrome values.

A value of zero represents eigenvalue +1, and a value of one represents eigenvalue -1.

### 4.3 Syndrome extraction

The essential quantum correction workflow is:

1. Encode the logical state.
2. Allow physical noise to act on the qubits.
3. Measure stabilizer operators.
4. Convert the outcomes into a syndrome.
5. Identify the likely physical error.
6. Apply the corresponding recovery operation.
7. Preserve the encoded logical amplitudes.

The stabilizer measurements reveal information about the error without directly measuring the unknown logical amplitudes.

An actual quantum implementation requires ancilla qubits and suitable quantum circuits to extract these syndromes. The Python state-vector model and the other implementations are educational abstractions of this process.

## 5. Three-Qubit Quantum Phase-Flip Code

The bit-flip repetition code does not independently correct phase errors.

The phase-flip code addresses this limitation by encoding in the Hadamard basis.

The Hadamard transformation is:

\[
H=\frac{1}{\sqrt{2}}
\begin{bmatrix}
1&1\\
1&-1
\end{bmatrix}
\]

It transforms the computational basis as follows:

\[
H|0\rangle=|+\rangle
\]

\[
H|1\rangle=|-\rangle
\]

The encoded logical states become:

\[
|0_L\rangle=|+++\rangle
\]

\[
|1_L\rangle=|---\rangle
\]

A physical phase-flip error can be transformed into a bit-flip error using:

\[
HZH=X
\]

The transformed state can therefore be processed using the bit-flip repetition-code recovery mechanism.

After correction, the Hadamard transformations are reversed.

This demonstrates that quantum error correction can use different encoding bases to protect different error components.

## 6. Combined Quantum Error Correction

### 6.1 CSS construction

Calderbank-Shor-Steane codes, commonly called CSS codes, use separate structures for bit-flip and phase-flip error correction.

Their central design principle is to construct compatible classical error-correcting structures that protect different components of quantum noise.

The quantum CSS construction requires appropriate orthogonality conditions between the underlying parity-check structures.

A simple demonstration can therefore model independent X and Z syndrome processing.

### 6.2 Error-component decomposition

| Physical error | Bit component | Phase component |
|---|---|---|
| I | No | No |
| X | Yes | No |
| Z | No | Yes |
| Y | Yes | Yes |

For a combined error, the recovery system must determine both components.

For example:

\[
Y_1=iX_1Z_1
\]

The correction conceptually applies the corresponding X and Z recovery operations.

The global phase factor does not change the physical quantum state.

### 6.3 Important limitation

The three-qubit bit-flip and phase-flip repetition codes are not, by themselves, a complete arbitrary single-qubit Pauli-error-correcting code.

The CSS policy in the implementations is an abstract demonstration of independent bit and phase syndrome recovery.

It must not be interpreted as a physically realizable three-qubit code that corrects every arbitrary single-qubit error.

A standard nine-qubit Shor code or an appropriate five-qubit code provides a complete single-qubit quantum error-correction construction.

## 7. Classical and Quantum Comparison

| Characteristic | Classical correction | Quantum correction |
|---|---|---|
| Information unit | Bit | Qubit |
| Information states | 0 or 1 | Superposition of basis states |
| Redundancy | Repeated bits or structured codewords | Encoded entangled quantum states |
| Main error types | Bit corruption | Bit, phase, and combined errors |
| Detection mechanism | Parity checks | Stabilizer measurements |
| Recovery mechanism | Bit replacement or majority decoding | Syndrome-based quantum operations |
| Direct measurement | Usually compatible with decoding | Can destroy logical superposition |
| Cloning | Classical copying is possible | Arbitrary quantum cloning is forbidden |
| Noise model | Bit-error channels and other classical channels | Quantum channels and decoherence |
| Mathematical framework | Hamming distance and classical coding theory | Quantum codes and stabilizer formalism |

The central distinction is not simply that quantum computers have additional types of errors.

Quantum correction must preserve the amplitudes and relative phases of an encoded state while obtaining enough information to identify and reverse physical errors.

## 8. Python Implementation

### File

`classical_quantum_error_correction.py`

### Architecture

The Python implementation uses separate classes for classical coding, quantum state operations, quantum encoding, noise simulation, and testing.

| Component | Responsibility |
|---|---|
| `ClassicalRepetitionCode` | Encoding, transmission, syndrome calculation, decoding |
| `QuantumState` | Validated three-qubit state vector |
| `QuantumOperations` | X, Y, Z operations and computational-basis measurement |
| `QuantumBitFlipCode` | Computational-basis logical encoding and recovery |
| `QuantumPhaseFlipCode` | Hadamard-basis encoding and recovery |
| `QuantumNoise` | Pauli error-channel simulation |
| `ErrorCorrectionTests` | Automated validation |

### State-vector representation

A three-qubit state contains eight complex amplitudes:

\[
|\psi\rangle=
\sum_{j=0}^{7}a_j|j\rangle
\]

The implementation stores these amplitudes in a Python list.

Normalization is enforced through:

\[
\sum_{j=0}^{7}|a_j|^2=1
\]

The state-vector representation permits direct testing of the effects of Pauli operators and the preservation of logical amplitudes.

### Fidelity evaluation

The implementation evaluates recovery using pure-state fidelity:

\[
F=
|\langle\psi_{\text{original}}|
\psi_{\text{recovered}}\rangle|^2
\]

Perfect recovery produces:

\[
F=1
\]

This measurement is more appropriate for the quantum-state comparison than simply comparing computational-basis measurement outcomes.

### Testing

The automated tests cover:

- Classical encoding.
- Single-bit error recovery.
- Double-bit error limitations.
- Quantum bit-flip recovery.
- Quantum phase-flip recovery.
- Invalid state normalization.
- Error probability boundaries.

### Execution

Run the script using Python 3.10 or later:

`python classical_quantum_error_correction.py`

No external packages are required.

## 9. JavaScript Implementation

### File

`error-correction.js`

The JavaScript implementation uses an event-driven architecture rather than reproducing the Python state-vector implementation.

Its primary focus is error classification, recovery policies, asynchronous processing, and experiment lifecycle management.

| Component | Responsibility |
|---|---|
| `ClassicalCode` | Classical repetition coding |
| `PauliError` | Immutable physical-error representation |
| `StabilizerEngine` | Syndrome calculation |
| `RecoveryPolicy` | Error-capability definition |
| `QuantumRecoveryService` | Policy-driven recovery |
| `ExperimentEngine` | Asynchronous experiment processing |
| `ComparisonLaboratory` | Comparative performance tracking |

### Event-driven processing

The experiment engine uses Node.js `EventEmitter`.

It generates events when experiments:

- Complete successfully.
- Fail during processing.

The experiment registry uses a `Map`, allowing experiment records to be retrieved by identifier.

`Promise`-based execution allows independent experiments to be processed asynchronously.

### Policy evaluation

The implementation separates physical error classification from recovery decisions.

A bit-flip policy rejects unsupported phase errors.

A phase-flip policy rejects unsupported bit errors.

The CSS demonstration processes the bit and phase components independently.

This design makes recovery capabilities explicit rather than embedding all error-handling rules inside one decoder.

### Execution

`node error-correction.js`

The implementation requires Node.js 18 or later and no npm dependencies.

## 10. C++17 Implementation

### File

`error-correction.cpp`

The C++ implementation focuses on a deterministic recovery engine with explicit domain types and efficient value-based processing.

### Main components

| Component | Responsibility |
|---|---|
| `ClassicalRepetitionCode` | Classical encoding and syndrome decoding |
| `PauliErrorModel` | Pauli error classification |
| `StabilizerDecoder` | Bit and phase syndrome calculations |
| `QuantumRecoveryEngine` | Code-specific recovery decisions |
| `NoiseModel` | Stochastic Pauli noise generation |
| `Benchmark` | Recovery statistics |

### Domain representation

The implementation uses:

- `enum class` for error types, code types, and recovery states.
- `struct` for syndromes and physical error events.
- `std::array` for fixed-length classical codewords.
- `std::vector` for correction operations.
- `std::mt19937` for reproducible pseudorandom sampling.

The use of fixed-size arrays reflects the known three-bit codeword structure.

### Recovery engine

The recovery engine evaluates a physical error against a selected code.

Its result contains:

- Bit syndrome.
- Phase syndrome.
- Recovery status.
- Selected correction operations.
- Explanation of the recovery decision.

This makes unsupported error types explicit.

### Complexity

For a fixed three-bit repetition code:

| Operation | Time complexity |
|---|---|
| Classical encoding | O(1) |
| Classical syndrome calculation | O(1) |
| Classical decoding | O(1) |
| Pauli classification | O(1) |
| Syndrome lookup | O(1) |
| Recovery decision | O(1) |
| Benchmark aggregation | O(1) per event |

The implementation does not allocate a full quantum state vector. It focuses on recovery-policy evaluation rather than quantum circuit simulation.

### Compilation

Using GCC:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic error-correction.cpp -o error_correction`

Execution:

`./error_correction`

On Windows:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic error-correction.cpp -o error_correction.exe`

`.\error_correction.exe`

## 11. Java 17 Implementation

### File

`ErrorCorrectionEnterprise.java`

The Java implementation uses an enterprise-oriented domain model.

Its design separates:

- Error representation.
- Recovery policies.
- Syndrome calculations.
- Experiment lifecycle.
- Asynchronous execution.
- Audit reporting.

### Domain types

Java records represent immutable domain information.

Important records include:

- `Syndrome`
- `PauliError`
- `CorrectionOperation`
- `RecoveryResult`
- `ExperimentReport`

Enums restrict error types, experiment states, and recovery outcomes to known values.

### Policy registry

`PolicyRegistry` maintains the available recovery policies.

Each policy implements the `RecoveryPolicy` interface.

This allows the experiment service to evaluate different correction strategies without embedding their behavior in experiment-management code.

### Experiment lifecycle

The experiment state transitions are:

`CREATED → RUNNING → COMPLETED`

A failed experiment follows:

`CREATED → RUNNING → FAILED`

Invalid transitions are rejected.

This prevents completed experiments from being silently restarted and makes failures distinguishable from successful recovery outcomes.

### Asynchronous execution

`ExperimentService` uses:

- `ExecutorService`
- `CompletableFuture`
- `AtomicLong`

Independent experiments can run concurrently.

The audit service records completed experiment results and groups them by recovery status.

The executor is shut down through `AutoCloseable`, ensuring orderly resource management.

### Execution

Compilation:

`javac --release 17 ErrorCorrectionEnterprise.java`

Execution:

`java ErrorCorrectionEnterprise`

No third-party dependencies are required.

## 12. PostgreSQL Implementation

### File

`error_correction.sql`

The database provides a persistent relational model for error-correction experiments.

It separates physical noise events, syndrome measurements, recovery policies, and recovery outcomes.

### Relational structure

The principal relationship is:

    Research Organizations
             |
          Researchers
             |
         Experiments
             |
       +-----+----------------+
       |                      |
    Physical Errors      Recovery Results
       |                      |
       |                 Recovery Policies
       |
    Syndrome Measurements
             |
        Correction Codes

### Database entities

| Table | Purpose |
|---|---|
| `research_organizations` | Research organization records |
| `researchers` | Experiment ownership |
| `correction_codes` | Registered coding schemes |
| `experiments` | Experiment configuration and lifecycle |
| `physical_errors` | Physical Pauli error events |
| `syndrome_measurements` | Recorded syndrome information |
| `recovery_policies` | Code-specific correction capabilities |
| `recovery_results` | Recovery decisions and outcomes |
| `experiment_audit` | Experiment state-transition history |

### Integrity controls

The database uses:

- Primary keys.
- Foreign keys.
- Unique constraints.
- Check constraints.
- Enum types.
- Indexes.
- Triggers.
- Stored functions.
- Stored procedures.

Probability values are restricted to the interval [0,1].

Physical error positions are restricted to the three physical qubits represented by the demonstration.

Syndrome components are restricted to binary values.

### Experiment lifecycle enforcement

The experiment lifecycle trigger permits:

- `CREATED` to `RUNNING`.
- `CREATED` to `FAILED`.
- `RUNNING` to `COMPLETED`.
- `RUNNING` to `FAILED`.

Terminal states cannot be silently changed.

An audit trigger records state transitions.

### Recovery-policy evaluation

The function `evaluate_quantum_error()` evaluates whether a policy supports a particular Pauli error.

The distinction is important:

- X errors require bit-error correction capability.
- Z errors require phase-error correction capability.
- Y errors require both components and the combined-error capability represented by the policy.

The database stores policy eligibility separately from actual experimental recovery results.

### Reporting

The SQL implementation provides queries for:

- Registered correction schemes.
- Physical error distributions.
- Syndrome measurements.
- Recovery eligibility.
- Recovery success percentages.
- Experiment status.
- Processing duration.
- Policy failure rates.
- Experiment audit history.

The `experiment_performance` view aggregates experiment outcomes.

The `quantum_recovery_audit` view combines physical errors, measured syndromes, policy decisions, and recovery operations.

### Database transaction

The script uses a transaction to keep schema creation, sample data, and reporting objects consistent.

It also demonstrates savepoint-based processing.

### Execution

Execute the script against PostgreSQL 15 or later:

`psql -U postgres -d error_correction_db -f error_correction.sql`

The database must permit schema and object creation.

## 13. Important Engineering Limitations

The implementations deliberately distinguish educational models from production quantum-computing systems.

| Implementation | What it demonstrates | What it does not implement |
|---|---|---|
| Python | Three-qubit state-vector transformations and idealized syndrome recovery | Physical ancilla-based syndrome circuits and realistic decoherence simulation |
| JavaScript | Error classification, recovery policies, and asynchronous processing | Quantum state-vector evolution |
| C++17 | Deterministic recovery engine and stochastic error classification | Full quantum circuit simulation |
| Java 17 | Enterprise policy management and experiment lifecycle | Hardware-level quantum execution |
| PostgreSQL | Persistent experiment, syndrome, and recovery records | Quantum gates or physical quantum measurements |

### 13.1 Syndrome measurement limitations

The Python bit-flip syndrome calculation identifies a definite syndrome sector in the state vector.

It is not a complete implementation of ancilla-based stabilizer measurement, measurement back-action, or mixed-state evolution.

### 13.2 Quantum noise limitations

The discrete Pauli model represents a restricted family of quantum error channels.

Real quantum devices can experience:

- Amplitude damping.
- Dephasing.
- Depolarization.
- Leakage outside the computational subspace.
- Crosstalk.
- Gate errors.
- Measurement errors.
- Time-dependent noise.

A complete quantum noise model requires density matrices, quantum channels, or an equivalent physical simulation framework.

### 13.3 Error correction versus error detection

Error detection identifies evidence of corruption.

Error correction additionally provides a recovery operation capable of restoring the encoded logical information.

Not every code can correct every detected error.

For a distance-three code, arbitrary single-qubit errors are correctable under the code's assumptions, but two-qubit errors may exceed its correction capability.

### 13.4 Fault tolerance

Error correction alone does not guarantee a fault-tolerant quantum computer.

Fault tolerance also requires controlling errors during:

- State preparation.
- Quantum gate execution.
- Syndrome extraction.
- Ancilla preparation.
- Measurement.
- Recovery operations.

A fault-tolerant architecture must prevent the correction process itself from spreading errors uncontrollably.

## 14. Performance and Security Considerations

### Classical systems

Classical repetition coding is computationally inexpensive.

Its major cost is communication or storage redundancy.

Three physical bits are required for one logical bit, giving a physical-to-logical storage ratio of:

\[
3:1
\]

### Quantum systems

Quantum error correction introduces additional physical qubits, gate operations, measurements, and classical decoding overhead.

The actual resource requirements depend on:

- Code distance.
- Physical error rates.
- Connectivity.
- Gate fidelity.
- Measurement fidelity.
- Decoder latency.
- Hardware architecture.

Quantum error correction is not simply a matter of increasing the number of physical qubits.

The code must also be compatible with the noise characteristics and operational constraints of the hardware.

### Security considerations

Error correction and cryptographic security are different objectives.

Error correction preserves information against noise.

Cryptography protects information against unauthorized access or manipulation.

A successful error-correction procedure does not establish the authenticity of transmitted information.

Similarly, syndrome measurements and recovery logs should be protected against unauthorized modification in research and production systems.

The PostgreSQL implementation therefore separates researcher ownership, experiment configuration, physical error events, policy definitions, and recovery records.

For production use, database permissions, audit immutability, backup policies, and transaction isolation must also be configured appropriately.

## 15. Learning Outcomes

The five implementations provide different technical perspectives on the same error-correction problem.

| Area | Principal concept |
|---|---|
| Classical coding theory | Redundancy, Hamming distance, parity, majority decoding |
| Quantum mechanics | Superposition, entanglement, measurement, no-cloning |
| Quantum information | Pauli operators and quantum noise |
| Stabilizer formalism | Commuting observables and syndrome extraction |
| CSS construction | Independent bit and phase error protection |
| Numerical computing | State vectors and fidelity |
| Software architecture | Domain modeling and recovery policies |
| Systems engineering | Asynchronous experiments and lifecycle management |
| Database engineering | Relational integrity, auditability, and reporting |

The essential conceptual relationship is:

**Classical error correction identifies and reverses corruption in distinguishable classical symbols. Quantum error correction identifies and reverses physical errors through syndrome information while preserving the encoded quantum state.**
