# Day 117: Quantum Sensing

## Project objective
Simulate a Ramsey-style phase measurement, estimate a small phase from repeated binary measurements, and observe shot-noise scaling.

## Model and core relationship
An analysis-basis offset gives P(1) = [1 + sin(φ)]/2. The estimator is arcsin(2k/N − 1), within its principal interval.

**Core relationship:** At quadrature, the phase uncertainty scales approximately as Δφ ≈ 1/√N for N independent shots.

## Deliverables
- `day_117_quantum_sensing.py`: Python 3 program.
- `day_117_quantum_sensing.js`: Node.js program.
- `day_117_quantum_sensing.cpp`: C++17 program.
- `day_117_quantum_sensing.java`: Java 17 program.
- `day_117_quantum_sensing.sql`: PostgreSQL schema and analysis.
- `README.md`: project explanation and instructions.

## Run from PowerShell
```powershell
python day_117_quantum_sensing.py
node day_117_quantum_sensing.js
g++ -std=c++17 -O2 -Wall -Wextra day_117_quantum_sensing.cpp -o day_117
.\day_117.exe
javac day_117_quantum_sensing.java
java Day117QuantumSensing
psql -U postgres -d postgres -f day_117_quantum_sensing.sql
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
