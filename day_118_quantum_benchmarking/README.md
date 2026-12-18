# Day 118: Quantum Benchmarking

## Project objective
Estimate a randomized-benchmarking decay parameter from survival probabilities at different sequence lengths, then derive a simple single-qubit error proxy.

## Model and core relationship
Fit log(P(m) − B) = log(A) + m log(p) using a fixed asymptotic offset B. The slope gives log(p).

**Core relationship:** For a single-qubit depolarizing model, average gate infidelity r ≈ (1 − p)/2.

## Deliverables
- `day_118_quantum_benchmarking.py`: Python 3 program.
- `day_118_quantum_benchmarking.js`: Node.js program.
- `day_118_quantum_benchmarking.cpp`: C++17 program.
- `day_118_quantum_benchmarking.java`: Java 17 program.
- `day_118_quantum_benchmarking.sql`: PostgreSQL schema and analysis.
- `README.md`: project explanation and instructions.

## Run from PowerShell
```powershell
python day_118_quantum_benchmarking.py
node day_118_quantum_benchmarking.js
g++ -std=c++17 -O2 -Wall -Wextra day_118_quantum_benchmarking.cpp -o day_118
.\day_118.exe
javac day_118_quantum_benchmarking.java
java Day118QuantumBenchmarking
psql -U postgres -d postgres -f day_118_quantum_benchmarking.sql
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
