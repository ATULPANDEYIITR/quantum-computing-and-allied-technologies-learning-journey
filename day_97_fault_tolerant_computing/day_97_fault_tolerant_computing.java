import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.Objects;

/**
 * Fractional Knapsack and 0/1 Optimization.
 *
 * Enterprise scenario:
 * Warehouse management and constrained cargo allocation.
 *
 * Java version: 17
 */
public class FractionalKnapsack {

    private static final double EPSILON = 1e-9;
    private static final long PRECISION = 1000;
    private static final long MAX_CAPACITY_UNITS = 1_000_000;

    enum SelectionMode {
        FRACTIONAL,
        ZERO_ONE
    }

    record Item(
        String id,
        String name,
        double weight,
        double value
    ) {
        Item {
            if (id == null || id.isBlank()) {
                throw new IllegalArgumentException(
                    "Item ID cannot be empty."
                );
            }

            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException(
                    "Item name cannot be empty."
                );
            }

            if (!Double.isFinite(weight) || weight <= 0) {
                throw new IllegalArgumentException(
                    "Weight must be positive and finite."
                );
            }

            if (!Double.isFinite(value) || value < 0) {
                throw new IllegalArgumentException(
                    "Value must be non-negative and finite."
                );
            }
        }

        double ratio() {
            return value / weight;
        }
    }

    record Allocation(
        String itemId,
        String name,
        double originalWeight,
        double selectedWeight,
        double fraction,
        double selectedValue,
        double ratio
    ) {}

    record OptimizationResult(
        SelectionMode mode,
        double capacity,
        double totalWeight,
        double totalValue,
        double remainingCapacity,
        List<Allocation> allocations
    ) {
        OptimizationResult {
            allocations = List.copyOf(allocations);
        }
    }

    record Comparison(
        double fractionalValue,
        double zeroOneValue,
        double fractionalAdvantage,
        boolean fractionalAtLeastAsGood
    ) {}

    interface OptimizationStrategy {
        OptimizationResult optimize(
            List<Item> items,
            double capacity
        );
    }

    static final class InventoryService {

        private final List<Item> items = new ArrayList<>();
        private final Set<String> identifiers = new HashSet<>();

        public void add(Item item) {
            Objects.requireNonNull(item, "Item cannot be null.");

            if (!identifiers.add(item.id())) {
                throw new IllegalArgumentException(
                    "Duplicate item ID: " + item.id()
                );
            }

            items.add(item);
        }

        public List<Item> snapshot() {
            return List.copyOf(items);
        }

        public int size() {
            return items.size();
        }
    }

    static abstract class BaseStrategy
        implements OptimizationStrategy {

        protected void validate(
            List<Item> items,
            double capacity
        ) {
            Objects.requireNonNull(items, "Items cannot be null.");

            if (!Double.isFinite(capacity) || capacity < 0) {
                throw new IllegalArgumentException(
                    "Capacity must be finite and non-negative."
                );
            }

            Set<String> identifiers = new HashSet<>();

            for (Item item : items) {
                Objects.requireNonNull(item, "Null inventory item.");

                if (!identifiers.add(item.id())) {
                    throw new IllegalArgumentException(
                        "Duplicate item ID: " + item.id()
                    );
                }
            }
        }
    }

    static final class FractionalStrategy extends BaseStrategy {

        @Override
        public OptimizationResult optimize(
            List<Item> items,
            double capacity
        ) {
            validate(items, capacity);

            // Highest value-to-weight ratio receives priority.
            List<Item> ordered = new ArrayList<>(items);

            ordered.sort(
                Comparator.comparingDouble(Item::ratio)
                    .reversed()
                    .thenComparing(Item::id)
            );

            double remaining = capacity;
            double totalWeight = 0;
            double totalValue = 0;

            List<Allocation> allocations = new ArrayList<>();

            for (Item item : ordered) {
                if (remaining <= EPSILON) {
                    break;
                }

                double selectedWeight = Math.min(
                    item.weight(),
                    remaining
                );

                if (selectedWeight <= 0) {
                    continue;
                }

                double fraction = selectedWeight / item.weight();
                double selectedValue = item.value() * fraction;

                allocations.add(
                    new Allocation(
                        item.id(),
                        item.name(),
                        item.weight(),
                        selectedWeight,
                        fraction,
                        selectedValue,
                        item.ratio()
                    )
                );

                totalWeight += selectedWeight;
                totalValue += selectedValue;
                remaining -= selectedWeight;
            }

            return new OptimizationResult(
                SelectionMode.FRACTIONAL,
                capacity,
                totalWeight,
                totalValue,
                Math.max(0, remaining),
                allocations
            );
        }
    }

    static final class ZeroOneStrategy extends BaseStrategy {

        @Override
        public OptimizationResult optimize(
            List<Item> items,
            double capacity
        ) {
            validate(items, capacity);

            long capacityUnits = Math.round(
                capacity * PRECISION
            );

            if (
                Math.abs(
                    capacityUnits / (double) PRECISION - capacity
                ) > EPSILON
            ) {
                throw new IllegalArgumentException(
                    "Capacity supports at most three decimal places."
                );
            }

            if (capacityUnits > MAX_CAPACITY_UNITS) {
                throw new IllegalArgumentException(
                    "Capacity exceeds the configured DP limit."
                );
            }

            List<Long> weights = new ArrayList<>();

            for (Item item : items) {
                long units = Math.round(
                    item.weight() * PRECISION
                );

                if (
                    Math.abs(
                        units / (double) PRECISION - item.weight()
                    ) > EPSILON
                ) {
                    throw new IllegalArgumentException(
                        "Weight precision exceeded for " + item.id()
                    );
                }

                weights.add(units);
            }

            int limit = Math.toIntExact(capacityUnits);

            double[] dp = new double[limit + 1];

            // Decision matrix records the selected items.
            boolean[][] decisions = new boolean[items.size()][limit + 1];

            for (int i = 0; i < items.size(); i++) {
                int weight = Math.toIntExact(weights.get(i));

                if (weight > limit) {
                    continue;
                }

                // Descending capacity prevents selecting an item twice.
                for (int c = limit; c >= weight; c--) {
                    double candidate = dp[c - weight]
                        + items.get(i).value();

                    if (candidate > dp[c] + EPSILON) {
                        dp[c] = candidate;
                        decisions[i][c] = true;
                    }
                }
            }

            int current = limit;
            List<Allocation> selected = new ArrayList<>();

            for (int i = items.size() - 1; i >= 0; i--) {
                if (decisions[i][current]) {
                    Item item = items.get(i);

                    selected.add(
                        new Allocation(
                            item.id(),
                            item.name(),
                            item.weight(),
                            item.weight(),
                            1.0,
                            item.value(),
                            item.ratio()
                        )
                    );

                    current -= Math.toIntExact(weights.get(i));
                }
            }

            java.util.Collections.reverse(selected);

            double totalWeight = selected.stream()
                .mapToDouble(Allocation::selectedWeight)
                .sum();

            double totalValue = selected.stream()
                .mapToDouble(Allocation::selectedValue)
                .sum();

            return new OptimizationResult(
                SelectionMode.ZERO_ONE,
                capacity,
                totalWeight,
                totalValue,
                Math.max(0, capacity - totalWeight),
                selected
            );
        }
    }

    static final class OptimizationService {

        private final OptimizationStrategy fractionalStrategy;
        private final OptimizationStrategy zeroOneStrategy;

        OptimizationService(
            OptimizationStrategy fractionalStrategy,
            OptimizationStrategy zeroOneStrategy
        ) {
            this.fractionalStrategy = fractionalStrategy;
            this.zeroOneStrategy = zeroOneStrategy;
        }

        public Comparison compare(
            List<Item> items,
            double capacity
        ) {
            OptimizationResult fractional =
                fractionalStrategy.optimize(items, capacity);

            OptimizationResult zeroOne =
                zeroOneStrategy.optimize(items, capacity);

            double advantage =
                fractional.totalValue() - zeroOne.totalValue();

            return new Comparison(
                fractional.totalValue(),
                zeroOne.totalValue(),
                advantage,
                advantage >= -EPSILON
            );
        }

        public List<OptimizationResult> optimizeBoth(
            List<Item> items,
            double capacity
        ) {
            return List.of(
                fractionalStrategy.optimize(items, capacity),
                zeroOneStrategy.optimize(items, capacity)
            );
        }
    }

    private static void display(OptimizationResult result) {
        System.out.println("\n" + result.mode() + " KNAPSACK");
        System.out.println("---------------------------------------------");

        System.out.printf("Capacity: %.3f%n", result.capacity());
        System.out.printf("Total weight: %.3f%n", result.totalWeight());
        System.out.printf("Total value: %.3f%n", result.totalValue());
        System.out.printf(
            "Remaining capacity: %.3f%n",
            result.remainingCapacity()
        );

        System.out.println("\nAllocations:");

        if (result.allocations().isEmpty()) {
            System.out.println("No items selected.");
        }

        for (Allocation allocation : result.allocations()) {
            System.out.printf(
                "%s | %s | weight=%.3f | fraction=%.2f%% "
                    + "| value=%.3f | ratio=%.3f%n",
                allocation.itemId(),
                allocation.name(),
                allocation.selectedWeight(),
                allocation.fraction() * 100,
                allocation.selectedValue(),
                allocation.ratio()
            );
        }
    }

    private static void runTests(
        OptimizationService service,
        List<Item> items
    ) {
        Comparison comparison = service.compare(items, 50);

        if (Math.abs(comparison.fractionalValue() - 240) > EPSILON) {
            throw new AssertionError("Fractional result incorrect.");
        }

        if (Math.abs(comparison.zeroOneValue() - 220) > EPSILON) {
            throw new AssertionError("0/1 result incorrect.");
        }

        if (!comparison.fractionalAtLeastAsGood()) {
            throw new AssertionError("Comparison property failed.");
        }

        List<OptimizationResult> empty = service.optimizeBoth(
            List.of(),
            10
        );

        if (empty.stream().anyMatch(
            result -> result.totalValue() != 0
        )) {
            throw new AssertionError("Empty inventory test failed.");
        }

        List<OptimizationResult> zeroCapacity =
            service.optimizeBoth(items, 0);

        if (zeroCapacity.stream().anyMatch(
            result -> result.totalWeight() != 0
        )) {
            throw new AssertionError("Zero capacity test failed.");
        }

        System.out.println("\nAll Java 17 tests passed.");
    }

    public static void main(String[] args) {
        try {
            InventoryService inventory = new InventoryService();

            inventory.add(new Item("A", "Gold", 10, 60));
            inventory.add(new Item("B", "Silver", 20, 100));
            inventory.add(new Item("C", "Bronze", 30, 120));
            inventory.add(new Item("D", "Copper", 15, 45));
            inventory.add(new Item("E", "Platinum", 5, 40));

            OptimizationService service = new OptimizationService(
                new FractionalStrategy(),
                new ZeroOneStrategy()
            );

            double capacity = 50;

            List<OptimizationResult> results =
                service.optimizeBoth(inventory.snapshot(), capacity);

            results.forEach(FractionalKnapsack::display);

            Comparison comparison = service.compare(
                inventory.snapshot(),
                capacity
            );

            System.out.println("\nOPTIMIZATION COMPARISON");
            System.out.println(comparison);

            runTests(
                service,
                List.of(
                    new Item("A", "Gold", 10, 60),
                    new Item("B", "Silver", 20, 100),
                    new Item("C", "Bronze", 30, 120)
                )
            );

        } catch (Exception error) {
            System.err.println(
                "Optimization failed: " + error.getMessage()
            );
            System.exit(1);
        }
    }
}
