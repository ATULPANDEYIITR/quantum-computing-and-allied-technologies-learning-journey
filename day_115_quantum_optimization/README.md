# Day 115: Quantum Optimization

## Learning objective
Study the p=1 Quantum Approximate Optimization Algorithm (QAOA) for a three-vertex MaxCut graph, and compare its expected cut value with the classical optimum.

## Mathematical model
Construct the uniform initial state, apply the graph cost phase exp(−iγC(z)), then apply the product mixer RX(2β) to each qubit.

**Core relationship:** 〈C〉 = Σ_z |〈z|U_B(β)U_C(γ)|+〉^n|² C(z).

## Files
- `day_115_quantum_optimization.py`: Python 3 implementation.
- `day_115_quantum_optimization.js`: Node.js implementation.
- `day_115_quantum_optimization.cpp`: C++17 implementation.
- `day_115_quantum_optimization.java`: Java 17 implementation.
- `day_115_quantum_optimization.sql`: PostgreSQL example and analysis.
- `README.md`: theory, assumptions, and execution notes.

## Run
```powershell
python day_115_quantum_optimization.py
node day_115_quantum_optimization.js
g++ -std=c++17 -O2 -Wall -Wextra day_115_quantum_optimization.cpp -o day_115
.\day_115.exe
javac day_115_quantum_optimization.java
java Day115QuantumOptimization
psql -U postgres -d postgres -f day_115_quantum_optimization.sql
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
