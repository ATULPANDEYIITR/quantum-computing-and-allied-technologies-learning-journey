# Classical Cryptography and Public-Key Encryption

## 1. Cryptographic Foundations

Cryptography is the study and application of techniques for protecting information through mathematical transformations.

A cryptographic system accepts information, applies an algorithm and a key, and produces an output that can be interpreted only by an authorized process.

The principal operations are:

- **Plaintext:** Original readable information.
- **Ciphertext:** Transformed information.
- **Encryption:** Transformation of plaintext into ciphertext.
- **Decryption:** Recovery of plaintext from ciphertext.
- **Cipher:** Mathematical procedure used for encryption and decryption.
- **Key:** Parameter controlling the transformation.
- **Keyspace:** Set of possible keys.
- **Cryptanalysis:** Study of methods for recovering information or keys without authorized access.
- **Cryptographic strength:** Resistance against practical attacks.

Two major cryptographic categories are covered:

1. Classical cryptography, based primarily on historical substitution and related techniques.
2. Public-key cryptography, based on mathematical problems that allow public and private key separation.

## 2. Classical Cryptography

Classical cryptography historically relied on transformations of alphabetic characters.

The implementations cover three important techniques.

### 2.1 Caesar Cipher

The Caesar cipher replaces each alphabetic character with another character at a fixed distance in the alphabet.

Its encryption function is:

\[
E(x)=(x+k)\bmod 26
\]

Its decryption function is:

\[
D(x)=(x-k)\bmod 26
\]

Where:

- \(x\) is the numerical representation of a character.
- \(k\) is the shift key.
- 26 represents the English alphabet.

For a shift of three:

| Plaintext | Ciphertext |
|---|---|
| A | D |
| B | E |
| C | F |
| H | K |
| E | H |
| L | O |
| O | R |

The implementation preserves character case and nonalphabetic characters.

**Weakness:** Only 26 effective shifts exist. Exhaustive key testing makes the cipher unsuitable for confidentiality.

### 2.2 Affine Cipher

The Affine cipher combines multiplication and addition in modular arithmetic.

Encryption:

\[
E(x)=(ax+b)\bmod 26
\]

Decryption:

\[
D(x)=a^{-1}(x-b)\bmod 26
\]

The parameters are:

- \(a\): Multiplicative key.
- \(b\): Additive key.
- \(a^{-1}\): Modular multiplicative inverse.

The critical condition is:

\[
\gcd(a,26)=1
\]

This condition ensures that the multiplicative inverse exists.

For example:

\[
a=5,\quad b=8
\]

Since:

\[
\gcd(5,26)=1
\]

the key is valid.

The modular inverse satisfies:

\[
5^{-1}\bmod 26=21
\]

The implementation rejects invalid multipliers rather than producing an irreversible transformation.

**Weakness:** The limited keyspace and preservation of substitution relationships make frequency analysis and exhaustive search effective.

### 2.3 Vigenere Cipher

The Vigenere cipher uses a repeating alphabetic key to apply different Caesar shifts to successive characters.

Encryption:

\[
C_i=(P_i+K_i)\bmod 26
\]

Decryption:

\[
P_i=(C_i-K_i)\bmod 26
\]

Where:

- \(P_i\) is a plaintext character.
- \(C_i\) is its ciphertext equivalent.
- \(K_i\) is the corresponding key character.

Example:

| Plaintext | ATTACKATDAWN |
|---|---|
| Repeating key | LEMONLEMONLE |
| Ciphertext | LXFOPVEFRNHR |

The implementation advances the key position only when an alphabetic character is processed.

Spaces and punctuation remain unchanged and do not consume key positions.

**Weakness:** Repeated keys introduce statistical patterns. Kasiski examination and index-of-coincidence analysis can help identify the key length and recover the plaintext.

## 3. Number Theory

Public-key cryptography relies on mathematical operations that are straightforward in one direction but computationally difficult to reverse without additional information.

The implementations use the following number-theoretic mechanisms.

### 3.1 Greatest Common Divisor

The greatest common divisor of two integers is the largest positive integer that divides both without a remainder.

The Euclidean algorithm repeatedly applies:

\[
\gcd(a,b)=\gcd(b,a\bmod b)
\]

It terminates when the second operand becomes zero.

Its time complexity is:

\[
O(\log(\min(a,b)))
\]

The GCD operation is required for validating RSA public exponents and Affine cipher keys.

### 3.2 Extended Euclidean Algorithm

The extended Euclidean algorithm calculates integers \(x\) and \(y\) satisfying:

\[
ax+by=\gcd(a,b)
\]

When the GCD is one, the coefficient \(x\) provides the modular inverse.

The modular inverse is defined by:

\[
aa^{-1}\equiv1\pmod m
\]

It is required for calculating the RSA private exponent.

### 3.3 Modular Exponentiation

RSA relies on exponentiation under a modulus:

\[
c=m^e\bmod n
\]

Directly calculating the complete exponentiation is inefficient.

Repeated squaring reduces the number of multiplication operations to logarithmic complexity:

\[
O(\log e)
\]

Python uses its built-in three-argument `pow()` operation.

Java uses `BigInteger.modPow()`.

JavaScript uses `BigInt` with repeated squaring.

C++ uses an intermediate wide integer for modular multiplication.

PostgreSQL implements the same repeated-squaring mechanism using `NUMERIC`.

## 4. Public-Key Cryptography

Public-key cryptography uses two mathematically related keys.

| Property | Public key | Private key |
|---|---|---|
| Distribution | May be shared | Must remain secret |
| Encryption | Used to encrypt | Not used for encryption in the basic RSA model |
| Decryption | Cannot normally decrypt | Used to decrypt |
| Ownership | Associated with an identity | Controlled by its owner |

For RSA, the public key consists of:

\[
(e,n)
\]

The private key consists of:

\[
(d,n)
\]

The modulus is:

\[
n=pq
\]

Where \(p\) and \(q\) are distinct prime numbers.

Euler's totient for the two-prime RSA construction is:

\[
\phi(n)=(p-1)(q-1)
\]

The public exponent must satisfy:

\[
1<e<\phi(n)
\]

And:

\[
\gcd(e,\phi(n))=1
\]

The private exponent is calculated using:

\[
d=e^{-1}\bmod\phi(n)
\]

This produces:

\[
ed\equiv1\pmod{\phi(n)}
\]

### 4.1 RSA Key Generation Example

The implementations use small values to make the calculations understandable and reproducible.

\[
p=61
\]

\[
q=53
\]

Therefore:

\[
n=61\times53=3233
\]

And:

\[
\phi(n)=60\times52=3120
\]

Choose:

\[
e=17
\]

The modular inverse gives:

\[
d=2753
\]

The resulting keys are:

**Public key**

\[
(17,3233)
\]

**Private key**

\[
(2753,3233)
\]

These values are deliberately insecure and must not be used for real information.

### 4.2 RSA Encryption

The RSA encryption operation is:

\[
c=m^e\bmod n
\]

Where:

- \(m\) is the numerical plaintext block.
- \(e\) is the public exponent.
- \(n\) is the modulus.
- \(c\) is the ciphertext block.

Anyone possessing the public key can perform the encryption operation.

### 4.3 RSA Decryption

The decryption operation is:

\[
m=c^d\bmod n
\]

The private exponent enables the authorized recipient to recover the original numerical plaintext block.

The programs use ASCII characters as individual educational RSA blocks.

This design is deliberately simple. It is not a practical message-encoding scheme.

## 5. Important Distinction: Classical and Public-Key Cryptography

| Characteristic | Classical cryptography | Public-key cryptography |
|---|---|---|
| Key structure | Usually shared secret | Public/private pair |
| Key distribution | Requires secret-key exchange | Public key can be distributed |
| Main mathematical basis | Substitution and related transformations | Number theory and computational problems |
| Typical historical example | Caesar cipher | RSA |
| Main educational purpose | Understanding early encryption | Understanding asymmetric key relationships |
| Security status of implementations | Insecure | Educational RSA is insecure |

Classical cryptography is useful for studying substitution, keyspaces, frequency analysis and historical cryptanalysis.

Public-key cryptography addresses the key-distribution problem through mathematically related public and private keys.

These approaches should not be treated as equally secure or interchangeable.

## 6. Cryptographic Workflows

### 6.1 Classical Encryption Workflow

The classical implementations follow this sequence:

Plaintext
→ Input validation
→ Key validation
→ Cipher transformation
→ Ciphertext
→ Reverse transformation
→ Recovered plaintext

The three algorithms use different transformations, but they share alphabet validation and preservation of nonalphabetic characters.

### 6.2 RSA Encryption Workflow

The RSA implementation follows this sequence:

Prime factors
→ Modulus calculation
→ Totient calculation
→ Public exponent validation
→ Private exponent calculation
→ Public key distribution
→ Encryption
→ Ciphertext transfer
→ Private-key decryption
→ Plaintext recovery

The Python, C++ and Java implementations model this workflow with explicit key structures.

The JavaScript implementation also introduces asynchronous service execution and event notifications.

The PostgreSQL implementation stores the educational cryptographic metadata and records the resulting operations.

## 7. Implementation Architecture

The five source files use the same cryptographic domain but different engineering approaches.

| Implementation | Main design | Distinct capability |
|---|---|---|
| Python | Dataclasses, classes, exceptions and unit tests | Compact mathematical modeling and serialization |
| JavaScript | Classes, BigInt, Maps, Promises and EventEmitter | Event-driven asynchronous cryptographic operations |
| C++17 | Domain structures, STL containers and wide integer arithmetic | Explicit modular arithmetic and controlled numeric representation |
| Java 17 | Records, immutable objects, services and policy objects | Enterprise-oriented domain validation and state management |
| PostgreSQL | Relational schema, functions, triggers and procedures | Persistent cryptographic operation records and reporting |

### 7.1 Python Architecture

The Python script separates the system into:

- `ClassicalCipher`
- `NumberTheory`
- `EducationalRSA`
- `PublicKey`
- `PrivateKey`
- `RSAKeyPair`
- `RSAEnvelope`
- `KeyFileManager`
- `CryptographyTests`

Dataclasses represent key and envelope structures.

Frozen dataclasses prevent accidental modification of key parameters.

The envelope supports JSON serialization and validation.

The standard-library `unittest` framework verifies the implemented algorithms and rejects invalid input.

### 7.2 JavaScript Architecture

The JavaScript implementation uses `BigInt` because ordinary JavaScript numbers cannot represent arbitrary-size integers exactly.

The modular exponentiation implementation avoids direct construction of very large intermediate powers.

`CryptographyService` extends `EventEmitter` and produces:

- `operationStarted`
- `operationCompleted`
- `operationFailed`

Encryption and decryption return Promises.

Public keys can be serialized to JSON files.

The service records operation metadata without storing plaintext in its operation history.

### 7.3 C++17 Architecture

The C++ program uses separate structures for public keys, private keys, key pairs and ciphertext envelopes.

The `RSAEngine` class manages key generation, encryption and decryption.

The `CryptographyManager` maintains operation records using an `unordered_map`.

The implementation uses `unsigned __int128` for intermediate multiplication in modular exponentiation.

This avoids overflow in intermediate products for the supported 64-bit unsigned operands on compilers that support the extension.

The program does not use third-party cryptographic libraries.

### 7.4 Java 17 Architecture

The Java implementation uses records for immutable domain objects.

Its main components are:

- `InputValidator`
- `NumberTheoryService`
- `ClassicalCipherService`
- `RSAKeyService`
- `RSAService`
- `CryptographicPolicy`
- `OperationService`

`BigInteger` supports arbitrary-precision integer calculations.

`CryptographicPolicy` distinguishes educational algorithms from production-approved cryptographic mechanisms.

`OperationService` manages valid state transitions.

The implementation uses explicit exceptions for key validation, policy violations and cryptographic failures.

### 7.5 PostgreSQL Architecture

The database organizes cryptographic information into relational entities.

The principal relationships are:

Cryptographic Users
→ Cryptographic Keys
→ RSA Key Pairs

Algorithms
→ Cryptographic Policies
→ Allowed Algorithms

Cryptographic Operations
→ Encryption Records
→ Audit Records

The database uses foreign keys to maintain entity relationships.

Check constraints validate numeric parameters.

Triggers enforce operation state transitions and create audit records.

Stored functions implement modular arithmetic and the three classical ciphers.

Stored procedures manage operation creation and ciphertext persistence.

Views and CTEs support operational reporting.

## 8. Database Design and Integrity

### 8.1 Algorithm Registry

The `algorithms` table distinguishes the supported algorithms through:

- Algorithm identifier
- Algorithm family
- Asymmetric classification
- Production-safety classification

This allows the system to distinguish historical substitution techniques from public-key algorithms.

### 8.2 Key Management Records

The `cryptographic_keys` table records:

- Owner
- Algorithm
- Key type
- Key identifier
- Modulus
- Exponent
- Key size
- Activation state
- Expiration time

The `rsa_key_pairs` table associates public and private key records.

The educational schema stores private exponent metadata to demonstrate RSA relationships. A real deployment must not store private key material in an ordinary database column.

### 8.3 Policy Enforcement

The `cryptographic_policies` table describes algorithm restrictions.

The `policy_allowed_algorithms` table associates policies with permitted algorithms.

The `evaluate_algorithm_policy()` function checks whether an algorithm is permitted.

The educational policy allows all four implemented algorithms.

The production policy rejects the implemented classical ciphers and textbook RSA.

This distinction is important: RSA is a public-key algorithm, but the particular textbook RSA implementation in this project is not production-safe.

### 8.4 Operation State Management

The operation lifecycle is:

CREATED
→ VALIDATED
→ ENCRYPTED

Alternative failure path:

CREATED
→ FAILED

Or:

VALIDATED
→ FAILED

The database trigger rejects invalid transitions.

A failure requires a descriptive reason.

Completed encryption and decryption operations receive completion timestamps.

The audit trigger records operation state changes.

### 8.5 Transactions

The SQL script uses transactions for related database operations.

The encryption procedure locks the corresponding operation row before storing the ciphertext.

This prevents concurrent processing from silently acting on an unexpected operation state.

A failed operation is recorded separately from a successful encryption.

## 9. Security Considerations

The implementations demonstrate cryptographic mathematics, not production-grade protection.

### 9.1 Classical Cipher Weaknesses

Caesar, Affine and Vigenere ciphers are vulnerable to established cryptanalysis.

Their limitations include:

- Small or structured keyspaces.
- Frequency-pattern leakage.
- Repeated-key patterns.
- Lack of modern integrity protection.
- Lack of authentication.

They must not protect passwords, financial records, personal information or organizational communications.

### 9.2 Textbook RSA Weaknesses

The educational RSA implementations encrypt individual characters using deterministic textbook RSA.

This introduces serious security problems:

- Identical characters produce identical ciphertext blocks.
- There is no randomized padding.
- Messages have no built-in integrity protection.
- The small modulus is easily factorized.
- The implementation does not provide side-channel protection.
- Character-by-character encryption does not provide a secure message encoding.

The small demonstration modulus is intentionally unsuitable for real cryptographic use.

### 9.3 Production RSA

Real RSA encryption requires an established padding construction, particularly RSA-OAEP.

Common production considerations include:

- Adequate RSA modulus size, generally at least 2048 bits where RSA is appropriate.
- Secure random key generation.
- Secure private-key storage.
- Private-key access controls.
- Key rotation and revocation.
- Certificate validation.
- Authenticated communication.
- Protection against timing and side-channel attacks.

RSA is commonly used for key establishment or encryption of small data values rather than directly encrypting large application messages.

### 9.4 Hybrid Encryption

Practical systems commonly combine asymmetric and symmetric cryptography.

A hybrid workflow is:

Generate symmetric session key
→ Encrypt data using authenticated symmetric encryption
→ Protect or establish the session key using public-key cryptography
→ Transfer encrypted data and key information
→ Recover session key
→ Authenticate and decrypt data

Authenticated encryption schemes such as AES-GCM provide confidentiality and integrity.

The public-key mechanism addresses key establishment or key transport.

The symmetric mechanism handles bulk data efficiently.

This project does not implement a production hybrid-encryption protocol.

### 9.5 Private-Key Protection

Private keys must not be distributed with public keys.

A production key-management architecture should consider:

- Hardware security modules.
- Dedicated key-management services.
- Restricted administrative access.
- Encryption at rest.
- Key rotation.
- Revocation.
- Backup and recovery controls.
- Audit logging.

The PostgreSQL model deliberately treats private-key metadata as educational data, not a secure key vault.

## 10. Validation and Failure Conditions

The implementations explicitly handle invalid cryptographic inputs.

| Failure condition | Expected handling |
|---|---|
| Empty plaintext | Reject input |
| Non-ASCII text | Reject unsupported encoding |
| Empty Vigenere key | Reject key |
| Invalid Affine multiplier | Reject noninvertible multiplier |
| Equal RSA prime factors | Reject key generation |
| Composite RSA factor | Reject key generation |
| Invalid public exponent | Reject key generation |
| Missing modular inverse | Raise validation exception |
| Ciphertext outside modulus | Reject ciphertext |
| Incorrect RSA modulus | Reject decryption |
| Invalid operation transition | Reject state update |
| Disallowed algorithm | Reject policy evaluation |
| Database operation failure | Preserve failure information |

Validation is performed before cryptographic transformations wherever possible.

## 11. Performance Characteristics

| Operation | Complexity or consideration |
|---|---|
| Caesar encryption | \(O(n)\) |
| Affine encryption | \(O(n)\) |
| Vigenere encryption | \(O(n)\) |
| Euclidean GCD | \(O(\log m)\) |
| Extended Euclidean algorithm | \(O(\log m)\) |
| Modular exponentiation | \(O(\log e)\) modular multiplications |
| Trial-division primality testing | \(O(\sqrt p)\) divisions |
| RSA character encryption | One modular exponentiation per character |
| RSA character decryption | One modular exponentiation per character |
| Database operation lookup | Indexed lookup, subject to query planning |
| Operation reporting | Depends on dataset size, indexes and grouping |

The character-by-character RSA design is inefficient.

It is retained because it makes the relationship between modular arithmetic and RSA encryption easy to inspect.

Production RSA uses standardized encoding and padding rather than directly processing individual characters.

## 12. Educational Outcomes

The implementations demonstrate the following technical relationships:

| Concept | Practical implementation |
|---|---|
| Substitution | Caesar cipher |
| Modular linear transformation | Affine cipher |
| Polyalphabetic substitution | Vigenere cipher |
| Greatest common divisor | Euclidean algorithm |
| Modular inverse | Extended Euclidean algorithm |
| Efficient exponentiation | Repeated squaring |
| Asymmetric keys | RSA public/private key pair |
| Key validation | RSA key-generation services |
| Immutable domain objects | Java records and Python frozen dataclasses |
| Arbitrary-precision arithmetic | Java BigInteger and JavaScript BigInt |
| Numeric overflow control | C++ wide intermediate multiplication |
| Event-driven processing | JavaScript EventEmitter |
| Persistent state | PostgreSQL relational tables |
| Integrity enforcement | PostgreSQL constraints and triggers |
| Policy enforcement | Java policy objects and PostgreSQL policy functions |
| Testing | Automated tests in all four application languages |

## 13. Technical Limitations

The project deliberately focuses on the mathematics and engineering structure of classical ciphers and RSA.

It does not implement:

- RSA-OAEP.
- RSA-PSS digital signatures.
- Elliptic Curve Cryptography.
- Diffie-Hellman key exchange.
- AES encryption.
- Authenticated encryption.
- Digital certificate issuance.
- Certificate-chain validation.
- Production random key generation.
- Hardware security module integration.
- Production key rotation.
- Constant-time cryptographic operations.

The implementations use ASCII for their educational message-processing examples.

The PostgreSQL implementation uses `NUMERIC` for RSA modular arithmetic and JSONB for ciphertext blocks. It is intended for demonstration and testing rather than high-throughput cryptographic processing.

The Python, JavaScript, C++17 and Java 17 applications are independently executable implementations. Their mathematical examples use the same small RSA parameters so that encryption, decryption and modular arithmetic results can be compared across languages.

The central technical distinction remains:

- Classical cryptography transforms information using historical substitution-based techniques.
- Public-key cryptography separates public encryption parameters from private decryption parameters.
- RSA demonstrates how modular arithmetic and number theory support asymmetric encryption.
- Secure production cryptography requires standardized constructions, appropriate key sizes, secure key management and authenticated protocols.
