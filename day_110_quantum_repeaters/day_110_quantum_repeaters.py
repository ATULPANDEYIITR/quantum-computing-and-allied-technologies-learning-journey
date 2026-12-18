#!/usr/bin/env python3
"""Day 110: Quantum Repeaters -- reproducible teaching simulation."""
import random
random.seed(110)
SEGMENTS, LINK_P, SWAP_P, TRIALS = 4, 0.75, 0.85, 100_000
successes = 0
for _ in range(TRIALS):
    links_ready = all(random.random() < LINK_P for _ in range(SEGMENTS))
    swaps_ready = all(random.random() < SWAP_P for _ in range(SEGMENTS - 1))
    successes += links_ready and swaps_ready
theory = LINK_P ** SEGMENTS * SWAP_P ** (SEGMENTS - 1)
print(f"Segments: {SEGMENTS}; trials: {TRIALS}")
print(f"Simulated end-to-end success: {successes / TRIALS:.4f}")
print(f"Independent-operation estimate: {theory:.4f}")
print(f"Mean link-generation attempts per segment: {1 / LINK_P:.3f}")
