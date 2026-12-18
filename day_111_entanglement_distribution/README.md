# Day 111: Entanglement Distribution

## Learning objective
Track Bell-pair fidelity through noisy links and idealized entanglement swapping.

## Model
Represent each noisy Bell pair as a Werner state; convert fidelity to visibility, multiply visibility during ideal swapping, then convert back.

**Core relationship:** v = (4F−1)/3; F = (1+3v)/4. For ideal swapping, v_out = v_1 × v_2.

## Files
- `day_111_entanglement_distribution.py`: Python 3 reference simulation.
- `day_111_entanglement_distribution.js`: Node.js implementation.
- `day_111_entanglement_distribution.cpp`: C++17 implementation.
- `day_111_entanglement_distribution.java`: Java 17 implementation.
- `day_111_entanglement_distribution.sql`: PostgreSQL data model and analysis.
- `README.md`: concept, assumptions, and execution guide.

## Run the implementations

Python:
```powershell
python day_111_entanglement_distribution.py
```

JavaScript:
```powershell
node day_111_entanglement_distribution.js
```

C++17:
```powershell
g++ -std=c++17 -O2 -Wall -Wextra day_111_entanglement_distribution.cpp -o day_111
.\day_111.exe
```

Java 17:
```powershell
javac day_111_entanglement_distribution.java
java Day111EntanglementDistribution
```

PostgreSQL:
```powershell
psql -U postgres -d postgres -f day_111_entanglement_distribution.sql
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
