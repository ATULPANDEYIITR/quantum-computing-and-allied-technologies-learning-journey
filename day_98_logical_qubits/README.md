# Physical Qubits and Logical Qubits

## 1. Project scope

This project examines the distinction between physical qubits and logical qubits in quantum computing.

A physical qubit is a hardware-level quantum information carrier. It is implemented using a physical quantum system, such as a superconducting circuit, trapped ion, neutral atom, or another quantum technology.

A logical qubit is an encoded quantum information unit constructed from multiple physical qubits. Its purpose is to protect quantum information against errors through quantum error correction.

The relationship can be represented as:

Physical quantum hardware
    |
    v
Physical qubits
    |
    v
Quantum error correction encoding
    |
    v
Logical qubits
    |
    v
Logical quantum operations
    |
    v
Fault-tolerant quantum computation

The implementations use a repetition code to demonstrate the resource overhead, error detection, correction, and reliability differences between the two levels.

## 2. Physical qubits

A physical qubit is the basic hardware component used to represent quantum information.

Unlike a classical bit, a qubit can occupy a quantum superposition:

\[
|\psi\rangle = \alpha|0\rangle+\beta|1\rangle
\]

where:

\[
|\alpha|^2+|\beta|^2=1
\]

The coefficients are generally complex numbers.

Physical qubits are affected by environmental interactions, imperfect control operations, measurement errors, and other hardware limitations.

Important characteristics include:

| Characteristic | Meaning |
|---|---|
| Coherence time | Duration over which quantum information retains coherence |
| Gate fidelity | Accuracy of a quantum gate operation |
| Measurement fidelity | Accuracy of a measurement outcome |
| Physical error rate | Probability of an error under a specified error model |
| Connectivity | Availability of interactions between physical qubits |
| Calibration | Process of characterizing and adjusting hardware behavior |

A physical qubit does not automatically provide fault-tolerant quantum information storage.

The physical error probability used in the implementations represents an assumed independent stochastic bit-flip probability. It is not a complete characterization of real quantum hardware.

## 3. Logical qubits

A logical qubit represents encoded quantum information distributed across several physical qubits.

Quantum error-correcting codes introduce redundancy so that errors can be detected and, under suitable conditions, corrected without directly measuring the encoded quantum information.

A logical qubit is not simply another physical qubit with improved hardware specifications.

It is a higher-level information unit whose behavior depends on:

- Encoding structure.
- Physical-qubit quality.
- Code distance.
- Error-correction procedures.
- Measurement reliability.
- Connectivity and hardware architecture.
- Fault-tolerant logical operations.

The number of physical qubits required per logical qubit depends on the selected code and the target logical error rate.

There is no universal physical-to-logical qubit conversion ratio.

## 4. Physical versus logical qubits

| Property | Physical qubit | Logical qubit |
|---|---|---|
| Implementation | Quantum hardware | Encoded quantum information |
| Construction | Physical quantum system | Multiple physical qubits |
| Primary purpose | Hardware-level quantum information | Protected quantum information |
| Error exposure | Directly affected by hardware errors | Errors are detected and corrected through encoding |
| Resource requirement | One physical device | Multiple physical devices |
| Reliability | Depends on hardware characteristics | Depends on code, hardware, and correction |
| Operations | Physical quantum gates | Encoded logical gates |
| Overhead | Hardware-level | Encoding and correction overhead |
| Scalability | Hardware-dependent | Depends on hardware and error-correction architecture |

The important distinction is that a logical qubit is an encoded information unit, whereas a physical qubit is an underlying hardware resource.

## 5. Repetition-code encoding

The implementations use the bit-flip repetition code.

For a three-qubit repetition code:

\[
|0_L\rangle=|000\rangle
\]

\[
|1_L\rangle=|111\rangle
\]

The logical computational-basis states are represented by three physical qubits.

The encoding can detect and correct one physical bit-flip error under ideal syndrome measurement and recovery assumptions.

For example:

| Original state | Error | Received state | Decoded result |
|---|---|---|---|
| 000 | None | 000 | 0 |
| 000 | Qubit 1 flips | 100 | 0 |
| 000 | Qubit 2 flips | 010 | 0 |
| 000 | Qubit 3 flips | 001 | 0 |
| 000 | Two qubits flip | 110 | Incorrect |
| 000 | Three qubits flip | 111 | Incorrect |

The code uses majority voting to identify the most likely encoded computational-basis value.

This is a simplified classical error model of a quantum encoding structure.

**Important limitation:** The bit-flip repetition code alone does not protect against arbitrary quantum errors. It does not independently provide protection against phase-flip errors or arbitrary coherent errors.

It also does not demonstrate a complete quantum error-correction protocol for preserving arbitrary superposition states.

## 6. Code distance

Code distance describes the minimum number of physical errors required to transform one valid encoded codeword into another.

For the repetition code, the code distance equals the number of physical qubits.

For an odd code distance \(d\), the maximum number of correctable independent bit-flip errors is:

\[
t=\left\lfloor\frac{d-1}{2}\right\rfloor
\]

| Code distance | Physical qubits | Correctable bit flips |
|---:|---:|---:|
| 3 | 3 | 1 |
| 5 | 5 | 2 |
| 7 | 7 | 3 |
| 9 | 9 | 4 |
| 11 | 11 | 5 |

Increasing code distance improves protection against errors within the assumed code model.

It also increases physical resource consumption.

## 7. Syndrome extraction

A syndrome is the measurement information used to identify error patterns.

For the bit-flip repetition code, neighboring parity checks are:

\[
s_1=q_1\oplus q_2
\]

\[
s_2=q_2\oplus q_3
\]

Here, \(\oplus\) denotes binary exclusive OR.

For a three-qubit code:

| Physical state | Syndrome | Interpretation |
|---|---|---|
| 000 | 00 | No detected bit-flip error |
| 100 | 10 | First qubit differs |
| 010 | 11 | Middle qubit differs from both neighbors |
| 001 | 01 | Last qubit differs |
| 111 | 00 | No detected bit-flip error |

A zero syndrome does not prove that the encoded state is error-free. Multiple errors can produce undetected or misleading patterns.

In a complete quantum error-correction system, syndrome extraction must be designed so that it does not reveal the encoded quantum information.

## 8. Error correction

The recovery process uses the measured syndrome and an error-decoding procedure to determine the appropriate correction.

The supplied implementations use majority voting.

The logical computational-basis state is determined by:

\[
q_L=
\begin{cases}
1 & \text{if the number of ones exceeds }d/2\\
0 & \text{otherwise}
\end{cases}
\]

Physical bits that disagree with the majority are corrected.

The implementation distinguishes three operations:

- Noise application changes physical-qubit states.
- Syndrome extraction identifies parity disagreements.
- Recovery modifies physical-qubit states according to the decoding rule.

These operations are separate because error occurrence, error detection, and error recovery represent different stages of an error-correction system.

## 9. Logical error probability

For independent physical bit-flip errors with probability \(p\), ideal syndrome extraction, and ideal recovery, the logical failure probability of an odd-distance repetition code is:

\[
P_L=
\sum_{k=\lceil d/2\rceil}^{d}
\binom{d}{k}
p^k(1-p)^{d-k}
\]

For distance three:

\[
P_L=3p^2(1-p)+p^3
\]

Equivalently:

\[
P_L=3p^2-2p^3
\]

For a physical error probability of 0.01:

\[
P_L=0.000298
\]

The logical error probability is therefore lower than the physical error probability under this simplified model.

This improvement is not automatic for every physical error model or every quantum error-correction architecture.

## 10. Fault-tolerance threshold

A fault-tolerance threshold is the physical error-rate boundary below which increasing code resources can improve logical reliability under the assumptions of a particular error-correction architecture.

For the simplified repetition-code model:

\[
P_L < p
\]

when:

\[
0<p<0.5
\]

This result applies to independent bit-flip errors with ideal correction.

It must not be interpreted as the practical threshold of a real quantum processor.

Real systems must account for:

- Imperfect syndrome measurements.
- Faulty physical gates.
- Correlated errors.
- Leakage outside the computational subspace.
- Crosstalk.
- Qubit connectivity.
- Decoder latency.
- Fault-tolerant gate implementation.
- Error propagation.
- Measurement and reset operations.

A practical threshold depends on the complete hardware and error-correction architecture.

## 11. Resource overhead

Logical encoding requires more physical qubits than the number of logical information units.

The physical-to-logical resource ratio is:

\[
R=\frac{N_P}{N_L}
\]

where:

- \(N_P\) represents allocated physical qubits.
- \(N_L\) represents allocated logical qubits.

For a distance-five repetition code:

\[
R=5
\]

This is the encoding overhead before accounting for additional ancilla qubits, syndrome extraction circuits, routing, measurement infrastructure, and fault-tolerant gate requirements.

A real fault-tolerant quantum computer can require substantially more resources than the simplified examples.

## 12. Python implementation

The Python implementation provides a simulation-oriented perspective.

Its principal components are:

| Component | Responsibility |
|---|---|
| `PhysicalQubit` | Represents an individual physical qubit |
| `LogicalQubit` | Represents an encoded computational-basis state |
| `Syndrome` | Stores parity-check measurements |
| `QuantumRegister` | Allocates and manages logical qubits |
| `theoretical_logical_error_rate` | Calculates analytical logical failure probability |
| `monte_carlo_experiment` | Estimates logical failure probability experimentally |

The simulation uses:

- Dataclasses for structured domain objects.
- Enums for qubit and error states.
- Lists for physical-qubit collections.
- Deterministic random-number generation.
- Assertions for correctness checks.
- JSON output for benchmark reporting.

The analytical and Monte Carlo results provide two independent ways to examine logical reliability.

## 13. JavaScript implementation

The JavaScript implementation emphasizes resource management and event-driven execution.

Its principal components include:

| Component | Responsibility |
|---|---|
| `PhysicalQubit` | Maintains hardware-level state |
| `LogicalQubit` | Performs encoding-related operations |
| `QuantumRepository` | Manages physical and logical resources |
| `DeterministicRandom` | Provides reproducible random values |
| `benchmark` | Executes asynchronous Monte Carlo experiments |

The event system publishes:

- `logical:encoded`
- `physical:noise`
- `logical:syndrome`
- `logical:corrected`
- `logical:failure`

This design separates resource allocation, physical noise, syndrome extraction, and recovery events.

The implementation also enforces a maximum physical-qubit allocation limit.

The asynchronous cycle demonstrates event-driven processing. It does not simulate real quantum hardware scheduling or concurrent quantum operations.

## 14. C++17 implementation

The C++17 implementation emphasizes explicit resource management and domain modeling.

Its major components are:

| Component | Responsibility |
|---|---|
| `PhysicalQubit` | Hardware-level representation |
| `LogicalQubit` | Encoded qubit and recovery operations |
| `Syndrome` | Error-detection information |
| `ResourceManager` | Capacity-controlled allocation |
| `BenchmarkResult` | Structured performance measurements |
| `logicalErrorProbability` | Analytical reliability calculation |

The implementation uses:

- Structures for domain data.
- Enumerations for state representation.
- Classes for resource ownership.
- STL vectors and maps.
- Standard random distributions.
- Exceptions for invalid configurations.
- Algorithms for state evaluation.

The resource manager prevents allocation beyond the configured physical-qubit capacity.

The simulation uses a seeded random-number generator to make experiments reproducible.

## 15. Java 17 implementation

The Java implementation models an enterprise-oriented quantum resource management service.

Its domain architecture separates:

- Encoding policy.
- Physical-qubit inventory.
- Logical-qubit entities.
- Syndrome records.
- Correction results.
- Benchmark analytics.
- Resource allocation services.

Important Java constructs include:

| Construct | Application |
|---|---|
| Records | Immutable policy and benchmark data |
| Enums | State and error classifications |
| Interfaces | Logical-qubit service contract |
| Classes | Resource and domain management |
| Collections | Physical and logical inventory |
| Streams | Logical-state evaluation |
| Custom exceptions | Invalid resource and encoding operations |

The `EncodingPolicy` class establishes organizational constraints on minimum distance, maximum distance, available capacity, and physical error probability.

The repository implementation applies these rules before allocating physical qubits.

This separates policy validation from the operational error-correction cycle.

## 16. PostgreSQL database architecture

The PostgreSQL implementation models a relational quantum-resource management system.

Its principal entities are:

| Table | Purpose |
|---|---|
| `physical_qubits` | Physical hardware inventory |
| `encoding_policies` | Code families and encoding configurations |
| `logical_qubits` | Encoded quantum information units |
| `logical_physical_mapping` | Physical-to-logical resource relationships |
| `error_events` | Recorded physical error events |
| `syndrome_measurements` | Syndrome extraction history |
| `correction_operations` | Recovery operation records |
| `benchmark_experiments` | Logical reliability experiments |

The central relationship is:

Repository schema
    |
    +-- Physical qubits
    |
    +-- Encoding policies
    |
    +-- Logical qubits
            |
            +-- Physical mappings
            |
            +-- Error events
            |
            +-- Syndrome measurements
            |
            +-- Correction operations
    |
    +-- Benchmark experiments

### Database integrity

Primary keys provide unique resource identities.

Foreign keys maintain relationships between physical qubits, logical qubits, encoding policies, and correction records.

Check constraints enforce valid code distances, error probabilities, resource counts, and experiment measurements.

Triggers enforce physical-resource allocation rules.

The `validate_logical_encoding` function verifies that a logical qubit has the required number of active physical mappings.

The `activate_logical_qubit` procedure prevents incomplete encodings from entering the active state.

The `logical_error_probability` function calculates the theoretical repetition-code failure probability.

The reliability view aggregates resource allocation, error events, syndrome cycles, and correction operations.

## 17. Database transaction behavior

Physical-qubit allocation and release are state-changing operations.

A physical qubit must not be assigned to multiple active logical-qubit encodings.

The mapping table and its allocation trigger enforce this restriction.

The SQL script also demonstrates transactional resource release using a savepoint.

The example rolls back the release operation, leaving the sample logical-qubit allocation intact.

In a production system, concurrent allocation should also use appropriate transaction isolation, row locking, and consistent lock ordering.

## 18. Failure conditions and edge cases

The implementations explicitly address several failure conditions.

| Condition | Expected behavior |
|---|---|
| Negative qubit identifier | Reject allocation |
| Invalid physical error probability | Reject configuration |
| Even repetition-code distance | Reject encoding |
| Distance below minimum | Reject encoding |
| Physical capacity exceeded | Reject allocation |
| Unknown logical-qubit identifier | Report failure |
| Incomplete logical encoding | Reject activation |
| Invalid benchmark trial count | Reject experiment |
| Multiple physical errors | Evaluate majority-decoding outcome |
| Unresolved logical failure | Record failure status |

The majority decoder can fail when the number of bit-flip errors exceeds its correction capability.

This behavior is important because error correction improves reliability but does not guarantee that every error can be recovered.

## 19. Performance considerations

For a repetition code containing \(d\) physical qubits:

- Encoding requires \(O(d)\) time.
- Syndrome extraction requires \(O(d)\) time.
- Majority decoding requires \(O(d)\) time.
- Recovery requires \(O(d)\) time.
- Physical resource storage requires \(O(d)\) space.

For \(T\) Monte Carlo trials, the experiment requires:

\[
O(Td)
\]

time.

The database uses indexes on resource status, logical-qubit identifiers, mapping relationships, and event timestamps.

For large experiments, benchmark results should be stored in batches rather than issuing individual database operations for every simulated error.

## 20. Security and operational considerations

A quantum hardware management system should protect:

- Hardware inventory.
- Calibration records.
- Physical-qubit identifiers.
- Logical-to-physical mappings.
- Error telemetry.
- Experimental configurations.
- Correction histories.

Database access should follow least-privilege principles.

Resource allocation should be transactional.

Calibration changes should be auditable.

Experiment results should retain their physical error assumptions, code configuration, random seed where applicable, and measurement provenance.

The sample programs are educational simulations. They do not implement production-grade hardware control, quantum-state simulation, secure multi-user authorization, or a complete fault-tolerant quantum computing stack.

## 21. Important technical limitations

The repetition-code implementation uses classical binary states to demonstrate bit-flip detection and majority recovery.

It does not represent the complete mathematical state of a quantum system.

In particular:

- It does not represent complex probability amplitudes.
- It does not implement quantum superposition.
- It does not implement entanglement.
- It does not implement phase-flip correction.
- It does not implement arbitrary quantum error correction.
- It assumes independent physical bit-flip errors.
- It assumes ideal syndrome extraction and recovery.
- It does not implement logical quantum gates.
- It does not calculate the complete resource overhead of a surface-code architecture.

A real logical qubit requires an encoding and correction architecture capable of protecting the relevant quantum information, including both bit-flip and phase-flip error mechanisms.

## 22. Execution requirements

| File | Runtime | Execution |
|---|---|---|
| Python | Python 3.10+ | `python logical_qubits.py` |
| JavaScript | Node.js 18+ | `node logical_qubits.js` |
| C++17 | C++17 compiler | Compile with `g++ -std=c++17 -O2 -Wall -Wextra -pedantic` |
| Java | Java 17 | Compile with `javac LogicalQubitEnterprise.java` and execute with `java LogicalQubitEnterprise` |
| PostgreSQL | PostgreSQL 15+ | Execute using `psql -d database_name -f logical_qubits.sql` |

The Python and JavaScript programs produce a JSON benchmark report. The C++17 and Java programs display their results in the terminal. The SQL script creates the relational schema, inserts sample data, evaluates error probabilities, and demonstrates transactional resource management.

## 23. Educational outcomes

The implementations establish the relationship between physical quantum hardware and encoded logical quantum information.

The central technical distinction is:

**Physical qubits provide the underlying quantum hardware. Logical qubits use multiple physical qubits and quantum error-correction procedures to protect encoded quantum information.**

The effectiveness of this approach depends on physical error characteristics, encoding choice, code distance, syndrome reliability, correction procedures, and the resource overhead required to achieve the target logical error rate.
