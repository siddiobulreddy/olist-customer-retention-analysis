-- =====================================================================
-- OLIST PROJECT: 02 - VIEWS (cleaning rules and dashboard feeds)
-- Run after the tables are loaded. Run the statements in this order,
-- because later views depend on earlier ones.
-- =====================================================================

-- ---------- CLEANING VIEWS ----------

-- Delivered orders with a delivery date, plus the real customer ID.
-- Canceled/unfinished orders are excluded; check: 96470 rows
CREATE VIEW delivered_orders AS
SELECT o.*, c.customer_unique_id, c.customer_state
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

-- One review per order (the newest). check: 98673 rows
CREATE VIEW order_review_clean AS
SELECT DISTINCT ON (order_id) order_id, review_score
FROM order_reviews
ORDER BY order_id, review_creation_date DESC;

-- One total payment per order. check: 99440 rows
CREATE VIEW order_revenue AS
SELECT order_id, SUM(payment_value) AS revenue
FROM order_payments
GROUP BY order_id;

-- ---------- HELPER VIEWS ----------

-- Orders per customer
CREATE VIEW customer_orders AS
SELECT customer_unique_id, COUNT(*) AS orders_count
FROM delivered_orders
GROUP BY customer_unique_id;

-- Orders and number of different purchase days per customer
CREATE VIEW customer_days AS
SELECT customer_unique_id,
       COUNT(*) AS orders_count,
       COUNT(DISTINCT order_purchase_timestamp::date) AS days_count
FROM delivered_orders
GROUP BY customer_unique_id;

-- Each customer's first order. check: 93350 rows
CREATE VIEW first_orders AS
SELECT DISTINCT ON (customer_unique_id)
       customer_unique_id, order_id,
       order_delivered_customer_date, order_estimated_delivery_date
FROM delivered_orders
ORDER BY customer_unique_id, order_purchase_timestamp, order_id;

-- Total spend per customer
CREATE VIEW customer_money AS
SELECT d.customer_unique_id,
       SUM(COALESCE(r.revenue, 0)) AS total_spent
FROM delivered_orders d
LEFT JOIN order_revenue r ON d.order_id = r.order_id
GROUP BY d.customer_unique_id;

-- ---------- DASHBOARD VIEWS (read by Power BI) ----------

-- 1 row: 93350 | 2801 | 3.00 | 96470 | 7826 | 8.11
CREATE VIEW dash_kpi AS
SELECT total_customers,
       repeat_customers,
       ROUND(100.0 * repeat_customers / total_customers, 2) AS repeat_percent,
       delivered_orders,
       late_orders,
       ROUND(100.0 * late_orders / delivered_orders, 2) AS late_percent
FROM (
    SELECT
        (SELECT COUNT(*) FROM customer_days) AS total_customers,
        (SELECT COUNT(*) FROM customer_days WHERE orders_count > 1) AS repeat_customers,
        (SELECT COUNT(*) FROM delivered_orders) AS delivered_orders,
        (SELECT COUNT(*) FROM delivered_orders
         WHERE order_delivered_customer_date > order_estimated_delivery_date) AS late_orders
) t;

-- 9 rows: 1 -> 90549, 2 -> 2573, ...
CREATE VIEW dash_orders_per_customer AS
SELECT orders_count, COUNT(*) AS customers
FROM customer_days
GROUP BY orders_count;

-- 17 rows, MA 19.67 at the top
CREATE VIEW dash_state_delivery AS
SELECT customer_state,
       COUNT(*) AS orders,
       SUM(CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                THEN 1 ELSE 0 END) AS late_orders,
       ROUND(100.0 * SUM(CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                              THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_percent
FROM delivered_orders
GROUP BY customer_state
HAVING COUNT(*) >= 500;

-- Late 7661 / 2.57 | On time 88163 / 4.29
CREATE VIEW dash_review_by_delivery AS
SELECT CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
            THEN 'Late' ELSE 'On time' END AS delivery,
       COUNT(*) AS orders,
       ROUND(AVG(r.review_score), 2) AS avg_review
FROM delivered_orders o
JOIN order_review_clean r ON o.order_id = r.order_id
GROUP BY 1;

-- Late 7605 / 192 / 2.52 | On time 85745 / 2609 / 3.04
CREATE VIEW dash_first_order AS
SELECT CASE WHEN f.order_delivered_customer_date > f.order_estimated_delivery_date
            THEN 'Late' ELSE 'On time' END AS first_delivery,
       COUNT(*) AS customers,
       SUM(CASE WHEN c.orders_count > 1 THEN 1 ELSE 0 END) AS came_back,
       ROUND(100.0 * SUM(CASE WHEN c.orders_count > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS came_back_percent
FROM first_orders f
JOIN customer_days c ON f.customer_unique_id = c.customer_unique_id
GROUP BY 1;

-- Repeat 2801 / 864357 / 309 | One-time 90549 / 14556726 / 161
CREATE VIEW dash_money AS
SELECT CASE WHEN c.orders_count > 1 THEN 'Repeat customers'
            ELSE 'One-time customers' END AS customer_type,
       COUNT(*) AS customers,
       ROUND(SUM(m.total_spent), 0) AS total_revenue,
       ROUND(AVG(m.total_spent), 0) AS revenue_per_customer
FROM customer_days c
JOIN customer_money m ON c.customer_unique_id = m.customer_unique_id
GROUP BY 1;

-- 829 | 587 | 492 | 413 | 480
CREATE VIEW dash_wait_time AS
WITH numbered_orders AS (
    SELECT customer_unique_id,
           order_purchase_timestamp,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                              ORDER BY order_purchase_timestamp, order_id) AS order_number
    FROM delivered_orders
),
first_and_second AS (
    SELECT f.customer_unique_id,
           s.order_purchase_timestamp::date - f.order_purchase_timestamp::date AS days_between
    FROM numbered_orders f
    JOIN numbered_orders s ON f.customer_unique_id = s.customer_unique_id
    WHERE f.order_number = 1 AND s.order_number = 2
)
SELECT CASE WHEN days_between = 0   THEN '1. Same day'
            WHEN days_between <= 30  THEN '2. 1-30 days'
            WHEN days_between <= 90  THEN '3. 31-90 days'
            WHEN days_between <= 180 THEN '4. 91-180 days'
            ELSE '5. Over 180 days' END AS wait_time,
       COUNT(*) AS customers
FROM first_and_second
GROUP BY 1;

-- 15 rows, first row 2017-01 | 717 | 4 | 6 | 0.84
CREATE VIEW dash_cohort AS
WITH first_order AS (
    SELECT customer_unique_id,
           MIN(order_purchase_timestamp::date) AS first_date
    FROM delivered_orders
    GROUP BY customer_unique_id
),
next_order AS (
    SELECT f.customer_unique_id,
           MIN(d.order_purchase_timestamp::date) AS next_date
    FROM first_order f
    JOIN delivered_orders d
      ON d.customer_unique_id = f.customer_unique_id
     AND d.order_purchase_timestamp::date > f.first_date
    GROUP BY f.customer_unique_id
)
SELECT TO_CHAR(f.first_date, 'YYYY-MM') AS first_order_month,
       COUNT(*) AS new_customers,
       SUM(CASE WHEN n.next_date - f.first_date <= 30 THEN 1 ELSE 0 END) AS back_in_30_days,
       SUM(CASE WHEN n.next_date - f.first_date <= 90 THEN 1 ELSE 0 END) AS back_in_90_days,
       ROUND(100.0 * SUM(CASE WHEN n.next_date - f.first_date <= 90 THEN 1 ELSE 0 END) / COUNT(*), 2) AS back_90_percent
FROM first_order f
LEFT JOIN next_order n ON f.customer_unique_id = n.customer_unique_id
WHERE f.first_date >= '2017-01-01'
  AND f.first_date <  '2018-04-01'
GROUP BY 1;

-- 2801 | 7659 | 29324 | 10722 | 42844
CREATE VIEW dash_segments AS
WITH customer_summary AS (
    SELECT d.customer_unique_id,
           COUNT(*) AS orders,
           SUM(COALESCE(r.revenue, 0)) AS total_spent,
           MAX(d.order_purchase_timestamp::date) AS last_order_date
    FROM delivered_orders d
    LEFT JOIN order_revenue r ON d.order_id = r.order_id
    GROUP BY d.customer_unique_id
),
with_days AS (
    SELECT *,
           (SELECT MAX(order_purchase_timestamp::date) FROM delivered_orders)
               - last_order_date AS days_since_last_order
    FROM customer_summary
)
SELECT CASE WHEN orders >= 2 THEN '1. Loyal (2+ orders)'
            WHEN days_since_last_order <= 180 AND total_spent >= 200 THEN '2. Recent big spenders'
            WHEN days_since_last_order <= 180 THEN '3. Recent small spenders'
            WHEN total_spent >= 200 THEN '4. Old big spenders'
            ELSE '5. Old small spenders' END AS segment,
       COUNT(*) AS customers,
       ROUND(SUM(total_spent), 0) AS total_revenue,
       ROUND(AVG(total_spent), 0) AS avg_spent
FROM with_days
GROUP BY 1;

-- 90549 | 2015 | 786
CREATE VIEW dash_return_split AS
SELECT 'Bought once' AS group_name, COUNT(*) AS customers
FROM customer_days WHERE orders_count = 1
UNION ALL
SELECT 'Came back on another day', COUNT(*)
FROM customer_days WHERE days_count > 1
UNION ALL
SELECT 'Same-day orders only', COUNT(*)
FROM customer_days WHERE orders_count > 1 AND days_count = 1;
