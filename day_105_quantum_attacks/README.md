# Quantum Attacks: Shor's Algorithm and Cryptographic Threat Assessment

## 1. Project Overview

This project demonstrates the mathematical foundations of Shor's algorithm and its implications for modern public-key cryptography.

It implements an educational RSA vulnerability assessment using the classical stages of Shor's factoring workflow.

The project is independently implemented in:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

All five implementations perform the same underlying computation.

**Important:** These implementations simulate order finding using classical computation. They do not implement a quantum circuit or demonstrate quantum computational advantage.

## 2. Problem Statement

Modern cryptographic systems rely on mathematical problems that are computationally difficult for classical computers.

Two important examples are:

- Integer factorization, which underpins RSA.
- The discrete logarithm problem, which underpins conventional Diffie-Hellman, elliptic-curve Diffie-Hellman, and elliptic-curve digital signatures.

Shor's algorithm demonstrates that sufficiently powerful, fault-tolerant quantum computers could solve integer factorization and discrete logarithms in polynomial time.

For RSA, factoring the public modulus:

N = p × q

allows an attacker to calculate:

φ(N) = (p - 1) × (q - 1)

The private exponent can then be recovered:

d = e⁻¹ mod φ(N)

where:

- N is the public RSA modulus.
- p and q are the prime factors.
- φ(N) is Euler's totient function.
- e is the public exponent.
- d is the private exponent.

This project demonstrates that mathematical relationship.

## 3. Objectives

- Understand the mathematical structure of Shor's algorithm.
- Demonstrate multiplicative order finding.
- Extract non-trivial integer factors.
- Calculate the RSA Euler totient.
- Recover an RSA private exponent when valid.
- Evaluate the implications of successful factorization.
- Understand the need for post-quantum cryptography.
- Compare implementations across five programming environments.

## 4. Shor's Algorithm: Technical Foundation

Shor's algorithm reduces integer factorization to an order-finding problem.

For a composite integer N, select an integer a such that:

1 < a < N

and:

gcd(a, N) = 1

Find the smallest positive integer r satisfying:

aʳ ≡ 1 (mod N)

The integer r is called the multiplicative order of a modulo N.

If r is even, calculate:

x = a^(r/2) mod N

If x is not congruent to -1 modulo N, calculate:

p = gcd(x - 1, N)

q = gcd(x + 1, N)

A non-trivial factor may be obtained from either expression.

Not every choice of a produces a successful factorization. Different bases may need to be tested.

### Actual quantum implementation

A real Shor implementation uses:

1. Quantum state preparation.
2. Quantum modular exponentiation.
3. Quantum phase estimation or quantum Fourier transform.
4. Measurement.
5. Classical continued-fraction post-processing.
6. Greatest common divisor calculations.

The implementations in this repository replace quantum period estimation with bounded classical iteration.

This makes them useful for studying the mathematics, but not for measuring quantum performance.

## 5. System Architecture

The common processing workflow is:

Input RSA parameters
→ Validate modulus and exponent
→ Select candidate base
→ Calculate GCD
→ Determine multiplicative order
→ Check whether the order is even
→ Calculate modular exponentiation
→ Extract non-trivial factors
→ Validate factorization
→ Calculate Euler totient
→ Calculate private exponent
→ Generate security assessment

### Implementation responsibilities

| Component | Responsibility |
|---|---|
| Input validation | Validate N and e |
| GCD | Find common divisors |
| Modular exponentiation | Calculate powers efficiently |
| Order finding | Determine multiplicative order |
| Factor extraction | Recover p and q |
| Totient calculation | Calculate φ(N) |
| Modular inverse | Recover d |
| Threat assessment | Report cryptographic exposure |

## 6. Implementation Details

### Python

File: quantum_threat_assessment.py

Features:

- Python arbitrary-precision integers.
- Dataclasses for structured reports.
- Type annotations.
- Modular exponentiation using repeated squaring.
- Extended Euclidean algorithm.
- Command-line arguments.
- Exception handling.

### JavaScript

File: quantum_threat_assessment.js

Features:

- Native BigInt arithmetic.
- Modular exponentiation.
- Extended Euclidean algorithm.
- Modular inverse.
- Structured threat reports.
- Node.js command-line execution.
- Exported functions for reuse.

BigInt is used instead of JavaScript Number to prevent floating-point precision errors.

### C++17

File: quantum_threat_assessment.cpp

Features:

- Strongly typed structures.
- Optional values for unsuccessful factorization.
- unsigned __int128 intermediate multiplication.
- Standard library algorithms.
- Exception-based error handling.
- Command-line input validation.

The implementation uses a wider intermediate integer type to prevent multiplication overflow within the configured modulus limit.

### Java 17

File: QuantumThreatAssessment.java

Features:

- BigInteger arithmetic.
- Records for structured data.
- BigInteger.modPow().
- BigInteger.modInverse().
- Null-safe factorization results.
- Exception handling.
- Command-line argument processing.

BigInteger ensures exact arithmetic without fixed-width integer overflow.

### PostgreSQL

File: quantum_threat_assessment.sql

Features:

- PL/pgSQL functions.
- Modular exponentiation.
- Extended Euclidean algorithm.
- Classical order finding.
- Factor extraction.
- RSA private exponent calculation.
- Structured SQL result sets.
- Input validation.

NUMERIC intermediate calculations prevent overflow in modular multiplication.

## 7. Execution Instructions

### 7.1 Python

Requirements:

- Python 3.10 or later.
- No external dependencies.

Run:

    python quantum_threat_assessment.py

Custom input:

    python quantum_threat_assessment.py --modulus 15 --exponent 3

Another example:

    python quantum_threat_assessment.py --modulus 35 --exponent 5

### 7.2 JavaScript

Requirements:

- Node.js 18 or later.
- No external dependencies.

Run:

    node quantum_threat_assessment.js

Custom input:

    node quantum_threat_assessment.js --modulus 15 --exponent 3

Another example:

    node quantum_threat_assessment.js --modulus 35 --exponent 5

### 7.3 C++17

Requirements:

- GCC or Clang with C++17 support.

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic quantum_threat_assessment.cpp -o quantum_threat_assessment

Run:

    ./quantum_threat_assessment

Custom input:

    ./quantum_threat_assessment --modulus 15 --exponent 3

Windows PowerShell:

    g++ -std=c++17 -O2 -Wall -Wextra quantum_threat_assessment.cpp -o quantum_threat_assessment.exe

    .\quantum_threat_assessment.exe --modulus 15 --exponent 3

### 7.4 Java 17

Requirements:

- JDK 17 or later.

Compile:

    javac QuantumThreatAssessment.java

Run:

    java QuantumThreatAssessment

Custom input:

    java QuantumThreatAssessment --modulus 15 --exponent 3

### 7.5 PostgreSQL

Requirements:

- PostgreSQL 14 or later.
- Permission to create functions.

Execute using psql:

    psql -U postgres -d postgres -f quantum_threat_assessment.sql

Or open the SQL file in pgAdmin and execute it.

Individual assessment:

    SELECT * FROM quantum_threat_assessment(15, 3);

Additional tests:

    SELECT * FROM quantum_threat_assessment(21, 5);

    SELECT * FROM quantum_threat_assessment(35, 5);

    SELECT * FROM quantum_threat_assessment(77, 7);

## 8. Expected Example

Input:

    N = 15
    e = 3

A possible successful calculation:

    N = 15
    a = 2

    2^1 mod 15 = 2
    2^2 mod 15 = 4
    2^3 mod 15 = 8
    2^4 mod 15 = 1

Therefore:

    r = 4

Since r is even:

    x = 2^(4/2) mod 15
    x = 4

Calculate:

    gcd(4 - 1, 15) = 3
    gcd(4 + 1, 15) = 5

Therefore:

    p = 3
    q = 5

Calculate Euler's totient:

    φ(15) = (3 - 1)(5 - 1)
    φ(15) = 8

Calculate the private exponent:

    d = 3⁻¹ mod 8
    d = 3

Final result:

    N = 15
    p = 3
    q = 5
    φ(N) = 8
    e = 3
    d = 3

Assessment:

    RSA_KEY_COMPROMISED

This is a deliberately small educational example, not a demonstration of breaking practical RSA keys.

## 9. Input Validation and Security

All implementations enforce the following restrictions:

| Validation | Rule |
|---|---|
| Minimum modulus | N ≥ 4 |
| Maximum modulus | N ≤ 1,000,000,000 |
| Public exponent | 1 < e < N |
| Public exponent parity | e must be odd |
| Period search | Maximum 1,000,000 iterations |
| Base search | Maximum 64 candidate bases |
| Factor validation | p × q must equal N |
| RSA parameter validation | gcd(e, φ(N)) must equal 1 |

Additional considerations:

- Invalid parameters are rejected.
- Arithmetic overflow is controlled using suitable integer types.
- Factorization results are independently validated.
- Unsuccessful factorization does not imply security.
- Private exponents are displayed only for educational examples.

The modulus limit is intentionally restrictive because the order-finding stage uses classical iteration.

## 10. Complexity Analysis

Let:

- N represent the RSA modulus.
- r represent the multiplicative order.
- B represent the number of candidate bases.
- M(N) represent the cost of multiplication for integers of the relevant size.

### Greatest common divisor

Euclidean algorithm:

    O(log N)

### Modular exponentiation

Repeated squaring:

    O(log exponent) modular multiplications.

### Classical order finding

The implementation uses repeated modular multiplication:

    O(r × M(N))

### Factor extraction

Two GCD operations:

    O(log N)

### Overall bounded search

For B candidate bases:

    O(B × (r × M(N) + log N))

The configured search limits bound the number of iterations.

### Space complexity

The algorithms use a constant number of working variables.

Excluding arbitrary-precision integer storage:

    O(1)

For the actual integer representation, memory depends on the bit length of the modulus.

### Important comparison

Shor's algorithm has polynomial-time complexity in the input bit length under its quantum computational model.

The classical simulation here does not achieve that complexity. Its order-finding stage can require a number of iterations proportional to the multiplicative order.

## 11. Cryptographic Threat Analysis

### RSA

RSA depends on the computational difficulty of factoring large composite integers.

A sufficiently capable fault-tolerant quantum computer running Shor's algorithm could recover RSA private keys from public moduli.

### Diffie-Hellman

Shor's algorithm also threatens conventional finite-field Diffie-Hellman key exchange because it solves the discrete logarithm problem.

### Elliptic-curve cryptography

The same algorithm threatens elliptic-curve cryptography, including:

- ECDH.
- ECDSA.
- EdDSA.

### Symmetric cryptography

Shor's algorithm is not the primary quantum threat to symmetric encryption.

Grover's algorithm provides a quantum search speedup, which changes the security considerations for symmetric key lengths and hash functions.

## 12. Post-Quantum Cryptography

Organizations should prepare for migration to cryptographic systems designed to resist known quantum attacks.

Important NIST-standardized algorithms include:

| Algorithm | Purpose |
|---|---|
| ML-KEM | Post-quantum key encapsulation |
| ML-DSA | Post-quantum digital signatures |
| SLH-DSA | Stateless hash-based digital signatures |

Relevant standards:

- FIPS 203: ML-KEM.
- FIPS 204: ML-DSA.
- FIPS 205: SLH-DSA.

Recommended actions:

1. Inventory cryptographic assets.
2. Identify RSA and elliptic-curve dependencies.
3. Identify long-lived confidential information.
4. Assess harvest-now, decrypt-later exposure.
5. Establish cryptographic migration priorities.
6. Evaluate standardized post-quantum algorithms.
7. Test hybrid key-establishment mechanisms where appropriate.
8. Develop cryptographic agility.
9. Update certificate and key-management processes.
10. Monitor standards and implementation guidance.

## 13. Testing Strategy

Recommended test cases:

| Modulus | Public exponent | Purpose |
|---:|---:|---|
| 15 | 3 | Basic successful factorization |
| 21 | 5 | Alternative composite modulus |
| 35 | 5 | Invalid RSA exponent after factorization |
| 77 | 7 | RSA parameter validation |
| 4 | 3 | Even modulus |
| 13 | 3 | Prime modulus |
| 1 | 3 | Invalid modulus |
| 15 | 2 | Invalid even exponent |
| 15 | 15 | Invalid exponent range |
| 1000000001 | 3 | Modulus boundary validation |

The implementations should be compared using identical inputs and should produce equivalent factorization and RSA assessment results when their search limits permit successful factorization.

## 14. Technical Limitations

This project is an educational mathematical demonstration.

It does not:

- Execute quantum circuits.
- Simulate quantum superposition.
- Simulate quantum entanglement.
- Implement a quantum Fourier transform.
- Estimate logical or physical qubit requirements.
- Model quantum error correction.
- Benchmark quantum hardware.
- Demonstrate attacks against production RSA keys.

The classical order-finding procedure is deliberately used to make Shor's mathematical post-processing understandable without requiring quantum hardware.

A failure to factor a modulus within the configured limits does not indicate resistance to Shor's algorithm.

## 15. Further Development

Potential extensions include:

1. Implement a quantum-circuit version using Qiskit.
2. Implement quantum phase estimation.
3. Implement continued-fraction reconstruction.
4. Add circuit-depth and qubit-count estimation.
5. Compare RSA, ECC, and post-quantum cryptography.
6. Add a cryptographic asset inventory.
7. Build a quantum-readiness assessment dashboard.
8. Add hybrid key-establishment demonstrations.
9. Add cryptographic migration tracking.
10. Integrate NIST post-quantum standards into a security assessment workflow.

## 16. References

1. Peter W. Shor, Algorithms for Quantum Computation: Discrete Logarithms and Factoring, Proceedings of the 35th Annual Symposium on Foundations of Computer Science, 1994.

2. National Institute of Standards and Technology, FIPS 203: Module-Lattice-Based Key-Encapsulation Mechanism Standard.

3. National Institute of Standards and Technology, FIPS 204: Module-Lattice-Based Digital Signature Standard.

4. National Institute of Standards and Technology, FIPS 205: Stateless Hash-Based Digital Signature Standard.

5. National Institute of Standards and Technology, Post-Quantum Cryptography Project.

6. Daniel J. Bernstein, Johannes Buchmann, and Erik Dahmen, Post-Quantum Cryptography, Springer.

## 17. Project Outcome

The project demonstrates the relationship between integer factorization, multiplicative order finding, and RSA private-key recovery.

It provides five independent implementations for understanding the same mathematical workflow and introduces the practical implications of quantum attacks on current public-key cryptographic systems.

The main security lesson is that organizations should begin post-quantum cryptographic preparation before large-scale fault-tolerant quantum computers become available.
