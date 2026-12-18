import cmath, itertools, math
# Four-vertex weighted graph representing candidate quantum-network links.
EDGES=[(0,1,2.0),(1,2,1.0),(2,3,2.0),(3,0,1.0),(0,2,1.0)]
N=4; SIZE=1<<N; GAMMA=.55; BETA=.32
def cut(z):
    return sum(w for u,v,w in EDGES if ((z>>u)&1)!=((z>>v)&1))
state=[cmath.exp(-1j*GAMMA*cut(z))/math.sqrt(SIZE) for z in range(SIZE)]
c,s=math.cos(BETA),-1j*math.sin(BETA)
for q in range(N):
    mask=1<<q
    for z in range(SIZE):
        if z&mask: continue
        y=z|mask;a,b=state[z],state[y]
        state[z],state[y]=c*a+s*b,s*a+c*b
expected=sum(abs(state[z])**2*cut(z) for z in range(SIZE))
optimum=max(cut(z) for z in range(SIZE))
opt_probability=sum(abs(state[z])**2 for z in range(SIZE) if cut(z)==optimum)
best_measurement=max(range(SIZE),key=lambda z:abs(state[z])**2)
print("QUANTUM NETWORK PLANNING CAPSTONE: QAOA p=1 MaxCut")
print("Candidate links:",EDGES)
print(f"QAOA expected objective: {expected:.6f}")
print(f"Exact classical optimum: {optimum:.3f}")
print(f"Approximation ratio: {expected/optimum:.4f}")
print(f"Probability of sampling an optimum: {opt_probability:.4%}")
print(f"Most likely bitstring: {best_measurement:04b}; its cut: {cut(best_measurement):.3f}")
print("This is a statevector teaching prototype, not a quantum-hardware result.")