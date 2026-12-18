import cmath, math
A, B, TIME, STEPS = 0.7, 1.2, 1.0, 80
OMEGA = math.hypot(A, B)
def exact_state(t):
    c, s = math.cos(OMEGA*t), math.sin(OMEGA*t)/OMEGA
    return [complex(c, -B*s), complex(0, -A*s)]
def apply_rx(state, angle):
    c, s = math.cos(angle/2), -1j*math.sin(angle/2)
    x, y = state
    return [c*x+s*y, s*x+c*y]
def apply_rz(state, angle):
    return [cmath.exp(-1j*angle/2)*state[0], cmath.exp(1j*angle/2)*state[1]]
def fidelity(a,b):
    overlap=sum(x.conjugate()*y for x,y in zip(a,b))
    return abs(overlap)**2
dt=TIME/STEPS
state=[1+0j,0j]
for _ in range(STEPS):
    state=apply_rz(state,2*B*dt)
    state=apply_rx(state,2*A*dt)
exact=exact_state(TIME)
print("Hamiltonian: H = aX + bZ")
print(f"a={A}, b={B}, time={TIME}, Trotter steps={STEPS}")
print(f"Exact state: {exact}")
print(f"Trotter state: {state}")
print(f"State fidelity: {fidelity(exact,state):.10f}")