# 6. README.md

# Post-Quantum Cryptography Fundamentals

## 1. Project Overview

This project introduces Post-Quantum Cryptography (PQC) through an executable educational reference application.

It provides information about classical and post-quantum cryptographic algorithms, their mathematical foundations, purposes, standardization references, and exposure to quantum-computing attacks.

The project contains five independent implementations:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

Each implementation maintains the same reference catalog and supports algorithm lookup and catalog listing.

The application is an educational information system. It does not generate keys, encrypt messages, perform digital signatures, or implement cryptographic primitives.

## 2. Problem Statement

Traditional public-key cryptography relies on mathematical problems that are considered computationally difficult for classical computers.

Important examples include:

- Integer factorization.
- Discrete logarithms.
- Elliptic-curve discrete logarithms.

Advances in quantum computing introduce potential threats to these cryptographic foundations.

Shor's algorithm provides a theoretical method for efficiently solving integer factorization and discrete logarithm problems on sufficiently capable fault-tolerant quantum computers.

Grover's algorithm provides a quadratic speedup for unstructured search, affecting the security analysis of symmetric cryptography and cryptographic hash functions.

Organizations therefore need to understand existing cryptographic algorithms, identify quantum-vulnerable components, and prepare migration strategies.

This project provides a simple reference system for learning these concepts.

## 3. Post-Quantum Cryptography Fundamentals

### 3.1 What Is Post-Quantum Cryptography?

Post-Quantum Cryptography refers to cryptographic algorithms designed to remain secure against attacks from both classical and sufficiently capable quantum computers.

PQC generally uses mathematical problems that are not known to be efficiently solvable by large-scale quantum computers.

Important mathematical approaches include:

- Lattice-based cryptography.
- Hash-based cryptography.
- Code-based cryptography.
- Multivariate polynomial cryptography.
- Isogeny-based cryptography.

Not every mathematical approach has achieved the same security or standardization status.

### 3.2 Why Traditional Cryptography Faces Quantum Risks

Traditional public-key cryptographic systems depend on mathematical assumptions.

| Algorithm | Mathematical foundation | Quantum consideration |
|---|---|---|
| RSA | Integer factorization | Vulnerable to Shor's algorithm |
| ECDH | Elliptic-curve discrete logarithms | Vulnerable to Shor's algorithm |
| ECDSA | Elliptic-curve discrete logarithms | Vulnerable to Shor's algorithm |
| AES-256 | Symmetric-key cryptography | Grover's algorithm affects security margins |
| SHA-256 | Cryptographic hashing | Quantum algorithms affect security margins |

Quantum vulnerability does not mean that all current cryptographic systems can be immediately broken.

The practical threat depends on the capabilities of future quantum computers, implementation details, attack resources, and the cryptographic parameters used.

### 3.3 Important Quantum Algorithms

**Shor's Algorithm**

Shor's algorithm is a quantum algorithm for integer factorization and discrete logarithms.

Its implications include:

- RSA security is threatened.
- Classical Diffie-Hellman key exchange is threatened.
- Elliptic-curve key agreement is threatened.
- Elliptic-curve digital signatures are threatened.

**Grover's Algorithm**

Grover's algorithm provides a quadratic speedup for unstructured search.

Its implications include:

- Reduced effective security margins for symmetric encryption.
- Increased importance of appropriate key lengths.
- Changes to cryptographic hash security analysis.

Grover's algorithm does not automatically make symmetric encryption insecure.

## 4. NIST Post-Quantum Cryptography Standards

The application includes three important NIST post-quantum standards.

### 4.1 ML-KEM

ML-KEM stands for Module-Lattice-Based Key-Encapsulation Mechanism.

Standard: NIST FIPS 203.

Formerly known as CRYSTALS-Kyber.

Purpose:

- Establishing shared cryptographic secrets.
- Supporting secure key establishment.
- Providing a quantum-resistant alternative to classical public-key key-establishment mechanisms.

ML-KEM is based on structured lattice problems.

It is a key-encapsulation mechanism, not a general-purpose encryption algorithm.

### 4.2 ML-DSA

ML-DSA stands for Module-Lattice-Based Digital Signature Algorithm.

Standard: NIST FIPS 204.

Formerly known as CRYSTALS-Dilithium.

Purpose:

- Digital signatures.
- Message authenticity.
- Integrity verification.
- Signer authentication.

ML-DSA uses lattice-based mathematical constructions.

### 4.3 SLH-DSA

SLH-DSA stands for Stateless Hash-Based Digital Signature Algorithm.

Standard: NIST FIPS 205.

Formerly known as SPHINCS+.

Purpose:

- Digital signatures.
- Authentication.
- Integrity verification.

Unlike ML-DSA, SLH-DSA relies on hash-based cryptographic constructions.

Its different mathematical foundation provides an important alternative in post-quantum signature design.

## 5. Project Features

The application provides the following functionality:

1. Algorithm identification.
2. Cryptographic family classification.
3. Algorithm purpose identification.
4. Standardization reference lookup.
5. Quantum-threat information.
6. Security considerations.
7. Complete algorithm catalog listing.
8. Input validation.
9. Error handling.
10. Structured reference data.

### Supported Algorithms

| Algorithm | Family | Purpose |
|---|---|---|
| ML-KEM | Lattice-based | Key encapsulation |
| ML-DSA | Lattice-based | Digital signatures |
| SLH-DSA | Hash-based | Digital signatures |
| RSA | Integer factorization | Encryption and signatures |
| ECDH | Elliptic-curve | Key agreement |
| ECDSA | Elliptic-curve | Digital signatures |
| AES-256 | Symmetric cryptography | Encryption |
| SHA-256 | Cryptographic hash | Integrity verification |

## 6. Architecture

The application follows a simple data-driven architecture.

### Processing Flow

1. Receive an algorithm name or catalog-list request.
2. Validate the supplied input.
3. Normalize the algorithm identifier.
4. Search the reference catalog.
5. Retrieve the corresponding algorithm information.
6. Display the result.
7. Return a meaningful error for invalid or unknown input.

### Architecture Diagram

User Input  
↓  
Input Validation  
↓  
Algorithm Name Normalization  
↓  
Algorithm Reference Catalog  
↓  
Algorithm Lookup  
↓  
Quantum Security Information  
↓  
Formatted Output

### Implementation Architecture

| Language | Data structure | Lookup approach |
|---|---|---|
| Python | Dictionary | Hash lookup |
| JavaScript | Map | Hash lookup |
| C++17 | std::map | Ordered lookup |
| Java 17 | LinkedHashMap | Hash lookup |
| PostgreSQL | Relational table | Indexed lookup |

## 7. Implementation Details

### Python

Uses:

- Dataclasses for structured algorithm records.
- Dictionaries for efficient lookup.
- Argparse for command-line processing.
- Type annotations.
- Exceptions for validation and error handling.

Python provides a straightforward implementation suitable for experimentation and educational extensions.

### JavaScript

Uses:

- ES6 features.
- Object records.
- Map for algorithm lookup.
- Strict mode.
- Node.js process arguments.
- Exception handling.

The application executes directly through Node.js without requiring third-party dependencies.

### C++17

Uses:

- Structures for algorithm records.
- STL vector for the reference catalog.
- STL map for lookup.
- Standard exceptions.
- Const references to avoid unnecessary copies.

The implementation follows the C++17 standard.

### Java 17

Uses:

- Java records for immutable algorithm data.
- LinkedHashMap for catalog storage.
- Collections.unmodifiableMap for protecting the reference catalog.
- Regular expressions for validation.
- Exception handling.

The implementation requires Java 17 because it uses record types.

### PostgreSQL

Uses:

- Relational database design.
- Primary keys.
- Unique constraints.
- Check constraints.
- Identity columns.
- INSERT ... ON CONFLICT.
- PL/pgSQL lookup functions.
- Transaction management.

The database implementation supports reusable algorithm queries and structured reporting.

## 8. Execution Instructions

### 8.1 Python

Requirements:

- Python 3.10 or later.
- No external dependencies.

Execute:

    python pqc_fundamentals.py --list

Search for ML-KEM:

    python pqc_fundamentals.py ML-KEM

Search for RSA:

    python pqc_fundamentals.py RSA

Search for AES-256:

    python pqc_fundamentals.py AES-256

### 8.2 JavaScript

Requirements:

- Node.js 18 or later.
- No external packages.

Execute:

    node pqc_fundamentals.js --list

Search:

    node pqc_fundamentals.js ML-DSA

### 8.3 C++17

Requirements:

- C++17-compatible compiler.
- GCC, Clang, or MSVC.

Compile using GCC:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic pqc_fundamentals.cpp -o pqc_fundamentals

Execute:

    ./pqc_fundamentals --list

Search:

    ./pqc_fundamentals SLH-DSA

Windows execution:

    .\pqc_fundamentals.exe ML-KEM

### 8.4 Java 17

Requirements:

- JDK 17 or later.

Compile:

    javac PqcFundamentals.java

Execute:

    java PqcFundamentals --list

Search:

    java PqcFundamentals ECDH

### 8.5 PostgreSQL

Requirements:

- PostgreSQL 14 or later.
- A database user with permission to create schemas, tables, and functions.

Execute the SQL file:

    psql -U postgres -d postgres -f pqc_fundamentals.sql

Display the catalog:

    SELECT * FROM pqc_fundamentals.algorithms;

Search:

    SELECT * FROM pqc_fundamentals.get_algorithm('ML-KEM');

Search for classical quantum-vulnerable algorithms:

    SELECT algorithm_name, quantum_impact
    FROM pqc_fundamentals.algorithms
    WHERE quantum_impact LIKE 'Vulnerable%';

## 9. Input Validation and Security

The application applies basic input validation to prevent malformed requests.

Validation includes:

- Rejecting empty algorithm names.
- Rejecting NULL input in PostgreSQL.
- Enforcing a maximum identifier length.
- Normalizing algorithm names.
- Restricting accepted identifier characters.
- Handling unsupported algorithm names.
- Using parameterized PostgreSQL function arguments.
- Using immutable or read-only catalog structures where practical.

The database implementation uses constraints to protect stored reference data.

The project does not accept arbitrary SQL statements from users.

It does not process secret keys, private keys, passwords, or confidential cryptographic material.

For production systems, additional controls should include authentication, authorization, audit logging, controlled database privileges, and secure deployment practices.

## 10. Validation and Test Cases

The following test cases can be used to validate the implementations.

| Test case | Input | Expected result |
|---|---|---|
| 1 | ML-KEM | FIPS 203 information |
| 2 | ML-DSA | FIPS 204 information |
| 3 | SLH-DSA | FIPS 205 information |
| 4 | RSA | Classical quantum-vulnerable algorithm |
| 5 | ECDH | Classical key-agreement algorithm |
| 6 | ECDSA | Classical signature algorithm |
| 7 | AES-256 | Symmetric encryption information |
| 8 | SHA-256 | Hashing information |
| 9 | UNKNOWN | Unknown algorithm error |
| 10 | Empty input | Validation error |
| 11 | More than 40 characters | Length validation error |
| 12 | Invalid special characters | Validation error |

Example expected output for ML-KEM:

    Algorithm       : ML-KEM
    Family          : Lattice-based
    Purpose         : Key encapsulation mechanism
    Standard        : NIST FIPS 203
    Quantum impact  : Designed to resist known quantum attacks

The output should remain consistent across all five implementations.

## 11. Complexity Analysis

Let n represent the number of algorithms stored in the catalog.

### Python

- Catalog construction: O(n).
- Average lookup: O(1).
- Listing: O(n).
- Space complexity: O(n).

### JavaScript

- Catalog construction: O(n).
- Average Map lookup: O(1).
- Listing: O(n).
- Space complexity: O(n).

### C++17

The implementation uses std::map.

- Catalog construction: O(n log n).
- Lookup: O(log n).
- Listing: O(n).
- Space complexity: O(n).

### Java 17

The implementation uses LinkedHashMap.

- Catalog construction: O(n).
- Average lookup: O(1).
- Listing: O(n).
- Space complexity: O(n).

### PostgreSQL

With the unique constraint on algorithm_name:

- Catalog insertion: dependent on index maintenance.
- Indexed lookup: approximately O(log n).
- Full catalog listing: O(n).
- Storage complexity: O(n).

These complexity estimates describe the data structures and operations, not cryptographic algorithm performance.

## 12. Important Technical Considerations

### 12.1 PQC Is Not Quantum Cryptography

Post-Quantum Cryptography and Quantum Cryptography are different concepts.

PQC uses classical computers to execute cryptographic algorithms designed to resist quantum attacks.

Quantum cryptography uses quantum-mechanical properties to support cryptographic tasks, such as quantum key distribution.

PQC does not require quantum hardware.

### 12.2 Cryptographic Agility

Cryptographic agility is the ability to replace cryptographic algorithms without redesigning an entire system.

Organizations should consider:

- Algorithm inventories.
- Protocol compatibility.
- Certificate management.
- Hardware dependencies.
- Software dependencies.
- Key-management systems.
- Secure update mechanisms.
- Interoperability testing.

### 12.3 Harvest Now, Decrypt Later

An attacker may collect encrypted information today and attempt to decrypt it in the future when sufficiently capable quantum computers become available.

This creates a particular concern for information requiring long-term confidentiality.

Organizations should assess the confidentiality lifetime of their information and prioritize sensitive data accordingly.

### 12.4 Hybrid Cryptography

Hybrid key establishment combines classical and post-quantum mechanisms.

For example, a protocol may combine a classical key-establishment mechanism with ML-KEM.

The purpose is to provide security protection under multiple assumptions during migration.

Hybrid implementations must follow carefully specified protocols and approved constructions. Simply concatenating cryptographic outputs does not automatically create a secure hybrid system.

### 12.5 Standardization and Implementation

A standardized algorithm is not automatically secure in every implementation.

Production deployment requires:

- Correct standard implementation.
- Validated cryptographic libraries where required.
- Appropriate parameter selection.
- Secure random-number generation.
- Side-channel protection.
- Key lifecycle management.
- Protocol-level security testing.
- Compatibility assessment.

## 13. Learning Outcomes

After completing this project, learners should understand:

1. The meaning and purpose of Post-Quantum Cryptography.
2. Differences between classical and post-quantum cryptographic algorithms.
3. The impact of Shor's and Grover's algorithms.
4. Lattice-based cryptography fundamentals.
5. Hash-based digital signatures.
6. NIST PQC standardization.
7. Key encapsulation mechanisms.
8. Digital signature algorithms.
9. Cryptographic agility.
10. Quantum migration considerations.
11. Cross-language implementation.
12. Relational database representation of cryptographic metadata.

## 14. Future Extensions

Potential improvements include:

- Add the NIST FIPS 206 FN-DSA standard when its finalized publication is incorporated into the reference catalog.
- Add HQC information following its applicable standardization and publication status.
- Introduce a cryptographic asset inventory.
- Add algorithm migration tracking.
- Build a PQC readiness assessment dashboard.
- Add certificate and protocol inventory analysis.
- Introduce algorithm dependency mapping.
- Integrate approved cryptographic libraries for actual ML-KEM and ML-DSA operations.
- Add automated compatibility testing.
- Create an enterprise cryptographic migration planner.

## 15. Official Technical References

1. NIST FIPS 203: Module-Lattice-Based Key-Encapsulation Mechanism Standard  
   https://csrc.nist.gov/pubs/fips/203/final

2. NIST FIPS 204: Module-Lattice-Based Digital Signature Standard  
   https://csrc.nist.gov/pubs/fips/204/final

3. NIST FIPS 205: Stateless Hash-Based Digital Signature Standard  
   https://csrc.nist.gov/pubs/fips/205/final

4. NIST Post-Quantum Cryptography Project  
   https://csrc.nist.gov/projects/post-quantum-cryptography

5. NIST Cryptographic Standards and Guidelines  
   https://csrc.nist.gov/projects/cryptographic-standards-and-guidelines

6. NIST FIPS 197: Advanced Encryption Standard  
   https://csrc.nist.gov/pubs/fips/197/final

7. NIST FIPS 180-4: Secure Hash Standard  
   https://csrc.nist.gov/pubs/fips/180-4/upd1/final

## 16. Project Conclusion

This project provides a practical introduction to Post-Quantum Cryptography through five independent programming and database implementations.

It establishes a foundation for understanding quantum threats, modern cryptographic standards, algorithm classification, and cryptographic migration planning.

The implementation is intended for education, experimentation, and further development into a comprehensive PQC readiness and cryptographic inventory platform.
