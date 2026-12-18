#!/usr/bin/env python3
"""Day 109: Quantum Communication -- reproducible teaching simulation."""
import random
random.seed(109)
SHOTS, CHANNEL_ERROR = 2000, 0.02
sent = [(random.randrange(2), random.randrange(2)) for _ in range(SHOTS)]
received = []
for bit, basis in sent:
    receiver_basis = random.randrange(2)
    measured = bit if basis == receiver_basis else random.randrange(2)
    if random.random() < CHANNEL_ERROR:
        measured ^= 1
    received.append((basis == receiver_basis, bit, measured))
sifted = [(a, b) for matched, a, b in received if matched]
errors = sum(a != b for a, b in sifted)
qber = errors / len(sifted) if sifted else 0.0
print(f"Transmissions: {SHOTS}; sifted bits: {len(sifted)}")
print(f"Observed errors: {errors}; QBER: {qber:.3%}")
print("Teaching model only: not a secure QKD implementation.")
