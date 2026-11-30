# End-to-End Quantum Machine Learning (QML)

## Project Overview

This project implements an end-to-end Quantum Machine Learning workflow using a two-qubit Variational Quantum Classifier (VQC).

The implementation demonstrates how classical data can be encoded into quantum states, processed through parameterized quantum circuits, measured using quantum observables, and optimized using a classical training algorithm.

Five independent implementations provide complementary perspectives:

| File | Technology | Primary responsibility |
|---|---|---|
| qml_project.py | Python | Quantum simulation and model training |
| qml_project.js | JavaScript | Event-driven experiment execution |
| qml_project.cpp | C++17 | Quantum circuit and optimization engine |
| QMLProject.java | Java 17 | Enterprise-oriented QML architecture |
| qml_project.sql | PostgreSQL | Experiment storage and analytical reporting |

The project uses a two-qubit statevector simulator. It does not require a physical quantum processor or a quantum cloud service.

## 1. Quantum Machine Learning Fundamentals

Quantum Machine Learning combines quantum computation with classical machine learning.

Classical machine learning generally represents information using numerical values stored in conventional memory.

Quantum computation represents information using quantum states.

A qubit is represented as:

\[
|\psi\rangle = \alpha|0\rangle+\beta|1\rangle
\]

where:

\[
|\alpha|^2+|\beta|^2=1
\]

The complex amplitudes describe the quantum state. Their squared magnitudes determine measurement probabilities.

For a two-qubit system:

\[
|\psi\rangle =
\alpha_{00}|00\rangle+
\alpha_{01}|01\rangle+
\alpha_{10}|10\rangle+
\alpha_{11}|11\rangle
\]

The statevector contains four complex amplitudes.

An n-qubit statevector contains:

\[
2^n
\]

complex amplitudes.

Consequently, classical statevector simulation has exponential memory requirements as the number of qubits increases.

## 2. Project Architecture

The complete workflow is:

    Classical Dataset
           |
           v
    Data Validation
           |
           v
    Feature Normalization
           |
           v
    Quantum Feature Encoding
           |
           v
    Variational Quantum Circuit
           |
           v
    Entanglement Operations
           |
           v
    Quantum Measurement
           |
           v
    Classical Probability Mapping
           |
           v
    Loss Calculation
           |
           v
    Parameter-Shift Gradients
           |
           v
    Classical Optimization
           |
           v
    Model Evaluation
           |
           v
    Model Persistence

The quantum circuit performs state transformations and measurements. Classical computation handles the optimization objective and parameter updates.

This is a hybrid quantum-classical learning architecture.

## 3. Dataset and Feature Encoding

The project uses the XOR classification problem.

| Feature 1 | Feature 2 | Target |
|---:|---:|---:|
| 0 | 0 | 0 |
| 0 | 1 | 1 |
| 1 | 0 | 1 |
| 1 | 1 | 0 |

XOR is useful because a single classical linear decision boundary cannot correctly separate all four samples.

Each feature is normalized to the interval [0, 1].

The quantum feature map uses a rotation around the Y-axis:

\[
R_y(\theta)=
\begin{bmatrix}
\cos(\theta/2)&-\sin(\theta/2)\\
\sin(\theta/2)&\cos(\theta/2)
\end{bmatrix}
\]

The input features are converted into rotation angles:

\[
\theta_1=\pi x_1
\]

\[
\theta_2=\pi x_2
\]

The first rotation operates on qubit zero and the second on qubit one.

Feature encoding is distinct from model training. Encoding transforms the input into a quantum representation, while training adjusts the circuit's trainable parameters.

## 4. Quantum Statevector Simulation

The Python, JavaScript, C++17 and Java 17 implementations represent the two-qubit quantum state using four complex amplitudes.

The simulator supports two important operations.

### Rotation-Y gate

The rotation-Y gate changes the amplitudes associated with a selected qubit.

For a two-qubit system, the gate acts on pairs of computational basis states.

The implementation updates both amplitudes using the rotation matrix.

### Controlled-NOT gate

The Controlled-NOT gate is an entangling operation.

It flips the target qubit when the control qubit is in state one.

Its action on computational basis states includes:

\[
|00\rangle\rightarrow|00\rangle
\]

\[
|01\rangle\rightarrow|01\rangle
\]

\[
|10\rangle\rightarrow|11\rangle
\]

\[
|11\rangle\rightarrow|10\rangle
\]

The precise basis interpretation depends on the qubit indexing convention used by the simulator.

The CNOT operation can create entanglement when applied to appropriate superposition states.

## 5. Variational Quantum Circuit

The classifier uses a parameterized quantum circuit.

Its operations are:

1. Encode the first classical feature.
2. Encode the second classical feature.
3. Apply a trainable rotation to the first qubit.
4. Apply a trainable rotation to the second qubit.
5. Apply CNOT.
6. Measure the two-qubit Pauli-Z correlation.

The trainable parameter vector is:

\[
\boldsymbol{\theta}=
[\theta_0,\theta_1]
\]

The circuit produces a measurement expectation:

\[
z=\langle Z\otimes Z\rangle
\]

The Pauli-Z operator is:

\[
Z=
\begin{bmatrix}
1&0\\
0&-1
\end{bmatrix}
\]

For the two-qubit observable:

\[
Z\otimes Z=
\begin{bmatrix}
1&0&0&0\\
0&-1&0&0\\
0&0&-1&0\\
0&0&0&1
\end{bmatrix}
\]

The expectation value is:

\[
z=
P(00)-P(01)-P(10)+P(11)
\]

It lies between -1 and +1.

## 6. Measurement and Classification

The circuit's expectation value is converted into a binary classification probability using a sigmoid function:

\[
p(y=1|x)=\frac{1}{1+e^{-3z}}
\]

The classification rule is:

\[
\hat y=
\begin{cases}
1 & p\geq0.5\\
0 & p<0.5
\end{cases}
\]

The factor three controls the sigmoid's sensitivity.

The measurement in these implementations is an exact statevector expectation calculation. It is not a finite-shot sampling experiment.

A real quantum device would estimate the expectation using repeated measurements. This introduces statistical uncertainty and hardware-related noise.

## 7. Loss Function

The classifier uses binary cross-entropy.

\[
L=-\frac{1}{N}
\sum_{i=1}^{N}
\left[
y_i\log(p_i)
+
(1-y_i)\log(1-p_i)
\right]
\]

Where:

- N represents the number of training samples.
- y represents the actual binary label.
- p represents the predicted probability.

Small loss values indicate that the predicted probabilities are consistent with the target labels.

The implementation clips probabilities away from zero and one before evaluating logarithms. This prevents numerical errors caused by logarithms of zero.

## 8. Parameter-Shift Optimization

Variational quantum circuits require optimization of their trainable parameters.

The implementations use the parameter-shift rule for the rotation parameters.

For an expectation value generated by a suitable parameterized rotation:

\[
\frac{\partial f}{\partial\theta}
=
\frac{
f(\theta+\pi/2)-f(\theta-\pi/2)
}{2}
\]

The derivative of the complete binary cross-entropy objective is calculated using the chain rule.

The sigmoid derivative is:

\[
\frac{dp}{dz}=3p(1-p)
\]

For the binary cross-entropy loss:

\[
\frac{\partial L}{\partial z}=3(p-y)
\]

The parameter gradients are averaged over the training samples.

Gradient descent updates the parameters:

\[
\theta_i^{(t+1)}
=
\theta_i^{(t)}
-
\eta
\frac{\partial L}{\partial\theta_i}
\]

Here, the learning rate is 0.08 and the experiment runs for 150 epochs.

The parameter-shift rule is applicable to the individual rotation parameters used here. It should not be assumed to apply unchanged to every possible quantum gate or parameterization.

## 9. Python Implementation

`qml_project.py` provides the main simulation-oriented implementation.

Its architecture separates responsibilities into:

| Component | Responsibility |
|---|---|
| QMLConfig | Experiment configuration |
| Sample | Validated training record |
| Dataset | Dataset construction and validation |
| QuantumCircuit | Quantum gate operations |
| QuantumClassifier | Model, objective and optimization |

Important Python mechanisms include dataclasses, type annotations, standard-library JSON serialization, exception handling and logging.

The model artifact contains its format version, configuration, learned parameters and loss history.

The implementation uses a fixed random seed to support reproducible initialization.

Model loading validates the artifact version and trainable parameter values.

## 10. JavaScript Implementation

`qml_project.js` provides an event-driven architecture.

The implementation uses Node.js standard-library functionality.

Its components include:

- `QuantumDataset` for data validation.
- `QuantumState` for statevector simulation.
- `VariationalClassifier` for model execution.
- `ExperimentRunner` for experiment coordination.
- `RandomGenerator` for deterministic parameter initialization.

The experiment runner emits lifecycle events:

| Event | Meaning |
|---|---|
| started | Experiment execution begins |
| epoch | Training progress is available |
| completed | Evaluation is complete |

A `Map` stores event types, while `Set` stores event listeners.

Asynchronous model persistence uses Node.js file operations and temporary files to reduce the risk of partially written artifacts.

## 11. C++17 Implementation

`qml_project.cpp` emphasizes explicit quantum-state representation and efficient numerical operations.

Its components include:

- `Sample` for training records.
- `Dataset` for input validation.
- `QuantumCircuit` for gate operations.
- `QuantumClassifier` for optimization.
- `Metrics` for evaluation results.

The statevector uses `std::array<std::complex<double>, 4>`.

Fixed-size storage avoids unnecessary dynamic allocations for the two-qubit simulation.

The implementation uses `std::mt19937` for deterministic initialization and standard-library algorithms for validation and numerical operations.

The model artifact is stored in a simple versioned text format.

This implementation is suitable for understanding the computational mechanics of a small statevector simulator.

## 12. Java 17 Enterprise Implementation

`QMLProject.java` uses explicit domain types and service boundaries.

Its architecture separates:

| Component | Responsibility |
|---|---|
| Configuration | Valid experiment settings |
| Sample | Immutable input record |
| DatasetService | Dataset validation |
| QuantumState | Quantum simulation |
| QuantumModel | Model interface |
| VariationalClassifier | Training and inference |
| ExperimentService | Experiment coordination |
| Evaluation | Evaluation metrics |
| ExperimentStatus | Experiment lifecycle |

The experiment lifecycle is:

    CREATED
       |
       v
    RUNNING
       |
       +------> COMPLETED
       |
       +------> FAILED

The implementation rejects invalid configuration, invalid samples and malformed model artifacts.

Java records provide immutable domain objects, while interfaces separate the model contract from its implementation.

## 13. PostgreSQL Experiment Management

`qml_project.sql` provides the persistent relational layer.

The database stores experiment metadata, datasets, quantum circuits, gates, trainable parameters, training metrics and predictions.

### Main entities

| Table | Purpose |
|---|---|
| users | Experiment owners |
| projects | Research project organization |
| experiments | Experiment configuration and status |
| datasets | Dataset metadata |
| dataset_samples | Individual feature vectors and labels |
| quantum_circuits | Circuit configuration |
| circuit_gates | Ordered quantum gate operations |
| model_parameters | Trainable parameter values |
| training_runs | Individual training executions |
| training_metrics | Epoch-level metrics |
| predictions | Individual inference results |
| evaluation_reports | Model evaluation |
| audit_log | Training metric audit records |

Foreign keys preserve relationships between projects, experiments, datasets and training runs.

Unique constraints prevent duplicate sample indices and duplicate training-run numbers within an experiment.

Check constraints enforce valid ranges for probabilities, accuracy, feature counts and training configuration.

Indexes support common retrieval operations involving experiments, runs, datasets and training metrics.

### Database lifecycle enforcement

The experiment status trigger restricts invalid transitions.

A completed, failed or cancelled experiment cannot be returned to the running state through the normal update operation.

The `start_training_run` procedure locks the selected training-run row before checking and updating its status.

This reduces the possibility of concurrent transactions starting the same run simultaneously.

### Reporting

The SQL implementation includes:

- Experiment overview.
- Circuit gate retrieval.
- Parameter inspection.
- Dataset validation queries.
- Model eligibility evaluation.
- Training loss aggregation.
- Latest epoch retrieval.
- Confusion matrix calculation.
- Evaluation reporting.

The database records experiment information. It does not execute quantum gates or calculate parameter-shift gradients.

## 14. Important Technical Distinctions

| Concept | Function |
|---|---|
| Quantum encoding | Represents classical features in quantum states |
| Quantum gate | Transforms a quantum state |
| Entanglement | Creates correlations that cannot generally be represented as independent qubit states |
| Measurement | Extracts observable information from a quantum state |
| Variational parameter | Controls a trainable circuit operation |
| Objective function | Quantifies prediction error |
| Parameter-shift rule | Calculates derivatives of suitable quantum expectations |
| Classical optimizer | Updates trainable parameters |
| Quantum simulator | Emulates quantum-state operations using classical computation |
| Quantum processor | Executes quantum operations on physical hardware |

These mechanisms operate at different stages of the QML pipeline.

## 15. Validation and Failure Handling

The implementations address several operational failure conditions.

| Failure | Handling |
|---|---|
| Empty dataset | Reject training |
| Invalid feature dimensions | Reject sample |
| Non-normalized input | Reject sample |
| Invalid binary labels | Reject sample |
| Invalid qubit index | Reject gate operation |
| Invalid CNOT configuration | Reject circuit operation |
| Non-finite optimization loss | Stop training |
| Invalid model parameters | Reject model artifact |
| Missing model file | Report persistence error |
| Invalid experiment transition | Reject database update |
| Duplicate sample index | Enforce unique constraint |
| Invalid prediction probability | Enforce database check constraint |

The database and application layers enforce different responsibilities. Database constraints protect persistent data integrity, while application validation protects computation and model execution.

## 16. Performance and Scalability

Statevector simulation requires:

\[
O(2^n)
\]

memory for n qubits.

A general dense quantum-state transformation may require:

\[
O(2^n)
\]

work per gate.

The small two-qubit simulator has constant-sized storage and is suitable for instructional experiments.

The parameter-shift implementation evaluates two shifted circuits for each trainable parameter and each sample.

For N samples and P parameters, one gradient evaluation requires approximately:

\[
2NP
\]

shifted circuit evaluations, apart from the unshifted forward evaluations.

The implementation is therefore appropriate for small experiments, not large-scale quantum workloads.

For larger circuits, important engineering concerns include:

- Statevector memory requirements.
- Circuit depth.
- Gate decomposition.
- Hardware connectivity.
- Measurement-shot requirements.
- Noise and decoherence.
- Gradient estimation variance.
- Optimizer convergence.
- Distributed experiment execution.
- Reproducibility of hardware experiments.

## 17. Security and Reproducibility

The model artifacts contain configuration, parameters and training history.

Production deployments should apply:

- Access controls for experiment ownership.
- Encryption for stored datasets and model artifacts.
- Input validation at API boundaries.
- Artifact integrity verification.
- Controlled experiment permissions.
- Audit logging.
- Restricted database roles.
- Backup and recovery procedures.
- Versioned model formats.
- Reproducible random seeds.

A checksum can help detect accidental artifact modification. It does not independently establish authenticity. Production systems should use authenticated integrity verification and controlled signing keys.

## 18. Limitations

This implementation is an educational statevector-based QML system.

It has several deliberate limitations:

1. It supports exactly two qubits.
2. It uses a small XOR dataset.
3. It does not implement a physical quantum backend.
4. It does not simulate realistic gate noise or decoherence.
5. It uses exact expectation values rather than finite-shot measurements.
6. It does not provide a general-purpose quantum compiler.
7. It does not establish quantum advantage over classical machine learning.
8. It does not implement multiclass classification or large-scale model deployment.

The SQL training metrics are demonstration records. They are not automatically generated by the Python, JavaScript, C++17 or Java programs.

The four application implementations are independent examples of the same quantum learning architecture, not interoperable distributed training services.

## 19. Execution and Expected Artifacts

| Implementation | Execution | Output artifact |
|---|---|---|
| Python | `python qml_project.py` | `qml_model.json` |
| JavaScript | `node qml_project.js` | `qml_model_js.json` |
| C++17 | Compile with `g++ -std=c++17 -O2 qml_project.cpp -o qml_project` | `qml_model_cpp.txt` |
| Java 17 | `javac QMLProject.java` followed by `java QMLProject` | `qml_model_java.txt` |
| PostgreSQL | Execute `qml_project.sql` using `psql` | QML schema and experiment records |

The application implementations print training loss, evaluation metrics, predictions and model persistence verification.

The SQL implementation creates the experiment database schema and inserts a demonstration experiment with training metrics, predictions and evaluation records.
