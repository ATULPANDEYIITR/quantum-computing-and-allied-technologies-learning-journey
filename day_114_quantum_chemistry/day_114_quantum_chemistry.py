import math
A, B, D = -1.05, 0.35, 0.55
def energy(theta):
    c,s=math.cos(theta/2),math.sin(theta/2)
    return A*c*c + D*s*s + 2*B*c*s
exact=(A+D-math.sqrt((A-D)**2+4*B**2))/2
samples=20001
best=min((energy(-math.pi+2*math.pi*i/(samples-1)),-math.pi+2*math.pi*i/(samples-1)) for i in range(samples))
print("Two-state molecular Hamiltonian (illustrative, not a molecule-specific ab initio result)")
print(f"Exact lowest eigenvalue: {exact:.8f} Hartree-like units")
print(f"Variational grid minimum: {best[0]:.8f} at theta={best[1]:.5f} rad")
print(f"Variational energy error: {best[0]-exact:.3e}")