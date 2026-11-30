#!/usr/bin/env python3
"""
End-to-end Quantum Machine Learning (QML) project.

Implements:
- Classical dataset preparation
- Quantum angle encoding
- Two-qubit statevector simulation
- Variational quantum circuit
- Entanglement using CNOT
- Pauli-Z measurement
- Parameter-shift gradient calculation
- Binary cross-entropy optimization
- Model evaluation
- Prediction and model persistence

Dependencies: Python 3.10+
Uses only the Python standard library.
"""

from __future__ import annotations

import json
import math
import random
import logging
from dataclasses import dataclass, asdict
from pathlib import Path
from typing import Sequence


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s | %(message)s"
)

LOGGER = logging.getLogger("qml")


# ============================================================
# Configuration
# ============================================================

@dataclass(frozen=True)
class QMLConfig:
    n_qubits: int = 2
    learning_rate: float = 0.08
    epochs: int = 150
    seed: int = 42
    parameter_count: int = 2
    gradient_shift: float = math.pi / 2
    model_path: str = "qml_model.json"

    def validate(self):
        if self.n_qubits != 2:
            raise ValueError("This implementation requires exactly two qubits.")
        if self.learning_rate <= 0:
            raise ValueError("Learning rate must be positive.")
        if self.epochs <= 0:
            raise ValueError("Epoch count must be positive.")


# ============================================================
# Dataset
# ============================================================

@dataclass(frozen=True)
class Sample:
    features: tuple[float, float]
    label: int

    def validate(self):
        if len(self.features) != 2:
            raise ValueError("Exactly two features are required.")
        if any(not 0 <= x <= 1 for x in self.features):
            raise ValueError("Features must be normalized to [0, 1].")
        if self.label not in (0, 1):
            raise ValueError("Labels must be binary.")


class Dataset:
    @staticmethod
    def xor_dataset() -> list[Sample]:
        return [
            Sample((0.0, 0.0), 0),
            Sample((0.0, 1.0), 1),
            Sample((1.0, 0.0), 1),
            Sample((1.0, 1.0), 0),
        ]

    @staticmethod
    def validate(samples: Sequence[Sample]):
        if not samples:
            raise ValueError("Dataset cannot be empty.")

        for sample in samples:
            sample.validate()


# ============================================================
# Quantum Statevector Simulator
# ============================================================

class QuantumCircuit:
    """
    Two-qubit statevector representation.

    Basis ordering:
        index 0 = |00>
        index 1 = |01>
        index 2 = |10>
        index 3 = |11>
    """

    def __init__(self):
        self.state = [
            1.0 + 0j,
            0j,
            0j,
            0j
        ]

    def ry(self, qubit: int, theta: float):
        if qubit not in (0, 1):
            raise ValueError("Invalid qubit.")

        c = math.cos(theta / 2)
        s = math.sin(theta / 2)

        bit = 1 << qubit

        for index in range(4):
            if index & bit:
                continue

            paired = index | bit
            a = self.state[index]
            b = self.state[paired]

            self.state[index] = c * a - s * b
            self.state[paired] = s * a + c * b

    def cnot(self, control: int, target: int):
        if control == target or control not in (0, 1) or target not in (0, 1):
            raise ValueError("Invalid CNOT configuration.")

        control_bit = 1 << control
        target_bit = 1 << target

        for index in range(4):
            if index & control_bit:
                paired = index ^ target_bit
                if index < paired:
                    self.state[index], self.state[paired] = (
                        self.state[paired],
                        self.state[index]
                    )

    def expectation_zz(self) -> float:
        """
        Calculate expectation of Pauli-Z tensor Pauli-Z.
        Eigenvalues: +1 for |00>, |11>; -1 for |01>, |10>.
        """
        probabilities = [abs(amplitude) ** 2 for amplitude in self.state]

        return (
            probabilities[0]
            - probabilities[1]
            - probabilities[2]
            + probabilities[3]
        )


# ============================================================
# Variational Quantum Classifier
# ============================================================

class QuantumClassifier:

    def __init__(self, config: QMLConfig):
        config.validate()
        self.config = config
        random.seed(config.seed)

        self.parameters = [
            random.uniform(-0.1, 0.1)
            for _ in range(config.parameter_count)
        ]

        self.loss_history: list[float] = []

    @staticmethod
    def sigmoid(value: float) -> float:
        value = max(-30.0, min(30.0, value))
        return 1.0 / (1.0 + math.exp(-value))

    def circuit(self, features, parameters) -> float:
        circuit = QuantumCircuit()

        # Feature map: encode classical values into rotation angles.
        circuit.ry(0, math.pi * features[0])
        circuit.ry(1, math.pi * features[1])

        # Trainable variational layer.
        circuit.ry(0, parameters[0])
        circuit.ry(1, parameters[1])

        # Entanglement layer.
        circuit.cnot(0, 1)

        return circuit.expectation_zz()

    def predict_probability(self, features) -> float:
        expectation = self.circuit(features, self.parameters)
        return self.sigmoid(3.0 * expectation)

    def predict(self, features) -> int:
        return int(self.predict_probability(features) >= 0.5)

    def loss(self, samples) -> float:
        epsilon = 1e-12
        total = 0.0

        for sample in samples:
            probability = self.predict_probability(sample.features)
            probability = max(epsilon, min(1 - epsilon, probability))

            total -= (
                sample.label * math.log(probability)
                + (1 - sample.label) * math.log(1 - probability)
            )

        return total / len(samples)

    def gradients(self, samples) -> list[float]:
        """
        Parameter-shift rule:
        df/dtheta = [f(theta + pi/2) - f(theta - pi/2)] / 2.

        The output layer applies sigmoid to the expectation, so the
        chain rule is evaluated explicitly for each sample.
        """
        gradients = [0.0] * len(self.parameters)
        shift = self.config.gradient_shift

        for sample in samples:
            features = sample.features
            y = sample.label

            expectation = self.circuit(features, self.parameters)
            probability = self.sigmoid(3.0 * expectation)

            dloss_dz = 3.0 * (probability - y)

            for index in range(len(self.parameters)):
                original = self.parameters[index]

                self.parameters[index] = original + shift
                plus = self.circuit(features, self.parameters)

                self.parameters[index] = original - shift
                minus = self.circuit(features, self.parameters)

                self.parameters[index] = original

                derivative = (plus - minus) / 2.0

                gradients[index] += dloss_dz * derivative

        return [g / len(samples) for g in gradients]

    def train(self, samples):
        Dataset.validate(samples)

        for epoch in range(self.config.epochs):
            gradient = self.gradients(samples)

            # Gradient descent.
            self.parameters = [
                p - self.config.learning_rate * g
                for p, g in zip(self.parameters, gradient)
            ]

            current_loss = self.loss(samples)
            self.loss_history.append(current_loss)

            if epoch % 25 == 0 or epoch == self.config.epochs - 1:
                LOGGER.info(
                    "Epoch %03d | Loss %.6f | Parameters %s",
                    epoch,
                    current_loss,
                    [round(p, 5) for p in self.parameters]
                )

        return self

    def evaluate(self, samples) -> dict:
        Dataset.validate(samples)

        correct = sum(
            self.predict(sample.features) == sample.label
            for sample in samples
        )

        return {
            "accuracy": correct / len(samples),
            "loss": self.loss(samples),
            "samples": len(samples)
        }

    def save(self, path: str | None = None):
        destination = Path(path or self.config.model_path)

        payload = {
            "format_version": 1,
            "model_type": "two_qubit_variational_classifier",
            "config": asdict(self.config),
            "parameters": self.parameters,
            "loss_history": self.loss_history
        }

        destination.write_text(
            json.dumps(payload, indent=2),
            encoding="utf-8"
        )

        LOGGER.info("Model saved to %s", destination)

    @classmethod
    def load(cls, path: str):
        payload = json.loads(Path(path).read_text(encoding="utf-8"))

        if payload.get("format_version") != 1:
            raise ValueError("Unsupported model format.")

        config = QMLConfig(**payload["config"])
        model = cls(config)

        parameters = payload["parameters"]

        if len(parameters) != config.parameter_count:
            raise ValueError("Invalid parameter count.")

        if not all(math.isfinite(float(p)) for p in parameters):
            raise ValueError("Model contains non-finite parameters.")

        model.parameters = [float(p) for p in parameters]
        model.loss_history = payload.get("loss_history", [])

        return model


# ============================================================
# End-to-End Workflow
# ============================================================

def main():
    config = QMLConfig()

    training_data = Dataset.xor_dataset()

    model = QuantumClassifier(config)

    LOGGER.info("Starting quantum machine learning workflow.")

    model.train(training_data)

    metrics = model.evaluate(training_data)

    print("\nMODEL EVALUATION")
    print(json.dumps(metrics, indent=2))

    print("\nPREDICTIONS")

    for sample in training_data:
        probability = model.predict_probability(sample.features)

        print({
            "features": sample.features,
            "actual": sample.label,
            "predicted": model.predict(sample.features),
            "probability": round(probability, 5)
        })

    model.save()

    restored_model = QuantumClassifier.load(config.model_path)

    assert restored_model.evaluate(training_data)["accuracy"] == metrics["accuracy"]

    print("\nMODEL RESTORATION VERIFIED")

    # Edge-case validation.
    try:
        Dataset.validate([Sample((1.5, 0.0), 0)])
    except ValueError as error:
        LOGGER.info("Expected validation error: %s", error)

    print("\nEND-TO-END QML EXECUTION COMPLETED")


if __name__ == "__main__":
    main()
