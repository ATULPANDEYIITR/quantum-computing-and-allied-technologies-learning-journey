-- ============================================================
-- FRACTIONAL KNAPSACK AND 0/1 KNAPSACK
-- PostgreSQL 15+
--
-- Domain: Warehouse cargo allocation and value optimization.
--
-- Fractional optimization:
--   Greedy ordering by value / weight.
--   Partial item selection is permitted.
--
-- 0/1 optimization:
--   Each item is selected completely or rejected.
--   Dynamic programming is used by the application layer.
--
-- This script models inventory, optimization runs, allocations,
-- constraints, audit records, and result reporting.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS knapsack;

SET search_path TO knapsack, public;

-- ------------------------------------------------------------
-- 1. Domain types
-- ------------------------------------------------------------

CREATE TYPE optimization_mode AS ENUM (
    'FRACTIONAL',
    'ZERO_ONE'
);

CREATE TYPE optimization_status AS ENUM (
    'PENDING',
    'RUNNING',
    'COMPLETED',
    'FAILED'
);

CREATE TYPE allocation_status AS ENUM (
    'FULL',
    'PARTIAL',
    'REJECTED'
);

-- ------------------------------------------------------------
-- 2. Inventory
-- ------------------------------------------------------------

CREATE TABLE inventory_items (
    item_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    item_code VARCHAR(40) NOT NULL UNIQUE,
    item_name VARCHAR(150) NOT NULL,
    weight NUMERIC(15, 3) NOT NULL CHECK (weight > 0),
    value NUMERIC(18, 4) NOT NULL CHECK (value >= 0),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (length(trim(item_code)) > 0),
    CHECK (length(trim(item_name)) > 0)
);

-- Ratio is calculated at query time to avoid stale stored values.
CREATE INDEX idx_inventory_active
    ON inventory_items (active, item_id);

CREATE INDEX idx_inventory_value
    ON inventory_items (
        (value / NULLIF(weight, 0)) DESC
    )
    WHERE active = TRUE;

-- ------------------------------------------------------------
-- 3. Optimization runs
-- ------------------------------------------------------------

CREATE TABLE optimization_runs (
    run_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_reference VARCHAR(60) NOT NULL UNIQUE,
    mode optimization_mode NOT NULL,
    capacity NUMERIC(15, 3) NOT NULL CHECK (capacity >= 0),
    total_weight NUMERIC(18, 4) NOT NULL DEFAULT 0,
    total_value NUMERIC(20, 4) NOT NULL DEFAULT 0,
    remaining_capacity NUMERIC(18, 4) NOT NULL DEFAULT 0,
    status optimization_status NOT NULL DEFAULT 'PENDING',
    algorithm_version VARCHAR(30) NOT NULL DEFAULT '1.0',
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (length(trim(run_reference)) > 0),
    CHECK (total_weight >= 0),
    CHECK (total_value >= 0),
    CHECK (remaining_capacity >= 0),
    CHECK (
        completed_at IS NULL
        OR started_at IS NOT NULL
    ),
    CHECK (
        completed_at IS NULL
        OR completed_at >= started_at
    ),
    CHECK (
        status <> 'COMPLETED'
        OR completed_at IS NOT NULL
    )
);

CREATE INDEX idx_runs_status_created
    ON optimization_runs (status, created_at DESC);

-- ------------------------------------------------------------
-- 4. Snapshot of inventory considered in each run
-- ------------------------------------------------------------

CREATE TABLE run_items (
    run_id BIGINT NOT NULL
        REFERENCES optimization_runs(run_id) ON DELETE CASCADE,

    item_id BIGINT NOT NULL
        REFERENCES inventory_items(item_id) ON DELETE RESTRICT,

    item_code VARCHAR(40) NOT NULL,
    item_name VARCHAR(150) NOT NULL,
    original_weight NUMERIC(15, 3) NOT NULL CHECK (original_weight > 0),
    original_value NUMERIC(18, 4) NOT NULL CHECK (original_value >= 0),

    value_weight_ratio NUMERIC(20, 8)
        GENERATED ALWAYS AS (
            original_value / original_weight
        ) STORED,

    PRIMARY KEY (run_id, item_id)
);

CREATE INDEX idx_run_items_ratio
    ON run_items (run_id, value_weight_ratio DESC, item_id);

-- ------------------------------------------------------------
-- 5. Selected allocations
-- ------------------------------------------------------------

CREATE TABLE allocations (
    allocation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    run_id BIGINT NOT NULL,
    item_id BIGINT NOT NULL,

    selected_weight NUMERIC(18, 4) NOT NULL
        CHECK (selected_weight >= 0),

    selection_fraction NUMERIC(12, 10) NOT NULL
        CHECK (
            selection_fraction >= 0
            AND selection_fraction <= 1
        ),

    selected_value NUMERIC(20, 4) NOT NULL
        CHECK (selected_value >= 0),

    status allocation_status NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (run_id, item_id)
        REFERENCES run_items(run_id, item_id)
        ON DELETE CASCADE,

    UNIQUE (run_id, item_id)
);

CREATE INDEX idx_allocations_run
    ON allocations (run_id, status);

-- ------------------------------------------------------------
-- 6. Audit events
-- ------------------------------------------------------------

CREATE TABLE optimization_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id BIGINT
        REFERENCES optimization_runs(run_id) ON DELETE SET NULL,
    event_type VARCHAR(50) NOT NULL,
    event_details JSONB NOT NULL DEFAULT '{}'::JSONB,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_run_time
    ON optimization_audit (run_id, occurred_at DESC);

-- ------------------------------------------------------------
-- 7. Trigger: validate allocation against inventory snapshot
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_weight NUMERIC(15, 3);
    v_value NUMERIC(18, 4);
    v_mode optimization_mode;
    v_capacity NUMERIC(15, 3);
    v_run_status optimization_status;
BEGIN
    SELECT
        ri.original_weight,
        ri.original_value,
        r.mode,
        r.capacity,
        r.status
    INTO
        v_weight,
        v_value,
        v_mode,
        v_capacity,
        v_run_status
    FROM run_items ri
    JOIN optimization_runs r
      ON r.run_id = ri.run_id
    WHERE ri.run_id = NEW.run_id
      AND ri.item_id = NEW.item_id
    FOR UPDATE OF r;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Item does not belong to optimization run.';
    END IF;

    IF v_run_status NOT IN ('PENDING', 'RUNNING') THEN
        RAISE EXCEPTION 'Cannot allocate items to a finalized run.';
    END IF;

    IF NEW.selected_weight > v_weight THEN
        RAISE EXCEPTION 'Selected weight exceeds original weight.';
    END IF;

    IF v_mode = 'ZERO_ONE'
       AND NEW.selected_weight NOT IN (0, v_weight) THEN
        RAISE EXCEPTION
            '0/1 mode does not permit partial item selection.';
    END IF;

    IF abs(
        NEW.selection_fraction -
        NEW.selected_weight / v_weight
    ) > 0.00000001 THEN
        RAISE EXCEPTION 'Selection fraction is inconsistent.';
    END IF;

    IF abs(
        NEW.selected_value -
        v_value * NEW.selection_fraction
    ) > 0.0001 THEN
        RAISE EXCEPTION 'Selected value is inconsistent.';
    END IF;

    IF NEW.status = 'FULL'
       AND NEW.selected_weight <> v_weight THEN
        RAISE EXCEPTION 'FULL allocation requires full item weight.';
    END IF;

    IF NEW.status = 'PARTIAL'
       AND (
           NEW.selected_weight <= 0
           OR NEW.selected_weight >= v_weight
       ) THEN
        RAISE EXCEPTION 'PARTIAL allocation requires partial weight.';
    END IF;

    IF NEW.status = 'REJECTED'
       AND NEW.selected_weight <> 0 THEN
        RAISE EXCEPTION 'REJECTED allocation must have zero weight.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_allocation
BEFORE INSERT OR UPDATE ON allocations
FOR EACH ROW
EXECUTE FUNCTION validate_allocation();

-- ------------------------------------------------------------
-- 8. Trigger: enforce aggregate capacity
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION enforce_run_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacity NUMERIC(15, 3);
    v_total NUMERIC(20, 4);
BEGIN
    SELECT capacity
    INTO v_capacity
    FROM optimization_runs
    WHERE run_id = NEW.run_id
    FOR UPDATE;

    SELECT COALESCE(SUM(selected_weight), 0)
    INTO v_total
    FROM allocations
    WHERE run_id = NEW.run_id
      AND allocation_id <> COALESCE(NEW.allocation_id, -1);

    v_total := v_total + NEW.selected_weight;

    IF v_total > v_capacity THEN
        RAISE EXCEPTION
            'Capacity exceeded: selected %, available %',
            v_total,
            v_capacity;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_enforce_capacity
BEFORE INSERT OR UPDATE ON allocations
FOR EACH ROW
EXECUTE FUNCTION enforce_run_capacity();

-- ------------------------------------------------------------
-- 9. Trigger: maintain run totals
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION refresh_run_totals()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_run_id BIGINT;
BEGIN
    v_run_id := COALESCE(NEW.run_id, OLD.run_id);

    UPDATE optimization_runs r
    SET
        total_weight = COALESCE(
            (
                SELECT SUM(a.selected_weight)
                FROM allocations a
                WHERE a.run_id = v_run_id
            ),
            0
        ),
        total_value = COALESCE(
            (
                SELECT SUM(a.selected_value)
                FROM allocations a
                WHERE a.run_id = v_run_id
            ),
            0
        ),
        remaining_capacity = GREATEST(
            0,
            r.capacity - COALESCE(
                (
                    SELECT SUM(a.selected_weight)
                    FROM allocations a
                    WHERE a.run_id = v_run_id
                ),
                0
            )
        )
    WHERE r.run_id = v_run_id;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_refresh_totals
AFTER INSERT OR UPDATE OR DELETE ON allocations
FOR EACH ROW
EXECUTE FUNCTION refresh_run_totals();

-- ------------------------------------------------------------
-- 10. Function: create optimization run
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION create_optimization_run(
    p_reference VARCHAR,
    p_mode optimization_mode,
    p_capacity NUMERIC
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_run_id BIGINT;
BEGIN
    IF p_reference IS NULL OR length(trim(p_reference)) = 0 THEN
        RAISE EXCEPTION 'Run reference is required.';
    END IF;

    IF p_capacity IS NULL OR p_capacity < 0 THEN
        RAISE EXCEPTION 'Capacity must be non-negative.';
    END IF;

    INSERT INTO optimization_runs (
        run_reference,
        mode,
        capacity,
        remaining_capacity,
        status
    )
    VALUES (
        p_reference,
        p_mode,
        p_capacity,
        p_capacity,
        'PENDING'
    )
    RETURNING run_id INTO v_run_id;

    INSERT INTO optimization_audit (
        run_id,
        event_type,
        event_details
    )
    VALUES (
        v_run_id,
        'RUN_CREATED',
        jsonb_build_object(
            'mode', p_mode,
            'capacity', p_capacity
        )
    );

    RETURN v_run_id;
END;
$$;

-- ------------------------------------------------------------
-- 11. Procedure: capture immutable inventory snapshot
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE snapshot_inventory(
    p_run_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status optimization_status;
BEGIN
    SELECT status
    INTO v_status
    FROM optimization_runs
    WHERE run_id = p_run_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Optimization run not found.';
    END IF;

    IF v_status <> 'PENDING' THEN
        RAISE EXCEPTION 'Only pending runs can be snapshotted.';
    END IF;

    INSERT INTO run_items (
        run_id,
        item_id,
        item_code,
        item_name,
        original_weight,
        original_value
    )
    SELECT
        p_run_id,
        item_id,
        item_code,
        item_name,
        weight,
        value
    FROM inventory_items
    WHERE active = TRUE
    ORDER BY item_id;

    UPDATE optimization_runs
    SET
        status = 'RUNNING',
        started_at = CURRENT_TIMESTAMP
    WHERE run_id = p_run_id;

    INSERT INTO optimization_audit (
        run_id,
        event_type,
        event_details
    )
    VALUES (
        p_run_id,
        'INVENTORY_SNAPSHOTTED',
        jsonb_build_object(
            'item_count',
            (
                SELECT COUNT(*)
                FROM run_items
                WHERE run_id = p_run_id
            )
        )
    );
END;
$$;

-- ------------------------------------------------------------
-- 12. Procedure: process fractional allocation
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE execute_fractional(
    p_run_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacity NUMERIC(15, 3);
    v_remaining NUMERIC(18, 4);
    v_item RECORD;
    v_take NUMERIC(18, 4);
    v_fraction NUMERIC(12, 10);
    v_value NUMERIC(20, 4);
    v_status optimization_status;
BEGIN
    SELECT capacity, status
    INTO v_capacity, v_status
    FROM optimization_runs
    WHERE run_id = p_run_id
      AND mode = 'FRACTIONAL'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Fractional optimization run not found.';
    END IF;

    IF v_status <> 'RUNNING' THEN
        RAISE EXCEPTION 'Run must be RUNNING.';
    END IF;

    v_remaining := v_capacity;

    FOR v_item IN
        SELECT *
        FROM run_items
        WHERE run_id = p_run_id
        ORDER BY value_weight_ratio DESC, item_id ASC
    LOOP
        EXIT WHEN v_remaining <= 0;

        v_take := LEAST(
            v_item.original_weight,
            v_remaining
        );

        v_fraction := v_take / v_item.original_weight;
        v_value := v_item.original_value * v_fraction;

        INSERT INTO allocations (
            run_id,
            item_id,
            selected_weight,
            selection_fraction,
            selected_value,
            status
        )
        VALUES (
            p_run_id,
            v_item.item_id,
            v_take,
            v_fraction,
            v_value,
            CASE
                WHEN v_take = v_item.original_weight
                    THEN 'FULL'::allocation_status
                ELSE 'PARTIAL'::allocation_status
            END
        );

        v_remaining := v_remaining - v_take;
    END LOOP;

    UPDATE optimization_runs
    SET
        status = 'COMPLETED',
        completed_at = CURRENT_TIMESTAMP
    WHERE run_id = p_run_id;

    INSERT INTO optimization_audit (
        run_id,
        event_type,
        event_details
    )
    VALUES (
        p_run_id,
        'FRACTIONAL_OPTIMIZATION_COMPLETED',
        jsonb_build_object(
            'selected_value',
            (
                SELECT total_value
                FROM optimization_runs
                WHERE run_id = p_run_id
            )
        )
    );
END;
$$;

-- ------------------------------------------------------------
-- 13. View: ratio ranking
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW inventory_ratio_ranking AS
SELECT
    item_id,
    item_code,
    item_name,
    weight,
    value,
    ROUND(value / weight, 4) AS value_weight_ratio,
    RANK() OVER (
        ORDER BY value / weight DESC
    ) AS greedy_rank
FROM inventory_items
WHERE active = TRUE;

-- ------------------------------------------------------------
-- 14. View: optimization report
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW optimization_report AS
SELECT
    r.run_id,
    r.run_reference,
    r.mode,
    r.status,
    r.capacity,
    r.total_weight,
    r.total_value,
    r.remaining_capacity,
    COUNT(a.allocation_id) AS allocated_item_count,
    COUNT(*) FILTER (
        WHERE a.status = 'PARTIAL'
    ) AS partial_item_count,
    COUNT(*) FILTER (
        WHERE a.status = 'FULL'
    ) AS full_item_count
FROM optimization_runs r
LEFT JOIN allocations a
    ON a.run_id = r.run_id
GROUP BY r.run_id;

-- ------------------------------------------------------------
-- 15. Sample inventory
-- ------------------------------------------------------------

INSERT INTO inventory_items (
    item_code,
    item_name,
    weight,
    value
)
VALUES
    ('ITEM-01', 'Gold', 10, 60),
    ('ITEM-02', 'Silver', 20, 100),
    ('ITEM-03', 'Bronze', 30, 120),
    ('ITEM-04', 'Copper', 15, 45),
    ('ITEM-05', 'Platinum', 5, 40),
    ('ITEM-06', 'Low Value Cargo', 12, 0);

-- ------------------------------------------------------------
-- 16. Execute a fractional optimization transaction
-- ------------------------------------------------------------

DO $$
DECLARE
    v_run_id BIGINT;
BEGIN
    v_run_id := create_optimization_run(
        'FRAC-2026-001',
        'FRACTIONAL',
        50
    );

    CALL snapshot_inventory(v_run_id);

    CALL execute_fractional(v_run_id);
END;
$$;

-- ------------------------------------------------------------
-- 17. Demonstrate a separate 0/1 run
--
-- SQL stores the 0/1 result and validates its allocations.
-- Exact 0/1 optimization is performed using dynamic programming
-- in the Python, JavaScript, C++, or Java implementation.
-- ------------------------------------------------------------

DO $$
DECLARE
    v_run_id BIGINT;
    v_item RECORD;
BEGIN
    v_run_id := create_optimization_run(
        'ZERO-ONE-2026-001',
        'ZERO_ONE',
        50
    );

    CALL snapshot_inventory(v_run_id);

    -- This valid allocation is deliberately illustrative.
    -- The full optimal 0/1 solution for the sample is 220.
    FOR v_item IN
        SELECT *
        FROM run_items
        WHERE run_id = v_run_id
          AND item_code IN ('ITEM-01', 'ITEM-02', 'ITEM-03')
        ORDER BY item_id
    LOOP
        IF v_item.item_code IN ('ITEM-01', 'ITEM-03') THEN
            INSERT INTO allocations (
                run_id,
                item_id,
                selected_weight,
                selection_fraction,
                selected_value,
                status
            )
            VALUES (
                v_run_id,
                v_item.item_id,
                v_item.original_weight,
                1,
                v_item.original_value,
                'FULL'
            );
        END IF;
    END LOOP;

    UPDATE optimization_runs
    SET
        status = 'COMPLETED',
        completed_at = CURRENT_TIMESTAMP
    WHERE run_id = v_run_id;

    INSERT INTO optimization_audit (
        run_id,
        event_type,
        event_details
    )
    VALUES (
        v_run_id,
        'ZERO_ONE_EXAMPLE_COMPLETED',
        '{"selection_type":"whole_items"}'::JSONB
    );
END;
$$;

-- ------------------------------------------------------------
-- 18. Retrieval: active inventory
-- ------------------------------------------------------------

SELECT
    item_code,
    item_name,
    weight,
    value,
    ROUND(value / weight, 4) AS value_weight_ratio
FROM inventory_items
WHERE active = TRUE
ORDER BY value_weight_ratio DESC, item_id;

-- ------------------------------------------------------------
-- 19. Retrieval: selected allocations
-- ------------------------------------------------------------

SELECT
    r.run_reference,
    r.mode,
    ri.item_code,
    ri.item_name,
    a.selected_weight,
    a.selection_fraction,
    a.selected_value,
    a.status
FROM allocations a
JOIN optimization_runs r
    ON r.run_id = a.run_id
JOIN run_items ri
    ON ri.run_id = a.run_id
   AND ri.item_id = a.item_id
ORDER BY r.run_id, ri.item_id;

-- ------------------------------------------------------------
-- 20. Aggregation and comparison
-- ------------------------------------------------------------

SELECT
    mode,
    SUM(total_weight) AS total_selected_weight,
    SUM(total_value) AS aggregate_value,
    COUNT(*) AS run_count
FROM optimization_runs
WHERE status = 'COMPLETED'
GROUP BY mode;

-- ------------------------------------------------------------
-- 21. CTE: verify capacity and allocation fractions
-- ------------------------------------------------------------

WITH allocation_validation AS (
    SELECT
        r.run_id,
        r.run_reference,
        r.capacity,
        COALESCE(SUM(a.selected_weight), 0) AS allocated_weight,
        COUNT(a.allocation_id) AS allocation_count,
        COUNT(*) FILTER (
            WHERE a.selection_fraction > 0
              AND a.selection_fraction < 1
        ) AS fractional_count,
        COUNT(*) FILTER (
            WHERE a.selected_weight > ri.original_weight
        ) AS overweight_count
    FROM optimization_runs r
    LEFT JOIN allocations a
        ON a.run_id = r.run_id
    LEFT JOIN run_items ri
        ON ri.run_id = a.run_id
       AND ri.item_id = a.item_id
    GROUP BY r.run_id
)
SELECT
    *,
    allocated_weight <= capacity AS capacity_valid,
    overweight_count = 0 AS item_weight_valid
FROM allocation_validation;

-- ------------------------------------------------------------
-- 22. Evaluation: compare optimization modes
-- ------------------------------------------------------------

SELECT
    f.run_reference AS fractional_run,
    z.run_reference AS zero_one_run,
    f.total_value AS fractional_value,
    z.total_value AS zero_one_value,
    f.total_value - z.total_value AS value_difference
FROM optimization_runs f
CROSS JOIN optimization_runs z
WHERE f.mode = 'FRACTIONAL'
  AND z.mode = 'ZERO_ONE'
  AND f.status = 'COMPLETED'
  AND z.status = 'COMPLETED';

-- ------------------------------------------------------------
-- 23. Reporting
-- ------------------------------------------------------------

SELECT *
FROM optimization_report
ORDER BY created_at DESC NULLS LAST;

-- ------------------------------------------------------------
-- 24. Audit retrieval
-- ------------------------------------------------------------

SELECT
    audit_id,
    run_id,
    event_type,
    event_details,
    occurred_at
FROM optimization_audit
ORDER BY occurred_at DESC;

COMMIT;

-- ============================================================
-- SECURITY AND OPERATIONAL NOTES
--
-- 1. Use separate database roles for inventory management
--    and optimization execution in production.
--
-- 2. Grant SELECT access to reporting users rather than
--    unrestricted access to allocation tables.
--
-- 3. Run optimization processing inside a transaction.
--
-- 4. The inventory snapshot preserves the inputs used by
--    an optimization run even if current inventory changes.
--
-- 5. The run-level row lock serializes allocations for the
--    same run and prevents concurrent capacity oversubscription.
--
-- 6. The fractional algorithm is greedy and optimal for
--    divisible items with non-negative values and positive
--    weights.
--
-- 7. The 0/1 algorithm requires dynamic programming or another
--    exact/approximate combinatorial optimization method.
--
-- 8. The illustrative 0/1 SQL run is not a claim that SQL's
--    sample allocation procedure solves the general 0/1 problem.
--
-- 9. For very large inventories, use application-side dynamic
--    programming, memory limits, and bounded execution policies.
-- ============================================================
