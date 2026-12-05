#include <algorithm>
#include <cstdint>
#include <exception>
#include <functional>
#include <iostream>
#include <limits>
#include <map>
#include <queue>
#include <random>
#include <set>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

/*
 * Surface Code Quantum Error Correction Engine
 *
 * C++17 implementation of a periodic toric-code architecture.
 *
 * Features:
 * - Explicit stabilizer and logical-operator representation
 * - X/Z Pauli error tracking
 * - Syndrome measurement
 * - Shortest-path construction
 * - Exact minimum-weight defect matching
 * - Correction application
 * - Logical failure evaluation
 * - Repository-independent experimental reporting
 */

using Qubit = int;
using Vertex = int;

enum class Pauli {
    X,
    Z
};

struct Edge {
    Vertex destination;
    Qubit qubit;
};

struct Syndrome {
    Pauli error_type;
    std::vector<Vertex> defects;
};

struct ExperimentResult {
    int round;
    int x_defects;
    int z_defects;
    int corrections;
    bool logical_failure;
};

class ToricCode {
private:
    int distance_;
    int vertex_count_;
    int qubit_count_;

    std::vector<std::set<Qubit>> x_checks_;
    std::vector<std::set<Qubit>> z_checks_;

    std::set<Qubit> logical_x_;
    std::set<Qubit> logical_z_;

    using Graph = std::vector<std::vector<Edge>>;

    Vertex vertex(int x, int y) const {
        const int L = distance_;
        x = (x % L + L) % L;
        y = (y % L + L) % L;
        return y * L + x;
    }

    Qubit horizontal(int x, int y) const {
        return vertex(x, y);
    }

    Qubit vertical(int x, int y) const {
        return vertex(x, y) + vertex_count_;
    }

    void build_checks() {
        for (int y = 0; y < distance_; ++y) {
            for (int x = 0; x < distance_; ++x) {
                x_checks_.push_back({
                    horizontal(x, y),
                    horizontal(x - 1, y),
                    vertical(x, y),
                    vertical(x, y - 1)
                });

                z_checks_.push_back({
                    horizontal(x, y),
                    horizontal(x, y + 1),
                    vertical(x, y),
                    vertical(x + 1, y)
                });
            }
        }
    }

    void validate_commutation() const {
        for (const auto& x_check : x_checks_) {
            for (const auto& z_check : z_checks_) {
                int overlap = 0;

                for (Qubit q : x_check) {
                    if (z_check.count(q)) {
                        ++overlap;
                    }
                }

                if (overlap % 2 != 0) {
                    throw std::logic_error(
                        "Stabilizer commutation violation."
                    );
                }
            }
        }
    }

    Graph build_graph(Pauli type) const {
        Graph graph(vertex_count_);

        for (int y = 0; y < distance_; ++y) {
            for (int x = 0; x < distance_; ++x) {
                Vertex current = vertex(x, y);
                Vertex right = vertex(x + 1, y);
                Vertex down = vertex(x, y + 1);

                Qubit right_edge =
                    type == Pauli::Z
                        ? horizontal(x, y)
                        : vertical(x + 1, y);

                Qubit down_edge =
                    type == Pauli::Z
                        ? vertical(x, y)
                        : horizontal(x, y + 1);

                graph[current].push_back({right, right_edge});
                graph[right].push_back({current, right_edge});

                graph[current].push_back({down, down_edge});
                graph[down].push_back({current, down_edge});
            }
        }

        return graph;
    }

    std::vector<Qubit> shortest_path(
        Vertex start,
        Vertex target,
        const Graph& graph
    ) const {
        std::vector<int> parent(vertex_count_, -1);
        std::vector<int> parent_edge(vertex_count_, -1);

        std::queue<Vertex> pending;
        pending.push(start);
        parent[start] = start;

        while (!pending.empty()) {
            Vertex current = pending.front();
            pending.pop();

            if (current == target) {
                break;
            }

            for (const Edge& edge : graph[current]) {
                if (parent[edge.destination] != -1) {
                    continue;
                }

                parent[edge.destination] = current;
                parent_edge[edge.destination] = edge.qubit;
                pending.push(edge.destination);
            }
        }

        if (parent[target] == -1) {
            throw std::runtime_error("No correction path found.");
        }

        std::vector<Qubit> path;
        Vertex current = target;

        while (current != start) {
            path.push_back(parent_edge[current]);
            current = parent[current];
        }

        return path;
    }

    using Pair = std::pair<int, int>;

    struct Matching {
        int cost;
        std::vector<Pair> pairs;
    };

    Matching minimum_matching(
        const std::vector<std::vector<int>>& costs,
        std::uint64_t mask,
        std::unordered_map<std::uint64_t, Matching>& memo
    ) const {
        if (mask == 0) {
            return {0, {}};
        }

        auto found = memo.find(mask);

        if (found != memo.end()) {
            return found->second;
        }

        int n = static_cast<int>(costs.size());

        int first = 0;

        while (!(mask & (std::uint64_t{1} << first))) {
            ++first;
        }

        std::uint64_t remaining =
            mask & ~(std::uint64_t{1} << first);

        Matching best{
            std::numeric_limits<int>::max(),
            {}
        };

        for (int second = first + 1; second < n; ++second) {
            std::uint64_t bit =
                std::uint64_t{1} << second;

            if (!(remaining & bit)) {
                continue;
            }

            Matching candidate = minimum_matching(
                costs,
                remaining & ~bit,
                memo
            );

            candidate.cost += costs[first][second];
            candidate.pairs.push_back({first, second});

            if (candidate.cost < best.cost) {
                best = std::move(candidate);
            }
        }

        memo.emplace(mask, best);
        return best;
    }

public:
    explicit ToricCode(int distance)
        : distance_(distance),
          vertex_count_(distance * distance),
          qubit_count_(2 * distance * distance) {

        if (distance < 3 || distance > 15) {
            throw std::invalid_argument(
                "Distance must be between 3 and 15."
            );
        }

        build_checks();
        validate_commutation();

        for (int x = 0; x < distance_; ++x) {
            logical_x_.insert(horizontal(x, 0));
        }

        for (int y = 0; y < distance_; ++y) {
            logical_z_.insert(vertical(0, y));
        }
    }

    int distance() const {
        return distance_;
    }

    int qubit_count() const {
        return qubit_count_;
    }

    int x_stabilizer_count() const {
        return static_cast<int>(x_checks_.size());
    }

    int z_stabilizer_count() const {
        return static_cast<int>(z_checks_.size());
    }

    Syndrome measure_x(
        const std::set<Qubit>& z_errors
    ) const {
        Syndrome syndrome{Pauli::Z, {}};

        for (std::size_t i = 0; i < x_checks_.size(); ++i) {
            int parity = 0;

            for (Qubit q : x_checks_[i]) {
                parity ^= z_errors.count(q);
            }

            if (parity) {
                syndrome.defects.push_back(
                    static_cast<Vertex>(i)
                );
            }
        }

        return syndrome;
    }

    Syndrome measure_z(
        const std::set<Qubit>& x_errors
    ) const {
        Syndrome syndrome{Pauli::X, {}};

        for (std::size_t i = 0; i < z_checks_.size(); ++i) {
            int parity = 0;

            for (Qubit q : z_checks_[i]) {
                parity ^= x_errors.count(q);
            }

            if (parity) {
                syndrome.defects.push_back(
                    static_cast<Vertex>(i)
                );
            }
        }

        return syndrome;
    }

    std::set<Qubit> decode(const Syndrome& syndrome) const {
        const auto& defects = syndrome.defects;

        if (defects.empty()) {
            return {};
        }

        if (defects.size() % 2 != 0) {
            throw std::invalid_argument(
                "Periodic syndrome must have even parity."
            );
        }

        if (defects.size() > 62) {
            throw std::invalid_argument(
                "Exact matching supports at most 62 defects."
            );
        }

        Graph graph = build_graph(syndrome.error_type);

        const int n = static_cast<int>(defects.size());

        std::vector<std::vector<int>> costs(
            n, std::vector<int>(n, 0)
        );

        std::map<Pair, std::vector<Qubit>> paths;

        for (int i = 0; i < n; ++i) {
            for (int j = i + 1; j < n; ++j) {
                auto path = shortest_path(
                    defects[i],
                    defects[j],
                    graph
                );

                costs[i][j] = static_cast<int>(path.size());
                costs[j][i] = costs[i][j];

                paths[{i, j}] = std::move(path);
            }
        }

        std::unordered_map<std::uint64_t, Matching> memo;

        std::uint64_t mask =
            (std::uint64_t{1} << n) - 1;

        Matching matching = minimum_matching(
            costs, mask, memo
        );

        std::set<Qubit> correction;

        for (const Pair& pair : matching.pairs) {
            for (Qubit q : paths.at(pair)) {
                auto found = correction.find(q);

                if (found == correction.end()) {
                    correction.insert(q);
                } else {
                    correction.erase(found);
                }
            }
        }

        return correction;
    }

    static void apply_correction(
        std::set<Qubit>& errors,
        const std::set<Qubit>& correction
    ) {
        for (Qubit q : correction) {
            auto found = errors.find(q);

            if (found == errors.end()) {
                errors.insert(q);
            } else {
                errors.erase(found);
            }
        }
    }

    bool logical_failure(
        const std::set<Qubit>& x_errors,
        const std::set<Qubit>& z_errors
    ) const {
        int x_parity = 0;
        int z_parity = 0;

        for (Qubit q : x_errors) {
            x_parity ^= logical_z_.count(q);
        }

        for (Qubit q : z_errors) {
            z_parity ^= logical_x_.count(q);
        }

        return x_parity || z_parity;
    }
};

class QuantumErrorExperiment {
private:
    ToricCode code_;
    double probability_;
    std::mt19937_64 random_;
    std::bernoulli_distribution noise_;

public:
    QuantumErrorExperiment(
        int distance,
        double probability,
        std::uint64_t seed
    )
        : code_(distance),
          probability_(probability),
          random_(seed),
          noise_(probability) {

        if (probability < 0.0 || probability > 1.0) {
            throw std::invalid_argument(
                "Invalid physical error probability."
            );
        }
    }

    ExperimentResult run_round(int round) {
        std::set<Qubit> x_errors;
        std::set<Qubit> z_errors;

        for (int q = 0; q < code_.qubit_count(); ++q) {
            if (noise_(random_)) {
                x_errors.insert(q);
            }

            if (noise_(random_)) {
                z_errors.insert(q);
            }
        }

        Syndrome x_syndrome = code_.measure_x(z_errors);
        Syndrome z_syndrome = code_.measure_z(x_errors);

        auto x_correction = code_.decode(z_syndrome);
        auto z_correction = code_.decode(x_syndrome);

        ToricCode::apply_correction(x_errors, x_correction);
        ToricCode::apply_correction(z_errors, z_correction);

        return {
            round,
            static_cast<int>(x_syndrome.defects.size()),
            static_cast<int>(z_syndrome.defects.size()),
            static_cast<int>(
                x_correction.size() + z_correction.size()
            ),
            code_.logical_failure(x_errors, z_errors)
        };
    }

    void run(int rounds) {
        if (rounds <= 0) {
            throw std::invalid_argument(
                "Round count must be positive."
            );
        }

        int failures = 0;

        std::cout
            << "\nROUND  X-DEFECTS  Z-DEFECTS  CORRECTIONS  FAILURE\n";

        for (int i = 1; i <= rounds; ++i) {
            ExperimentResult result = run_round(i);

            failures += result.logical_failure;

            std::cout
                << result.round << "      "
                << result.x_defects << "          "
                << result.z_defects << "          "
                << result.corrections << "            "
                << (result.logical_failure ? "YES" : "NO")
                << '\n';
        }

        std::cout
            << "\nLogical failure rate: "
            << static_cast<double>(failures) / rounds
            << '\n';
    }
};

void run_tests() {
    ToricCode code(3);

    if (code.qubit_count() != 18 ||
        code.x_stabilizer_count() != 9 ||
        code.z_stabilizer_count() != 9) {
        throw std::runtime_error("Lattice validation failed.");
    }

    std::set<Qubit> x_error{0};

    Syndrome syndrome = code.measure_z(x_error);

    if (syndrome.defects.size() != 2) {
        throw std::runtime_error(
            "Single-qubit X syndrome test failed."
        );
    }

    auto correction = code.decode(syndrome);

    ToricCode::apply_correction(x_error, correction);

    if (code.logical_failure(x_error, {})) {
        throw std::runtime_error(
            "Single-qubit X correction test failed."
        );
    }

    std::cout << "All C++17 validation tests passed.\n";
}

int main(int argc, char* argv[]) {
    try {
        int distance = 3;
        int rounds = 5;
        double probability = 0.08;
        std::uint64_t seed = 42;

        for (int i = 1; i < argc; ++i) {
            std::string option = argv[i];

            if (option == "--test") {
                run_tests();
                return 0;
            }

            if (i + 1 >= argc) {
                throw std::invalid_argument(
                    "Missing option value."
                );
            }

            std::string value = argv[++i];

            if (option == "--distance") {
                distance = std::stoi(value);
            } else if (option == "--rounds") {
                rounds = std::stoi(value);
            } else if (option == "--probability") {
                probability = std::stod(value);
            } else if (option == "--seed") {
                seed = std::stoull(value);
            } else {
                throw std::invalid_argument(
                    "Unknown argument: " + option
                );
            }
        }

        ToricCode code(distance);

        std::cout << "SURFACE CODE GOVERNANCE AND QEC ENGINE\n";
        std::cout << "========================================\n";
        std::cout << "Distance: " << code.distance() << '\n';
        std::cout << "Data qubits: " << code.qubit_count() << '\n';
        std::cout << "X stabilizers: "
                  << code.x_stabilizer_count() << '\n';
        std::cout << "Z stabilizers: "
                  << code.z_stabilizer_count() << '\n';
        std::cout << "Encoded logical qubits: 2\n";

        QuantumErrorExperiment experiment(
            distance,
            probability,
            seed
        );

        experiment.run(rounds);

    } catch (const std::exception& error) {
        std::cerr << "Execution error: "
                  << error.what() << '\n';
        return 1;
    }

    return 0;
}
