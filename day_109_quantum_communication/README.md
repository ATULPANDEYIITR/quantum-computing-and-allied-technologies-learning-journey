# Day 109: Quantum Communication

## Learning objective
Simulate basis-dependent quantum transmission, channel noise, and the quantum bit error rate (QBER).

## Model
Prepare random bits and bases, transmit through a noisy channel, then retain measurements only where sender and receiver bases match.

**Core relationship:** QBER = errors among sifted bits / number of sifted bits.

## Files
- `day_109_quantum_communication.py`: Python 3 reference simulation.
- `day_109_quantum_communication.js`: Node.js implementation.
- `day_109_quantum_communication.cpp`: C++17 implementation.
- `day_109_quantum_communication.java`: Java 17 implementation.
- `day_109_quantum_communication.sql`: PostgreSQL data model and analysis.
- `README.md`: concept, assumptions, and execution guide.

## Run the implementations

Python:
```powershell
python day_109_quantum_communication.py
```

JavaScript:
```powershell
node day_109_quantum_communication.js
```

C++17:
```powershell
g++ -std=c++17 -O2 -Wall -Wextra day_109_quantum_communication.cpp -o day_109
.\day_109.exe
```

Java 17:
```powershell
javac day_109_quantum_communication.java
java Day109QuantumCommunication
```

PostgreSQL:
```powershell
psql -U postgres -d postgres -f day_109_quantum_communication.sql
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
