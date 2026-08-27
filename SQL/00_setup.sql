-- ============================================================
-- 00_setup.sql
-- KPI Reconciliation & Metric Governance
-- Creates the six tables and confirms the data loaded correctly.
-- Load order: run this first, then import the six CSVs from /data.
-- Dialect: PostgreSQL
-- ============================================================

CREATE TABLE customers (
    customer_id         TEXT,
    customer_unique_id  TEXT,
    signup_date         DATE,
    state               TEXT
);

CREATE TABLE orders (
    order_id                     TEXT,
    customer_id                  TEXT,
    order_purchase_timestamp_utc TIMESTAMP,
    order_status                 TEXT
);

CREATE TABLE payments (
    order_id       TEXT,
    payment_value  NUMERIC(10,2)
);

CREATE TABLE refunds (
    order_id      TEXT,
    refund_date   DATE,
    refund_value  NUMERIC(10,2)
);

CREATE TABLE email_engagement (
    customer_unique_id  TEXT,
    event_type          TEXT,
    event_ts_utc        TIMESTAMP
);

CREATE TABLE logins (
    customer_unique_id  TEXT,
    login_ts_pacific    TIMESTAMP   -- NOTE: stored in US/Pacific, not UTC (see profiling)
);

-- Row-count check after loading the CSVs.
-- Expected: customers 1080, orders 2415, payments 2415,
--           refunds 129, email_engagement 4408, logins 2743.
SELECT 'customers'        AS tbl, COUNT(*) FROM customers
UNION ALL SELECT 'orders',            COUNT(*) FROM orders
UNION ALL SELECT 'payments',          COUNT(*) FROM payments
UNION ALL SELECT 'refunds',           COUNT(*) FROM refunds
UNION ALL SELECT 'email_engagement',  COUNT(*) FROM email_engagement
UNION ALL SELECT 'logins',            COUNT(*) FROM logins;
