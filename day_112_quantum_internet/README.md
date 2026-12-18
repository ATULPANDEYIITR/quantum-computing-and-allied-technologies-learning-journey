# Day 112: Quantum Internet

## Learning objective
Find a route through a small quantum network while balancing latency and link fidelity.

## Model
Use a shortest-path cost of latency_weight × latency − ln(fidelity), so weak links increase route cost.

**Core relationship:** Path fidelity = product of link fidelities; additive path cost = Σ(weight × latency − ln(link fidelity)).

## Files
- `day_112_quantum_internet.py`: Python 3 reference simulation.
- `day_112_quantum_internet.js`: Node.js implementation.
- `day_112_quantum_internet.cpp`: C++17 implementation.
- `day_112_quantum_internet.java`: Java 17 implementation.
- `day_112_quantum_internet.sql`: PostgreSQL data model and analysis.
- `README.md`: concept, assumptions, and execution guide.

## Run the implementations

Python:
```powershell
python day_112_quantum_internet.py
```

JavaScript:
```powershell
node day_112_quantum_internet.js
```

C++17:
```powershell
g++ -std=c++17 -O2 -Wall -Wextra day_112_quantum_internet.cpp -o day_112
.\day_112.exe
```

Java 17:
```powershell
javac day_112_quantum_internet.java
java Day112QuantumInternet
```

PostgreSQL:
```powershell
psql -U postgres -d postgres -f day_112_quantum_internet.sql
```

## Interpretation and limitations
The code is a reproducible learning model, not a production quantum network, cryptographic protocol, or hardware performance claim. The simulations simplify physical processes and omit implementation details that would be needed for deployment. Compare results across languages and change the parameters to observe sensitivity.

## Practice tasks
1. Change the input parameters and record how the output changes.
2. Add validation for invalid probabilities and boundary values.
3. Add one realistic source of noise or operational overhead missing from the simplified model.
4. Compare the simulation output with the analytical estimate where available.

## Learning outcome
By completing this day, you can explain the model, reproduce its calculation in four programming languages, query the corresponding data in PostgreSQL, and state where the model is an approximation.
