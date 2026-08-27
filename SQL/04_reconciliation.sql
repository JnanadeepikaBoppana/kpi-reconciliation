-- ============================================================
-- 04_reconciliation.sql
-- Decompose the finance drop (328 naive -> 278 governed) into named causes,
-- plus quantify the cross-cutting data-quality findings.
-- ============================================================


-- ------------------------------------------------------------
-- The finance bridge, all stages in one query.
-- Counts DISTINCT PEOPLE at each stage of qualification (not raw order
-- removals), so a customer with one refunded + one clean order is kept.
--
-- Result:  s1 = 326  ->  s2 = 295  ->  s3 = 278
-- Waterfall:  328 (naive accounts)
--             326  (-2  dedup identities)
--             295  (-31 remove non-sales)
--             278  (-17 remove refunds)
-- ------------------------------------------------------------
WITH q2_orders AS (
    SELECT o.order_id,
           o.order_status,
           cu.customer_unique_id,
           r.order_id AS refund_match
    FROM orders o
    JOIN customers cu ON cu.customer_id = o.customer_id
    LEFT JOIN refunds r ON r.order_id = o.order_id
    WHERE o.order_purchase_timestamp_utc BETWEEN '2025-04-01' AND '2025-06-30 23:59:59'
)
SELECT
    -- Stage 1: dedup only (people with ANY Q2 order)
    COUNT(DISTINCT customer_unique_id) AS s1_dedup_people,

    -- Stage 2: + real sales only (delivered/shipped)
    COUNT(DISTINCT CASE WHEN order_status IN ('delivered','shipped')
                        THEN customer_unique_id END) AS s2_real_sales,

    -- Stage 3: + not refunded (final governed number)
    COUNT(DISTINCT CASE WHEN order_status IN ('delivered','shipped')
                         AND refund_match IS NULL
                        THEN customer_unique_id END) AS s3_governed
FROM q2_orders;


-- ------------------------------------------------------------
-- Cross-cutting finding: duplicate-identity revenue exposure.
-- Revenue sitting under duplicate accounts that would be misattributed
-- if grouped by customer_id instead of customer_unique_id.
-- Result: 98 accounts / 70 people / $34,064.45 in completed sales.
-- ------------------------------------------------------------
WITH dup_people AS (
    SELECT customer_unique_id
    FROM customers
    GROUP BY customer_unique_id
    HAVING COUNT(*) > 1
)
SELECT
    COUNT(DISTINCT c.customer_id)        AS accounts_involved,
    COUNT(DISTINCT c.customer_unique_id) AS people_involved,
    ROUND(SUM(p.payment_value), 2)       AS revenue_under_dup_accounts
FROM customers c
JOIN dup_people d ON d.customer_unique_id = c.customer_unique_id
JOIN orders o     ON o.customer_id = c.customer_id
JOIN payments p   ON p.order_id = o.order_id
WHERE o.order_status IN ('delivered','shipped');
