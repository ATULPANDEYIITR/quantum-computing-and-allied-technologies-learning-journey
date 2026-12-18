# Day 110: Quantum Repeaters

## Learning objective
Model elementary-link generation, probabilistic entanglement swapping, and end-to-end link success.

## Model
A chain succeeds only when every elementary link and every required swapping operation succeeds.

**Core relationship:** P(end-to-end) = p_link^N × p_swap^(N−1), assuming independent equal-probability operations.

## Files
- `day_110_quantum_repeaters.py`: Python 3 reference simulation.
- `day_110_quantum_repeaters.js`: Node.js implementation.
- `day_110_quantum_repeaters.cpp`: C++17 implementation.
- `day_110_quantum_repeaters.java`: Java 17 implementation.
- `day_110_quantum_repeaters.sql`: PostgreSQL data model and analysis.
- `README.md`: concept, assumptions, and execution guide.

## Run the implementations

Python:
```powershell
python day_110_quantum_repeaters.py
```

JavaScript:
```powershell
node day_110_quantum_repeaters.js
```

C++17:
```powershell
g++ -std=c++17 -O2 -Wall -Wextra day_110_quantum_repeaters.cpp -o day_110
.\day_110.exe
```

Java 17:
```powershell
javac day_110_quantum_repeaters.java
java Day110QuantumRepeaters
```

PostgreSQL:
```powershell
psql -U postgres -d postgres -f day_110_quantum_repeaters.sql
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
