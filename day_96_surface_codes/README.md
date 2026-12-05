# Surface Codes: Quantum Error Correction Architecture

## 1. Introduction

Surface codes are a leading architecture for fault-tolerant quantum error correction. They use local interactions between physical data qubits and measurement ancillas to detect errors without directly measuring the encoded quantum information.

Their importance comes from four architectural properties:

- Local interactions between neighboring qubits.
- Stabilizer measurements that reveal error syndromes.
- Logical information distributed across multiple physical qubits.
- Improved logical protection as code distance increases, provided the physical noise remains within the relevant decoding threshold.

This project implements a periodic square-lattice toric code, a surface-code variant with periodic boundaries. It provides a computational model for stabilizer construction, syndrome extraction, error correction, and logical failure analysis.

The five implementations approach the same domain from different engineering perspectives.

| Implementation | Main responsibility |
|---|---|
| Python | Quantum error correction simulation and experiments |
| JavaScript | Event-driven syndrome processing |
| C++17 | Efficient decoding and correction engine |
| Java 17 | Enterprise-oriented QEC domain model |
| PostgreSQL | Persistent experiment and measurement management |

## 2. Surface-Code Architecture

### 2.1 Physical and logical qubits

A physical qubit is a hardware-level quantum information unit. Physical qubits are arranged on a lattice and participate in local stabilizer measurements.

A logical qubit is an encoded quantum information unit whose state is distributed across multiple physical qubits.

The code distance determines the minimum weight of a nontrivial logical Pauli operator. A distance-\(d\) code can correct up to

\[
t=\left\lfloor\frac{d-1}{2}\right\rfloor
\]

arbitrary errors under idealized code-capacity assumptions.

The relationship is not a guarantee of equivalent performance under realistic noisy syndrome extraction. Measurement errors, correlated noise, leakage, and decoder limitations affect practical performance.

### 2.2 Periodic square-lattice model

The implementations use a periodic square lattice with distance \(L\).

The physical data-qubit count is

\[
N=2L^2
\]

The lattice contains:

- \(L^2\) horizontal edges.
- \(L^2\) vertical edges.
- \(L^2\) vertices.
- \(L^2\) plaquettes.

Each edge represents a data qubit.

The architecture uses periodic boundaries. Coordinates wrap around the lattice, connecting opposite edges.

For this toric-code construction:

| Property | Value |
|---|---:|
| Data qubits | \(2L^2\) |
| X stabilizers | \(L^2\) |
| Z stabilizers | \(L^2\) |
| Independent stabilizers | \(2L^2-2\) |
| Encoded logical qubits | 2 |
| Code distance | \(L\) |

The number of independent stabilizers is smaller than the total number of stabilizer generators because two global stabilizer dependencies exist.

The code parameters are

\[
[[2L^2,2,L]]
\]

### 2.3 Stabilizer operators

A stabilizer is a multi-qubit Pauli operator whose measurement provides information about errors.

Two stabilizer families are used.

**X-type star stabilizers**

An X stabilizer acts on the four edges meeting at a lattice vertex:

\[
A_v=\prod_{e\in star(v)}X_e
\]

**Z-type plaquette stabilizers**

A Z stabilizer acts on the four edges surrounding a plaquette:

\[
B_p=\prod_{e\in boundary(p)}Z_e
\]

The complete stabilizer group must be mutually commuting.

For every star and plaquette pair,

\[
A_vB_p=B_pA_v
\]

Their supports either do not overlap or overlap on an even number of data qubits.

This commutation property allows the stabilizers to be measured without destroying the encoded logical information.

## 3. Pauli Errors and Syndrome Extraction

### 3.1 Pauli error operators

The main single-qubit Pauli errors are:

| Error | Matrix | Effect |
|---|---|---|
| X | Bit-flip operator | Changes computational-basis states |
| Z | Phase-flip operator | Changes relative phase |
| Y | Combined X and Z | Produces both error components |

The Pauli Y operator satisfies

\[
Y=iXZ
\]

The implementations track X and Z error components separately. This is valid for Pauli error tracking because global phase does not affect the measured syndrome.

### 3.2 Error detection

An X error anticommutes with Z-type stabilizers.

A Z error anticommutes with X-type stabilizers.

Consequently:

- X errors produce defects in plaquette measurements.
- Z errors produce defects in star measurements.

A syndrome is the collection of stabilizer measurement outcomes that differ from their expected values.

For a stabilizer \(S_i\), the measurement outcome is either \(+1\) or \(-1\).

A defect is associated with a \(-1\) outcome.

The syndrome identifies the boundaries of an error chain rather than directly identifying every erroneous physical qubit.

### 3.3 Error-chain interpretation

An isolated physical error generally produces two syndrome defects.

A sequence of physical errors can produce a longer chain.

Two different error chains can produce the same syndrome if they have identical boundaries.

This creates the central decoding problem: identify a likely physical error chain consistent with the observed syndrome.

## 4. Decoding and Error Correction

### 4.1 Minimum-weight matching

The implementations use an exact minimum-weight pairing algorithm for small periodic lattices.

The decoder performs the following operations:

1. Collect the syndrome defects.
2. Construct a graph connecting possible defect pairs.
3. Calculate shortest-path costs.
4. Find a minimum-cost perfect matching.
5. Reconstruct correction paths.
6. Apply corrections using binary parity.

The matching objective is

\[
M^*=
\underset{M}{\operatorname{argmin}}
\sum_{(i,j)\in M}d(i,j)
\]

where \(d(i,j)\) is the shortest-path distance between defects.

The decoder uses unweighted edges in the demonstration implementation.

This corresponds to a simplified noise model. For nonuniform physical error probabilities, the decoder should use likelihood-based edge weights.

A common edge-weight construction is

\[
w_e=\log\left(\frac{1-p_e}{p_e}\right)
\]

where \(p_e\) is the probability of an error on edge \(e\).

### 4.2 Correction operations

Corrections are applied using symmetric difference.

If a qubit is already included in the error set, applying the same Pauli correction removes it from the residual set.

Otherwise, the correction adds it.

This represents the binary nature of repeated Pauli operations:

\[
X^2=I,\qquad Z^2=I
\]

The correction does not need to reconstruct the original physical error configuration. It only needs to return the system to the correct logical equivalence class.

### 4.3 Logical error detection

A correction can remove all observed syndrome defects and still leave a logical error.

This happens when the residual error forms a noncontractible loop.

Such a loop commutes with every stabilizer but acts nontrivially on encoded logical information.

The implementation evaluates the parity between residual errors and selected logical operators.

A nonzero anticommutation parity indicates a logical failure for the tracked logical observable.

This is distinct from ordinary syndrome detection. Zero syndrome does not necessarily mean that the logical state is correct.

## 5. Python Implementation

The Python implementation is a self-contained experimental simulator.

### Main components

| Component | Responsibility |
|---|---|
| `SurfaceCode` | Constructs the periodic lattice |
| `Qubit` | Represents a physical edge |
| `Syndrome` | Stores detected defects |
| `RoundResult` | Stores correction-round results |
| `SurfaceCodeExperiment` | Runs noise and correction experiments |
| `binary_rank` | Calculates stabilizer rank over GF(2) |

### Important mechanisms

The lattice uses two coordinate-based qubit mappings:

- Horizontal edges map to indices from zero through \(L^2-1\).
- Vertical edges map to indices from \(L^2\) through \(2L^2-1\).

The stabilizer construction uses modular coordinates to implement periodic boundaries.

The `binary_rank` function performs Gaussian elimination over the binary field. It verifies the expected stabilizer rank and encoded logical-qubit count.

The decoder uses memoized subset dynamic programming to find the exact minimum-weight pairing.

The matching algorithm has exponential complexity in the number of defects. It is intended for small demonstration lattices rather than large-scale quantum processors.

### Execution

Run the default experiment with:

`python surface_code.py`

Run validation tests with:

`python surface_code.py --test`

Configure the lattice and noise:

`python surface_code.py --distance 3 --probability 0.08 --rounds 5`

Run a Monte Carlo comparison:

`python surface_code.py --benchmark --trials 100`

The simulation uses a reproducible random seed by default.

## 6. JavaScript Implementation

The JavaScript implementation uses an event-driven architecture.

### Main components

| Component | Responsibility |
|---|---|
| `ToricLattice` | Lattice and stabilizer construction |
| `SeededRandom` | Reproducible noise generation |
| `CorrectionController` | Experiment orchestration |
| `SurfaceCodeError` | Domain-specific error handling |

The correction controller extends Node.js `EventEmitter`.

Two events are produced:

- `syndrome`: reports detected X and Z defects.
- `corrected`: reports correction activity and logical failure.

This separates measurement processing from experiment reporting.

The asynchronous `executeRound()` method provides a suitable boundary for integrating future hardware or remote measurement services.

The current implementation executes the decoding calculation synchronously. Asynchronous method declarations do not make the matching algorithm itself parallel.

### Engineering decisions

JavaScript `Set` objects represent Pauli error configurations and correction sets.

`Map` objects cache matching states and shortest-path information.

BigInt bitmasks represent subsets of defects, avoiding JavaScript's ordinary 32-bit bitwise limitations.

The deterministic random generator makes experiments reproducible.

The exact matching algorithm remains exponential. Its use is restricted to small demonstration instances.

## 7. C++17 Implementation

The C++ implementation emphasizes explicit domain structures and efficient data handling.

### Main components

| Component | Responsibility |
|---|---|
| `ToricCode` | Lattice construction and decoding |
| `Syndrome` | Error-boundary representation |
| `ExperimentResult` | Measurement and correction report |
| `QuantumErrorExperiment` | Noise generation and simulation |

The implementation uses:

- `std::set` for error and correction configurations.
- `std::vector` for stabilizer collections.
- `std::queue` for breadth-first search.
- `std::unordered_map` for matching-state memoization.
- `std::mt19937_64` for stochastic experiments.

The shortest-path algorithm uses breadth-first search because the demonstration graph has uniform edge costs.

The matching algorithm uses a 64-bit subset representation and explicitly limits the number of defects supported by the exact decoder.

This is a resource-safety constraint. Large defect sets require a scalable matching implementation.

### Execution

Compile:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic surface_code.cpp -o surface_code`

Run:

`./surface_code`

Run validation:

`./surface_code --test`

Configure an experiment:

`./surface_code --distance 3 --probability 0.08 --rounds 5`

The program validates configuration values and reports invalid execution parameters through exceptions.

## 8. Java 17 Implementation

The Java implementation models the quantum error correction workflow as a structured application domain.

### Main components

| Component | Responsibility |
|---|---|
| `ToricLattice` | Physical lattice and stabilizer definitions |
| `Syndrome` | Immutable syndrome representation |
| `IndependentPauliNoise` | Noise-channel implementation |
| `NoiseChannel` | Noise abstraction |
| `ExperimentService` | Experiment execution |
| `ExperimentState` | Experiment lifecycle |
| `RoundReport` | Immutable measurement result |

Java records represent immutable experiment and measurement values.

The `NoiseChannel` interface separates physical noise behavior from the decoding service.

The experiment state machine uses four states:

`CREATED → RUNNING → COMPLETED`

A failed execution transitions to `FAILED`.

Terminal states cannot be reused for a new experiment.

### Enterprise engineering considerations

A production system would separate the following services:

- Hardware measurement acquisition.
- Stabilizer outcome normalization.
- Syndrome storage.
- Decoder execution.
- Correction scheduling.
- Logical error monitoring.
- Experiment audit reporting.

The current implementation combines these operations in a single executable domain model to make the workflow reproducible without external services.

### Execution

Compile:

`javac SurfaceCodeEngine.java`

Run:

`java SurfaceCodeEngine`

The implementation requires Java 17 because it uses records and modern collection APIs.

## 9. PostgreSQL Data Architecture

The PostgreSQL implementation provides persistent storage for surface-code configurations and experimental measurements.

### Relational entities

| Entity | Purpose |
|---|---|
| `processors` | Physical quantum processing systems |
| `code_configurations` | Surface-code parameters |
| `data_qubits` | Physical lattice edges |
| `stabilizers` | X and Z measurement operators |
| `stabilizer_support` | Stabilizer-to-qubit connectivity |
| `logical_operators` | Encoded logical operators |
| `logical_operator_support` | Physical support of logical operators |
| `noise_models` | Physical and measurement noise assumptions |
| `decoder_configurations` | Decoder algorithms and settings |
| `experiments` | Experimental execution records |
| `measurement_rounds` | Repeated syndrome measurements |
| `syndrome_defects` | Individual detected defects |
| `decoding_results` | Decoder execution outcomes |
| `correction_operations` | Proposed and applied corrections |
| `logical_error_events` | Logical failure observations |

### Database integrity

Primary keys uniquely identify database records.

Foreign keys preserve relationships between processors, code configurations, physical qubits, stabilizers, and experiments.

Check constraints validate:

- Positive code distances.
- Valid Pauli types.
- Valid physical error probabilities.
- Valid experiment states.
- Nonnegative measurement durations.
- Valid lattice coordinates.

Triggers prevent invalid cross-code stabilizer-to-qubit relationships and enforce experiment state transitions.

### Workflow

The experiment lifecycle is:

`CREATED → RUNNING → COMPLETED`

A failed experiment can instead enter `FAILED`.

The `start_experiment` procedure begins a run.

The `complete_experiment` procedure checks that the requested number of valid measurement rounds has been recorded before completion.

The reporting views calculate code integrity and experiment performance.

The `decoding_eligibility` view identifies experiments whose measurement and decoding records satisfy the completion conditions.

### Transactional behavior

The initial sample-data setup uses a transaction.

This ensures that the database setup either commits as a complete operation or rolls back if a constraint or data operation fails.

The schema uses indexes on frequently accessed foreign keys and experiment-status fields.

For large measurement datasets, partitioning `measurement_rounds` and `syndrome_defects` by experiment or measurement time would improve operational scalability.

## 10. Distinction Between Error Detection and Error Correction

These operations are related but technically different.

| Operation | Function |
|---|---|
| Stabilizer measurement | Measures error information |
| Syndrome extraction | Converts measurement outcomes into defect information |
| Decoding | Estimates a likely error configuration |
| Correction | Applies an operation that removes the estimated error |
| Logical verification | Determines whether a nontrivial logical error remains |

A stabilizer measurement does not directly identify the physical error location.

A decoder uses the syndrome and a noise model to estimate the most likely correction.

A correction can successfully remove the syndrome without necessarily restoring the original logical state.

The logical equivalence class is the relevant correctness condition.

## 11. Repeated Syndrome Measurement

Real surface-code systems do not rely on a single perfect syndrome measurement.

They repeatedly measure stabilizers across time.

Repeated measurements introduce a third dimension into the decoding problem:

- Two spatial dimensions represent the physical lattice.
- The temporal dimension represents measurement rounds.

Measurement errors can create apparent syndrome changes even when no data-qubit error occurs.

A practical decoder must distinguish between data errors and measurement errors.

The implementations in this project provide repeated experiment rounds but treat each round as an independent data-noise correction trial.

They do not implement a complete three-dimensional space-time decoder.

A production architecture would construct a space-time decoding graph whose edges represent both data-qubit errors and measurement faults.

## 12. Logical Error Rates and Code Distance

A useful measure of fault-tolerance performance is the logical error probability.

For \(N\) independent experimental trials,

\[
\hat p_L=\frac{N_{\mathrm{fail}}}{N}
\]

where:

- \(N_{\mathrm{fail}}\) is the number of logical failures.
- \(N\) is the number of trials.

Physical error probability and logical error probability are not equivalent.

A useful surface-code implementation aims to suppress logical errors as distance increases while the physical error rate remains below the relevant threshold.

The threshold depends on the noise model, lattice architecture, measurement schedule, decoder, and hardware assumptions.

A single simulation cannot establish a universal surface-code threshold.

The Monte Carlo experiments in this project are intended to compare configurations under a specified simplified noise model.

## 13. Computational Complexity

The implementations use exact minimum-weight matching for clarity.

Let:

- \(V=L^2\) be the number of syndrome graph vertices.
- \(E=O(L^2)\) be the number of graph edges.
- \(S\) be the number of syndrome defects.

| Operation | Complexity |
|---|---|
| Lattice construction | \(O(L^2)\) |
| Stabilizer measurement | \(O(L^2)\) |
| Breadth-first shortest path | \(O(V+E)\) |
| Pairwise defect distances | \(O(S^2(V+E))\) |
| Exact matching dynamic programming | \(O(S^2 2^S)\) time |
| Matching memoization | \(O(2^S)\) states |
| Correction application | \(O(SL)\) in the demonstrated representation |

The exact matching approach becomes impractical as the number of defects increases.

Scalable quantum error correction systems require optimized minimum-weight perfect matching or alternative decoders.

## 14. Security and Reliability Considerations

Quantum error correction systems process sensitive hardware telemetry and experiment records.

A production implementation should enforce:

- Authentication for hardware-control services.
- Authorization for correction operations.
- Integrity checks on measurement records.
- Protection against duplicate correction execution.
- Immutable experiment audit records.
- Validation of decoder configurations.
- Reproducible noise-model metadata.
- Secure transport between hardware and decoding services.
- Monitoring of measurement latency.
- Recovery procedures for incomplete experiment rounds.

Correction commands should be validated before transmission to physical hardware.

A decoder failure must not be interpreted as a successful correction.

A database record showing a correction was requested must not automatically be treated as evidence that the physical operation was successfully applied.

## 15. Model Limitations

The project intentionally implements a small mathematical model rather than a complete hardware-control stack.

| Area | Current implementation | Production requirement |
|---|---|---|
| Boundary conditions | Periodic | Architecture-specific boundaries |
| Code family | Toric surface-code variant | Device-specific surface-code layout |
| Noise | Independent Pauli errors | Calibrated correlated noise |
| Measurements | Ideal stabilizer outcomes | Noisy ancilla measurements |
| Decoder | Exact unweighted matching | Scalable weighted decoder |
| Time dimension | Independent rounds | Space-time decoding |
| Hardware | Simulated data qubits | Physical qubit-control interfaces |
| Logical monitoring | Selected logical parities | Full logical process characterization |

The code does not simulate quantum state vectors or density matrices. It models Pauli error configurations and their stabilizer syndromes.

The exact matching decoder is suitable for learning the decoding mechanism but is not a substitute for production-scale decoding software.

The PostgreSQL schema records experimental and architectural information. It does not independently execute quantum operations or mathematically prove every stabilizer-support relationship.

## 16. Practical Interpretation

The central architectural principle is that surface codes protect logical quantum information through local measurements and global decoding.

The physical system performs repeated stabilizer measurements. The classical processing system interprets the resulting syndromes, estimates error configurations, and determines appropriate correction operations.

The five implementations represent complementary parts of this architecture:

- Python provides experimental simulation.
- JavaScript provides event-driven processing.
- C++17 provides a computational decoding engine.
- Java 17 provides structured application and experiment management.
- PostgreSQL provides persistent configuration, measurement, and performance records.

The toric-code model demonstrates how local physical errors can produce detectable syndrome defects while nontrivial logical errors can remain invisible to ordinary stabilizer measurements.
