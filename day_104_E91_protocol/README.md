# E91 Protocol: Entanglement-Based Quantum Key Distribution

## 1. Project Overview

This project implements the E91 quantum key distribution protocol using five independent programming languages:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

E91 is an entanglement-based quantum key distribution protocol introduced by Artur Ekert in 1991.

It uses quantum entanglement and Bell inequality testing to establish whether two communicating parties share correlations that cannot be explained by a local hidden-variable model under the relevant experimental assumptions.

The implementation simulates the fundamental E91 workflow:

- Entangled-pair generation.
- Random measurement basis selection.
- Alice and Bob measurements.
- Key sifting.
- Bell inequality testing.
- Quantum bit error rate estimation.
- Raw key comparison.

**Important:** This project is an educational protocol simulator. It does not implement a complete cryptographically secure QKD system.

---

## 2. Problem Statement

Alice and Bob want to establish a shared binary secret key using entangled quantum particles.

An entangled pair is distributed between Alice and Bob.

Each party independently selects a measurement basis and measures their particle.

The measurement results are correlated according to quantum mechanics.

Alice and Bob subsequently:

1. Compare their measurement basis selections over an authenticated public channel.
2. Identify key-generation rounds.
3. Retain compatible measurement results.
4. Reveal a randomly selected sample of key-generation results.
5. Estimate the quantum bit error rate.
6. Perform Bell inequality testing using separate measurement settings.

The objective is to simulate these operations and evaluate the resulting measurement statistics.

---

## 3. Mathematical Foundation

### 3.1 Singlet State

The simulator models the maximally entangled singlet state:

\[
|\psi^-\rangle =
\frac{1}{\sqrt{2}}
\left(
|01\rangle-|10\rangle
\right)
\]

The state represents an entangled two-particle system.

Measurements on the two particles produce correlated outcomes.

### 3.2 Measurement Correlation

For polarization-style measurement angles, the simulator uses:

\[
E(a,b)=-V\cos(2(a-b))
\]

Where:

- \(E(a,b)\) = expected measurement correlation.
- \(a\) = Alice's measurement angle.
- \(b\) = Bob's measurement angle.
- \(V\) = visibility of the quantum channel.

Visibility is constrained to:

\[
0\leq V\leq 1
\]

An ideal channel has:

\[
V=1
\]

A completely uncorrelated channel has:

\[
V=0
\]

### 3.3 Measurement Probability

The probability that Alice and Bob obtain identical binary outcomes is:

\[
P(A=B)=\frac{1+E(a,b)}{2}
\]

The probability of different outcomes is:

\[
P(A\neq B)=\frac{1-E(a,b)}{2}
\]

The simulator generates Alice's outcome uniformly and determines Bob's outcome using the expected correlation.

### 3.4 Measurement Bases

Alice uses:

\[
A=\{0^\circ,45^\circ\}
\]

Bob uses:

\[
B=\{22.5^\circ,67.5^\circ,90^\circ\}
\]

The key-generation setting is:

\[
a=0^\circ,\quad b=90^\circ
\]

For an ideal channel:

\[
E(0^\circ,90^\circ)=1
\]

Consequently, Alice and Bob obtain identical binary outcomes in ideal key-generation rounds.

The other four basis combinations are used for Bell inequality testing.

---

## 4. CHSH Bell Inequality

The simulator evaluates the CHSH expression:

\[
S=|E_{00}-E_{01}+E_{10}+E_{11}|
\]

Where:

\[
E_{00}=E(0^\circ,22.5^\circ)
\]

\[
E_{01}=E(0^\circ,67.5^\circ)
\]

\[
E_{10}=E(45^\circ,22.5^\circ)
\]

\[
E_{11}=E(45^\circ,67.5^\circ)
\]

The classical local-hidden-variable bound is:

\[
|S|\leq 2
\]

Quantum mechanics permits:

\[
|S|\leq 2\sqrt{2}
\]

For an ideal maximally entangled state:

\[
S=2\sqrt{2}\approx 2.828427
\]

A statistically significant Bell inequality violation provides evidence of nonclassical correlations.

A finite experimental result above 2 is not, by itself, a complete security proof.

---

## 5. Quantum Bit Error Rate

The quantum bit error rate measures disagreement between Alice's and Bob's corresponding key-generation measurements.

It is calculated as:

\[
QBER=\frac{N_{\text{errors}}}{N_{\text{sample}}}
\]

Where:

- \(N_{\text{errors}}\) = number of mismatched disclosed sample bits.
- \(N_{\text{sample}}\) = number of publicly disclosed sample bits.

For an ideal channel:

\[
QBER=0
\]

For the simplified visibility model used here:

\[
QBER=\frac{1-V}{2}
\]

This relationship applies to the selected key-generation measurement setting in the simulator.

The simulator randomly selects a configurable proportion of key-generation rounds for public error estimation.

The disclosed sample is excluded from the remaining raw key.

---

## 6. Algorithm

### Step 1: Initialize

Configure:

- Number of entangled-pair rounds.
- Channel visibility.
- Key sample fraction.
- Random seed.

### Step 2: Generate Measurement Settings

For each round:

- Select Alice's basis randomly.
- Select Bob's basis randomly.

### Step 3: Simulate Quantum Measurements

Calculate:

\[
E(a,b)=-V\cos(2(a-b))
\]

Generate Alice's binary measurement outcome.

Generate Bob's outcome according to the probability of correlated measurement results.

### Step 4: Separate Key and Bell-Test Rounds

If:

\[
a=0^\circ,\quad b=90^\circ
\]

Store the measurement outcomes for key generation.

Otherwise, accumulate the appropriate Bell-test correlation statistics.

### Step 5: Calculate CHSH

Calculate all four empirical correlations.

Evaluate:

\[
S=|E_{00}-E_{01}+E_{10}+E_{11}|
\]

Check whether:

\[
S>2
\]

### Step 6: Estimate QBER

Randomly select the specified fraction of key-generation rounds.

Compare Alice's and Bob's disclosed sample bits.

Calculate the estimated QBER.

### Step 7: Construct Remaining Raw Keys

Exclude publicly disclosed sample positions.

Construct Alice's and Bob's remaining raw keys.

Compare the keys and calculate their remaining disagreement rate.

### Step 8: Generate Results

Return:

- Measurement statistics.
- Bell-test correlations.
- CHSH value.
- Bell inequality result.
- Estimated QBER.
- Remaining raw keys.
- Raw key agreement status.

---

## 7. Project Structure

Recommended repository structure:

    E91-QUANTUM-KEY-DISTRIBUTION/
    |
    |-- python/
    |   |-- e91.py
    |
    |-- javascript/
    |   |-- e91.js
    |
    |-- cpp/
    |   |-- e91.cpp
    |
    |-- java/
    |   |-- E91Simulator.java
    |
    |-- sql/
    |   |-- e91.sql
    |
    |-- README.md

Each implementation is independent.

No cross-language runtime dependency is required.

---

## 8. Execution Instructions

### 8.1 Python

Requirements:

- Python 3.9 or newer.
- Standard library only.

Execute:

    python e91.py

Custom configuration:

    python e91.py --rounds 100000 --visibility 1.0 --sample 0.20 --seed 42

### 8.2 JavaScript

Requirements:

- Node.js 16 or newer.
- No external npm packages.

Execute:

    node e91.js

Custom configuration:

    node e91.js --rounds 100000 --visibility 1 --sample 0.20 --seed 42

### 8.3 C++17

Requirements:

- C++17-compatible compiler.
- GCC, Clang, or MSVC.

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic e91.cpp -o e91

Execute:

    ./e91

Custom configuration:

    ./e91 --rounds 100000 --visibility 1 --sample 0.20 --seed 42

Windows:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic e91.cpp -o e91.exe

    .\e91.exe --rounds 100000 --visibility 1 --sample 0.20 --seed 42

### 8.4 Java 17

Requirements:

- JDK 17.
- Java 17 compiler.

Compile:

    javac E91Simulator.java

Execute:

    java E91Simulator

Custom configuration:

    java E91Simulator --rounds 100000 --visibility 1 --sample 0.20 --seed 42

### 8.5 PostgreSQL

Requirements:

- PostgreSQL 14 or newer.
- Permission to create functions in the selected database.

Execute the SQL script:

    psql -U postgres -d quantum_db -f e91.sql

The script creates the function:

    e91_simulate(
        p_rounds,
        p_visibility,
        p_sample_fraction,
        p_seed
    )

Execute a simulation:

    SELECT e91_simulate(
        100000,
        1.0,
        0.20,
        0.42
    );

Format the output:

    SELECT jsonb_pretty(
        e91_simulate(100000, 1.0, 0.20, 0.42)
    );

---

## 9. Input Validation

All implementations validate the principal simulation parameters.

| Parameter | Minimum | Maximum | Default |
|---|---:|---:|---:|
| Rounds | 100 | 10,000,000 | 100,000 |
| Visibility | 0.0 | 1.0 | 1.0 |
| Sample fraction | 0.05 | 0.50 | 0.20 |
| Seed | 0 | 4,294,967,295 | 42 |

Invalid inputs are rejected.

Additional safeguards include:

- Finite floating-point checks.
- Valid random seed checks.
- Empty-sample handling.
- Missing Bell-test setting detection.
- Division-by-zero protection.
- Safe handling of unavailable QBER estimates.

The PostgreSQL implementation uses parameter validation and raises exceptions for invalid arguments.

---

## 10. Complexity Analysis

Let:

- \(N\) = total measurement rounds.
- \(K\) = number of key-generation rounds.
- \(M\) = number of publicly disclosed sample bits.

### Time Complexity

| Operation | Complexity |
|---|---|
| Measurement simulation | \(O(N)\) |
| Basis classification | \(O(N)\) |
| Bell correlation accumulation | \(O(N)\) |
| Random sample selection | \(O(K)\) expected |
| Raw key construction | \(O(K)\) |
| QBER calculation | \(O(K)\) |
| Overall | \(O(N)\) expected |

The implementations use constant-time correlation calculations per measurement round.

### Space Complexity

| Data structure | Complexity |
|---|---|
| Key measurement storage | \(O(K)\) |
| Sample index storage | \(O(K)\) |
| Bell statistics | \(O(1)\) |
| Remaining raw keys | \(O(K)\) |
| Overall | \(O(K)\) |

The simulator stores key-generation measurements because sample selection occurs after the measurement phase.

A streaming implementation could reduce storage by using reservoir sampling and carefully maintaining sample-selection state.

---

## 11. Performance and Engineering Considerations

### Python

- Uses the standard `random` module.
- Uses lists for key measurements.
- Uses dictionaries for Bell-test statistics.
- Uses `argparse` for command-line configuration.
- Uses JSON serialization for structured output.

### JavaScript

- Uses Node.js built-in functionality.
- Uses typed numeric operations.
- Uses a seeded pseudorandom generator.
- Uses `Map` and `Set` for statistical aggregation and sample selection.
- Exposes a reusable simulation function.

### C++17

- Uses `std::mt19937`.
- Uses standard containers.
- Uses `std::shuffle` for sample selection.
- Uses fixed-size basis arrays.
- Uses structured types for measurement and Bell statistics.
- Compiles without third-party dependencies.

### Java 17

- Uses `Random`.
- Uses records for immutable data structures.
- Uses `ArrayList` and `LinkedHashMap`.
- Uses explicit parameter validation.
- Uses Java 17 switch expressions.

### PostgreSQL

- Uses PL/pgSQL.
- Uses arrays for measurement outcomes.
- Uses JSONB for structured results.
- Uses aggregate-compatible numeric operations.
- Uses exceptions for validation failures.
- Creates no permanent measurement-result tables.

---

## 12. Experimental Validation

The following tests are useful for evaluating the implementation.

| Test | Visibility | Expected behavior |
|---|---:|---|
| Ideal channel | 1.0 | QBER approximately 0 |
| Noisy channel | 0.8 | QBER approximately 0.1 |
| Highly noisy channel | 0.2 | QBER approximately 0.4 |
| Uncorrelated channel | 0.0 | QBER approximately 0.5 |

For a sufficiently large number of rounds, the ideal quantum correlations should approach:

\[
S=2\sqrt{2}
\]

The expected CHSH magnitude for the simplified visibility model is:

\[
S=2\sqrt{2}V
\]

Therefore, the expected CHSH violation occurs when:

\[
V>\frac{1}{\sqrt{2}}
\]

This is a theoretical expectation for the simulated measurement model, not a finite-sample guarantee.

Statistical fluctuations can cause individual simulation runs to differ.

The four Bell-test settings must each have observations before a CHSH estimate is available.

---

## 13. Security Limitations

This implementation demonstrates fundamental E91 concepts but is not suitable for deploying a real cryptographic communication system.

The following security components are not implemented:

1. Physical quantum entanglement generation.
2. Quantum optical transmission.
3. Detector efficiency and detector-side-channel models.
4. A realistic intercept-resend adversary.
5. Authentication of the classical communication channel.
6. Error correction.
7. Information reconciliation.
8. Privacy amplification.
9. Finite-key security analysis.
10. Composable security proofs.
11. Device-independent security certification.
12. Secure cryptographic random number generation.

The visibility parameter is a simplified phenomenological noise model.

It must not be interpreted as a complete model of an actual quantum communication channel.

The random number generators in these implementations are intended for reproducible simulation, not cryptographic key generation.

**Never use the generated raw keys directly as production encryption keys.**

A real E91 implementation requires a suitable security proof, authenticated classical communication, appropriate hardware assumptions, finite-key treatment, and a verified privacy amplification procedure.

---

## 14. Further Development

Potential extensions include:

- Intercept-resend attack simulation.
- Entanglement swapping.
- Depolarizing and detector-noise models.
- Detector efficiency analysis.
- Statistical confidence intervals.
- Finite-key security bounds.
- Error reconciliation.
- Privacy amplification using universal hash functions.
- Comparison of E91 and BBM92.
- Quantum circuit simulation.
- Integration with quantum computing frameworks.
- Experimental quantum optics data analysis.

---

## 15. References

1. Ekert, A. K. (1991). Quantum cryptography based on Bell's theorem. Physical Review Letters, 67, 661–663.

2. Bennett, C. H., Brassard, G., and Mermin, N. D. (1992). Quantum cryptography without Bell's theorem. Physical Review Letters, 68, 557–559.

3. Clauser, J. F., Horne, M. A., Shimony, A., and Holt, R. A. (1969). Proposed experiment to test local hidden-variable theories. Physical Review Letters, 23, 880–884.

4. Scarani, V., et al. (2009). The security of practical quantum key distribution. Reviews of Modern Physics, 81, 1301–1350.

5. Pironio, S., et al. (2009). Device-independent quantum key distribution secure against collective attacks. New Journal of Physics, 11, 045021.

---

## 16. Project Outcome

The project provides five independent implementations of an educational E91 protocol simulator.

It demonstrates:

- Entanglement-based measurement correlations.
- Quantum measurement basis selection.
- Key sifting.
- CHSH Bell inequality evaluation.
- Quantum bit error rate estimation.
- Raw key agreement analysis.
- Cross-language implementation of the same mathematical model.

The project provides a foundation for further experimentation in quantum cryptography, quantum information theory, and quantum communication security.
