# Lattice-Based Cryptography: Modern Post-Quantum Cryptography Approach

## 1. Project Overview

Lattice-Based Cryptography is a modern cryptographic approach designed to
protect information against attacks from both classical and sufficiently
powerful quantum computers.

Traditional public-key cryptographic systems frequently depend on the
difficulty of mathematical problems such as integer factorization and
discrete logarithms.

Quantum algorithms, particularly Shor's algorithm, threaten the security
of widely deployed RSA and elliptic-curve cryptographic systems.

Lattice-based cryptography provides an alternative based on the
computational difficulty of mathematical problems involving high-dimensional
integer lattices.

This project demonstrates the Learning With Errors (LWE) problem through
a simplified Regev-style public-key encryption construction.

## 2. Problem Statement

Develop an educational post-quantum cryptographic implementation that
demonstrates how lattice-based mathematical operations can provide
public-key encryption.

The implementation must:

1. Generate a public and private key pair.
2. Construct a matrix over a finite modular arithmetic domain.
3. Introduce small random errors into mathematical equations.
4. Encrypt a binary message using the public key.
5. Recover the original message using the private key.
6. Validate inputs and reject malformed cryptographic data.
7. Demonstrate equivalent mathematical functionality across multiple
   programming languages and PostgreSQL.

## 3. Mathematical Foundation

### 3.1 Modular Arithmetic

The implementation operates over the finite ring:

Z_q = {0, 1, 2, ..., q-1}

The educational modulus is:

q = 257

Every arithmetic result is reduced modulo q.

For an integer x:

x mod q

This keeps values within the selected modular domain.

### 3.2 Learning With Errors

The Learning With Errors problem involves solving noisy linear equations.

The central mathematical relationship is:

b = A × s + e mod q

Where:

A = Public random matrix
s = Private secret vector
e = Small error vector
b = Public vector
q = Modular arithmetic modulus

The public information consists of A and b.

The private information consists of s.

The error vector introduces uncertainty into the public equations.

Recovering the secret from appropriately parameterized noisy equations
is believed to be computationally difficult.

### 3.3 Key Generation

The demonstration uses these educational parameters:

q = 257
n = 8
m = 16

Generate a random matrix A with dimensions m × n.

Generate a binary secret vector:

s ∈ {0,1}^n

Generate a small error vector:

e ∈ {-1,0,1}^m

Calculate:

b = A × s + e mod q

The resulting public key is:

PK = (A,b)

The private key is:

SK = s

### 3.4 Encryption

The message is one binary bit:

μ ∈ {0,1}

Generate a random binary vector:

r ∈ {0,1}^m

Calculate:

u = Aᵀ × r mod q

Calculate:

v = bᵀ × r + μ × floor(q/2) mod q

The ciphertext becomes:

C = (u,v)

The encryption operation uses only the public key.

### 3.5 Decryption

Using the private key, calculate:

phase = v - sᵀ × u mod q

Substituting the encryption equations:

phase = eᵀ × r + μ × floor(q/2) mod q

The small error term does not normally prevent recovery in this
demonstration.

The decoder identifies the value closest to:

0, for message 0

q/2, for message 1

The recovered bit is the decrypted message.

## 4. Implementation Architecture

The project provides six independent implementations.

### Python 3

File: lattice_crypto.py

Features:
- secrets module for random number generation.
- Native lists for matrices and vectors.
- Modular arithmetic functions.
- Input validation.
- Public-key encryption and private-key decryption.

Execution:

python lattice_crypto.py

### JavaScript

File: lattice_crypto.js

Requirements:
- Node.js
- Built-in crypto module

Features:
- Cryptographically oriented random number generation.
- Array-based matrix operations.
- Modular arithmetic.
- Input validation.
- Exception handling.

Execution:

node lattice_crypto.js

### C++17

File: lattice_crypto.cpp

Requirements:
- C++17-compatible compiler.

Features:
- std::array for fixed-size vectors and matrices.
- Standard random number generation interface.
- Strong type definitions.
- Exception-based error handling.
- Modular arithmetic.

Compilation:

g++ -std=c++17 -O2 -Wall -Wextra -pedantic lattice_crypto.cpp -o lattice_crypto

Execution:

./lattice_crypto

Windows PowerShell:

g++ -std=c++17 -O2 -Wall -Wextra -pedantic lattice_crypto.cpp -o lattice_crypto.exe

.\lattice_crypto.exe

Important: The standard C++ random_device interface does not guarantee
a cryptographically secure random generator on every platform.

### Java 17

File: LatticeCryptography.java

Requirements:
- JDK 17 or newer.

Features:
- SecureRandom for random generation.
- Records for cryptographic data structures.
- Fixed-size array representations.
- Modular arithmetic.
- Exception-based validation.

Compilation:

javac LatticeCryptography.java

Execution:

java LatticeCryptography

### PostgreSQL

File: lattice_crypto.sql

Requirements:
- PostgreSQL 13 or newer.
- pgcrypto extension.
- Permission to install the extension.

Features:
- PL/pgSQL functions.
- JSONB-based cryptographic data structures.
- Random integer generation.
- Modular arithmetic.
- Key generation.
- Encryption and decryption.
- Input validation.

Execution:

psql -U postgres -d postgres -f lattice_crypto.sql

The SQL implementation uses a simplified random sampling procedure.
Its modulo-based sampling introduces a small statistical bias.

## 5. Algorithm Workflow

The overall process is:

1. Initialize cryptographic parameters.
2. Generate matrix A.
3. Generate secret vector s.
4. Generate small error vector e.
5. Calculate public vector b.
6. Construct public and private keys.
7. Accept a binary message.
8. Generate a random encryption vector r.
9. Calculate ciphertext components u and v.
10. Calculate the decryption phase.
11. Decode the nearest binary message.
12. Compare the recovered message with the original.

## 6. Input Validation and Security Considerations

The implementations validate:

- Binary message values.
- Matrix dimensions.
- Vector dimensions.
- Modular arithmetic ranges.
- Public-key structure.
- Ciphertext structure.
- Invalid or missing cryptographic parameters.

The code also handles invalid input and arithmetic errors.

Important security limitations:

1. The parameters are intentionally tiny and insecure.
2. The construction is a teaching example, not a standardized cryptographic
   scheme.
3. The implementations do not provide authenticated encryption.
4. They do not implement ciphertext integrity protection.
5. The implementations do not provide constant-time guarantees.
6. The SQL random sampling procedure is not suitable for cryptographic use.
7. The C++ random generator is not guaranteed to be cryptographically secure.
8. The simplified noise distribution and parameters do not establish
   meaningful post-quantum security.

Never use these implementations to protect production data, passwords,
financial transactions, government communications, or sensitive information.

## 7. Complexity Analysis

Let:

n = Secret vector dimension
m = Number of public equations

### Key Generation

Generating the matrix requires:

O(m × n)

Computing the public vector requires:

O(m × n)

Overall:

O(m × n)

### Encryption

Calculating the ciphertext vector requires:

O(m × n)

Calculating the ciphertext scalar requires:

O(m)

Overall:

O(m × n)

### Decryption

Calculating the inner product requires:

O(n)

Overall:

O(n)

### Space Complexity

The public matrix requires:

O(m × n)

The vectors require:

O(m + n)

Overall:

O(m × n)

These estimates describe the educational implementations and exclude
implementation-specific runtime overhead.

## 8. Modern Post-Quantum Cryptography

Lattice-based cryptography is an important component of post-quantum
cryptographic standardization.

The National Institute of Standards and Technology (NIST) published
the following relevant standards:

### ML-KEM

Standard: FIPS 203

Module-Lattice-Based Key-Encapsulation Mechanism.

ML-KEM is derived from CRYSTALS-Kyber and provides a standardized approach
for establishing shared cryptographic secrets.

It supports three standardized parameter sets:

- ML-KEM-512
- ML-KEM-768
- ML-KEM-1024

### ML-DSA

Standard: FIPS 204

Module-Lattice-Based Digital Signature Algorithm.

Derived from CRYSTALS-Dilithium, ML-DSA provides digital signature
functionality.

### SLH-DSA

Standard: FIPS 205

Stateless Hash-Based Digital Signature Algorithm.

SLH-DSA provides a standardized hash-based alternative to
lattice-based digital signatures.

## 9. Practical Applications

Lattice-based cryptography has applications in:

- Post-quantum secure communication.
- Quantum-resistant key establishment.
- Secure enterprise infrastructure.
- Long-term encrypted data protection.
- Government communication systems.
- Financial infrastructure.
- Cloud security.
- Digital identity systems.
- Cryptographic migration planning.
- Secure software and hardware ecosystems.

## 10. Testing and Validation

Run each implementation independently.

Expected successful output includes:

Original message: 1
Decrypted message: 1
Verification: SUCCESS

The encryption output will vary between executions because the
implementation generates random values.

Recommended validation scenarios:

1. Encrypt message 0.
2. Encrypt message 1.
3. Verify the recovered message.
4. Reject messages outside the binary domain.
5. Reject malformed matrices.
6. Reject invalid ciphertext vectors.
7. Reject modular values outside the permitted range.
8. Run multiple independent encryption operations.

Because this is a small educational construction, successful recovery
is not a formal security or correctness guarantee for arbitrary inputs.

## 11. Further Development

Possible extensions include:

- Implementing Ring-LWE.
- Implementing Module-LWE.
- Implementing polynomial arithmetic.
- Implementing Number Theoretic Transform (NTT).
- Studying error distributions.
- Comparing lattice dimensions.
- Evaluating noise growth.
- Studying lattice reduction algorithms.
- Implementing standardized ML-KEM.
- Integrating post-quantum key establishment into TLS.
- Evaluating hybrid classical and post-quantum key exchange.
- Developing cryptographic migration tools.

For practical development, use an audited implementation of ML-KEM
rather than adapting this educational construction.

## 12. Official Technical References

NIST FIPS 203:
Module-Lattice-Based Key-Encapsulation Mechanism Standard.

https://csrc.nist.gov/pubs/fips/203/final

NIST FIPS 204:
Module-Lattice-Based Digital Signature Standard.

https://csrc.nist.gov/pubs/fips/204/final

NIST FIPS 205:
Stateless Hash-Based Digital Signature Standard.

https://csrc.nist.gov/pubs/fips/205/final

NIST Post-Quantum Cryptography Project:

https://csrc.nist.gov/projects/post-quantum-cryptography

## 13. Project Outcome

This project demonstrates the mathematical foundation of LWE-based
public-key encryption through six independent implementations.

It provides a starting point for understanding lattice-based cryptography,
modular arithmetic, noisy linear equations, public-key encryption,
and modern post-quantum cryptographic approaches.
