# Quantum-Safe Security: Migration and Security Strategy

## 1. Project Overview

This project implements a Quantum-Safe Security Migration Assessment
Framework using five technologies:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

The objective is to identify cryptographic systems that may become
vulnerable to sufficiently capable quantum computers and prioritize
their migration to post-quantum cryptography.

The framework evaluates:

- Existing cryptographic algorithms.
- Information sensitivity.
- Data retention period.
- External and internal exposure.
- Migration complexity.
- Availability of replacement algorithms.
- Harvest-now-decrypt-later (HNDL) risk.

All five implementations use the same sample inventory and
prioritization formula.

This is a migration-planning demonstration, not a cryptographic
implementation or certification tool.

## 2. Problem Statement

Traditional public-key cryptographic algorithms such as RSA and
elliptic-curve cryptography depend on mathematical problems that
sufficiently capable quantum computers could solve efficiently.

Shor's algorithm creates a significant future threat to these
public-key systems.

An attacker may also collect encrypted information today and attempt
to decrypt it in the future.

This is known as:

Harvest Now, Decrypt Later (HNDL).

Organizations holding sensitive information for many years must
therefore begin migration planning before cryptographically relevant
quantum computers become available.

## 3. Project Objectives

1. Identify quantum-vulnerable cryptographic algorithms.
2. Classify cryptographic assets.
3. Calculate migration priority.
4. Identify information exposed to HNDL attacks.
5. Recommend standardized post-quantum alternatives.
6. Support migration planning and security governance.
7. Maintain a historical assessment record in PostgreSQL.

## 4. Cryptographic Standards

The framework uses the following NIST post-quantum cryptographic
standards as migration references.

### FIPS 203: ML-KEM

Module-Lattice-Based Key-Encapsulation Mechanism.

Purpose:

- Establish shared cryptographic secrets.
- Replace vulnerable public-key key-establishment mechanisms.
- Support post-quantum key establishment.

### FIPS 204: ML-DSA

Module-Lattice-Based Digital Signature Algorithm.

Purpose:

- Digital signatures.
- Document authentication.
- Software signing.
- Identity verification.

### FIPS 205: SLH-DSA

Stateless Hash-Based Digital Signature Algorithm.

Purpose:

- Quantum-resistant digital signatures.
- Hash-based signature applications.
- Alternative signature security assumptions.

These algorithms should be selected according to application
requirements, implementation support, and security policies.

## 5. Cryptographic Asset Classification

The demonstration includes six cryptographic assets.

| Asset | Existing algorithm | Classification |
|---|---|---|
| External TLS Gateway | RSA-2048 | Quantum vulnerable |
| Digital Signing Service | ECDSA-P256 | Quantum vulnerable |
| Database Encryption | AES-256 | Retain and review |
| Document Integrity | SHA-256 | Retain and review |
| Legacy VPN | RSA-3072 | Quantum vulnerable |
| Offline Archive | ECC-P384 | Quantum vulnerable |

Important distinction:

RSA and elliptic-curve cryptography are vulnerable to sufficiently
capable quantum computers running Shor's algorithm.

AES-256 and SHA-256 are not broken by Shor's algorithm.

Grover's algorithm can reduce the effective security of symmetric
cryptographic operations, but AES-256 remains an appropriate
post-quantum security choice under conventional security assumptions.

## 6. Migration Priority Calculation

The framework uses a demonstration scoring formula.

Priority Score =

40
+ (Minimum of Data Lifetime and 20 × 2)
+ Exposure Score
+ Replacement Availability Score
- (Migration Complexity × 3)

The final score is restricted to a range of 0 to 100.

Only algorithms classified as quantum vulnerable receive a
migration priority score.

### Exposure Scores

| Exposure | Score |
|---|---:|
| Internet | 30 |
| Internal | 20 |
| Isolated | 10 |

### Replacement Availability

| Condition | Score |
|---|---:|
| Replacement available | +10 |
| Replacement unavailable | 0 |

### Migration Complexity

Complexity ranges from 1 to 5.

Higher complexity reduces the calculated priority score in this
demonstration model.

This is a planning heuristic, not a validated quantitative risk model.
Organizations should separately account for regulatory deadlines,
business criticality, dependency concentration, exploitability,
and implementation uncertainty.

## 7. HNDL Risk Assessment

An asset receives an HNDL risk flag when:

- Information sensitivity is HIGH or CRITICAL.
- Information retention period is at least five years.

This identifies information requiring early confidentiality
protection.

HNDL classification is independent of migration priority.

An isolated archive can still contain sensitive information
that requires quantum-safe protection.

The five-year threshold is a demonstration setting, not a universal
security threshold. Actual decisions should consider the expected
confidentiality period, attacker capabilities, and migration time.

## 8. Implementation Architecture

### Python

Uses:

- Dataclasses.
- Sets and dictionaries.
- Functions.
- Input validation.
- Sorting.
- Exception handling.

Execution:

    python quantum_safe_migration.py

### JavaScript

Uses:

- ES6 classes-free object structures.
- Sets.
- Maps.
- Array operations.
- Strict mode.
- Exception handling.

Execution:

    node quantum_safe_migration.js

### C++17

Uses:

- Structures.
- STL vectors.
- STL sets.
- Sorting algorithms.
- Lambda expressions.
- Exception handling.

Compilation:

    g++ -std=c++17 -O2 -Wall -Wextra quantum_safe_migration.cpp -o quantum_safe_migration

Execution:

    ./quantum_safe_migration

On Windows:

    g++ -std=c++17 -O2 -Wall -Wextra quantum_safe_migration.cpp -o quantum_safe_migration.exe

    .\quantum_safe_migration.exe

### Java 17

Uses:

- Records.
- Collections.
- Immutable sets.
- Comparator.
- Stream-compatible data structures.
- Exception handling.

Compilation:

    javac QuantumSafeMigration.java

Execution:

    java QuantumSafeMigration

### PostgreSQL

Uses:

- Relational tables.
- Primary and foreign keys.
- CHECK constraints.
- Common Table Expressions.
- CASE expressions.
- Aggregate functions.
- Views.
- Historical assessment records.
- Transactions.

Execution:

    psql -U postgres -d quantum_security -f quantum_safe_migration.sql

Create the database before executing the script:

    CREATE DATABASE quantum_security;

The database user must have permission to create schemas and tables.

## 9. Migration Strategy

### Phase 1: Cryptographic Discovery

Identify cryptographic components throughout the organization.

Inventory:

- TLS certificates.
- RSA keys.
- ECC keys.
- VPN connections.
- Digital signatures.
- Encryption libraries.
- Authentication systems.
- Hardware security modules.
- Cloud key management services.
- Software dependencies.
- Third-party cryptographic services.

Maintain a centralized cryptographic inventory.

### Phase 2: Risk Assessment

Determine:

- Which algorithms are quantum vulnerable.
- Which information must remain confidential.
- How long information must remain protected.
- Which systems communicate externally.
- Which cryptographic dependencies cannot be easily replaced.

Prioritize HNDL-sensitive information.

### Phase 3: Cryptographic Agility

Design applications so cryptographic algorithms can be replaced
without rebuilding entire systems.

Recommended practices:

- Separate cryptographic operations from application logic.
- Avoid hardcoded algorithm dependencies.
- Centralize key management.
- Support algorithm configuration.
- Maintain versioned cryptographic policies.
- Test backward compatibility.

### Phase 4: Post-Quantum Migration

Evaluate standardized algorithms.

| Existing requirement | Migration direction |
|---|---|
| RSA/ECC key establishment | ML-KEM |
| RSA/ECC digital signatures | ML-DSA |
| Alternative signature requirements | SLH-DSA |
| AES encryption | Retain AES-256 |
| SHA-256 hashing | Retain and assess requirements |

Where appropriate, use hybrid key establishment combining
classical and post-quantum mechanisms during the transition.

Hybrid deployment must use reviewed protocols and secure
compositions. Simply combining algorithms does not automatically
guarantee security.

### Phase 5: Testing and Validation

Test:

- Cryptographic correctness.
- Key generation.
- Key encapsulation and decapsulation.
- Signature generation and verification.
- Interoperability.
- Performance.
- Memory consumption.
- Network overhead.
- Certificate compatibility.
- Backup and recovery.
- Hardware and software support.

Use validated cryptographic implementations where required.

### Phase 6: Deployment and Monitoring

After successful testing:

1. Deploy to a controlled environment.
2. Monitor security events.
3. Validate interoperability.
4. Conduct rollback testing.
5. Update cryptographic inventories.
6. Review third-party dependencies.
7. Repeat assessments periodically.

## 10. Security Considerations

This project is an assessment framework.

It does not generate production cryptographic keys or implement
ML-KEM, ML-DSA, or SLH-DSA.

Production deployments should:

- Use trusted cryptographic libraries.
- Follow applicable NIST standards.
- Protect private keys.
- Use authenticated and integrity-protected communications.
- Validate certificates and signatures.
- Prevent downgrade attacks.
- Secure cryptographic configuration.
- Maintain algorithm and key rotation policies.
- Protect historical encrypted information.
- Assess implementation side-channel risks.

Migration must also consider certificate infrastructure,
protocol negotiation, firmware, hardware, and third-party systems.

## 11. Complexity Analysis

Let:

- N = Number of cryptographic assets.
- K = Number of recognized vulnerable algorithms.

### Assessment

Each asset undergoes a constant number of checks.

Time complexity:

O(N)

### Sorting

Results are sorted by migration priority.

Time complexity:

O(N log N)

### Total Time Complexity

O(N log N)

### Space Complexity

O(N)

The SQL implementation uses relational storage and a view to
calculate migration priorities.

For larger inventories, indexes on algorithm, exposure,
sensitivity, and asset identifiers can improve query performance.

## 12. Validation and Edge Cases

The implementations validate:

- Missing asset identifiers.
- Missing algorithm names.
- Negative data retention periods.
- Invalid exposure classifications.
- Invalid sensitivity classifications.
- Migration complexity outside the permitted range.
- Unknown cryptographic algorithms.

Additional considerations:

- Non-vulnerable algorithms receive priority zero.
- Long retention periods are capped for scoring.
- Scores cannot exceed 100.
- Scores cannot become negative.
- HNDL assessment remains independent of migration scoring.
- Repeated SQL inventory execution updates existing asset records.

## 13. Testing Recommendations

Recommended test scenarios:

1. RSA-2048 receives a non-zero migration priority.
2. ECDSA-P256 receives a non-zero migration priority.
3. AES-256 receives migration priority zero.
4. SHA-256 receives migration priority zero.
5. Internet-facing assets receive higher exposure scores.
6. Long-lived sensitive information receives an HNDL flag.
7. Negative data lifetime is rejected.
8. Invalid migration complexity is rejected.
9. Invalid exposure classification is rejected.
10. Results are sorted by descending priority.

## 14. Future Development

Possible extensions:

- Automated cryptographic asset discovery.
- SBOM integration.
- TLS certificate scanning.
- Certificate inventory management.
- Cloud KMS integration.
- Hardware security module assessment.
- Automated PQC compatibility testing.
- Hybrid TLS deployment monitoring.
- Cryptographic dependency mapping.
- Regulatory compliance reporting.
- Migration progress dashboards.
- Enterprise risk management integration.
- Automated migration scheduling.

## 15. References

1. NIST FIPS 203: Module-Lattice-Based Key-Encapsulation Mechanism Standard.
2. NIST FIPS 204: Module-Lattice-Based Digital Signature Standard.
3. NIST FIPS 205: Stateless Hash-Based Digital Signature Standard.
4. NIST Post-Quantum Cryptography Project.
5. NIST Cybersecurity White Paper: Migration to Post-Quantum Cryptography.
6. NSA Commercial National Security Algorithm Suite 2.0.
7. IETF Post-Quantum Cryptography Working Group.

Official resources:

- https://csrc.nist.gov/pubs/fips/203/final
- https://csrc.nist.gov/pubs/fips/204/final
- https://csrc.nist.gov/pubs/fips/205/final
- https://www.nist.gov/pqcrypto
- https://www.nsa.gov/Cybersecurity/Post-Quantum-Cybersecurity-Resources/

## 16. Expected Outcome

The project provides a common framework for identifying
quantum-vulnerable cryptographic assets and preparing a
structured migration strategy.

It demonstrates how software engineering, cryptographic
standards, security assessment, and database management
can support organizational quantum-readiness planning.
