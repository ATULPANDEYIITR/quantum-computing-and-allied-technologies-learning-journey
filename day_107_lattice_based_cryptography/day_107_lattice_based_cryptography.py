"""
Lattice-Based Cryptography: Learning With Errors (LWE)
Educational implementation of Regev-style public-key encryption.

WARNING:
This is a simplified demonstration, NOT production-ready cryptography.
Use standardized ML-KEM (FIPS 203) for real post-quantum security.
"""

import secrets
from typing import List, Tuple

Q = 257
N = 8
M = 16


def validate_vector(vector: List[int], length: int, name: str) -> None:
    if not isinstance(vector, list) or len(vector) != length:
        raise ValueError(f"{name} must contain exactly {length} elements.")
    if any(not isinstance(x, int) or isinstance(x, bool) for x in vector):
        raise ValueError(f"{name} must contain integers.")
    if any(x < 0 or x >= Q for x in vector):
        raise ValueError(f"{name} contains an invalid modular value.")


def mod(value: int) -> int:
    return value % Q


def random_matrix(rows: int, cols: int) -> List[List[int]]:
    return [
        [secrets.randbelow(Q) for _ in range(cols)]
        for _ in range(rows)
    ]


def random_error() -> int:
    return secrets.choice([-1, 0, 1])


def key_generation() -> Tuple:
    """Generate an educational LWE public/private key pair."""

    a = random_matrix(M, N)
    secret = [secrets.randbelow(2) for _ in range(N)]
    error = [random_error() for _ in range(M)]

    b = [
        mod(sum(a[i][j] * secret[j] for j in range(N)) + error[i])
        for i in range(M)
    ]

    public_key = (a, b)
    private_key = secret

    return public_key, private_key


def encrypt(public_key: Tuple, message: int) -> Tuple[List[int], int]:
    """Encrypt one binary message bit."""

    if message not in (0, 1):
        raise ValueError("Message must be either 0 or 1.")

    a, b = public_key

    if len(a) != M or len(b) != M:
        raise ValueError("Invalid public key dimensions.")

    r = [secrets.randbelow(2) for _ in range(M)]

    u = [
        mod(sum(r[i] * a[i][j] for i in range(M)))
        for j in range(N)
    ]

    v = mod(
        sum(r[i] * b[i] for i in range(M))
        + message * (Q // 2)
    )

    return u, v


def decrypt(private_key: List[int], ciphertext: Tuple) -> int:
    """Recover the encrypted binary message."""

    validate_vector(private_key, N, "Private key")

    u, v = ciphertext

    validate_vector(u, N, "Ciphertext vector")

    if not isinstance(v, int) or isinstance(v, bool) or not 0 <= v < Q:
        raise ValueError("Invalid ciphertext scalar.")

    phase = mod(v - sum(private_key[i] * u[i] for i in range(N)))

    distance_zero = min(phase, Q - phase)
    distance_one = min(
        abs(phase - Q // 2),
        Q - abs(phase - Q // 2)
    )

    return 0 if distance_zero < distance_one else 1


def main() -> None:
    print("Lattice-Based Cryptography: LWE Demonstration")
    print("-" * 50)

    public_key, private_key = key_generation()

    message = 1
    ciphertext = encrypt(public_key, message)
    recovered = decrypt(private_key, ciphertext)

    print("Original message:", message)
    print("Encrypted vector:", ciphertext[0])
    print("Encrypted scalar:", ciphertext[1])
    print("Decrypted message:", recovered)

    if message == recovered:
        print("Verification: SUCCESS")
    else:
        print("Verification: FAILURE")


if __name__ == "__main__":
    main()
