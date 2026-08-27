-- ============================================================
-- 01_profiling.sql
-- Phase 1: Find the data-quality issues BEFORE fixing anything.
-- Each query below surfaces one seeded problem.
-- ============================================================


-- ------------------------------------------------------------
-- 1. How many real people are hiding behind the accounts?
--    (1,080 accounts vs 1,000 real people -> 80 duplicate identities)
-- ------------------------------------------------------------
SELECT
    COUNT(*)                            AS total_accounts,
    COUNT(DISTINCT customer_unique_id)  AS real_people
FROM customers;


-- ------------------------------------------------------------
-- 2. Show the actual duplicate identities (one person, two accounts).
-- ------------------------------------------------------------
SELECT
    customer_unique_id,
    COUNT(*)                       AS num_accounts,
    STRING_AGG(customer_id, ', ')  AS account_ids
FROM customers
GROUP BY customer_unique_id
HAVING COUNT(*) > 1
ORDER BY customer_unique_id;


-- ------------------------------------------------------------
-- 3. What order statuses exist, and which are real sales?
--    (delivered/shipped = sales; canceled/unavailable = not)
-- ------------------------------------------------------------
SELECT
    order_status,
    COUNT(*)                                           AS num_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_total
FROM orders
GROUP BY order_status
ORDER BY num_orders DESC;


-- ------------------------------------------------------------
-- 4. Do refunds land in the same period as the purchase?
--    (refunds recorded 10-40 days later -> a Q2 sale can be refunded in Q3)
-- ------------------------------------------------------------
SELECT
    o.order_id,
    o.order_purchase_timestamp_utc                       AS purchased,
    r.refund_date                                        AS refunded,
    r.refund_date - o.order_purchase_timestamp_utc::date AS days_gap
FROM refunds r
JOIN orders o ON o.order_id = r.order_id
ORDER BY days_gap DESC
LIMIT 20;


-- ------------------------------------------------------------
-- 5. Who is missing from the email data entirely?
--    (~306 people have no email rows -> a naive INNER JOIN would drop them)
-- ------------------------------------------------------------
SELECT
    COUNT(DISTINCT c.customer_unique_id) AS people_with_no_email
FROM customers c
LEFT JOIN email_engagement e
       ON e.customer_unique_id = c.customer_unique_id
WHERE e.customer_unique_id IS NULL;


-- ------------------------------------------------------------
-- 6. The timezone trap: logins are in Pacific, everything else is UTC.
--    Inspect the May/June boundary where naive vs corrected month differ.
-- ------------------------------------------------------------
SELECT
    customer_unique_id,
    login_ts_pacific                                          AS stored_pacific,
    login_ts_pacific + INTERVAL '7 hours'                     AS actual_utc,
    DATE_TRUNC('month', login_ts_pacific)                     AS month_if_naive,
    DATE_TRUNC('month', login_ts_pacific + INTERVAL '7 hours') AS month_if_correct
FROM logins
WHERE login_ts_pacific BETWEEN '2025-05-31 18:00:00' AND '2025-06-01 06:00:00'
ORDER BY login_ts_pacific;


-- Quantify the whole problem: how many logins change month once corrected?
-- (Result: 540 login records)
SELECT COUNT(*) AS logins_that_change_month
FROM logins
WHERE DATE_TRUNC('month', login_ts_pacific)
   <> DATE_TRUNC('month', login_ts_pacific + INTERVAL '7 hours');
