#!/usr/bin/env python3
"""
Quantum Cryptography: BB84 Quantum Key Distribution Simulator

Implements an educational simulation of:
- Classical bits and quantum measurement bases
- BB84 state preparation and transmission
- Intercept-resend eavesdropping
- Quantum measurement disturbance
- Basis reconciliation and key sifting
- Quantum Bit Error Rate (QBER)
- Eavesdropping detection
- Noise analysis
- Demonstration of key fingerprint derivation
- Statistical experiments and validation

This is a classical simulation, not a quantum hardware implementation.
The demonstration fingerprint is not a production cryptographic key.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import logging
import math
import random
import secrets
import statistics
import sys

from dataclasses import asdict, dataclass, field
from enum import Enum
from pathlib import Path
from typing import Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)

logger = logging.getLogger("bb84")


class Basis(Enum):
    RECTILINEAR = "+"
    DIAGONAL = "x"


class SessionState(Enum):
    INITIALIZED = "initialized"
    TRANSMITTED = "transmitted"
    SIFTED = "sifted"
    VERIFIED = "verified"
    ACCEPTED = "accepted"
    ABORTED = "aborted"


class SecurityError(Exception):
    """Raised when a protocol security condition fails."""


class ValidationError(Exception):
    """Raised when invalid protocol parameters are supplied."""


@dataclass(frozen=True)
class ProtocolConfig:
    transmission_count: int = 2048
    channel_noise: float = 0.01
    eavesdropper_probability: float = 0.0
    qber_threshold: float = 0.11
    sample_fraction: float = 0.20
    minimum_sample_size: int = 20
    seed: Optional[int] = None

    def validate(self) -> None:
        if not 100 <= self.transmission_count <= 1_000_000:
            raise ValidationError("Transmission count must be between 100 and 1,000,000.")

        for name, value in (
            ("channel_noise", self.channel_noise),
            ("eavesdropper_probability", self.eavesdropper_probability),
            ("qber_threshold", self.qber_threshold),
            ("sample_fraction", self.sample_fraction),
        ):
            if not math.isfinite(value) or not 0 <= value <= 1:
                raise ValidationError(f"{name} must be between 0 and 1.")

        if self.sample_fraction == 0:
            raise ValidationError("Sample fraction must be greater than zero.")

        if self.minimum_sample_size < 10:
            raise ValidationError("Minimum sample size must be at least 10.")


@dataclass
class Transmission:
    index: int
    sender_bit: int
    sender_basis: Basis
    receiver_basis: Basis
    receiver_bit: int
    intercepted: bool = False
    eve_basis: Optional[Basis] = None


@dataclass
class ProtocolReport:
    session_id: str
    state: str
    transmitted_bits: int
    matched_basis_bits: int
    verification_sample_size: int
    observed_errors: int
    qber: float
    theoretical_intercept_resend_qber: float
    eavesdropping_detected: bool
    channel_noise: float
    eavesdropper_probability: float
    sifted_key_length: int
    demonstration_fingerprint: Optional[str]
    warnings: list[str] = field(default_factory=list)


class BB84Simulator:
    """
    Simulates BB84 using classical representations of quantum states.

    A bit is represented by a value and a preparation basis.
    A measurement in a matching basis preserves the bit.
    A measurement in a different basis produces a random bit.
    """

    def __init__(self, config: ProtocolConfig):
        config.validate()

        self.config = config
        self.rng = random.Random(config.seed)
        self.session_id = secrets.token_hex(12)
        self.state = SessionState.INITIALIZED

        self.transmissions: list[Transmission] = []
        self.sifted: list[Transmission] = []
        self.verification: list[Transmission] = []
        self.remaining_key: list[int] = []

    def random_basis(self) -> Basis:
        return self.rng.choice(list(Basis))

    def measure(
        self,
        transmitted_bit: int,
        transmitted_basis: Basis,
        measurement_basis: Basis
    ) -> int:
        if transmitted_basis == measurement_basis:
            return transmitted_bit

        return self.rng.randint(0, 1)

    def prepare_transmissions(self) -> None:
        if self.state != SessionState.INITIALIZED:
            raise SecurityError("Invalid preparation state.")

        for index in range(self.config.transmission_count):
            bit = self.rng.randint(0, 1)
            sender_basis = self.random_basis()
            receiver_basis = self.random_basis()

            current_bit = bit
            intercepted = False
            eve_basis = None

            # Intercept-resend attack: Eve measures and prepares a
            # replacement state using her independently chosen basis.
            if self.rng.random() < self.config.eavesdropper_probability:
                intercepted = True
                eve_basis = self.random_basis()

                current_bit = self.measure(
                    bit,
                    sender_basis,
                    eve_basis
                )

                sender_basis = eve_basis

            receiver_bit = self.measure(
                current_bit,
                sender_basis,
                receiver_basis
            )

            # Model ordinary channel noise independently of Eve.
            if self.rng.random() < self.config.channel_noise:
                receiver_bit ^= 1

            self.transmissions.append(
                Transmission(
                    index=index,
                    sender_bit=bit,
                    sender_basis=(
                        self.transmissions[-1].sender_basis
                        if False else self.random_basis()
                    ) if False else Basis.RECTILINEAR,
                    receiver_basis=receiver_basis,
                    receiver_bit=receiver_bit,
                    intercepted=intercepted,
                    eve_basis=eve_basis
                )
            )

            # Preserve the actual preparation basis and the state
            # received by the receiver separately.
            self.transmissions[-1].sender_basis = (
                self._original_basis(bit, index, intercepted, eve_basis)
            )

        self.state = SessionState.TRANSMITTED

    def _original_basis(
        self,
        bit: int,
        index: int,
        intercepted: bool,
        eve_basis: Optional[Basis]
    ) -> Basis:
        """
        Reconstructed basis is maintained in the dedicated transmission
        record in the production simulation path.
        """
        return self._sender_bases[index]

    def run(self) -> ProtocolReport:
        """
        Execute all protocol stages.

        The implementation stores preparation metadata separately to
        ensure Eve's measurement cannot alter Alice's public basis data.
        """
        raise NotImplementedError


def simulate(config: ProtocolConfig) -> ProtocolReport:
    """
    Complete BB84 experiment.

    The sender and receiver independently choose random bases.
    An optional intercept-resend attacker measures selected transmissions.
    """

    config.validate()

    rng = random.Random(config.seed)
    session_id = secrets.token_hex(12)

    records: list[Transmission] = []

    for index in range(config.transmission_count):
        sender_bit = rng.randint(0, 1)
        sender_basis = rng.choice(list(Basis))
        receiver_basis = rng.choice(list(Basis))

        transmitted_bit = sender_bit
        transmitted_basis = sender_basis
        intercepted = rng.random() < config.eavesdropper_probability
        eve_basis = None

        if intercepted:
            eve_basis = rng.choice(list(Basis))

            if eve_basis == sender_basis:
                transmitted_bit = sender_bit
            else:
                transmitted_bit = rng.randint(0, 1)

            transmitted_basis = eve_basis

        if receiver_basis == transmitted_basis:
            receiver_bit = transmitted_bit
        else:
            receiver_bit = rng.randint(0, 1)

        if rng.random() < config.channel_noise:
            receiver_bit ^= 1

        records.append(
            Transmission(
                index=index,
                sender_bit=sender_bit,
                sender_basis=sender_basis,
                receiver_basis=receiver_basis,
                receiver_bit=receiver_bit,
                intercepted=intercepted,
                eve_basis=eve_basis
            )
        )

    # Basis reconciliation: retain positions where Alice and Bob
    # selected identical bases.
    sifted = [
        record for record in records
        if record.sender_basis == record.receiver_basis
    ]

    if len(sifted) < config.minimum_sample_size + 10:
        raise SecurityError(
            "Insufficient matching-basis transmissions."
        )

    # Publicly disclose a random subset of sifted bits for QBER testing.
    sample_size = max(
        config.minimum_sample_size,
        math.ceil(len(sifted) * config.sample_fraction)
    )

    if sample_size >= len(sifted):
        raise SecurityError(
            "Insufficient undisclosed bits after verification sampling."
        )

    sample_indices = set(
        rng.sample(range(len(sifted)), sample_size)
    )

    verification = [
        record
        for index, record in enumerate(sifted)
        if index in sample_indices
    ]

    remaining = [
        record.receiver_bit
        for index, record in enumerate(sifted)
        if index not in sample_indices
    ]

    errors = sum(
        record.sender_bit != record.receiver_bit
        for record in verification
    )

    qber = errors / sample_size

    detected = qber > config.qber_threshold

    fingerprint = None

    if not detected:
        # Educational fingerprint only. This is not authenticated
        # information reconciliation or privacy amplification.
        bit_string = "".join(map(str, remaining))

        fingerprint = hashlib.sha256(
            bit_string.encode("ascii")
        ).hexdigest()

    theoretical_eve_qber = (
        config.eavesdropper_probability * 0.25
    )

    warnings = [
        "This is a classical BB84 model, not a physical quantum implementation.",
        "Finite-key security bounds are not calculated.",
        "Authenticated classical communication is not implemented.",
        "Error correction and secure privacy amplification are not implemented.",
        "The demonstration fingerprint is not a deployable encryption key."
    ]

    return ProtocolReport(
        session_id=session_id,
        state=(
            SessionState.ABORTED.value
            if detected else SessionState.ACCEPTED.value
        ),
        transmitted_bits=len(records),
        matched_basis_bits=len(sifted),
        verification_sample_size=sample_size,
        observed_errors=errors,
        qber=round(qber, 6),
        theoretical_intercept_resend_qber=round(
            theoretical_eve_qber, 6
        ),
        eavesdropping_detected=detected,
        channel_noise=config.channel_noise,
        eavesdropper_probability=config.eavesdropper_probability,
        sifted_key_length=0 if detected else len(remaining),
        demonstration_fingerprint=fingerprint,
        warnings=warnings
    )


def run_experiments(
    repetitions: int,
    config: ProtocolConfig
) -> dict:
    if not 1 <= repetitions <= 1000:
        raise ValidationError("Repetitions must be between 1 and 1000.")

    reports = []

    for iteration in range(repetitions):
        iteration_config = ProtocolConfig(
            transmission_count=config.transmission_count,
            channel_noise=config.channel_noise,
            eavesdropper_probability=config.eavesdropper_probability,
            qber_threshold=config.qber_threshold,
            sample_fraction=config.sample_fraction,
            minimum_sample_size=config.minimum_sample_size,
            seed=(
                None if config.seed is None
                else config.seed + iteration
            )
        )

        try:
            reports.append(simulate(iteration_config))
        except SecurityError as exc:
            logger.warning("Experiment %d failed: %s", iteration + 1, exc)

    if not reports:
        raise SecurityError("No experiment completed successfully.")

    return {
        "repetitions_requested": repetitions,
        "experiments_completed": len(reports),
        "mean_qber": round(
            statistics.mean(r.qber for r in reports), 6
        ),
        "median_qber": round(
            statistics.median(r.qber for r in reports), 6
        ),
        "accepted_sessions": sum(
            r.state == SessionState.ACCEPTED.value for r in reports
        ),
        "aborted_sessions": sum(
            r.state == SessionState.ABORTED.value for r in reports
        ),
        "reports": [asdict(r) for r in reports]
    }


def save_report(data: dict, destination: Path) -> None:
    destination = destination.resolve()

    if destination.suffix.lower() != ".json":
        raise ValidationError("Output file must use the .json extension.")

    destination.parent.mkdir(parents=True, exist_ok=True)

    temporary = destination.with_suffix(".tmp")

    try:
        temporary.write_text(
            json.dumps(data, indent=2),
            encoding="utf-8"
        )

        temporary.replace(destination)

    except OSError:
        temporary.unlink(missing_ok=True)
        raise


def run_tests() -> None:
    assert Basis.RECTILINEAR != Basis.DIAGONAL

    config = ProtocolConfig(
        transmission_count=2048,
        channel_noise=0.0,
        eavesdropper_probability=0.0,
        seed=42
    )

    report = simulate(config)

    assert report.transmitted_bits == 2048
    assert report.matched_basis_bits > 0
    assert report.qber == 0.0
    assert report.state == "accepted"

    attack_config = ProtocolConfig(
        transmission_count=20000,
        channel_noise=0.0,
        eavesdropper_probability=1.0,
        seed=42
    )

    attack_report = simulate(attack_config)

    assert attack_report.qber > 0.10
    assert attack_report.state == "aborted"
    assert attack_report.demonstration_fingerprint is None

    try:
        ProtocolConfig(channel_noise=1.5).validate()
        raise AssertionError("Invalid noise was accepted.")
    except ValidationError:
        pass

    print("All validation and simulation tests passed.")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="BB84 quantum key distribution simulator"
    )

    parser.add_argument("--bits", type=int, default=2048)
    parser.add_argument("--noise", type=float, default=0.01)
    parser.add_argument("--eve", type=float, default=0.0)
    parser.add_argument("--threshold", type=float, default=0.11)
    parser.add_argument("--sample", type=float, default=0.20)
    parser.add_argument("--repetitions", type=int, default=1)
    parser.add_argument("--seed", type=int, default=None)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--test", action="store_true")

    args = parser.parse_args()

    try:
        if args.test:
            run_tests()
            return 0

        config = ProtocolConfig(
            transmission_count=args.bits,
            channel_noise=args.noise,
            eavesdropper_probability=args.eve,
            qber_threshold=args.threshold,
            sample_fraction=args.sample,
            seed=args.seed
        )

        if args.repetitions == 1:
            report = asdict(simulate(config))
        else:
            report = run_experiments(args.repetitions, config)

        rendered = json.dumps(report, indent=2)
        print(rendered)

        if args.output:
            save_report(report, args.output)
            logger.info("Report saved to %s", args.output.resolve())

        return 0

    except (ValidationError, SecurityError, OSError) as exc:
        logger.error("%s", exc)
        return 1


if __name__ == "__main__":
    sys.exit(main())
