# Day 120: Final Quantum Computing Project

## Project objective
Build and compare an end-to-end QAOA p=1 MaxCut prototype and an exact classical baseline for a weighted four-node quantum-network planning graph.

## Model and core relationship
Create a four-qubit uniform state, apply a weighted graph cost phase, apply an RX mixer, then compare expected cut value and optimum probability with exhaustive enumeration.

**Core relationship:** QAOA objective = Σ_z P(z) C(z); approximation ratio = 〈C〉 / C_max.

## Deliverables
- `day_120_final_quantum_computing_project.py`: Python 3 program.
- `day_120_final_quantum_computing_project.js`: Node.js program.
- `day_120_final_quantum_computing_project.cpp`: C++17 program.
- `day_120_final_quantum_computing_project.java`: Java 17 program.
- `day_120_final_quantum_computing_project.sql`: PostgreSQL schema and analysis.
- `README.md`: project explanation and instructions.

## Run from PowerShell
```powershell
python day_120_final_quantum_computing_project.py
node day_120_final_quantum_computing_project.js
g++ -std=c++17 -O2 -Wall -Wextra day_120_final_quantum_computing_project.cpp -o day_120
.\day_120.exe
javac day_120_final_quantum_computing_project.java
java Day120FinalQuantumComputingProject
psql -U postgres -d postgres -f day_120_final_quantum_computing_project.sql
```

## Important assumptions
The code is an educational prototype. Synthetic data, simplified noise assumptions, idealized gates, and reduced model sizes are used to make the logic transparent. This is not a validated hardware benchmark, clinical instrument, investment recommendation, or verified market analysis.

## Practical exercises
1. Run the Python and JavaScript implementations with changed input parameters.
2. Compile and execute the C++17 and Java 17 implementations.
3. Execute the SQL file in a test PostgreSQL database.
4. Add a test for an invalid input and a boundary condition.
5. Explain one limitation that would matter in a real experiment or deployment.

## Expected learning outcome
You can explain the selected model, reproduce the calculation in multiple languages, inspect structured results in PostgreSQL, and distinguish a simplified learning prototype from a validated real-world system.
