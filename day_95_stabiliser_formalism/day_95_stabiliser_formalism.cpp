#include <algorithm>
#include <cstdint>
#include <exception>
#include <iostream>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;

/*
 * Stabilizer Formalism: C++17 Clifford simulation engine.
 *
 * Pauli convention:
 *     P(x,z) = i^phase X^x Z^z
 *
 * Implements:
 * - Binary symplectic algebra
 * - Hermitian stabilizer generators
 * - Clifford conjugation
 * - H, S, S-dagger and CNOT
 * - Measurement and eigenvalue determination
 * - Bell and GHZ state verification
 *
 * Complexity:
 * - Symplectic product: O(n)
 * - Generator validation: O(n^3)
 * - Clifford operation: O(n^2)
 * - Deterministic measurement: O(2^n * n^2)
 */

class StabilizerException : public runtime_error {
public:
    explicit StabilizerException(const string& message)
        : runtime_error(message) {}
};

struct Pauli {
    vector<int> x;
    vector<int> z;
    int phase = 0;

    Pauli(vector<int> xValues, vector<int> zValues, int p = 0)
        : x(move(xValues)), z(move(zValues)), phase(p) {
        if (x.empty() || x.size() != z.size()) {
            throw StabilizerException("Invalid Pauli dimensions.");
        }

        if (phase < 0 || phase > 3) {
            throw StabilizerException("Invalid phase.");
        }

        for (int bit : x) {
            if (bit != 0 && bit != 1) {
                throw StabilizerException("X vector must be binary.");
            }
        }

        for (int bit : z) {
            if (bit != 0 && bit != 1) {
                throw StabilizerException("Z vector must be binary.");
            }
        }
    }

    size_t size() const {
        return x.size();
    }

    Pauli multiply(const Pauli& other) const {
        check(other);

        int cross = 0;

        for (size_t i = 0; i < size(); ++i) {
            cross += z[i] * other.x[i];
        }

        vector<int> nx(size()), nz(size());

        for (size_t i = 0; i < size(); ++i) {
            nx[i] = x[i] ^ other.x[i];
            nz[i] = z[i] ^ other.z[i];
        }

        return Pauli(
            move(nx),
            move(nz),
            (phase + other.phase + 2 * cross) % 4
        );
    }

    int symplecticProduct(const Pauli& other) const {
        check(other);

        int result = 0;

        for (size_t i = 0; i < size(); ++i) {
            result ^= (
                (x[i] & other.z[i]) ^
                (z[i] & other.x[i])
            );
        }

        return result;
    }

    bool commutesWith(const Pauli& other) const {
        return symplecticProduct(other) == 0;
    }

    string label() const {
        string result = {"+" , "+i", "-", "-i"}[phase];

        for (size_t i = 0; i < size(); ++i) {
            if (x[i] == 0 && z[i] == 0) result += "I";
            else if (x[i] == 1 && z[i] == 0) result += "X";
            else if (x[i] == 0 && z[i] == 1) result += "Z";
            else result += "Y";
        }

        return result;
    }

private:
    void check(const Pauli& other) const {
        if (size() != other.size()) {
            throw StabilizerException("Pauli dimensions differ.");
        }
    }
};

Pauli identity(int n) {
    return Pauli(vector<int>(n, 0), vector<int>(n, 0));
}

Pauli singlePauli(int n, int q, char operation) {
    if (q < 0 || q >= n) {
        throw StabilizerException("Invalid qubit index.");
    }

    vector<int> x(n, 0), z(n, 0);
    int phase = 0;

    switch (operation) {
        case 'I':
            break;
        case 'X':
            x[q] = 1;
            break;
        case 'Z':
            z[q] = 1;
            break;
        case 'Y':
            x[q] = z[q] = 1;
            phase = 1;
            break;
        default:
            throw StabilizerException("Unknown Pauli operator.");
    }

    return Pauli(move(x), move(z), phase);
}

int binaryRank(vector<vector<int>> matrix) {
    if (matrix.empty()) return 0;

    const size_t columns = matrix.front().size();

    for (const auto& row : matrix) {
        if (row.size() != columns) {
            throw StabilizerException("Nonrectangular binary matrix.");
        }
    }

    int rank = 0;

    for (size_t col = 0; col < columns; ++col) {
        int pivot = rank;

        while (
            pivot < static_cast<int>(matrix.size()) &&
            matrix[pivot][col] == 0
        ) {
            ++pivot;
        }

        if (pivot == static_cast<int>(matrix.size())) continue;

        swap(matrix[pivot], matrix[rank]);

        for (size_t row = 0; row < matrix.size(); ++row) {
            if (static_cast<int>(row) != rank && matrix[row][col]) {
                for (size_t j = 0; j < columns; ++j) {
                    matrix[row][j] ^= matrix[rank][j];
                }
            }
        }

        ++rank;

        if (rank == static_cast<int>(matrix.size())) break;
    }

    return rank;
}

class StabilizerState {
private:
    int n;
    vector<Pauli> generators;
    mt19937 randomEngine;

    void checkQubit(int q) const {
        if (q < 0 || q >= n) {
            throw StabilizerException("Qubit outside circuit.");
        }
    }

    void conjugate(const vector<Pauli>& mapping) {
        vector<Pauli> transformed;

        for (const Pauli& generator : generators) {
            Pauli result(
                vector<int>(n, 0),
                vector<int>(n, 0),
                generator.phase
            );

            for (int q = 0; q < n; ++q) {
                if (generator.x[q]) {
                    result = result.multiply(mapping[q]);
                }
            }

            for (int q = 0; q < n; ++q) {
                if (generator.z[q]) {
                    result = result.multiply(mapping[n + q]);
                }
            }

            transformed.push_back(move(result));
        }

        generators = move(transformed);
        validate();
    }

    int deterministicMeasurement(const Pauli& target) const {
        const uint64_t combinations = uint64_t{1} << n;

        for (uint64_t mask = 0; mask < combinations; ++mask) {
            Pauli product = identity(n);

            for (int i = 0; i < n; ++i) {
                if (mask & (uint64_t{1} << i)) {
                    product = product.multiply(generators[i]);
                }
            }

            if (product.x == target.x && product.z == target.z) {
                if (product.phase == 0) return 0;
                if (product.phase == 2) return 1;
            }
        }

        throw StabilizerException("Measurement eigenvalue not found.");
    }

public:
    explicit StabilizerState(int qubits, uint32_t seed = 42)
        : n(qubits), randomEngine(seed) {
        if (n < 1 || n > 20) {
            throw StabilizerException("Qubit count must be 1 through 20.");
        }

        for (int q = 0; q < n; ++q) {
            generators.push_back(singlePauli(n, q, 'Z'));
        }

        validate();
    }

    void validate() const {
        if (static_cast<int>(generators.size()) != n) {
            throw StabilizerException("Incorrect generator count.");
        }

        vector<vector<int>> matrix;

        for (int i = 0; i < n; ++i) {
            const auto& generator = generators[i];

            if (
                static_cast<int>(generator.size()) != n ||
                (generator.phase != 0 && generator.phase != 2)
            ) {
                throw StabilizerException("Invalid Hermitian generator.");
            }

            vector<int> row = generator.x;
            row.insert(row.end(), generator.z.begin(), generator.z.end());
            matrix.push_back(move(row));

            for (int j = i + 1; j < n; ++j) {
                if (!generator.commutesWith(generators[j])) {
                    throw StabilizerException("Noncommuting generators.");
                }
            }
        }

        if (binaryRank(matrix) != n) {
            throw StabilizerException("Dependent stabilizer generators.");
        }
    }

    void h(int q) {
        checkQubit(q);

        vector<Pauli> mapping(2 * n, identity(n));

        for (int i = 0; i < n; ++i) {
            mapping[i] = singlePauli(n, i, i == q ? 'Z' : 'X');
            mapping[n + i] = singlePauli(n, i, i == q ? 'X' : 'Z');
        }

        conjugate(mapping);
    }

    void s(int q, bool inverse = false) {
        checkQubit(q);

        vector<Pauli> mapping(2 * n, identity(n));

        for (int i = 0; i < n; ++i) {
            mapping[i] = singlePauli(
                n, i, i == q ? 'Y' : 'X'
            );

            if (i == q && inverse) {
                mapping[i].phase = 3;
            }

            mapping[n + i] = singlePauli(n, i, 'Z');
        }

        conjugate(mapping);
    }

    void cnot(int control, int target) {
        checkQubit(control);
        checkQubit(target);

        if (control == target) {
            throw StabilizerException("CNOT qubits must differ.");
        }

        vector<Pauli> mapping(2 * n, identity(n));

        for (int i = 0; i < n; ++i) {
            vector<int> x(n, 0), z(n, 0);

            x[i] = 1;
            if (i == control) x[target] = 1;

            mapping[i] = Pauli(x, vector<int>(n, 0));

            z[i] = 1;
            if (i == target) z[control] = 1;

            mapping[n + i] = Pauli(vector<int>(n, 0), z);
        }

        conjugate(mapping);
    }

    int measureZ(int q) {
        checkQubit(q);

        Pauli observable = singlePauli(n, q, 'Z');

        int pivot = -1;

        for (int i = 0; i < n; ++i) {
            if (!generators[i].commutesWith(observable)) {
                pivot = i;
                break;
            }
        }

        if (pivot == -1) {
            return deterministicMeasurement(observable);
        }

        uniform_int_distribution<int> distribution(0, 1);
        int outcome = distribution(randomEngine);

        Pauli pivotGenerator = generators[pivot];

        for (int i = 0; i < n; ++i) {
            if (i != pivot &&
                !generators[i].commutesWith(observable)) {
                generators[i] = generators[i].multiply(pivotGenerator);
            }
        }

        generators[pivot] = Pauli(
            observable.x,
            observable.z,
            outcome ? 2 : 0
        );

        validate();
        return outcome;
    }

    string measureAll() {
        string result;

        for (int q = 0; q < n; ++q) {
            result += to_string(measureZ(q));
        }

        return result;
    }

    void display() const {
        for (const auto& generator : generators) {
            cout << "  " << generator.label() << '\n';
        }
    }

    int qubits() const {
        return n;
    }
};

class CliffordCircuit {
private:
    StabilizerState state;

public:
    explicit CliffordCircuit(int n, uint32_t seed = 42)
        : state(n, seed) {}

    CliffordCircuit& H(int q) {
        state.h(q);
        return *this;
    }

    CliffordCircuit& S(int q) {
        state.s(q);
        return *this;
    }

    CliffordCircuit& SDG(int q) {
        state.s(q, true);
        return *this;
    }

    CliffordCircuit& CNOT(int control, int target) {
        state.cnot(control, target);
        return *this;
    }

    string measure() {
        return state.measureAll();
    }

    const StabilizerState& getState() const {
        return state;
    }
};

void verifyBell() {
    set<string> outcomes;

    for (uint32_t seed = 0; seed < 100; ++seed) {
        CliffordCircuit circuit(2, seed);

        circuit.H(0).CNOT(0, 1);

        outcomes.insert(circuit.measure());
    }

    for (const string& result : outcomes) {
        if (result != "00" && result != "11") {
            throw StabilizerException("Bell correlation violated.");
        }
    }

    if (outcomes.size() != 2) {
        throw StabilizerException("Expected both Bell outcomes.");
    }

    cout << "Bell outcomes: ";

    for (const auto& outcome : outcomes) {
        cout << outcome << ' ';
    }

    cout << '\n';
}

void verifyGHZ() {
    set<string> outcomes;

    for (uint32_t seed = 0; seed < 100; ++seed) {
        CliffordCircuit circuit(3, seed);

        circuit.H(0)
               .CNOT(0, 1)
               .CNOT(0, 2);

        outcomes.insert(circuit.measure());
    }

    for (const string& result : outcomes) {
        if (result != "000" && result != "111") {
            throw StabilizerException("GHZ correlation violated.");
        }
    }

    cout << "GHZ outcomes: ";

    for (const auto& outcome : outcomes) {
        cout << outcome << ' ';
    }

    cout << '\n';
}

int main() {
    try {
        cout << "STABILIZER FORMALISM\n";
        cout << "====================\n";

        Pauli x = singlePauli(1, 0, 'X');
        Pauli z = singlePauli(1, 0, 'Z');

        cout << "X-Z symplectic product: "
             << x.symplecticProduct(z) << '\n';

        CliffordCircuit bell(2, 7);
        bell.H(0).CNOT(0, 1);

        cout << "\nBell stabilizer generators:\n";
        bell.getState().display();

        verifyBell();

        cout << "\nGHZ experiment:\n";
        verifyGHZ();

        CliffordCircuit phase(1);
        phase.H(0).S(0);

        cout << "\nH followed by S generators:\n";
        phase.getState().display();

        try {
            CliffordCircuit invalid(2);
            invalid.CNOT(0, 0);
        } catch (const StabilizerException& error) {
            cout << "\nExpected validation failure: "
                 << error.what() << '\n';
        }

        cout << "\nAll verification tests passed.\n";
        return 0;

    } catch (const exception& error) {
        cerr << "Simulation failure: " << error.what() << '\n';
        return 1;
    }
}
