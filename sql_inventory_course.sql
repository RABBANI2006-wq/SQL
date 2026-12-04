SELECT 'SETUP: SCHEMA' AS section;

DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS categories CASCADE;
DROP TABLE IF EXISTS suppliers CASCADE;
DROP TABLE IF EXISTS customers CASCADE;

CREATE TABLE suppliers (
    supplier_id SERIAL PRIMARY KEY,
    name        VARCHAR(100) NOT NULL UNIQUE,
    email       VARCHAR(150),
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE categories (
    category_id SERIAL PRIMARY KEY,
    name        VARCHAR(80) NOT NULL UNIQUE,
    parent_id   INT REFERENCES categories (category_id)
);

CREATE TABLE products (
    product_id      SERIAL PRIMARY KEY,
    sku             VARCHAR(30) NOT NULL UNIQUE,
    name            VARCHAR(150) NOT NULL,
    category_id     INT NOT NULL REFERENCES categories (category_id),
    supplier_id     INT NOT NULL REFERENCES suppliers (supplier_id),
    unit_price      DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    stock_qty       INT NOT NULL DEFAULT 0 CHECK (stock_qty >= 0),
    reorder_level   INT NOT NULL DEFAULT 10,
    discontinued_at DATE
);

CREATE TABLE customers (
    customer_id SERIAL PRIMARY KEY,
    full_name   VARCHAR(120) NOT NULL,
    email       VARCHAR(150) NOT NULL UNIQUE,
    referred_by INT REFERENCES customers (customer_id),
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE orders (
    order_id    SERIAL PRIMARY KEY,
    customer_id INT NOT NULL REFERENCES customers (customer_id),
    order_date  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status      VARCHAR(20) NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending', 'paid', 'shipped', 'cancelled'))
);

CREATE TABLE order_items (
    order_id   INT NOT NULL REFERENCES orders (order_id) ON DELETE CASCADE,
    product_id INT NOT NULL REFERENCES products (product_id),
    quantity   INT NOT NULL CHECK (quantity > 0),
    unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    PRIMARY KEY (order_id, product_id)
);

SELECT 'SETUP: SAMPLE DATA' AS section;

INSERT INTO suppliers (name, email) VALUES
    ('Acme Electronics', 'sales@acme.example'),
    ('HomeWorks Ltd', 'orders@homeworks.example'),
    ('BrightLight Co', NULL),
    ('Idle Supplier', 'hello@idle.example');

INSERT INTO categories (name, parent_id) VALUES
    ('Electronics', NULL),
    ('Home', NULL);

INSERT INTO categories (name, parent_id) VALUES
    ('Phones', 1),
    ('Laptops', 1),
    ('Kitchen', 2);

INSERT INTO products (sku, name, category_id, supplier_id, unit_price, stock_qty, reorder_level) VALUES
    ('PH-100', 'Phone X',     3, 1,  599.00,  25, 10),
    ('LP-200', 'Laptop Pro',  4, 1, 1299.00,   8, 10),
    ('KT-300', 'Blender',     5, 2,   59.90,  40, 15),
    ('KT-310', 'Toaster',     5, 2,   49.00,   5, 10),
    ('HM-400', 'Desk Lamp',   2, 3,   24.50, 100, 20),
    ('HM-410', 'Door Mat',    2, 3,   15.00,  60, 20);

INSERT INTO customers (full_name, email, referred_by) VALUES
    ('Asha Rao',    'asha@example.com',  NULL),
    ('Ravi Kumar',  'ravi@example.com',  1),
    ('Meera Nair',  'meera@example.com', 1),
    ('Kiran Shah',  'kiran@example.com', NULL);

INSERT INTO orders (customer_id, order_date, status)
SELECT 1 + (g % 3),
       CURRENT_TIMESTAMP - (g * INTERVAL '9 hours'),
       CASE WHEN g % 13 = 0 THEN 'cancelled' ELSE 'shipped' END
FROM generate_series(1, 40) AS g;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.order_id, 1 + (o.order_id % 5), 1 + (o.order_id % 4), p.unit_price
FROM orders o
JOIN products p ON p.product_id = 1 + (o.order_id % 5);

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.order_id, 1 + ((o.order_id + 2) % 5), 1 + (o.order_id % 3), p.unit_price
FROM orders o
JOIN products p ON p.product_id = 1 + ((o.order_id + 2) % 5)
WHERE o.order_id % 2 = 0;

SELECT 'SECTION 1: BASICS' AS section;

SELECT * FROM products;

SELECT sku, name, unit_price
FROM products
WHERE unit_price > 50
ORDER BY unit_price DESC
LIMIT 3;

SELECT name, category_id, stock_qty
FROM products
WHERE category_id IN (2, 5)
  AND stock_qty BETWEEN 10 AND 100
  AND name LIKE '%a%';

SELECT name
FROM products
WHERE category_id = 3 OR unit_price < 20;

SELECT name, discontinued_at
FROM products
WHERE discontinued_at IS NULL;

SELECT name
FROM products
WHERE discontinued_at IS NOT NULL;

SELECT DISTINCT supplier_id FROM products ORDER BY supplier_id;

SELECT p.name AS product_name,
       p.unit_price * p.stock_qty AS stock_value
FROM products AS p
ORDER BY stock_value DESC;

SELECT CAST('2026-12-04' AS DATE) AS a_date,
       CURRENT_TIMESTAMP AS a_timestamp,
       12.5::DECIMAL(5,2) AS a_decimal,
       42::INT AS an_int,
       'abc'::VARCHAR(10) AS a_varchar;

SELECT 'SECTION 2: CHANGING DATA (DML AND DDL)' AS section;

INSERT INTO suppliers (name, email) VALUES ('Temp Supplier', 'temp@example.com');

INSERT INTO products (sku, name, category_id, supplier_id, unit_price, stock_qty)
VALUES ('PH-110', 'Phone Mini', 3, 1, 399.00, 12),
       ('PH-120', 'Phone Max',  3, 1, 899.00, 6);

INSERT INTO products (sku, name, category_id, supplier_id, unit_price, stock_qty)
SELECT 'CLONE-' || sku, name || ' (clone)', category_id, supplier_id, unit_price, 0
FROM products
WHERE sku = 'HM-400';

INSERT INTO products (sku, name, category_id, supplier_id, unit_price, stock_qty)
VALUES ('HM-400', 'Desk Lamp', 2, 3, 26.00, 100)
ON CONFLICT (sku) DO UPDATE SET unit_price = EXCLUDED.unit_price;

UPDATE products
SET unit_price = ROUND(unit_price * 1.05, 2)
WHERE category_id = 5;

UPDATE products
SET stock_qty = stock_qty + 20,
    reorder_level = 15
WHERE sku = 'KT-310';

DELETE FROM products WHERE sku LIKE 'CLONE-%';
DELETE FROM products WHERE sku IN ('PH-110', 'PH-120');
DELETE FROM suppliers WHERE name = 'Temp Supplier';

CREATE TABLE stock_adjustments (
    adjustment_id SERIAL PRIMARY KEY,
    product_id    INT NOT NULL REFERENCES products (product_id) ON DELETE CASCADE,
    delta         INT NOT NULL CHECK (delta <> 0),
    reason        VARCHAR(50) NOT NULL DEFAULT 'manual',
    batch_code    VARCHAR(20),
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE stock_adjustments ADD COLUMN note TEXT;
ALTER TABLE stock_adjustments ALTER COLUMN batch_code TYPE VARCHAR(40);
ALTER TABLE stock_adjustments ADD CONSTRAINT uq_adjustment_batch UNIQUE (product_id, batch_code);
ALTER TABLE stock_adjustments ADD CONSTRAINT chk_reason CHECK (reason IN ('manual', 'damaged', 'recount', 'return'));
ALTER TABLE stock_adjustments RENAME COLUMN note TO comment_text;
ALTER TABLE stock_adjustments DROP COLUMN comment_text;

INSERT INTO stock_adjustments (product_id, delta, reason, batch_code)
VALUES (1, -2, 'damaged', 'B-001');

SELECT * FROM stock_adjustments;

DROP TABLE stock_adjustments;
DROP TABLE IF EXISTS never_created;

SELECT 'SECTION 3: AGGREGATION' AS section;

SELECT COUNT(*) AS products,
       COUNT(discontinued_at) AS discontinued,
       SUM(stock_qty) AS total_units,
       AVG(unit_price) AS avg_price,
       MIN(unit_price) AS cheapest,
       MAX(unit_price) AS priciest
FROM products;

SELECT c.name AS category,
       SUM(p.stock_qty) AS total_stock,
       COUNT(*) AS product_count
FROM products p
JOIN categories c ON c.category_id = p.category_id
GROUP BY c.name
ORDER BY total_stock DESC;

SELECT c.name AS category,
       SUM(p.stock_qty) AS total_stock
FROM products p
JOIN categories c ON c.category_id = p.category_id
GROUP BY c.name
HAVING SUM(p.stock_qty) < 100
ORDER BY total_stock;

SELECT o.order_date::date AS sale_date,
       SUM(oi.quantity) AS units_sold,
       SUM(oi.quantity * oi.unit_price) AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status <> 'cancelled'
GROUP BY o.order_date::date
ORDER BY sale_date;

SELECT p.name,
       SUM(oi.quantity) AS units_sold
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
GROUP BY p.name
HAVING SUM(oi.quantity) > 20
ORDER BY units_sold DESC;

SELECT 'SECTION 4: JOINS' AS section;

SELECT o.order_id,
       o.order_date::date AS order_date,
       c.full_name,
       p.name AS product,
       oi.quantity,
       oi.quantity * oi.unit_price AS line_total
FROM orders o
INNER JOIN customers c ON c.customer_id = o.customer_id
INNER JOIN order_items oi ON oi.order_id = o.order_id
INNER JOIN products p ON p.product_id = oi.product_id
ORDER BY o.order_id, p.name
LIMIT 15;

SELECT o.order_id,
       SUM(oi.quantity * oi.unit_price) AS order_total
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY o.order_id
ORDER BY order_total DESC
LIMIT 5;

SELECT p.name
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.product_id IS NULL;

SELECT c.full_name, COUNT(o.order_id) AS orders_placed
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id
GROUP BY c.full_name
ORDER BY orders_placed DESC;

SELECT p.name AS product, s.name AS supplier
FROM products p
RIGHT JOIN suppliers s ON s.supplier_id = p.supplier_id
ORDER BY s.name;

SELECT s.name AS supplier, p.name AS product
FROM suppliers s
FULL JOIN products p ON p.supplier_id = s.supplier_id
ORDER BY s.name NULLS LAST;

SELECT c.name AS category, s.name AS supplier
FROM categories c
CROSS JOIN suppliers s
ORDER BY c.name, s.name;

SELECT cu.full_name AS customer,
       r.full_name AS referred_by
FROM customers cu
LEFT JOIN customers r ON r.customer_id = cu.referred_by;

SELECT child.name AS category,
       parent.name AS parent_category
FROM categories child
LEFT JOIN categories parent ON parent.category_id = child.parent_id
ORDER BY parent.name NULLS FIRST, child.name;

SELECT a.name AS product_a, b.name AS product_b
FROM products a
JOIN products b ON a.category_id = b.category_id AND a.product_id < b.product_id;

SELECT 'SECTION 5: SUBQUERIES AND CTEs' AS section;

SELECT name, unit_price
FROM products
WHERE unit_price > (SELECT AVG(unit_price) FROM products);

SELECT name
FROM products
WHERE product_id IN (
    SELECT product_id
    FROM order_items
    GROUP BY product_id
    HAVING SUM(quantity) > 30
);

SELECT t.category_id, t.total_stock
FROM (
    SELECT category_id, SUM(stock_qty) AS total_stock
    FROM products
    GROUP BY category_id
) AS t
WHERE t.total_stock > 50;

SELECT p.name,
       p.stock_qty,
       (SELECT COALESCE(SUM(oi.quantity), 0)
        FROM order_items oi
        WHERE oi.product_id = p.product_id) AS lifetime_units_sold
FROM products p
ORDER BY lifetime_units_sold DESC;

SELECT p.name, p.unit_price, p.category_id
FROM products p
WHERE p.unit_price > (
    SELECT AVG(p2.unit_price)
    FROM products p2
    WHERE p2.category_id = p.category_id
);

SELECT c.full_name
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM orders o
    WHERE o.customer_id = c.customer_id
      AND o.status = 'shipped'
);

SELECT c.full_name
FROM customers c
WHERE c.customer_id IN (
    SELECT o.customer_id
    FROM orders o
    WHERE o.status = 'shipped'
);

SELECT p.name
FROM products p
WHERE NOT EXISTS (
    SELECT 1 FROM order_items oi WHERE oi.product_id = p.product_id
);

SELECT p.name
FROM products p
WHERE p.product_id NOT IN (
    SELECT oi.product_id FROM order_items oi WHERE oi.product_id IS NOT NULL
);

WITH product_sales AS (
    SELECT product_id, SUM(quantity) AS units
    FROM order_items
    GROUP BY product_id
),
category_sales AS (
    SELECT p.category_id, SUM(ps.units) AS units
    FROM product_sales ps
    JOIN products p ON p.product_id = ps.product_id
    GROUP BY p.category_id
)
SELECT c.name, cs.units
FROM category_sales cs
JOIN categories c ON c.category_id = cs.category_id
ORDER BY cs.units DESC;

WITH RECURSIVE category_tree AS (
    SELECT category_id, name, parent_id, 0 AS depth, name::TEXT AS path
    FROM categories
    WHERE parent_id IS NULL
    UNION ALL
    SELECT c.category_id, c.name, c.parent_id, t.depth + 1, t.path || ' > ' || c.name
    FROM categories c
    JOIN category_tree t ON c.parent_id = t.category_id
)
SELECT repeat('  ', depth) || name AS category, path
FROM category_tree
ORDER BY path;

WITH RECURSIVE referral_chain AS (
    SELECT customer_id, full_name, referred_by, 1 AS level
    FROM customers
    WHERE referred_by IS NULL
    UNION ALL
    SELECT c.customer_id, c.full_name, c.referred_by, rc.level + 1
    FROM customers c
    JOIN referral_chain rc ON c.referred_by = rc.customer_id
)
SELECT * FROM referral_chain ORDER BY level, customer_id;

SELECT 'SECTION 6: WINDOW FUNCTIONS' AS section;

SELECT category_id, name, unit_price,
       ROW_NUMBER() OVER (PARTITION BY category_id ORDER BY unit_price DESC) AS rn
FROM products;

SELECT name, unit_price
FROM (
    SELECT name, unit_price,
           ROW_NUMBER() OVER (PARTITION BY category_id ORDER BY unit_price DESC) AS rn
    FROM products
) ranked
WHERE rn = 1;

SELECT name, supplier_id, stock_qty,
       RANK() OVER (PARTITION BY supplier_id ORDER BY stock_qty DESC) AS rnk,
       DENSE_RANK() OVER (PARTITION BY supplier_id ORDER BY stock_qty DESC) AS dense_rnk
FROM products;

WITH daily AS (
    SELECT o.order_date::date AS sale_date, SUM(oi.quantity) AS units
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY o.order_date::date
)
SELECT sale_date,
       units,
       LAG(units)  OVER (ORDER BY sale_date) AS prev_day_units,
       LEAD(units) OVER (ORDER BY sale_date) AS next_day_units,
       units - LAG(units) OVER (ORDER BY sale_date) AS change_vs_prev
FROM daily
ORDER BY sale_date;

WITH daily AS (
    SELECT o.order_date::date AS sale_date, SUM(oi.quantity) AS units
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY o.order_date::date
)
SELECT sale_date,
       units,
       SUM(units) OVER (ORDER BY sale_date) AS running_total
FROM daily
ORDER BY sale_date;

WITH daily AS (
    SELECT oi.product_id, o.order_date::date AS sale_date, SUM(oi.quantity) AS units
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY oi.product_id, o.order_date::date
)
SELECT product_id, sale_date, units,
       SUM(units) OVER (PARTITION BY product_id ORDER BY sale_date) AS running_units
FROM daily
ORDER BY product_id, sale_date;

WITH days AS (
    SELECT d::date AS sale_date
    FROM generate_series(CURRENT_DATE - 29, CURRENT_DATE, INTERVAL '1 day') AS d
),
daily AS (
    SELECT oi.product_id, o.order_date::date AS sale_date, SUM(oi.quantity) AS units
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY oi.product_id, o.order_date::date
),
grid AS (
    SELECT p.product_id, d.sale_date
    FROM products p
    CROSS JOIN days d
),
filled AS (
    SELECT g.product_id, g.sale_date, COALESCE(dl.units, 0) AS units
    FROM grid g
    LEFT JOIN daily dl ON dl.product_id = g.product_id AND dl.sale_date = g.sale_date
),
moving AS (
    SELECT product_id, sale_date, units,
           AVG(units) OVER (
               PARTITION BY product_id
               ORDER BY sale_date
               ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
           ) AS ma7
    FROM filled
)
SELECT p.product_id,
       p.name,
       p.stock_qty,
       ROUND(m.ma7, 2) AS avg_daily_units_7d,
       CASE WHEN m.ma7 > 0 THEN ROUND(p.stock_qty / m.ma7, 1) END AS days_of_stock,
       CASE
           WHEN m.ma7 > 0 AND p.stock_qty / m.ma7 < 7 THEN 'REORDER NOW'
           WHEN m.ma7 > 0 AND p.stock_qty / m.ma7 < 14 THEN 'REORDER SOON'
           WHEN m.ma7 = 0 THEN 'NO RECENT SALES'
           ELSE 'OK'
       END AS status
FROM moving m
JOIN products p ON p.product_id = m.product_id
WHERE m.sale_date = CURRENT_DATE
ORDER BY days_of_stock NULLS LAST;

SELECT 'SECTION 7: DATABASE DESIGN' AS section;

CREATE TABLE orders_unnormalized (
    order_id        INT,
    customer_name   VARCHAR(120),
    customer_email  VARCHAR(150),
    product_names   VARCHAR(500),
    product_prices  VARCHAR(200),
    supplier_name   VARCHAR(100),
    supplier_email  VARCHAR(150)
);

INSERT INTO orders_unnormalized VALUES
    (1, 'Asha Rao', 'asha@example.com', 'Phone X, Blender', '599.00, 59.90', 'Acme Electronics', 'sales@acme.example');

DROP TABLE orders_unnormalized;

SELECT tc.table_name,
       kcu.column_name,
       ccu.table_name AS references_table,
       ccu.column_name AS references_column
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu
  ON kcu.constraint_name = tc.constraint_name
JOIN information_schema.constraint_column_usage ccu
  ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
ORDER BY tc.table_name, kcu.column_name;

CREATE INDEX idx_products_category ON products (category_id);
CREATE INDEX idx_products_supplier ON products (supplier_id);
CREATE INDEX idx_order_items_product ON order_items (product_id);
CREATE INDEX idx_orders_customer_date ON orders (customer_id, order_date);
CREATE INDEX idx_orders_date ON orders (order_date);
CREATE INDEX idx_products_low_stock ON products (stock_qty) WHERE stock_qty < 10;

EXPLAIN
SELECT * FROM orders
WHERE customer_id = 1
  AND order_date >= CURRENT_DATE - 7;

EXPLAIN
SELECT * FROM orders
WHERE order_date >= CURRENT_DATE - 7;

EXPLAIN
SELECT * FROM products
WHERE stock_qty < 10;

SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;

DROP INDEX idx_orders_date;

SELECT 'SECTION 8: TRANSACTIONS AND CONCURRENCY' AS section;

BEGIN;
UPDATE products SET stock_qty = stock_qty - 1 WHERE sku = 'PH-100';
SELECT sku, stock_qty FROM products WHERE sku = 'PH-100';
ROLLBACK;

SELECT sku, stock_qty FROM products WHERE sku = 'PH-100';

BEGIN;
INSERT INTO orders (customer_id, status) VALUES (1, 'pending');
SAVEPOINT after_order;
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval('orders_order_id_seq'), 1, 1, 599.00);
ROLLBACK TO SAVEPOINT after_order;
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval('orders_order_id_seq'), 2, 1, 1299.00);
COMMIT;

SHOW transaction_isolation;

BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT stock_qty FROM products WHERE sku = 'PH-100';
COMMIT;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT SUM(stock_qty) FROM products;
COMMIT;

UPDATE products SET stock_qty = 1 WHERE sku = 'LP-200';

CREATE OR REPLACE FUNCTION buy_product(p_customer_id INT, p_product_id INT, p_qty INT)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id INT;
    v_price    DECIMAL(10,2);
BEGIN
    UPDATE products
    SET stock_qty = stock_qty - p_qty
    WHERE product_id = p_product_id
      AND stock_qty >= p_qty
      AND discontinued_at IS NULL
    RETURNING unit_price INTO v_price;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Insufficient stock or unavailable product: %', p_product_id
            USING ERRCODE = 'P0001';
    END IF;

    INSERT INTO orders (customer_id, status)
    VALUES (p_customer_id, 'paid')
    RETURNING order_id INTO v_order_id;

    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
    VALUES (v_order_id, p_product_id, p_qty, v_price);

    RETURN v_order_id;
END;
$$;

SELECT buy_product(1, 2, 1);
SELECT buy_product(2, 2, 1);

SELECT sku, stock_qty FROM products WHERE sku = 'LP-200';

UPDATE products SET stock_qty = 1 WHERE sku = 'LP-200';

BEGIN;
SELECT product_id, stock_qty
FROM products
WHERE sku = 'LP-200'
FOR UPDATE;
UPDATE products SET stock_qty = stock_qty - 1 WHERE sku = 'LP-200' AND stock_qty >= 1;
INSERT INTO orders (customer_id, status) VALUES (1, 'paid');
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval('orders_order_id_seq'), 2, 1, 1299.00);
COMMIT;

BEGIN;
SELECT product_id, stock_qty
FROM products
WHERE product_id IN (1, 2)
ORDER BY product_id
FOR UPDATE;
UPDATE products SET stock_qty = stock_qty + 5 WHERE product_id = 1;
UPDATE products SET stock_qty = stock_qty + 5 WHERE product_id = 2;
COMMIT;

BEGIN;
SELECT * FROM products WHERE product_id = 1 FOR UPDATE NOWAIT;
COMMIT;

BEGIN;
SELECT * FROM products
WHERE stock_qty > 0
ORDER BY product_id
LIMIT 1
FOR UPDATE SKIP LOCKED;
COMMIT;

SELECT locktype, relation::regclass AS relation, mode, granted, pid
FROM pg_locks
WHERE relation IS NOT NULL
  AND pid <> pg_backend_pid();

SELECT pid, state, wait_event_type, wait_event, query
FROM pg_stat_activity
WHERE datname = current_database()
  AND pid <> pg_backend_pid();

SHOW deadlock_timeout;
