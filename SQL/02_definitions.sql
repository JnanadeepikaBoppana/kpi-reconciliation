-- ============================================================
-- 02_definitions.sql
-- The three "active customer" definitions, computed two ways:
--   NAIVE    = how each team computes it today (errors included)
--   GOVERNED = agreed rules: count people, UTC, real sales, net of refunds
--
-- Results:
--   Marketing  498 (naive) -> 498 (governed)
--   Finance    328 (naive) -> 278 (governed)
--   Product    451 (naive) -> 459 (governed)
-- ============================================================


-- ============================================================
-- NAIVE DEFINITIONS  (reproduce the disagreement)
-- ============================================================

-- Marketing, naive: email open/click in the last 90 days.
-- (Already keyed by customer_unique_id -> no dedup problem.)
SELECT COUNT(DISTINCT customer_unique_id) AS marketing_active_naive
FROM email_engagement
WHERE event_ts_utc >= '2025-04-01 00:00:00'
  AND event_ts_utc <= '2025-06-30 23:59:59';


-- Finance, naive: any Q2 order, counting customer_id (ignores status + refunds).
SELECT COUNT(DISTINCT customer_id) AS finance_active_naive
FROM orders
WHERE order_purchase_timestamp_utc >= '2025-04-01 00:00:00'
  AND order_purchase_timestamp_utc <= '2025-06-30 23:59:59';


-- Product, naive: June order OR June login, using raw Pacific login time.
WITH june_orders AS (
    SELECT DISTINCT customer_id AS acct
    FROM orders
    WHERE order_purchase_timestamp_utc >= '2025-06-01 00:00:00'
      AND order_purchase_timestamp_utc <= '2025-06-30 23:59:59'
),
june_logins AS (
    SELECT DISTINCT customer_unique_id AS acct
    FROM logins
    WHERE login_ts_pacific >= '2025-06-01 00:00:00'
      AND login_ts_pacific <= '2025-06-30 23:59:59'
)
SELECT COUNT(*) AS product_active_naive
FROM (
    SELECT acct FROM june_orders
    UNION
    SELECT acct FROM june_logins
) combined;


-- ============================================================
-- GOVERNED DEFINITIONS  (the trusted numbers)
--
-- Governance rules:
--   1. Count people (customer_unique_id), never accounts (customer_id).
--   2. All times UTC (logins converted from Pacific, +7 hours).
--   3. A sale = order_status IN ('delivered','shipped').
--   4. "Paid this quarter" = Q2 sale not refunded as of the as-of date.
-- ============================================================

-- Governed Finance -> 278
SELECT COUNT(DISTINCT cu.customer_unique_id) AS finance_active_governed
FROM orders o
JOIN customers cu ON cu.customer_id = o.customer_id     -- rule 1: real person
LEFT JOIN refunds r ON r.order_id = o.order_id          -- attach refund info
WHERE o.order_purchase_timestamp_utc >= '2025-04-01 00:00:00'
  AND o.order_purchase_timestamp_utc <= '2025-06-30 23:59:59'
  AND o.order_status IN ('delivered','shipped')          -- rule 3: real sales
  AND r.order_id IS NULL;                                -- rule 4: not refunded


-- Governed Product -> 459
WITH june_orders AS (
    SELECT DISTINCT cu.customer_unique_id AS person
    FROM orders o
    JOIN customers cu ON cu.customer_id = o.customer_id   -- fix: real person
    WHERE o.order_purchase_timestamp_utc >= '2025-06-01 00:00:00'
      AND o.order_purchase_timestamp_utc <= '2025-06-30 23:59:59'
),
june_logins AS (
    SELECT DISTINCT customer_unique_id AS person
    FROM logins
    WHERE login_ts_pacific + INTERVAL '7 hours' >= '2025-06-01 00:00:00'  -- fix: Pacific->UTC
      AND login_ts_pacific + INTERVAL '7 hours' <= '2025-06-30 23:59:59'
)
SELECT COUNT(*) AS product_active_governed
FROM (
    SELECT person FROM june_orders
    UNION
    SELECT person FROM june_logins
) combined;


-- Governed Marketing -> 498 (verify it was already clean: rows vs distinct people)
SELECT
    COUNT(*)                            AS total_email_rows,
    COUNT(DISTINCT customer_unique_id)  AS distinct_people
FROM email_engagement
WHERE event_ts_utc >= '2025-04-01 00:00:00'
  AND event_ts_utc <= '2025-06-30 23:59:59';
