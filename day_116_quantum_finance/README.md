# Day 116: Quantum Finance

## Learning objective
Build a small portfolio-selection model with budget, expected return, covariance risk, and a risk-adjusted objective.

## Mathematical model
Enumerate binary asset selections. Reject portfolios over budget and maximize expected return − λ × variance. The exhaustive solver is a classical baseline for a QUBO-style formulation.

**Core relationship:** Utility(x) = μᵀx − λ xᵀΣx, subject to budgetᵀx ≤ B and xᵢ ∈ {0,1}.

## Files
- `day_116_quantum_finance.py`: Python 3 implementation.
- `day_116_quantum_finance.js`: Node.js implementation.
- `day_116_quantum_finance.cpp`: C++17 implementation.
- `day_116_quantum_finance.java`: Java 17 implementation.
- `day_116_quantum_finance.sql`: PostgreSQL example and analysis.
- `README.md`: theory, assumptions, and execution notes.

## Run
```powershell
python day_116_quantum_finance.py
node day_116_quantum_finance.js
g++ -std=c++17 -O2 -Wall -Wextra day_116_quantum_finance.cpp -o day_116
.\day_116.exe
javac day_116_quantum_finance.java
java Day116QuantumFinance
psql -U postgres -d postgres -f day_116_quantum_finance.sql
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
