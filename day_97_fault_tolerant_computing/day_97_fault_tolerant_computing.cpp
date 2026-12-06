#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>
#include <unordered_set>
#include <vector>

using namespace std;

constexpr double EPSILON = 1e-9;

enum class SelectionMode {
    Fractional,
    ZeroOne
};

struct Item {
    string id;
    string name;
    double weight;
    double value;

    double ratio() const {
        return value / weight;
    }
};

struct Allocation {
    string itemId;
    string name;
    double originalWeight;
    double selectedWeight;
    double fraction;
    double selectedValue;
    double ratio;
};

struct Result {
    SelectionMode mode;
    double capacity;
    double totalWeight = 0.0;
    double totalValue = 0.0;
    double remainingCapacity = 0.0;
    vector<Allocation> allocations;
};

class KnapsackEngine {
private:
    static void validateCapacity(double capacity) {
        if (!isfinite(capacity) || capacity < 0.0) {
            throw invalid_argument(
                "Capacity must be finite and non-negative."
            );
        }
    }

    static void validateItems(const vector<Item>& items) {
        unordered_set<string> identifiers;

        for (const auto& item : items) {
            if (item.id.empty() || item.name.empty()) {
                throw invalid_argument(
                    "Item ID and name cannot be empty."
                );
            }

            if (!isfinite(item.weight) || item.weight <= 0.0) {
                throw invalid_argument(
                    "Item weight must be positive and finite."
                );
            }

            if (!isfinite(item.value) || item.value < 0.0) {
                throw invalid_argument(
                    "Item value must be non-negative and finite."
                );
            }

            if (!identifiers.insert(item.id).second) {
                throw invalid_argument(
                    "Duplicate item ID: " + item.id
                );
            }
        }
    }

public:
    Result solveFractional(
        const vector<Item>& items,
        double capacity
    ) const {
        validateCapacity(capacity);
        validateItems(items);

        vector<Item> ordered = items;

        // Greedy ordering: highest value-to-weight ratio first.
        sort(
            ordered.begin(),
            ordered.end(),
            [](const Item& a, const Item& b) {
                if (abs(a.ratio() - b.ratio()) > EPSILON) {
                    return a.ratio() > b.ratio();
                }
                return a.id < b.id;
            }
        );

        Result result{
            SelectionMode::Fractional,
            capacity,
            0.0,
            0.0,
            capacity,
            {}
        };

        for (const auto& item : ordered) {
            if (result.remainingCapacity <= EPSILON) {
                break;
            }

            const double selectedWeight = min(
                item.weight,
                result.remainingCapacity
            );

            if (selectedWeight <= 0.0) {
                continue;
            }

            const double fraction = selectedWeight / item.weight;
            const double selectedValue = item.value * fraction;

            result.allocations.push_back({
                item.id,
                item.name,
                item.weight,
                selectedWeight,
                fraction,
                selectedValue,
                item.ratio()
            });

            result.totalWeight += selectedWeight;
            result.totalValue += selectedValue;
            result.remainingCapacity -= selectedWeight;
        }

        result.remainingCapacity = max(
            0.0,
            result.remainingCapacity
        );

        return result;
    }

    Result solveZeroOne(
        const vector<Item>& items,
        double capacity
    ) const {
        validateCapacity(capacity);
        validateItems(items);

        constexpr long long PRECISION = 1000;

        const long long capacityUnits = llround(
            capacity * PRECISION
        );

        if (
            abs(
                static_cast<double>(capacityUnits) / PRECISION
                - capacity
            ) > EPSILON
        ) {
            throw invalid_argument(
                "Capacity supports at most three decimal places."
            );
        }

        vector<long long> weights;

        for (const auto& item : items) {
            const long long units = llround(
                item.weight * PRECISION
            );

            if (
                abs(
                    static_cast<double>(units) / PRECISION
                    - item.weight
                ) > EPSILON
            ) {
                throw invalid_argument(
                    "Item weight supports at most three decimal places."
                );
            }

            weights.push_back(units);
        }

        if (capacityUnits > 1000000) {
            throw length_error(
                "Capacity is too large for the DP implementation."
            );
        }

        const size_t capacitySize =
            static_cast<size_t>(capacityUnits);

        vector<double> dp(capacitySize + 1, 0.0);

        // Decision matrix supports reconstruction of selected items.
        vector<vector<bool>> decisions(
            items.size(),
            vector<bool>(capacitySize + 1, false)
        );

        for (size_t i = 0; i < items.size(); ++i) {
            const size_t weight = static_cast<size_t>(weights[i]);

            if (weight > capacitySize) {
                continue;
            }

            // Descending capacity prevents repeated item selection.
            for (
                size_t c = capacitySize + 1;
                c-- > weight;
            ) {
                const double candidate =
                    dp[c - weight] + items[i].value;

                if (candidate > dp[c] + EPSILON) {
                    dp[c] = candidate;
                    decisions[i][c] = true;
                }
            }
        }

        vector<Allocation> selected;
        size_t current = capacitySize;

        for (size_t i = items.size(); i-- > 0;) {
            if (decisions[i][current]) {
                const auto& item = items[i];

                selected.push_back({
                    item.id,
                    item.name,
                    item.weight,
                    item.weight,
                    1.0,
                    item.value,
                    item.ratio()
                });

                current -= static_cast<size_t>(weights[i]);
            }
        }

        reverse(selected.begin(), selected.end());

        Result result{
            SelectionMode::ZeroOne,
            capacity,
            0.0,
            0.0,
            capacity,
            selected
        };

        for (const auto& allocation : selected) {
            result.totalWeight += allocation.selectedWeight;
            result.totalValue += allocation.selectedValue;
        }

        result.remainingCapacity = max(
            0.0,
            capacity - result.totalWeight
        );

        return result;
    }
};

void printResult(const Result& result) {
    cout << "\n"
         << (result.mode == SelectionMode::Fractional
             ? "FRACTIONAL KNAPSACK"
             : "0/1 KNAPSACK")
         << "\n";

    cout << string(75, '-') << "\n";

    cout << fixed << setprecision(3);
    cout << "Capacity:           " << result.capacity << "\n";
    cout << "Total weight:       " << result.totalWeight << "\n";
    cout << "Total value:        " << result.totalValue << "\n";
    cout << "Remaining capacity: " << result.remainingCapacity << "\n";

    cout << "\nSelected items:\n";

    for (const auto& allocation : result.allocations) {
        cout << allocation.itemId
             << " | " << allocation.name
             << " | weight=" << allocation.selectedWeight
             << " | fraction=" << allocation.fraction * 100.0 << "%"
             << " | value=" << allocation.selectedValue
             << " | ratio=" << allocation.ratio
             << "\n";
    }

    if (result.allocations.empty()) {
        cout << "No items selected.\n";
    }
}

void runTests(const KnapsackEngine& engine) {
    const vector<Item> items = {
        {"A", "Gold", 10, 60},
        {"B", "Silver", 20, 100},
        {"C", "Bronze", 30, 120}
    };

    const auto fractional = engine.solveFractional(items, 50);
    const auto zeroOne = engine.solveZeroOne(items, 50);

    if (abs(fractional.totalValue - 240.0) > EPSILON) {
        throw runtime_error("Fractional test failed.");
    }

    if (abs(zeroOne.totalValue - 220.0) > EPSILON) {
        throw runtime_error("0/1 test failed.");
    }

    if (fractional.totalWeight > 50 + EPSILON) {
        throw runtime_error("Fractional capacity violation.");
    }

    if (zeroOne.totalWeight > 50 + EPSILON) {
        throw runtime_error("0/1 capacity violation.");
    }

    if (fractional.totalValue + EPSILON < zeroOne.totalValue) {
        throw runtime_error("Optimality comparison failed.");
    }

    if (engine.solveFractional({}, 10).totalValue != 0.0) {
        throw runtime_error("Empty inventory test failed.");
    }

    if (engine.solveFractional(items, 0).totalValue != 0.0) {
        throw runtime_error("Zero capacity test failed.");
    }

    bool invalidCaught = false;

    try {
        engine.solveFractional(
            {{"X", "Invalid", 0, 10}},
            10
        );
    } catch (const invalid_argument&) {
        invalidCaught = true;
    }

    if (!invalidCaught) {
        throw runtime_error("Invalid weight was not rejected.");
    }

    cout << "\nAll C++17 tests passed.\n";
}

int main() {
    try {
        const KnapsackEngine engine;

        // Warehouse cargo allocation scenario.
        const vector<Item> inventory = {
            {"ITEM-01", "Gold", 10, 60},
            {"ITEM-02", "Silver", 20, 100},
            {"ITEM-03", "Bronze", 30, 120},
            {"ITEM-04", "Copper", 15, 45},
            {"ITEM-05", "Platinum", 5, 40}
        };

        const double capacity = 50.0;

        const auto fractional = engine.solveFractional(
            inventory,
            capacity
        );

        const auto zeroOne = engine.solveZeroOne(
            inventory,
            capacity
        );

        printResult(fractional);
        printResult(zeroOne);

        cout << "\nOPTIMIZATION COMPARISON\n";
        cout << "Fractional advantage: "
             << fractional.totalValue - zeroOne.totalValue
             << "\n";

        cout << "Fractional solution is at least as valuable: "
             << boolalpha
             << (fractional.totalValue + EPSILON >= zeroOne.totalValue)
             << "\n";

        runTests(engine);

    } catch (const exception& error) {
        cerr << "Execution error: " << error.what() << "\n";
        return 1;
    }

    return 0;
}
