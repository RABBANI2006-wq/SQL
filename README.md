# SQL
# SQL Inventory Course

A hands-on SQL course built around one inventory-management database. It runs from `SELECT` basics up to stopping two customers from buying the last item at the same time.

## Files

| File | Purpose |
|------|---------|
| `sql_inventory_course.sql` | The full course script for PostgreSQL (schema, sample data, and queries for all 8 sections) |
| `sql_inventory_course_output.txt` | Captured output for each statement. It was produced on SQLite, not PostgreSQL (see "About the output") |

## Requirements

- PostgreSQL 12 or newer (the script uses `RETURNING`, `ON CONFLICT`, window functions, recursive CTEs, PL/pgSQL)
- `psql` or any SQL client that can run a multi-statement script

## Quick start

```bash
createdb inventory_course
psql -d inventory_course -f sql_inventory_course.sql
```

The script drops and recreates its own tables, so it is safe to re-run. Each section begins with a `SELECT 'SECTION N: ...'` banner so you can find your place in the output.

## Schema

```
suppliers 1 ──< products >── 1 categories (self-referencing parent_id)
                  │
                  └──< order_items >── orders >── 1 customers (self-referencing referred_by)
```

| Table | Key columns |
|-------|-------------|
| `suppliers` | `supplier_id`, `name` (unique), `email` |
| `categories` | `category_id`, `name`, `parent_id` (category tree) |
| `products` | `product_id`, `sku` (unique), `unit_price` (>= 0), `stock_qty` (>= 0), `reorder_level` |
| `customers` | `customer_id`, `email` (unique), `referred_by` |
| `orders` | `order_id`, `customer_id`, `order_date`, `status` (pending / paid / shipped / cancelled) |
| `order_items` | composite key (`order_id`, `product_id`), `quantity` (> 0), `unit_price` |

`order_items` resolves the many-to-many relationship between orders and products.

Sample data: 6 products, 4 suppliers, 4 customers, 40 orders over about 15 days. It includes one supplier with no products, one product never sold, and one customer with no orders, so the outer joins have something to show.

## What each section covers

| # | Topic | Inventory example |
|---|-------|-------------------|
| 1 | `SELECT`, `WHERE`, `ORDER BY`, `LIMIT`, `AND`/`OR`/`IN`/`BETWEEN`/`LIKE`/`IS NULL`, `DISTINCT`, aliases, data types | Filtering and pricing products |
| 2 | `INSERT`, `UPDATE`, `DELETE`, `CREATE`/`ALTER`/`DROP TABLE`, constraints | Upserts, stock adjustments table, constraint violations |
| 3 | `COUNT`, `SUM`, `AVG`, `MIN`, `MAX`, `GROUP BY`, `HAVING` | Total stock per category, units sold per day |
| 4 | Inner, left, right, full, cross and self joins | Orders + order items + products + customers |
| 5 | Subqueries (`WHERE`/`FROM`/`SELECT`), correlated subqueries, CTEs, recursive CTEs, `EXISTS` vs `IN` | Category tree, referral chain, never-sold products |
| 6 | `ROW_NUMBER`, `RANK`, `DENSE_RANK`, `LAG`/`LEAD`, running totals, `PARTITION BY` | 7-day moving average of sales and days-of-stock forecast |
| 7 | Normalization (1NF to 3NF), ER diagrams, indexes, composite and partial indexes | Foreign-key listing, `EXPLAIN` before and after indexing |
| 8 | ACID, `BEGIN`/`COMMIT`/`ROLLBACK`, savepoints, isolation levels, locks, deadlocks | Preventing two customers from buying the last item |

## Days-of-stock forecast (Section 6)

The query builds a calendar for the last 30 days, left-joins daily sales so zero-sale days count, and computes a 7-day moving average per product with `ROWS BETWEEN 6 PRECEDING AND CURRENT ROW`. Then `days_of_stock = stock_qty / moving_average`, labelled `REORDER NOW` (under 7 days), `REORDER SOON` (under 14 days), `OK` or `NO RECENT SALES`.

## Selling the last item (Section 8)

The wrong approach reads the stock, decides in the application, and then updates. Two simultaneous buyers both see `stock = 1`, both succeed, and stock goes to -1.

The script shows these safe approaches:

1. **Atomic conditional update (preferred).** `UPDATE products SET stock_qty = stock_qty - 1 WHERE product_id = ? AND stock_qty >= 1`. If no row is updated, the buyer is rejected. This is packaged as the `buy_product()` function.
2. **Pessimistic locking.** `SELECT ... FOR UPDATE` locks the row until commit, so the second buyer waits and then sees the updated stock.
3. **Consistent lock ordering.** Lock rows `ORDER BY product_id` when an order touches several products, which avoids deadlocks.
4. **`NOWAIT` / `SKIP LOCKED`.** Use these when you do not want to wait for a lock.
5. **`CHECK (stock_qty >= 0)`.** This is the last line of defence at the database level.

To reproduce a real race, open two `psql` sessions and run the `FOR UPDATE` block in both without committing the first.

## About the output file

`sql_inventory_course_output.txt` was generated on **SQLite**, because PostgreSQL was not available in the environment used to produce it. Sections 1 to 7 ran from a SQLite-adapted copy with equivalent syntax (for example `AUTOINCREMENT` instead of `SERIAL`, `DATE()` instead of `::date`, and a recursive CTE instead of `generate_series`). Dates are pinned to 2026-12-04 so results are reproducible. The Section 8 concurrency demos use real concurrent connections.

**Not run in the output (PostgreSQL only):** `FOR UPDATE` / `NOWAIT` / `SKIP LOCKED`, the `buy_product()` function, `pg_locks`, `pg_stat_activity`, and `SERIALIZABLE` retry and deadlock behaviour. Run these on PostgreSQL yourself.

`EXPLAIN` plans in the output are SQLite's. PostgreSQL's will look different.

## When not to index

The script indexes `order_date` and then drops the index again to show the trade-off. Skip an index on:

- tiny tables, where a full scan is already fast
- low-cardinality columns such as `orders.status`
- write-heavy tables where the read benefit is small
- columns already covered by the leftmost prefix of a composite index (for example `customer_id` alone, given `(customer_id, order_date)`)
