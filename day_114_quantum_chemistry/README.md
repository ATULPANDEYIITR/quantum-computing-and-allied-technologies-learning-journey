# Day 114: Quantum Chemistry

## Learning objective
Explore a two-state molecular Hamiltonian, calculate its ground-state energy, and minimize a parameterized trial state's energy.

## Mathematical model
Use a real symmetric 2×2 Hamiltonian as a deliberately small molecular model. Compare the analytic lowest eigenvalue with a grid-based variational search.

**Core relationship:** E(θ) = a cos²(θ/2) + d sin²(θ/2) + 2b sin(θ/2)cos(θ/2).

## Files
- `day_114_quantum_chemistry.py`: Python 3 implementation.
- `day_114_quantum_chemistry.js`: Node.js implementation.
- `day_114_quantum_chemistry.cpp`: C++17 implementation.
- `day_114_quantum_chemistry.java`: Java 17 implementation.
- `day_114_quantum_chemistry.sql`: PostgreSQL example and analysis.
- `README.md`: theory, assumptions, and execution notes.

## Run
```powershell
python day_114_quantum_chemistry.py
node day_114_quantum_chemistry.js
g++ -std=c++17 -O2 -Wall -Wextra day_114_quantum_chemistry.cpp -o day_114
.\day_114.exe
javac day_114_quantum_chemistry.java
java Day114QuantumChemistry
psql -U postgres -d postgres -f day_114_quantum_chemistry.sql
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
