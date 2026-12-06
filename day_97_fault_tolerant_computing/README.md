# Fractional Knapsack and 0/1 Knapsack

## 1. Problem Definition

The knapsack problem is an optimization problem involving a collection of items and a container with a fixed capacity.

Every item has two attributes:

- Weight: the amount of capacity consumed.
- Value: the benefit obtained by selecting the item.

The objective is to maximize total selected value without exceeding the available capacity.

Let:

- \(n\) represent the number of items.
- \(w_i\) represent the weight of item \(i\).
- \(v_i\) represent the value of item \(i\).
- \(W\) represent the maximum capacity.
- \(x_i\) represent the selection proportion of item \(i\).

The general optimization objective is:

\[
\max \sum_{i=1}^{n}v_ix_i
\]

Subject to:

\[
\sum_{i=1}^{n}w_ix_i\leq W
\]

The permissible values of \(x_i\) determine which knapsack problem is being solved.

## 2. Value-to-Weight Ratio

The value-to-weight ratio measures the value obtained from each unit of weight.

\[
R_i=\frac{v_i}{w_i}
\]

A higher ratio indicates that an item provides more value for each unit of available capacity.

Consider the following inventory:

| Item | Weight | Value | Value-to-weight ratio |
|---|---:|---:|---:|
| Gold | 10 | 60 | 6.00 |
| Silver | 20 | 100 | 5.00 |
| Bronze | 30 | 120 | 4.00 |

The greedy ordering is:

1. Gold
2. Silver
3. Bronze

This ordering is the central mechanism of the fractional knapsack algorithm.

The ratio is calculated from the original item weight and value. Selecting part of an item does not change its original ratio.

## 3. Fractional Knapsack

Fractional knapsack permits an item to be selected partially.

The selection variable satisfies:

\[
0\leq x_i\leq 1
\]

An item can be:

- Completely selected.
- Partially selected.
- Completely rejected.

The algorithm processes items in descending value-to-weight ratio.

For every item:

1. Calculate its value-to-weight ratio.
2. Sort the inventory by descending ratio.
3. Calculate the remaining capacity.
4. Select the complete item if it fits.
5. Otherwise, select the maximum available fraction.
6. Stop when capacity is exhausted or no useful items remain.

The selected fraction is:

\[
x_i=\min\left(1,\frac{W_{\text{remaining}}}{w_i}\right)
\]

The selected weight is:

\[
w_i'=w_ix_i
\]

The selected value is:

\[
v_i'=v_ix_i
\]

### Worked example

Assume:

\[
W=50
\]

The available inventory is:

| Item | Weight | Value | Ratio |
|---|---:|---:|---:|
| Gold | 10 | 60 | 6 |
| Silver | 20 | 100 | 5 |
| Bronze | 30 | 120 | 4 |

**First selection: Gold**

Gold is selected completely.

- Selected weight: 10
- Selected value: 60
- Remaining capacity: 40

**Second selection: Silver**

Silver is selected completely.

- Selected weight: 20
- Selected value: 100
- Remaining capacity: 20

**Third selection: Bronze**

Only 20 units of capacity remain.

The selected fraction is:

\[
x=\frac{20}{30}=\frac{2}{3}
\]

The selected value is:

\[
120\times\frac{2}{3}=80
\]

The final allocation is:

| Item | Original weight | Selected weight | Fraction | Selected value |
|---|---:|---:|---:|---:|
| Gold | 10 | 10 | 100% | 60 |
| Silver | 20 | 20 | 100% | 100 |
| Bronze | 30 | 20 | 66.67% | 80 |
| **Total** | **60** | **50** | | **240** |

The maximum achievable value is:

\[
\boxed{240}
\]

## 4. Greedy Algorithm

A greedy algorithm makes the best available local decision at each step.

For fractional knapsack, the local decision is to select the item with the highest remaining value-to-weight ratio.

The greedy approach is optimal because items are divisible and each unit of weight contributes a constant value within its item.

Suppose an allocation contains weight from a lower-ratio item while a higher-ratio item remains partially unselected.

Replacing some lower-ratio weight with the same amount of higher-ratio weight cannot decrease the total value.

Repeated exchanges produce an allocation ordered by descending ratio.

This establishes the optimality of the greedy strategy for the fractional problem.

### Algorithm complexity

Let \(n\) represent the number of available items.

| Operation | Time complexity |
|---|---|
| Calculate ratios | \(O(n)\) |
| Sort items | \(O(n\log n)\) |
| Allocate capacity | \(O(n)\) |
| Total | \(O(n\log n)\) |

The sorting operation dominates the total running time.

Auxiliary storage is \(O(n)\) when a separate sorted collection and allocation results are maintained.

## 5. Comparison with 0/1 Knapsack

The 0/1 knapsack problem does not permit fractional selection.

Its selection variable satisfies:

\[
x_i\in\{0,1\}
\]

Each item must be either completely selected or completely rejected.

For the same inventory and capacity of 50:

- Gold: weight 10, value 60.
- Silver: weight 20, value 100.
- Bronze: weight 30, value 120.

Selecting Gold and Bronze gives:

\[
10+30=40
\]

\[
60+120=180
\]

Selecting Silver and Bronze gives:

\[
20+30=50
\]

\[
100+120=220
\]

The optimal 0/1 result is therefore 220.

| Property | Fractional knapsack | 0/1 knapsack |
|---|---|---|
| Item selection | Partial or complete | Complete or rejected |
| Selection variable | \(0\leq x_i\leq1\) | \(x_i\in\{0,1\}\) |
| Standard optimal approach | Greedy | Dynamic programming |
| Ratio ordering | Optimal | Not generally optimal |
| Complexity | \(O(n\log n)\) | \(O(nW)\) |
| Problem category | Continuous optimization | Combinatorial optimization |
| Typical difficulty | Polynomial-time | NP-hard |
| Capacity utilization | Can fill capacity exactly | May leave unused capacity |

The dynamic programming solution for 0/1 knapsack uses the recurrence:

\[
DP[i][c]=
\max
\begin{cases}
DP[i-1][c]\\
v_i+DP[i-1][c-w_i]
\end{cases}
\]

The second option is considered only when \(w_i\leq c\).

A one-dimensional implementation can reduce the memory requirement to \(O(W)\), provided capacities are processed in descending order.

The implementations use integer weight units with three decimal places for dynamic programming. This avoids using floating-point numbers as array indices.

The \(O(nW)\) complexity is pseudopolynomial because it depends on the numerical capacity, not merely on the number of bits required to represent that capacity.

## 6. Why Greedy Ratio Ordering Does Not Solve 0/1 Knapsack

Consider:

| Item | Weight | Value | Ratio |
|---|---:|---:|---:|
| A | 10 | 60 | 6 |
| B | 20 | 100 | 5 |
| C | 30 | 120 | 4 |

Capacity:

\[
W=50
\]

The greedy ratio ordering selects A first and B second.

Only 20 units remain, so C cannot be selected.

The resulting value is:

\[
60+100=160
\]

The optimal 0/1 selection is B and C:

\[
100+120=220
\]

The greedy solution is not optimal.

The reason is that an entire item must be accepted or rejected. A locally attractive item can prevent a better combination of complete items.

## 7. Repository Implementation Structure

The six deliverables use different engineering approaches to implement the same mathematical problem.

| File | Implementation responsibility |
|---|---|
| Python | Object-oriented simulation, greedy optimization, dynamic programming and tests |
| JavaScript | Event-driven inventory processing and asynchronous execution |
| C++17 | Efficient optimization engine using STL containers and algorithms |
| Java 17 | Enterprise-oriented strategy pattern and immutable result models |
| PostgreSQL | Inventory persistence, allocation constraints, snapshots and reporting |
| README.md | Mathematical concepts, algorithm behavior and implementation comparison |

## 8. Python Implementation

The Python program uses the following domain structures:

- `Item`: immutable inventory record.
- `Selection`: selected quantity and value.
- `KnapsackResult`: complete optimization result.
- `SelectionMode`: optimization mode.
- `KnapsackSolver`: optimization algorithms.

The `fractional()` method sorts inventory by descending value-to-weight ratio.

The `zero_one()` method uses dynamic programming and reconstructs the selected items through a decision matrix.

The result structure contains:

- Optimization mode.
- Original capacity.
- Selected weight.
- Total value.
- Remaining capacity.
- Selected item fractions.
- Number of evaluated items.

The script also includes JSON inventory loading, JSON result export and assertion-based tests.

Run the program with:

`python fractional_knapsack.py`

Run the tests with:

`python fractional_knapsack.py --test`

The optional JSON input must contain a numeric capacity and an array of items with `item_id`, `name`, `weight` and `value` fields.

## 9. JavaScript Implementation

The JavaScript program uses an event-driven architecture.

Its primary components are:

- `Item`: validates and freezes inventory records.
- `Inventory`: manages inventory through a private `Map`.
- `FractionalKnapsackEngine`: performs both optimization methods.
- `OptimizationApplication`: coordinates processing and event handling.

The application emits events for:

- Inventory changes.
- Item allocation.
- Optimization completion.

The asynchronous application boundary uses a Promise-based execution flow.

The fractional algorithm uses JavaScript sorting and immutable allocation records.

The 0/1 implementation uses typed arrays for dynamic programming and selection reconstruction.

Run the program with:

`node fractional_knapsack.js`

Export results with:

`node fractional_knapsack.js --json`

The implementation uses Node.js standard-library modules and does not require external npm packages.

## 10. C++17 Implementation

The C++ program separates mathematical operations from presentation.

Its domain structures include:

- `Item`
- `Allocation`
- `Result`
- `SelectionMode`

The `KnapsackEngine` class implements two independent optimization methods.

The fractional implementation uses:

- `std::sort`
- A ratio-based comparison function.
- Sequential capacity allocation.
- Vector-based allocation records.

The 0/1 implementation uses:

- A dynamic programming array.
- A decision matrix.
- Reverse traversal for solution reconstruction.

The implementation validates:

- Positive finite weights.
- Non-negative finite values.
- Unique item identifiers.
- Non-negative finite capacity.
- Supported decimal precision.
- Dynamic programming capacity limits.

Compile using:

`g++ -std=c++17 -O2 fractional_knapsack.cpp -o fractional_knapsack`

Execute using:

`./fractional_knapsack`

The program uses standard C++17 facilities without external libraries.

## 11. Java 17 Implementation

The Java implementation models the problem through separate domain and service classes.

Its design uses:

- Records for immutable data.
- Enums for optimization modes.
- Interfaces for optimization strategies.
- Concrete strategy classes for both algorithms.
- An inventory service for duplicate detection.
- An optimization service for execution and comparison.

The `OptimizationStrategy` interface separates the optimization contract from the implementation.

`FractionalStrategy` performs greedy allocation.

`ZeroOneStrategy` performs dynamic programming.

`OptimizationService` executes both strategies and calculates the difference between their results.

The design permits another optimization strategy to be introduced without changing the inventory domain model.

Compile using:

`javac FractionalKnapsack.java`

Execute using:

`java FractionalKnapsack`

The implementation uses Java 17 features and standard-library classes only.

## 12. PostgreSQL Data Model

The database uses a dedicated `knapsack` schema.

Its principal entities are:

| Table | Responsibility |
|---|---|
| `inventory_items` | Original inventory records |
| `optimization_runs` | Capacity and optimization execution state |
| `run_items` | Inventory snapshots for individual runs |
| `allocations` | Selected weights, fractions and values |
| `optimization_audit` | Execution events and audit information |

### Relationships

The principal data relationship is:

Inventory Items  
→ Optimization Runs  
→ Run Items  
→ Allocations  
→ Optimization Reports

An optimization run stores its own capacity and mode.

The `run_items` table preserves the weight and value used during that particular execution. This prevents subsequent inventory modifications from changing the historical input data.

### Database integrity

The schema uses:

- Primary keys for record identification.
- Foreign keys for referential integrity.
- Unique constraints for item and run references.
- Check constraints for valid numerical ranges.
- Triggers for allocation validation.
- Triggers for aggregate capacity enforcement.
- Triggers for updating run totals.

The allocation validation trigger distinguishes fractional and 0/1 selection.

A fractional run accepts partial allocations.

A 0/1 run rejects an allocation whose selected weight is neither zero nor the complete original weight.

The aggregate capacity trigger prevents allocations from exceeding the run's capacity.

### Database procedures

`create_optimization_run()` creates an optimization record.

`snapshot_inventory()` captures active inventory and changes the run to `RUNNING`.

`execute_fractional()` processes the snapshot in descending ratio order and records allocations.

The reporting views provide optimization results and allocation counts.

### Important algorithm boundary

The PostgreSQL script implements the complete fractional greedy processing procedure.

The SQL 0/1 example demonstrates whole-item allocation and database validation. It does not claim to implement a general optimal 0/1 dynamic programming solver.

The exact 0/1 optimization algorithm is implemented in Python, JavaScript, C++17 and Java 17.

Execute the SQL script in a PostgreSQL session with permission to create schemas, tables, functions, procedures and triggers.

## 13. Practical Applications

Fractional knapsack is suitable when resources can be divided continuously.

Examples include:

- Allocating divisible raw materials.
- Loading bulk commodities.
- Distributing available storage capacity.
- Selecting divisible quantities of supplies.
- Allocating bandwidth or processing resources under linear value assumptions.

The 0/1 formulation is suitable when items cannot be divided.

Examples include:

- Selecting complete equipment units.
- Choosing indivisible cargo packages.
- Selecting complete software licenses.
- Choosing projects with fixed resource requirements.
- Selecting complete machines within a procurement budget.

The correct mathematical formulation depends on whether partial selection is physically and operationally permissible.

## 14. Edge Cases and Validation

The implementations address the following conditions:

| Condition | Expected behavior |
|---|---|
| Empty inventory | Return zero value |
| Zero capacity | Select nothing |
| Negative capacity | Reject input |
| Zero weight | Reject item |
| Negative value | Reject item |
| Duplicate item IDs | Reject inventory |
| Item heavier than capacity | Select a fraction or reject it |
| Zero-value item | Do not improve the objective |
| Capacity exactly exhausted | Stop allocation |
| Insufficient total inventory | Return unused capacity |
| Equal ratios | Apply deterministic item ordering |
| Excessive DP capacity | Reject or limit execution |

Floating-point calculations can introduce small numerical differences. The implementations use tolerances for comparisons and integer weight units for dynamic programming.

## 15. Performance and Security Considerations

### Performance

Fractional knapsack requires sorting, followed by one sequential allocation pass.

Its time complexity is:

\[
O(n\log n)
\]

The 0/1 dynamic programming implementation has:

\[
O(nW)
\]

time complexity and:

\[
O(nW)
\]

space complexity when a complete decision matrix is maintained for reconstruction.

The capacity value must be bounded in practical implementations because dynamic programming memory and processing requirements grow with the numerical capacity.

For larger problems, optimized memory layouts, sparse-state approaches, approximation algorithms or specialized optimization methods may be appropriate.

### Data integrity

The database validates allocations independently of the application.

This is important because application-level validation alone cannot prevent invalid records from being inserted by another database client.

### Concurrency

The PostgreSQL procedures use transaction boundaries and row locking for run-level capacity enforcement.

Production implementations should also consider transaction isolation, retry behavior, database privileges and execution time limits.

### Auditability

Inventory snapshots and optimization audit events provide a record of the inputs and execution results.

For reproducibility, an optimization record should retain its algorithm version, input snapshot and capacity.

## 16. Expected Demonstration Results

For the three-item example with capacity 50:

| Metric | Fractional | 0/1 |
|---|---:|---:|
| Selected weight | 50 | 50 |
| Maximum value | 240 | 220 |
| Partial selection | Yes | No |
| Optimization technique | Greedy | Dynamic programming |

The value difference is:

\[
240-220=20
\]

The fractional solution achieves a value 20 units greater because it can select two-thirds of the Bronze item.

This difference is a consequence of the selection constraints, not a failure of the 0/1 algorithm.

The fractional greedy method is optimal for divisible items under the stated assumptions. The 0/1 problem requires a method that considers combinations of complete items.
