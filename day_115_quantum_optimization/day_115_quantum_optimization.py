import cmath, itertools, math
EDGES=[(0,1),(1,2),(0,2)]
N=3; GAMMA=.8; BETA=.45; SIZE=1<<N
def cut(z): return sum(((z>>u)&1)!=((z>>v)&1) for u,v in EDGES)
# Cost phase applied to the uniform |+>^n state.
state=[cmath.exp(-1j*GAMMA*cut(z))/math.sqrt(SIZE) for z in range(SIZE)]
# Apply RX(2 beta) to each qubit: diagonal cos(beta), bit-flip -i sin(beta).
c,s=math.cos(BETA),-1j*math.sin(BETA)
for q in range(N):
    mask=1<<q
    for base in range(SIZE):
        if base & mask: continue
        other=base|mask; a,b=state[base],state[other]
        state[base],state[other]=c*a+s*b,s*a+c*b
expected=sum(abs(state[z])**2*cut(z) for z in range(SIZE))
optimum=max(cut(z) for z in range(SIZE))
print(f"Graph edges: {EDGES}; QAOA p=1, gamma={GAMMA}, beta={BETA}")
print(f"Expected cut: {expected:.6f}; exact classical optimum: {optimum}")
print(f"Approximation ratio: {expected/optimum:.4f}")