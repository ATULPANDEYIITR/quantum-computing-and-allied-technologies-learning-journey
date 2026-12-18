#!/usr/bin/env python3
"""Day 111: Entanglement Distribution -- reproducible teaching simulation."""
def visibility(fidelity):
    if not 0.25 <= fidelity <= 1.0:
        raise ValueError("Werner fidelity must be in [0.25, 1].")
    return (4 * fidelity - 1) / 3

def fidelity_from_visibility(value):
    return (1 + 3 * value) / 4

link_fidelities = [0.96, 0.94, 0.97]
combined_visibility = 1.0
for value in link_fidelities:
    combined_visibility *= visibility(value)
    print(f"Link fidelity: {value:.3f}")
end_fidelity = fidelity_from_visibility(combined_visibility)
print(f"End-to-end Bell-pair fidelity: {end_fidelity:.4f}")
print(f"Entangled under the Werner-state F > 0.5 test: {end_fidelity > 0.5}")
