# Day 113: Quantum Simulation

## Learning objective
Simulate single-qubit time evolution under a Hamiltonian containing non-commuting X and Z terms. Compare exact evolution with a first-order Trotter approximation.

## Mathematical model
The Hamiltonian is H = aX + bZ. The exact propagator is computed analytically for this two-level system; the approximation alternates Rz and Rx steps.

**Core relationship:** U(t) = cos(Ωt)I − i sin(Ωt)H/Ω, where Ω = √(a²+b²).

## Files
- `day_113_quantum_simulation.py`: Python 3 implementation.
- `day_113_quantum_simulation.js`: Node.js implementation.
- `day_113_quantum_simulation.cpp`: C++17 implementation.
- `day_113_quantum_simulation.java`: Java 17 implementation.
- `day_113_quantum_simulation.sql`: PostgreSQL example and analysis.
- `README.md`: theory, assumptions, and execution notes.

## Run
```powershell
python day_113_quantum_simulation.py
node day_113_quantum_simulation.js
g++ -std=c++17 -O2 -Wall -Wextra day_113_quantum_simulation.cpp -o day_113
.\day_113.exe
javac day_113_quantum_simulation.java
java Day113QuantumSimulation
psql -U postgres -d postgres -f day_113_quantum_simulation.sql
```

## Interpretation
The numerical values are small educational examples chosen to keep the model reproducible and inspectable. They are not hardware measurements, validated scientific results, molecular chemistry predictions, or market forecasts. Read each implementation's comments and assumptions before interpreting its output.

## Practice tasks
1. Change the model parameters and compare all four programming-language outputs.
2. Add input checks and test boundary cases.
3. Increase model size and record the effect on run time.
4. Identify at least one physical or operational effect omitted from the simplified model.

## Completion outcome
You can explain the model, run it independently, compare its numerical output, and describe the limits of the approximation.
