import math, random
random.seed(117)
SHOTS, TRUE_PHASE = 5000, 0.20
p_one=(1+math.sin(TRUE_PHASE))/2
ones=sum(random.random()<p_one for _ in range(SHOTS))
observed=ones/SHOTS
phase_hat=math.asin(max(-1.0,min(1.0,2*observed-1)))
shot_limit=1/math.sqrt(SHOTS)
print(f"True phase: {TRUE_PHASE:.5f} rad")
print(f"Observed P(1): {observed:.5f} ({ones}/{SHOTS})")
print(f"Estimated phase: {phase_hat:.5f} rad")
print(f"Absolute estimation error: {abs(phase_hat-TRUE_PHASE):.5f} rad")
print(f"Quadrature shot-noise scale 1/sqrt(N): {shot_limit:.5f} rad")
print("Illustrative idealized Ramsey measurement; ignores decoherence and detector bias.")