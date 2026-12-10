#!/usr/bin/env python3
"""
Classical Cryptography and Public-Key Encryption
Educational implementation of:
- Caesar cipher
- Affine cipher
- Vigenere cipher
- RSA public-key encryption
- Modular arithmetic
- Euclidean algorithm
- Extended Euclidean algorithm
- Modular exponentiation
- RSA key validation
- Encryption and decryption workflows

IMPORTANT:
The RSA implementation uses small educational keys and textbook RSA.
It is NOT suitable for protecting real information.
Production RSA requires RSA-OAEP with appropriate key sizes and
a vetted cryptographic library.
"""

from __future__ import annotations

import json
import logging
import math
import unittest

from dataclasses import dataclass, asdict
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)

LOGGER = logging.getLogger("cryptography")


# ============================================================
# ENUMERATIONS
# ============================================================

class CipherType(Enum):
    CAESAR = "caesar"
    AFFINE = "affine"
    VIGENERE = "vigenere"
    RSA = "rsa"


# ============================================================
# EXCEPTIONS
# ============================================================

class CryptographyError(Exception):
    """Base cryptographic exception."""


class ValidationError(CryptographyError):
    """Invalid cryptographic input."""


class KeyGenerationError(CryptographyError):
    """Invalid or impossible key generation."""


class EncryptionError(CryptographyError):
    """Encryption operation failed."""


class DecryptionError(CryptographyError):
    """Decryption operation failed."""


# ============================================================
# BASIC VALIDATION
# ============================================================

def validate_ascii_letters(text: str) -> None:
    if not isinstance(text, str):
        raise ValidationError("Input must be a string.")

    if not text:
        raise ValidationError("Input cannot be empty.")

    if not text.isascii():
        raise ValidationError("Only ASCII input is supported.")

    if not all(
        character.isalpha() or not character.isalpha()
        for character in text
    ):
        raise ValidationError("Invalid text.")


def validate_integer(value: int, name: str) -> None:
    if isinstance(value, bool) or not isinstance(value, int):
        raise ValidationError(f"{name} must be an integer.")


# ============================================================
# CLASSICAL CRYPTOGRAPHY
# ============================================================

class ClassicalCipher:

    @staticmethod
    def caesar_encrypt(text: str, shift: int) -> str:
        validate_ascii_letters(text)
        validate_integer(shift, "shift")

        shift %= 26
        result = []

        for char in text:
            if char.isupper():
                result.append(
                    chr((ord(char) - 65 + shift) % 26 + 65)
                )
            elif char.islower():
                result.append(
                    chr((ord(char) - 97 + shift) % 26 + 97)
                )
            else:
                result.append(char)

        return "".join(result)

    @staticmethod
    def caesar_decrypt(text: str, shift: int) -> str:
        return ClassicalCipher.caesar_encrypt(text, -shift)

    @staticmethod
    def affine_encrypt(
        text: str,
        multiplier: int,
        offset: int
    ) -> str:

        validate_ascii_letters(text)
        validate_integer(multiplier, "multiplier")
        validate_integer(offset, "offset")

        if math.gcd(multiplier, 26) != 1:
            raise ValidationError(
                "Affine multiplier must be coprime with 26."
            )

        result = []

        for char in text:
            if char.isalpha():
                base = 65 if char.isupper() else 97
                value = ord(char) - base

                encrypted = (
                    multiplier * value + offset
                ) % 26

                result.append(chr(encrypted + base))
            else:
                result.append(char)

        return "".join(result)

    @staticmethod
    def affine_decrypt(
        text: str,
        multiplier: int,
        offset: int
    ) -> str:

        if math.gcd(multiplier, 26) != 1:
            raise ValidationError(
                "Affine multiplier must be coprime with 26."
            )

        inverse = pow(multiplier, -1, 26)

        result = []

        for char in text:
            if char.isalpha():
                base = 65 if char.isupper() else 97
                value = ord(char) - base

                decrypted = (
                    inverse * (value - offset)
                ) % 26

                result.append(chr(decrypted + base))
            else:
                result.append(char)

        return "".join(result)

    @staticmethod
    def vigenere_encrypt(text: str, key: str) -> str:
        validate_ascii_letters(text)

        if not key or not key.isascii() or not key.isalpha():
            raise ValidationError(
                "Vigenere key must contain ASCII letters."
            )

        result = []
        key = key.upper()
        key_index = 0

        for char in text:
            if char.isalpha():
                base = 65 if char.isupper() else 97

                shift = (
                    ord(key[key_index % len(key)]) - 65
                )

                encrypted = (
                    ord(char) - base + shift
                ) % 26

                result.append(chr(encrypted + base))
                key_index += 1
            else:
                result.append(char)

        return "".join(result)

    @staticmethod
    def vigenere_decrypt(text: str, key: str) -> str:
        if not key or not key.isascii() or not key.isalpha():
            raise ValidationError("Invalid Vigenere key.")

        return ClassicalCipher.vigenere_encrypt(
            text,
            "".join(
                chr((26 - (ord(char.upper()) - 65)) % 26 + 65)
                for char in key
            )
        )


# ============================================================
# NUMBER THEORY
# ============================================================

class NumberTheory:

    @staticmethod
    def gcd(a: int, b: int) -> int:
        validate_integer(a, "a")
        validate_integer(b, "b")

        while b:
            a, b = b, a % b

        return abs(a)

    @staticmethod
    def extended_gcd(a: int, b: int) -> tuple[int, int, int]:
        if b == 0:
            return a, 1, 0

        gcd, x1, y1 = NumberTheory.extended_gcd(b, a % b)

        x = y1
        y = x1 - (a // b) * y1

        return gcd, x, y

    @staticmethod
    def modular_inverse(value: int, modulus: int) -> int:
        if modulus <= 1:
            raise ValidationError("Modulus must exceed one.")

        gcd, x, _ = NumberTheory.extended_gcd(
            value % modulus,
            modulus
        )

        if gcd != 1:
            raise ValidationError(
                "Modular inverse does not exist."
            )

        return x % modulus

    @staticmethod
    def modular_exponentiation(
        base: int,
        exponent: int,
        modulus: int
    ) -> int:

        if exponent < 0 or modulus <= 0:
            raise ValidationError(
                "Invalid modular exponentiation parameters."
            )

        return pow(base, exponent, modulus)


# ============================================================
# RSA DOMAIN MODELS
# ============================================================

@dataclass(frozen=True)
class PublicKey:
    e: int
    n: int


@dataclass(frozen=True)
class PrivateKey:
    d: int
    n: int


@dataclass(frozen=True)
class RSAKeyPair:
    public_key: PublicKey
    private_key: PrivateKey


@dataclass
class RSAEnvelope:
    algorithm: str
    ciphertext: list[int]
    modulus: int

    def to_json(self) -> str:
        return json.dumps(asdict(self), indent=2)

    @classmethod
    def from_json(cls, content: str) -> "RSAEnvelope":
        try:
            data = json.loads(content)

            if data["algorithm"] != "RSA-EDUCATIONAL":
                raise ValidationError("Unsupported algorithm.")

            envelope = cls(
                algorithm=data["algorithm"],
                ciphertext=data["ciphertext"],
                modulus=data["modulus"]
            )

            if not isinstance(envelope.ciphertext, list):
                raise ValidationError("Ciphertext must be a list.")

            if not all(
                isinstance(value, int)
                and not isinstance(value, bool)
                for value in envelope.ciphertext
            ):
                raise ValidationError("Invalid ciphertext values.")

            return envelope

        except (KeyError, TypeError, json.JSONDecodeError) as exc:
            raise ValidationError("Invalid RSA envelope.") from exc


# ============================================================
# RSA IMPLEMENTATION
# ============================================================

class EducationalRSA:

    @staticmethod
    def generate_key_pair(
        p: int,
        q: int,
        e: int = 17
    ) -> RSAKeyPair:

        validate_integer(p, "p")
        validate_integer(q, "q")
        validate_integer(e, "e")

        if p == q or p < 2 or q < 2:
            raise KeyGenerationError(
                "Prime factors must be distinct and positive."
            )

        if not EducationalRSA.is_prime(p):
            raise KeyGenerationError("p must be prime.")

        if not EducationalRSA.is_prime(q):
            raise KeyGenerationError("q must be prime.")

        n = p * q
        phi = (p - 1) * (q - 1)

        if not 1 < e < phi:
            raise KeyGenerationError("Invalid public exponent.")

        if math.gcd(e, phi) != 1:
            raise KeyGenerationError(
                "Public exponent must be coprime with phi."
            )

        d = NumberTheory.modular_inverse(e, phi)

        return RSAKeyPair(
            public_key=PublicKey(e=e, n=n),
            private_key=PrivateKey(d=d, n=n)
        )

    @staticmethod
    def is_prime(number: int) -> bool:
        if number < 2:
            return False

        if number in (2, 3):
            return True

        if number % 2 == 0:
            return False

        divisor = 3

        while divisor * divisor <= number:
            if number % divisor == 0:
                return False

            divisor += 2

        return True

    @staticmethod
    def encrypt(
        message: str,
        public_key: PublicKey
    ) -> RSAEnvelope:

        if not isinstance(message, str) or not message:
            raise EncryptionError("Message cannot be empty.")

        if not message.isascii():
            raise EncryptionError(
                "Educational RSA supports ASCII only."
            )

        if public_key.n <= 127:
            raise EncryptionError("RSA modulus is too small.")

        ciphertext = []

        for character in message:
            value = ord(character)

            if value >= public_key.n:
                raise EncryptionError(
                    "Message value exceeds RSA modulus."
                )

            ciphertext.append(
                pow(value, public_key.e, public_key.n)
            )

        return RSAEnvelope(
            algorithm="RSA-EDUCATIONAL",
            ciphertext=ciphertext,
            modulus=public_key.n
        )

    @staticmethod
    def decrypt(
        envelope: RSAEnvelope,
        private_key: PrivateKey
    ) -> str:

        if envelope.modulus != private_key.n:
            raise DecryptionError("RSA modulus mismatch.")

        if not envelope.ciphertext:
            raise DecryptionError("Empty ciphertext.")

        result = []

        for value in envelope.ciphertext:
            if not 0 <= value < private_key.n:
                raise DecryptionError(
                    "Ciphertext value outside valid range."
                )

            decrypted = pow(
                value,
                private_key.d,
                private_key.n
            )

            if not 0 <= decrypted <= 127:
                raise DecryptionError(
                    "Decrypted value is not valid ASCII."
                )

            result.append(chr(decrypted))

        return "".join(result)


# ============================================================
# KEY STORAGE
# ============================================================

class KeyFileManager:

    @staticmethod
    def save_public_key(
        key: PublicKey,
        filename: str
    ) -> None:

        path = Path(filename)

        path.write_text(
            json.dumps(asdict(key), indent=2),
            encoding="utf-8"
        )

    @staticmethod
    def load_public_key(filename: str) -> PublicKey:
        try:
            data = json.loads(
                Path(filename).read_text(encoding="utf-8")
            )

            key = PublicKey(
                e=int(data["e"]),
                n=int(data["n"])
            )

            if key.e <= 1 or key.n <= 2:
                raise ValidationError("Invalid public key.")

            return key

        except (OSError, ValueError, KeyError, TypeError) as exc:
            raise ValidationError(
                "Unable to load public key."
            ) from exc


# ============================================================
# COMPLETE CRYPTOGRAPHIC WORKFLOW
# ============================================================

def demonstrate_classical_cryptography() -> None:

    message = "HELLO WORLD"

    caesar = ClassicalCipher.caesar_encrypt(message, 3)
    affine = ClassicalCipher.affine_encrypt(message, 5, 8)
    vigenere = ClassicalCipher.vigenere_encrypt(
        message,
        "SECRET"
    )

    assert ClassicalCipher.caesar_decrypt(caesar, 3) == message

    assert ClassicalCipher.affine_decrypt(
        affine, 5, 8
    ) == message

    assert ClassicalCipher.vigenere_decrypt(
        vigenere, "SECRET"
    ) == message

    print("\nCLASSICAL CRYPTOGRAPHY")
    print("Original :", message)
    print("Caesar   :", caesar)
    print("Affine   :", affine)
    print("Vigenere :", vigenere)


def demonstrate_rsa() -> None:

    # Small fixed primes are used to make the example reproducible.
    # They are deliberately insecure.
    key_pair = EducationalRSA.generate_key_pair(
        p=61,
        q=53,
        e=17
    )

    message = "HELLO RSA"

    envelope = EducationalRSA.encrypt(
        message,
        key_pair.public_key
    )

    recovered = EducationalRSA.decrypt(
        envelope,
        key_pair.private_key
    )

    assert recovered == message

    print("\nPUBLIC-KEY CRYPTOGRAPHY")
    print("Public key :", key_pair.public_key)
    print("Private key:", key_pair.private_key)
    print("Message    :", message)
    print("Ciphertext :", envelope.ciphertext)
    print("Recovered  :", recovered)

    # Demonstrate serialization and validation.
    serialized = envelope.to_json()
    restored = RSAEnvelope.from_json(serialized)

    assert EducationalRSA.decrypt(
        restored,
        key_pair.private_key
    ) == message

    print("\nSERIALIZED ENVELOPE")
    print(serialized)


# ============================================================
# AUTOMATED TESTS
# ============================================================

class CryptographyTests(unittest.TestCase):

    def test_caesar(self):
        encrypted = ClassicalCipher.caesar_encrypt("Attack!", 3)
        self.assertEqual(encrypted, "Dwwdfn!")

        self.assertEqual(
            ClassicalCipher.caesar_decrypt(encrypted, 3),
            "Attack!"
        )

    def test_affine(self):
        encrypted = ClassicalCipher.affine_encrypt(
            "AFFINE",
            5,
            8
        )

        self.assertEqual(
            ClassicalCipher.affine_decrypt(encrypted, 5, 8),
            "AFFINE"
        )

    def test_vigenere(self):
        encrypted = ClassicalCipher.vigenere_encrypt(
            "ATTACK AT DAWN",
            "LEMON"
        )

        self.assertEqual(
            ClassicalCipher.vigenere_decrypt(
                encrypted,
                "LEMON"
            ),
            "ATTACK AT DAWN"
        )

    def test_rsa(self):
        pair = EducationalRSA.generate_key_pair(61, 53)

        encrypted = EducationalRSA.encrypt(
            "CRYPTO",
            pair.public_key
        )

        self.assertEqual(
            EducationalRSA.decrypt(encrypted, pair.private_key),
            "CRYPTO"
        )

    def test_invalid_affine_key(self):
        with self.assertRaises(ValidationError):
            ClassicalCipher.affine_encrypt("HELLO", 2, 5)

    def test_invalid_rsa_factor(self):
        with self.assertRaises(KeyGenerationError):
            EducationalRSA.generate_key_pair(15, 53)

    def test_invalid_rsa_modulus(self):
        pair = EducationalRSA.generate_key_pair(61, 53)
        envelope = EducationalRSA.encrypt("TEST", pair.public_key)

        invalid_key = PrivateKey(
            d=pair.private_key.d,
            n=9999
        )

        with self.assertRaises(DecryptionError):
            EducationalRSA.decrypt(envelope, invalid_key)

    def test_modular_inverse(self):
        self.assertEqual(
            NumberTheory.modular_inverse(17, 3120),
            2753
        )


# ============================================================
# APPLICATION ENTRY POINT
# ============================================================

def main() -> None:

    demonstrate_classical_cryptography()
    demonstrate_rsa()

    print("\nRUNNING AUTOMATED TESTS")

    suite = unittest.defaultTestLoader.loadTestsFromTestCase(
        CryptographyTests
    )

    result = unittest.TextTestRunner(verbosity=2).run(suite)

    if not result.wasSuccessful():
        raise SystemExit(1)

    print("\nAll cryptographic tests passed.")

    print("\nSECURITY NOTICE")
    print(
        "Classical ciphers and textbook RSA are educational "
        "implementations, not production security mechanisms."
    )


if __name__ == "__main__":
    main()
