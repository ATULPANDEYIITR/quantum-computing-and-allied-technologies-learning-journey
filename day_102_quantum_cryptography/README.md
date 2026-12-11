# Quantum Cryptography: Quantum Security Concepts

## 1. Scope and Technical Objectives

Quantum cryptography applies quantum-mechanical principles to cryptographic security. Its principal practical application is Quantum Key Distribution (QKD), which enables two parties to establish shared secret material while monitoring disturbances in a quantum communication channel.

This project implements an educational BB84 simulation and its associated security-monitoring architecture.

The implementations cover:

- Quantum state preparation and measurement.
- BB84 protocol operation.
- Rectilinear and diagonal measurement bases.
- Basis reconciliation and key sifting.
- Intercept-resend eavesdropping.
- Channel noise and measurement errors.
- Quantum Bit Error Rate (QBER).
- Security threshold evaluation.
- Session acceptance and rejection.
- Authentication requirements.
- Event-driven security auditing.
- Relational storage and security reporting.

All five source implementations use classical computation to model the protocol. They do not generate physical quantum states, operate quantum hardware, or establish cryptographically certified secret keys.

## 2. Quantum Cryptography Fundamentals

### 2.1 Classical cryptography and quantum cryptography

Classical cryptography primarily relies on mathematical problems, computational assumptions, and cryptographic algorithms.

Quantum cryptography uses quantum-mechanical properties to detect certain forms of interference during communication.

The distinction is important:

| Property | Classical cryptography | Quantum cryptography |
|---|---|---|
| Security foundation | Mathematical and computational assumptions | Quantum-mechanical principles and implementation assumptions |
| Communication medium | Classical communication channels | Quantum channel plus classical communication channel |
| Key establishment | Key agreement, key transport, or public-key exchange | Quantum Key Distribution |
| Eavesdropping detection | Protocol and computational security mechanisms | Measurement disturbance and protocol verification |
| Hardware requirements | Conventional computing infrastructure | Quantum communication equipment for physical QKD |
| Deployment considerations | Algorithm, implementation, and key management | Quantum devices, channel characteristics, authentication, and key management |

Quantum cryptography is not synonymous with post-quantum cryptography.

Post-quantum cryptography uses classical computers and communication channels but employs cryptographic algorithms designed to resist attacks by quantum computers.

### 2.2 Quantum states and measurement

A quantum bit, or qubit, differs from a classical bit.

A classical bit has one of two values:

- 0
- 1

A qubit can occupy a quantum state represented by a superposition of computational basis states.

Using Dirac notation:

\[
|\psi\rangle = \alpha|0\rangle+\beta|1\rangle
\]

where:

\[
|\alpha|^2+|\beta|^2=1
\]

The coefficients describe probability amplitudes.

Measurement produces a classical outcome. The measurement basis affects the probability of observing each outcome.

The BB84 protocol uses two mutually unbiased polarization bases.

For the rectilinear basis:

\[
|0\rangle,\quad |1\rangle
\]

For the diagonal basis:

\[
|+\rangle =
\frac{|0\rangle+|1\rangle}{\sqrt{2}}
\]

\[
|-\rangle =
\frac{|0\rangle-|1\rangle}{\sqrt{2}}
\]

A measurement in the preparation basis produces the original state with certainty in an ideal implementation.

A measurement in the other basis produces a random outcome.

The software represents these properties through random measurement outcomes rather than physical quantum states.

### 2.3 No-cloning principle

The no-cloning theorem states that an arbitrary unknown quantum state cannot be perfectly copied.

This property is important for QKD because an eavesdropper cannot simply duplicate an unknown quantum state, preserve the original, and measure the duplicate without introducing a different physical interaction.

The theorem does not mean that every communication system is automatically secure. Device imperfections, side channels, implementation weaknesses, and unauthenticated classical communication remain relevant.

## 3. BB84 Quantum Key Distribution

<text></text>

### 3.1 Protocol participants

| Participant | Responsibility |
|---|---|
| Alice | Prepares quantum states and chooses random bits and bases |
| Bob | Measures received states using independently selected bases |
| Eve | Represents a potential eavesdropper |
| Security auditor | Evaluates verification and protocol outcomes |

### 3.2 Protocol workflow

The BB84 protocol follows these stages:

1. Alice generates random classical bits.
2. Alice independently selects a preparation basis for each bit.
3. Alice prepares corresponding quantum states.
4. The states travel through a quantum communication channel.
5. Bob independently selects measurement bases.
6. Bob measures the received states.
7. Alice and Bob publicly compare basis choices.
8. Positions with matching bases are retained.
9. A subset of retained bits is disclosed for error estimation.
10. The measured QBER is compared against a security threshold.
11. Excessive errors cause the session to be aborted.
12. A sufficiently secure protocol execution continues through information reconciliation and privacy amplification.

The supplied programs simulate stages 1–10 and the accept-or-abort decision. They do not implement the complete cryptographic key-establishment protocol.

### 3.3 Basis reconciliation

Alice and Bob do not need to disclose their actual bit values when comparing basis choices.

They disclose the basis used for each transmission over the classical communication channel.

A transmission is retained when:

\[
B_A(i)=B_B(i)
\]

where:

- \(B_A(i)\) is Alice's preparation basis.
- \(B_B(i)\) is Bob's measurement basis.

With independent and uniformly random choices between two bases, approximately half of the transmitted positions survive basis reconciliation.

The original transmission count and the sifted-bit count therefore represent different quantities.

### 3.4 Intercept-resend attack

In an intercept-resend attack:

1. Eve intercepts a quantum transmission.
2. Eve independently selects a measurement basis.
3. Eve measures the state.
4. Eve prepares and transmits a replacement state.
5. Bob measures the replacement state.

When Eve chooses the incorrect basis, her measurement produces a random result.

For ideal BB84 with uniformly random bases, an intercept-resend attack on every transmission introduces an expected error rate of approximately:

\[
QBER = 25\%
\]

This is an expected theoretical result, not a guaranteed measurement result for every finite sample.

When Eve attacks a fraction \(p\) of transmissions and the channel is otherwise ideal:

\[
E[QBER] \approx \frac{p}{4}
\]

This relationship assumes the standard intercept-resend model, ideal measurements, independent random bases, and uniform attack selection.

## 4. Quantum Bit Error Rate

QBER measures the fraction of differing bit values in the verification sample.

\[
QBER =
\frac{\text{Number of erroneous sampled bits}}
{\text{Total sampled bits}}
\]

For example, if 20 bits are disclosed and one differs:

\[
QBER=\frac{1}{20}=0.05
\]

Therefore:

\[
QBER=5\%
\]

A higher QBER can indicate:

- Eavesdropping.
- Channel noise.
- Equipment imperfections.
- Measurement errors.
- Incorrect protocol configuration.

QBER alone does not identify the cause of an error.

### 4.1 Threshold evaluation

The implementations use a configurable demonstration threshold.

The default threshold is:

\[
QBER_{\max}=0.11
\]

A session is rejected when:

\[
QBER>QBER_{\max}
\]

This value is an educational policy parameter, not a universal production-security threshold.

A production QKD system requires finite-key security analysis, device-specific assumptions, statistical confidence bounds, and a complete security proof.

### 4.2 Verification sampling

A subset of the sifted bits is disclosed for verification.

The remaining undisclosed bits must not be treated as a certified secret key simply because their sampled QBER is below a threshold.

Sampling introduces statistical uncertainty. A small sample may fail to detect an attack that affects only a small fraction of transmissions.

The programs therefore validate minimum sample sizes and minimum remaining-bit counts.

## 5. Post-Quantum Cryptography

Post-quantum cryptography (PQC) is a separate field from quantum cryptography.

It develops classical cryptographic algorithms intended to resist attacks by both conventional and sufficiently capable quantum computers.

Important security considerations include:

- Public-key encryption.
- Key encapsulation mechanisms.
- Digital signatures.
- Cryptographic agility.
- Migration of legacy cryptographic systems.
- Hybrid classical and post-quantum key establishment.

### 5.1 Shor's algorithm

Shor's algorithm provides a polynomial-time quantum algorithm for integer factorization and discrete logarithms.

This creates significant risks for cryptographic systems whose security depends on these mathematical problems, including RSA and conventional elliptic-curve cryptography.

### 5.2 Grover's algorithm

Grover's algorithm provides a quadratic speedup for unstructured search.

Its implications for symmetric cryptography differ from Shor's implications for public-key cryptography.

The security impact depends on the algorithm, key size, and available quantum resources.

### 5.3 QKD and PQC distinction

| Feature | QKD | PQC |
|---|---|---|
| Main purpose | Establish shared key material | Provide quantum-resistant classical cryptographic operations |
| Quantum hardware | Required for physical QKD | Not required |
| Communication | Quantum and classical channels | Classical channels |
| Main security basis | Quantum physics and implementation assumptions | Mathematical security assumptions |
| Deployment cost | Specialized quantum communication infrastructure | Conventional computing infrastructure |
| Typical application | Secure key distribution | Encryption, key encapsulation, and digital signatures |

These approaches address related but different security problems.

## 6. Python Implementation

### 6.1 Architecture

The Python program provides a simulation-oriented design.

| Component | Responsibility |
|---|---|
| `Basis` | Defines rectilinear and diagonal bases |
| `SessionState` | Represents protocol lifecycle states |
| `ProtocolConfig` | Stores and validates simulation parameters |
| `Transmission` | Records one simulated transmission |
| `ProtocolReport` | Stores security evaluation results |
| `BB84Simulator` | Provides the protocol model |
| `simulate()` | Executes transmission, sifting, and verification |
| `run_experiments()` | Performs repeated statistical experiments |
| `save_report()` | Persists JSON reports |

### 6.2 Important implementation decisions

Python uses dataclasses for structured protocol records and enumerations for finite protocol states.

Lists maintain ordered transmission records.

Sets identify verification positions without replacement.

The implementation uses independent random decisions for:

- Alice's bit generation.
- Alice's preparation basis.
- Bob's measurement basis.
- Eve's measurement basis.
- Channel noise.

The random seed supports reproducible educational experiments. A seeded pseudorandom generator is not appropriate for generating production cryptographic secrets.

### 6.3 Error handling

The program distinguishes:

- Invalid configuration.
- Insufficient matching-basis measurements.
- Insufficient verification samples.
- File-system errors.
- Security rejection.

The report-writing mechanism uses a temporary file followed by replacement to reduce the possibility of incomplete report files.

### 6.4 Execution

Run a standard simulation:

`python quantum_cryptography.py`

Run an experiment with eavesdropping:

`python quantum_cryptography.py --bits 20000 --eve 1.0 --noise 0`

Change channel noise:

`python quantum_cryptography.py --bits 20000 --noise 0.03`

Perform repeated experiments:

`python quantum_cryptography.py --bits 5000 --eve 0.5 --repetitions 10`

Save a JSON report:

`python quantum_cryptography.py --output report.json`

Run validation tests:

`python quantum_cryptography.py --test`

The Python simulation uses only the standard library.

## 7. JavaScript Implementation

### 7.1 Architecture

The JavaScript implementation emphasizes asynchronous execution, event handling, and policy evaluation.

| Component | Responsibility |
|---|---|
| `RandomSource` | Provides random simulation decisions |
| `SecurityPolicy` | Evaluates security conditions |
| `BB84Session` | Manages an individual protocol session |
| `EventEmitter` | Publishes protocol audit events |
| `ExperimentService` | Executes repeated sessions |
| `saveReport()` | Writes structured JSON output |

### 7.2 Event-driven execution

The session publishes events for:

- State transitions.
- Transmission completion.
- Basis reconciliation.
- Security evaluation.
- Session completion.
- Session failure.

Consumers can subscribe to events without directly modifying protocol state.

This separates protocol execution from monitoring and reporting.

### 7.3 Asynchronous processing

The `execute()` method returns a Promise.

The experiment service awaits individual sessions and isolates failures between repetitions.

The implementation yields to the Node.js event loop between major processing stages.

For large workloads, a worker-thread architecture would be more suitable for parallel CPU-intensive simulation.

### 7.4 Security policy

The policy checks:

- Maximum permitted QBER.
- Minimum verification sample.
- Minimum remaining bits.
- Authentication of the classical communication channel.

An unauthenticated classical channel is rejected even when the measured QBER is zero.

This is an important security distinction: QKD does not eliminate the requirement for authenticated classical communication.

### 7.5 Execution

Run a normal simulation:

`node quantum-cryptography.js`

Run a high-eavesdropping simulation:

`node quantum-cryptography.js --bits 20000 --eve 1`

Run multiple experiments:

`node quantum-cryptography.js --bits 5000 --eve 0.5 --repetitions 10`

Save a report:

`node quantum-cryptography.js --output report.json`

Run validation tests:

`node quantum-cryptography.js --test`

The implementation requires Node.js 18 or later and does not require external npm packages.

## 8. C++17 Implementation

### 8.1 Architecture

The C++ implementation emphasizes an explicit security decision engine.

| Component | Responsibility |
|---|---|
| `ProtocolConfig` | Defines simulation and validation parameters |
| `Transmission` | Represents a transmitted and measured bit |
| `SecurityPolicy` | Evaluates security conditions |
| `SecurityDecision` | Represents eligibility and rejection reason |
| `BB84Engine` | Executes the protocol |
| `SessionReport` | Stores the resulting security assessment |

### 8.2 State management

The engine uses explicit state transitions:

`CREATED → TRANSMITTING → SIFTING → VERIFYING → ACCEPTED`

An unsuccessful security evaluation transitions to:

`VERIFYING → ABORTED`

Unexpected execution errors produce:

`FAILED`

Invalid state transitions throw exceptions.

This prevents a session from being verified before its transmissions have been processed.

### 8.3 Data structures and performance

The implementation uses:

- `std::vector` for transmission records.
- `std::set` for verification positions.
- `std::shuffle` for random sample selection.
- `std::mt19937` for deterministic simulation.
- Strongly typed enumerations for protocol states and security failures.

Transmission storage requires \(O(n)\) space.

Basis reconciliation requires \(O(n)\) time.

Sample selection uses an index vector and sorting-free random shuffling, requiring \(O(n)\) time.

The implementation is suitable for moderate educational simulations without external dependencies.

The Mersenne Twister generator is intended for simulation and must not be used as a production cryptographic random-number generator.

### 8.4 Compilation and execution

Compile:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic quantum_cryptography.cpp -o quantum_cryptography`

Run:

`./quantum_cryptography`

Specify transmission count, channel noise, and eavesdropping probability:

`./quantum_cryptography 20000 0.01 1.0`

Run tests:

`./quantum_cryptography --test`

## 9. Java 17 Implementation

### 9.1 Enterprise architecture

The Java implementation uses explicit domain models and service boundaries.

| Component | Responsibility |
|---|---|
| `Participant` | Represents protocol participants |
| `ProtocolConfig` | Immutable protocol configuration |
| `SecurityPolicy` | Defines verification requirements |
| `PolicyDecision` | Stores eligibility and failure codes |
| `StateMachine` | Controls legal session transitions |
| `AuditService` | Records protocol events |
| `BB84Session` | Executes an individual protocol session |
| `Repository` | Stores completed session reports |
| `QuantumSecurityService` | Coordinates execution and persistence |

### 9.2 Domain modeling

Java records represent immutable configuration, transmission, participant, audit, and report data.

Enums restrict valid participant roles, measurement bases, protocol states, and failure categories.

The `StateMachine` prevents invalid transitions.

The `SecurityPolicy` returns structured failure information rather than a single Boolean value.

This distinction allows the enterprise application to identify why a session was rejected.

### 9.3 Audit management

The audit service maintains session events and supports subscribers.

Audit events include timestamps, session identifiers, event types, and descriptions.

The implementation does not place raw secret-key material in audit records.

Production audit infrastructure would require durable storage, access controls, integrity protection, and appropriate retention policies.

### 9.4 Execution

Save the source as `QuantumCryptographyEnterprise.java`.

Compile:

`javac QuantumCryptographyEnterprise.java`

Run:

`java QuantumCryptographyEnterprise`

Specify simulation parameters:

`java QuantumCryptographyEnterprise 20000 0.01 1.0`

Run tests:

`java QuantumCryptographyEnterprise --test`

The implementation uses Java 17 standard-library features without third-party dependencies.

## 10. PostgreSQL Implementation

### 10.1 Relational architecture

The database separates protocol participants, configurations, observations, and decisions.

| Table | Purpose |
|---|---|
| `organization` | Stores participating organizations |
| `participant` | Stores Alice, Bob, Eve, and operational roles |
| `security_policy` | Stores QBER and authentication requirements |
| `qkd_session` | Stores individual protocol sessions |
| `transmission` | Stores bit and measurement observations |
| `sifted_bit` | Stores matching-basis transmissions |
| `attack_observation` | Stores observed security events |
| `qber_verification` | Stores verification measurements and decisions |
| `security_audit` | Stores protocol audit events |

### 10.2 Referential integrity

Primary keys identify records.

Foreign keys connect participants, policies, sessions, transmissions, and observations.

Unique constraints prevent duplicate transmission sequence numbers within one session.

Check constraints restrict bits to 0 or 1, enforce valid probabilities, and reject invalid QBER values.

Indexes support session retrieval, basis reconciliation, status reporting, and security-event analysis.

### 10.3 Stored procedures and functions

`perform_basis_sifting()` selects transmissions for which the preparation and measurement bases match.

`calculate_qber()` calculates the verification sample's error rate.

`evaluate_session_security()` evaluates the session against its associated security policy.

`finalize_qkd_session()` performs verification and records the final decision.

These database operations separate data integrity and workflow processing from application-level presentation.

### 10.4 Database triggers

The transmission validation trigger checks:

- Whether the session exists.
- Whether the session permits additional transmissions.
- Whether the sequence number is within the configured limit.
- Whether the session is in a valid transmission state.

The trigger also updates a newly created session to the transmission state when its first transmission is inserted.

### 10.5 Reporting

The dashboard view combines organization, participant, session, transmission, and verification information.

The SQL script also includes:

- QBER reporting.
- Basis reconciliation statistics.
- Attack observation retrieval.
- Session aggregation.
- CTE-based error analysis.
- Security eligibility evaluation.
- Audit event retrieval.

### 10.6 Execution

Execute the complete script using PostgreSQL:

`psql -U postgres -d postgres -f quantum_cryptography.sql`

The script creates a dedicated `quantum_security` schema.

It uses PostgreSQL transactions to group database setup and demonstration operations.

The sample records represent an idealized protocol execution with a controlled verification error and an unauthenticated-channel failure scenario.

## 11. Relationship Between the Five Implementations

The implementations share the same core security concepts but use different engineering approaches.

| Dimension | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Main focus | Protocol simulation | Events and policy evaluation | Security decision engine | Enterprise domain architecture | Relational security monitoring |
| State handling | Enum and workflow | Event-driven state machine | Explicit transitions | State-machine service | Session status and procedures |
| Validation | Dataclass methods | Policy and constructor checks | Configuration validation | Records and domain validation | Constraints and triggers |
| Error handling | Exceptions | Promise rejection | Exceptions | Custom exceptions | Transactional exceptions |
| Audit | JSON reports | EventEmitter | Session report | AuditService | Audit table |
| Persistence | JSON | JSON | In-memory report | In-memory repository | Relational database |

The same protocol concepts can be implemented using different abstractions without requiring identical internal designs.

## 12. Security Architecture and Production Limitations

### 12.1 Authentication

QKD requires authenticated classical communication.

Without authentication, an attacker may impersonate the participants or manipulate the classical discussion.

A complete system needs an appropriate authentication mechanism, such as pre-shared authentication material or a properly designed authenticated key-establishment process.

### 12.2 Information reconciliation

Quantum transmission errors can produce different raw keys at Alice and Bob.

Information reconciliation uses classical communication to correct discrepancies.

The communication itself may reveal information about the key.

The amount of information disclosed must be included in the security analysis.

None of the five programs implements a complete information-reconciliation protocol.

### 12.3 Privacy amplification

Privacy amplification reduces an adversary's potential information about the reconciled key.

It normally uses a carefully selected universal hash construction.

The final key length must account for:

- Observed error rate.
- Finite-key statistical bounds.
- Information revealed during reconciliation.
- Authentication costs.
- Protocol-specific security parameters.

A SHA-256 fingerprint in the supplied simulations is only a demonstration of deterministic data processing. It is not a substitute for privacy amplification.

### 12.4 Device security

Physical QKD systems introduce hardware-specific concerns:

- Detector efficiency.
- Source imperfections.
- Detector blinding.
- Timing side channels.
- Optical leakage.
- Calibration errors.
- Authentication failures.
- Environmental interference.

Security proofs must match the actual protocol and implementation assumptions.

### 12.5 Quantum random-number generation

The programs use conventional pseudorandom generators or operating-system random services to produce simulation inputs.

A physical deployment may require a validated quantum random-number generator or another appropriately secure random-number source.

Random-number generation must be evaluated separately from quantum key distribution.

### 12.6 Key management

A production key-management system must control:

- Key generation.
- Key identifiers.
- Key ownership.
- Key access permissions.
- Key rotation.
- Key expiration.
- Secure key storage.
- Key destruction.
- Audit logging.
- Secure integration with encryption services.

The database in this project intentionally stores session metadata rather than raw production keys.

## 13. Security Evaluation and Interpretation

The accept-or-abort decision in the supplied implementations is a simplified operational policy.

It is not a proof of information-theoretic security.

The following distinctions are essential:

| Concept | Meaning |
|---|---|
| Transmission | A simulated quantum-state transfer |
| Measurement | Observation in a selected basis |
| Sifting | Retention of matching-basis positions |
| Verification | Estimation of errors from disclosed sample bits |
| QBER | Observed error proportion |
| Authentication | Verification of the communicating parties |
| Information reconciliation | Correction of differences between raw keys |
| Privacy amplification | Reduction of adversarial information |
| Secure key | Key material satisfying a defined security analysis |

A successful demonstration session only indicates that the simulated observations satisfied the configured acceptance policy.

It does not establish that the remaining bits are a cryptographically secure key.

## 14. Complexity and Performance

Let:

- \(n\) represent the number of transmitted bits.
- \(s\) represent the verification sample size.
- \(k\) represent the number of sifted bits.

The principal computational operations have the following approximate costs:

| Operation | Time complexity | Space complexity |
|---|---:|---:|
| Random transmission preparation | \(O(n)\) | \(O(n)\) |
| Measurement simulation | \(O(n)\) | \(O(n)\) |
| Basis reconciliation | \(O(n)\) | \(O(k)\) |
| Verification sampling | \(O(k)\) in the supplied shuffle implementations | \(O(k)\) |
| QBER calculation | \(O(s)\) | \(O(1)\) additional |
| Database session aggregation | Depends on indexes and row count | Database-dependent |

For large simulations, transmission records can be processed in batches.

For production QKD systems, physical-device processing, statistical security analysis, error correction, and privacy amplification introduce additional computational and operational requirements.

## 15. Testing and Failure Scenarios

The source implementations include validation and test cases for important conditions.

| Scenario | Expected behavior |
|---|---|
| Clean simulated channel | Low QBER and policy acceptance |
| High channel noise | Increased QBER |
| Full intercept-resend attack | Increased QBER and likely session rejection |
| Invalid probability | Configuration validation failure |
| Insufficient sifted bits | Session execution failure |
| Insufficient verification sample | Security rejection or validation failure |
| Unauthenticated classical channel | Security rejection |
| Excessive QBER | Session abort |
| Duplicate or invalid database records | Database constraint failure |
| Invalid session transition | State-machine exception |

The results of finite simulations are statistical. A clean channel can produce errors when noise is introduced, and a finite verification sample does not guarantee detection of every attack.

## 16. Technical Boundaries

The following capabilities are outside the scope of these implementations:

- Physical photon preparation.
- Optical polarization hardware.
- Real quantum-channel communication.
- Quantum-device calibration.
- Device-independent QKD.
- Decoy-state BB84.
- Complete finite-key security proofs.
- Full information reconciliation.
- Production privacy amplification.
- Certified cryptographic key generation.
- Production key custody and distribution.
- Post-quantum encryption and digital-signature implementation.

These limitations are important when interpreting simulation outputs or evaluating real-world quantum security architectures.
