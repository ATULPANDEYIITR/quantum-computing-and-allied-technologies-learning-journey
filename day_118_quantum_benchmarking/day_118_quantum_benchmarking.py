import math
# Synthetic survival probabilities generated from A*p^m+B with small rounding.
DEPTHS=[2,4,8,16,32]
SURVIVAL=[0.9657,0.9373,0.8922,0.8165,0.7110]
OFFSET=0.5
xs=DEPTHS
ys=[math.log(v-OFFSET) for v in SURVIVAL]
xbar=sum(xs)/len(xs);ybar=sum(ys)/len(ys)
slope=sum((x-xbar)*(y-ybar) for x,y in zip(xs,ys))/sum((x-xbar)**2 for x in xs)
p=math.exp(slope)
infidelity=(1-p)/2
print("Illustrative single-qubit randomized-benchmarking fit")
print("Depths:",DEPTHS)
print("Survival:",SURVIVAL)
print(f"Decay parameter p: {p:.6f}")
print(f"Average gate infidelity proxy (1-p)/2: {infidelity:.6%}")
print("Assumptions: fixed offset B=0.5, exponential decay, and no confidence interval.")