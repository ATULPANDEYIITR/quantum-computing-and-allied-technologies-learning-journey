# BB84 Quantum Key Distribution Protocol

## 1. Overview

BB84 is a quantum key distribution (QKD) protocol introduced by Charles
Bennett and Gilles Brassard in 1984.

It enables two parties, Alice and Bob, to establish a shared secret key
using quantum states transmitted over a quantum communication channel.

The protocol uses the principles of quantum mechanics to detect
potential eavesdropping.

This project implements an educational BB84 simulator in six
independent implementations:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL
6. Documentation

Each implementation performs the same underlying simulation.

## 2. Problem Statement

Implement a BB84 quantum key distribution simulation that:

- Generates random binary information for Alice.
- Assigns random quantum preparation bases.
- Simulates transmission of quantum states.
- Allows Bob to measure received states using random bases.
- Supports an optional intercept-resend eavesdropping attack.
- Performs basis reconciliation.
- Estimates the Quantum Bit Error Rate (QBER).
- Excludes publicly compared bits.
- Produces the remaining candidate key.
- Reports whether the observed error rate crosses a configured
  demonstration threshold.

## 3. BB84 Protocol Fundamentals

BB84 uses two measurement bases.

### 3.1 Computational basis (Z)

The computational basis consists of:

| Bit | Quantum state |
|-----|---------------|
| 0 | |0> |
| 1 | |1> |

### 3.2 Diagonal basis (X)

The diagonal basis consists of:

| Bit | Quantum state |
|-----|---------------|
| 0 | |+> |
| 1 | |-> |

The diagonal states are:

|+> = (|0> + |1>) / sqrt(2)

|-> = (|0> - |1>) / sqrt(2)

When a quantum state is measured using its preparation basis,
the original bit is recovered.

When measured using the other basis, the outcome is random.

## 4. Protocol Workflow

### Step 1: Alice generates random bits

Alice generates a binary sequence.

Example:

1011010010

### Step 2: Alice selects random bases

Alice independently selects either the Z or X basis for each bit.

Example:

Bits:   1 0 1 1 0 1 0 0 1 0

Bases:  Z X X Z Z X Z X Z X

### Step 3: Quantum transmission

Alice prepares quantum states using the selected bits and bases.

The prepared states are transmitted to Bob.

### Step 4: Optional eavesdropping

Eve can intercept transmitted quantum states.

The simulator implements an intercept-resend attack:

1. Eve intercepts a state.
2. Eve selects a random measurement basis.
3. Eve measures the intercepted state.
4. Eve prepares a replacement state using her measurement result.
5. Eve sends the replacement state to Bob.

When Eve selects the wrong basis, her measurement can disturb
the transmitted quantum information.

### Step 5: Bob measures received states

Bob independently chooses a random measurement basis.

He measures every received state using his selected basis.

### Step 6: Basis reconciliation

Alice and Bob publicly compare their basis selections.

They retain only positions where their bases match.

They do not need to disclose their actual bit values during
basis reconciliation.

This produces the sifted key.

The expected sifted-key length is approximately 50% of the
original transmission length.

### Step 7: Error estimation

Alice and Bob publicly compare a randomly selected subset
of the sifted bits.

They calculate the Quantum Bit Error Rate.

QBER = Number of detected errors / Number of tested bits

A high QBER can indicate interception, channel noise,
or other transmission problems.

### Step 8: Candidate key generation

The publicly compared bits are excluded.

The remaining bits form the candidate key.

The Alice and Bob candidate keys should match when the
transmission is error-free.

## 5. Mathematical Foundation

### 5.1 Basis matching probability

Alice and Bob independently select one of two bases.

Therefore:

P(Matching basis) = 1/2

For N transmitted bits:

Expected sifted bits = N / 2

### 5.2 Intercept-resend attack

When Eve intercepts every transmitted state:

- Eve selects the correct basis with probability 1/2.
- Eve selects the incorrect basis with probability 1/2.
- Incorrect-basis measurement produces a random result.
- Bob detects an error with probability 1/2 when Eve used
  the incorrect basis and Bob's basis matches Alice's.

Therefore:

Expected QBER = 1/2 × 1/2

Expected QBER = 25%

For a partial interception probability p:

Expected QBER = p / 4

This relationship assumes an ideal channel and the
intercept-resend attack model implemented in this project.

## 6. Project Structure

Recommended project structure:

    BB84-Quantum-Key-Distribution/
    |
    |-- bb84.py
    |-- bb84.js
    |-- bb84.cpp
    |-- BB84Protocol.java
    |-- bb84.sql
    |
    |-- README.md

## 7. Execution Instructions

### 7.1 Python

Requirements:

- Python 3.9 or later
- Standard library only

Execute:

    python bb84.py

Run with custom parameters:

    python bb84.py --rounds 10000 --eve 0.5 --sample-rate 0.2

Parameters:

- rounds: Number of transmitted bits.
- eve: Probability of Eve intercepting a transmission.
- sample-rate: Fraction of sifted bits used for error estimation.

### 7.2 JavaScript

Requirements:

- Node.js 18 or later
- Standard library only

Execute:

    node bb84.js

Custom execution:

    node bb84.js --rounds 10000 --eve 0.5 --sample-rate 0.2

### 7.3 C++17

Requirements:

- C++17-compatible compiler
- GCC, Clang, or equivalent

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic bb84.cpp -o bb84

Execute:

    ./bb84

Custom execution:

    ./bb84 --rounds 10000 --eve 0.5 --sample-rate 0.2

On Windows:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic bb84.cpp -o bb84.exe

    .\bb84.exe --rounds 10000 --eve 0.5 --sample-rate 0.2

### 7.4 Java 17

Requirements:

- JDK 17 or later

Compile:

    javac BB84Protocol.java

Execute:

    java BB84Protocol

Custom execution:

    java BB84Protocol --rounds 10000 --eve 0.5 --sample-rate 0.2

### 7.5 PostgreSQL

Requirements:

- PostgreSQL 14 or later
- SQL execution privileges

Execute the SQL script using:

    psql -U postgres -d your_database -f bb84.sql

Alternatively, execute the script through pgAdmin.

Run a simulation without Eve:

    SELECT *
    FROM bb84_demo.simulate_bb84(10000, 0.0, 0.20);

Run a simulation with partial interception:

    SELECT *
    FROM bb84_demo.simulate_bb84(10000, 0.5, 0.20);

Run a simulation with full interception:

    SELECT *
    FROM bb84_demo.simulate_bb84(10000, 1.0, 0.20);

## 8. Input Validation

All implementations validate:

| Input | Validation |
|-------|------------|
| Number of rounds | Integer between 1 and 1,000,000 |
| Eve probability | Between 0 and 1 |
| Sample rate | Greater than 0 and less than 1 |
| Sifted key | At least two matching positions |
| Error estimation | At least one sampled bit |
| Final candidate key | At least one unsampled bit |

Invalid inputs result in an error rather than an
uncontrolled execution.

## 9. Expected Results

The following are theoretical expectations, not guaranteed
results from individual random simulations.

| Scenario | Expected QBER |
|----------|---------------|
| No interception | 0% |
| 25% interception | 6.25% |
| 50% interception | 12.5% |
| 75% interception | 18.75% |
| 100% interception | 25% |

The measured QBER varies because the simulation uses
random bits, random bases, and random measurement outcomes.

### Security threshold

The demonstration uses:

QBER threshold = 11%

Interpretation:

- Below 11%: Passes the configured threshold check.
- At or above 11%: Recommends aborting the demonstration session.

This threshold is an educational configuration, not a
universal BB84 security guarantee.

A real protocol requires security analysis, statistical
confidence bounds, authenticated communication, and
appropriate finite-key corrections.

## 10. Output Interpretation

The implementations report:

| Field | Meaning |
|-------|---------|
| Transmitted bits | Total quantum transmission rounds |
| Eve interceptions | Number of intercepted transmissions |
| Sifted bits | Positions where Alice and Bob selected matching bases |
| Tested bits | Positions publicly compared for error estimation |
| Detected errors | Number of disagreements in the tested subset |
| QBER | Observed quantum bit error rate |
| Security status | Result of the configured threshold check |
| Alice's remaining key | Alice's candidate key |
| Bob's remaining key | Bob's candidate key |

The remaining candidate keys should match in an ideal,
error-free transmission.

## 11. Complexity Analysis

Let:

- N = Number of transmitted bits.
- S = Number of sifted bits.
- T = Number of sampled bits.

### Time complexity

| Operation | Complexity |
|-----------|------------|
| Random bit generation | O(N) |
| Basis generation | O(N) |
| Quantum measurement simulation | O(N) |
| Basis reconciliation | O(N) |
| Sample selection | O(S) expected for hash-based selection |
| Sample error estimation | O(T) |
| Final key generation | O(S) |
| Sample-position shuffle | O(S) |

Overall time complexity:

O(N + S log S)

The sorting term is relevant to the set-based implementations
when ordered or tree-based operations are used. The
implementations using hash sets and array-based filtering
have expected O(N) overall processing time, apart from
the shuffle.

### Space complexity

The implementations retain:

- Alice's bits.
- Alice's bases.
- Bob's bases.
- Bob's measurement outcomes.
- Sifted positions.
- Sample positions.
- Candidate keys.

Overall space complexity:

O(N)

## 12. Language-Specific Technical Considerations

### Python

- Uses the secrets module.
- Uses lists for transmission data.
- Uses a set for sample-position lookup.
- Uses argparse for command-line configuration.
- Uses type annotations.

### JavaScript

- Uses Node.js crypto.
- Uses arrays for transmission data.
- Uses Set for sampled positions.
- Uses strict mode.
- Uses command-line arguments.

### C++17

- Uses STL vectors and sets.
- Uses random_device and mt19937_64.
- Uses Fisher-Yates shuffling through std::shuffle.
- Uses exception-based input validation.
- Uses modern C++17 syntax.

Important: mt19937_64 is not a cryptographically secure
random number generator. The C++ implementation is
intended for educational simulation.

### Java 17

- Uses SecureRandom.
- Uses primitive arrays for bit and basis storage.
- Uses ArrayList for sifted positions.
- Uses HashSet for sampled positions.
- Uses StringBuilder for key construction.

### PostgreSQL

- Uses PL/pgSQL.
- Uses arrays to store transmission rounds.
- Uses procedural loops for measurement simulation.
- Uses a Fisher-Yates shuffle.
- Returns structured simulation results.

Important: PostgreSQL random() is not cryptographically
secure and must not be used to generate production
cryptographic keys.

## 13. Security and Limitations

This project simulates the classical logic of BB84.
It does not implement actual quantum communication.

Important limitations:

1. Quantum states are represented using classical bits
   and basis labels.
2. No physical quantum hardware is required.
3. No quantum channel is implemented.
4. No detector imperfections are modeled.
5. No photon-number-splitting attack is modeled.
6. No channel loss is modeled.
7. No finite-key security proof is implemented.
8. No information reconciliation is implemented.
9. No privacy amplification is implemented.
10. No authenticated classical communication is implemented.

The candidate key must not be treated as a production
cryptographic key.

A production QKD implementation requires:

- A physically implemented quantum channel.
- Secure quantum-state preparation and measurement.
- Authenticated classical communication.
- Parameter estimation with statistical confidence.
- Error correction or information reconciliation.
- Privacy amplification.
- Finite-key security analysis.
- Secure key storage and lifecycle management.

## 14. Important Security Distinction

A QBER threshold check alone cannot establish that a
key is cryptographically secure.

The current implementations report candidate keys before
performing error correction and privacy amplification.

A production implementation must abort when its
security analysis fails and must never release an
unverified candidate key as a secure key.

The simulation's PASS status means only that the
observed sample QBER is below the configured threshold.

## 15. Learning Outcomes

This project demonstrates:

- Quantum key distribution fundamentals.
- BB84 protocol workflow.
- Computational and diagonal measurement bases.
- Quantum measurement disturbance.
- Intercept-resend eavesdropping.
- Basis reconciliation.
- Sifted-key generation.
- Quantum Bit Error Rate estimation.
- Random number generation.
- Statistical sampling.
- Cross-language algorithm implementation.
- PostgreSQL procedural programming.
- Security engineering considerations.

## 16. References

1. Bennett, C. H., and Brassard, G. (1984).
   Quantum cryptography: Public key distribution and
   coin tossing.
   Proceedings of the IEEE International Conference on
   Computers, Systems and Signal Processing.

2. Shor, P. W., and Preskill, J. (2000).
   Simple Proof of Security of the BB84 Quantum Key
   Distribution Protocol.
   Physical Review Letters, 85, 441-444.

3. NIST.
   Post-Quantum Cryptography and Quantum Information
   resources.
   https://www.nist.gov/

4. IBM Quantum Learning.
   Quantum information and quantum circuits.
   https://quantum.cloud.ibm.com/learning

5. ETSI.
   Quantum Key Distribution standards and specifications.
   https://www.etsi.org/

## 17. Conclusion

This project provides five independent implementations
of the BB84 quantum key distribution simulation.

It demonstrates how Alice and Bob can establish matching
candidate keys, how basis reconciliation reduces the
transmitted data, and how intercept-resend attacks can
introduce detectable errors.

The implementations provide a foundation for further
experimentation with quantum cryptography, statistical
security analysis, quantum computing, and secure
communication systems.
