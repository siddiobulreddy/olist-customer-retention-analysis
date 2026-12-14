-- =====================================================================
-- OLIST PROJECT: 03 - ANALYSIS QUERIES (PostgreSQL)
-- Run ONE query at a time: highlight it, then press F5.
-- Expected results are written in the comments.
-- =====================================================================

-- Q1. First 10 orders
SELECT order_id, customer_id, order_status, order_purchase_timestamp
FROM orders
LIMIT 10;

-- Q2. Delivered orders. Result: 96478
SELECT COUNT(*) AS delivered_orders
FROM orders
WHERE order_status = 'delivered';

-- Q3. Orders per status.
-- delivered 96478 | shipped 1107 | canceled 625 | unavailable 609
-- invoiced 314 | processing 301 | created 5 | approved 2
SELECT order_status, COUNT(*) AS orders
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- Q4. Orders with the customer's state (a join)
SELECT o.order_id, o.order_status, c.customer_state
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
LIMIT 10;

-- Q5. Real customers. Result: 96096 real customers | 99441 customer rows
SELECT COUNT(DISTINCT customer_unique_id) AS real_customers,
       COUNT(*) AS customer_rows
FROM customers;

-- Q9. Customers by number of orders.
-- 1 -> 90549 | 2 -> 2573 | 3 -> 181 | 4 -> 28 | 5 -> 9 | 6 -> 5 | 7 -> 3 | 9 -> 1 | 15 -> 1
SELECT orders_count, COUNT(*) AS customers
FROM customer_orders
GROUP BY orders_count
ORDER BY orders_count;

-- Q10. Repeat customers and customers who came back on another day.
-- Result: 93350 | 2801 | 2015
SELECT COUNT(*) AS total_customers,
       SUM(CASE WHEN orders_count > 1 THEN 1 ELSE 0 END) AS two_or_more_orders,
       SUM(CASE WHEN days_count > 1 THEN 1 ELSE 0 END) AS came_back_another_day
FROM customer_days;

-- Q11. Late deliveries. Result: 96470 | 7826 | 8.11
SELECT COUNT(*) AS delivered_orders,
       SUM(CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                THEN 1 ELSE 0 END) AS late_orders,
       ROUND(100.0 * SUM(CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                              THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_percent
FROM delivered_orders;

-- Q12. Review score, late vs on time. Result: Late 7661 / 2.57 | On time 88163 / 4.29
SELECT CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
            THEN 'Late' ELSE 'On time' END AS delivery,
       COUNT(*) AS orders,
       ROUND(AVG(r.review_score), 2) AS avg_review
FROM delivered_orders o
JOIN order_review_clean r ON o.order_id = r.order_id
GROUP BY delivery;

-- Q13. Late deliveries by state (17 rows). MA 19.67 at the top, PR 5.00 at the bottom
SELECT customer_state,
       COUNT(*) AS orders,
       SUM(CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                THEN 1 ELSE 0 END) AS late_orders,
       ROUND(100.0 * SUM(CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                              THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_percent
FROM delivered_orders
GROUP BY customer_state
HAVING COUNT(*) >= 500
ORDER BY late_percent DESC;

-- Q14. Late first order vs coming back. Result: Late 7605 / 192 / 2.52 | On time 85745 / 2609 / 3.04
SELECT CASE WHEN f.order_delivered_customer_date > f.order_estimated_delivery_date
            THEN 'Late' ELSE 'On time' END AS first_delivery,
       COUNT(*) AS customers,
       SUM(CASE WHEN c.orders_count > 1 THEN 1 ELSE 0 END) AS came_back,
       ROUND(100.0 * SUM(CASE WHEN c.orders_count > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS came_back_percent
FROM first_orders f
JOIN customer_days c ON f.customer_unique_id = c.customer_unique_id
GROUP BY first_delivery
ORDER BY first_delivery;

-- Q15. Money from repeat vs one-time customers.
-- Repeat 2801 / 864357 / 309 | One-time 90549 / 14556726 / 161
SELECT CASE WHEN c.orders_count > 1 THEN 'Repeat customers'
            ELSE 'One-time customers' END AS customer_type,
       COUNT(*) AS customers,
       ROUND(SUM(m.total_spent), 0) AS total_revenue,
       ROUND(AVG(m.total_spent), 0) AS revenue_per_customer
FROM customer_days c
JOIN customer_money m ON c.customer_unique_id = m.customer_unique_id
GROUP BY customer_type
ORDER BY customer_type DESC;

-- Q16. Waiting time before the second order (CTE + window function).
-- Same day 829 | 1-30 days 587 | 31-90 days 492 | 91-180 days 413 | Over 180 days 480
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
GROUP BY wait_time
ORDER BY wait_time;

-- Q17. Monthly retention (cohorts, CTEs).
-- 15 rows from 2017-01 (717 / 6 / 0.84) to 2018-03; overall 797 of 62033 back in 90 days (1.28%)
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
GROUP BY first_order_month
ORDER BY first_order_month;

-- Q18. Customer groups (RFM-style, CTEs).
-- 1 Loyal 2801 / 864357 | 2 Recent big 7659 / 3298604 | 3 Recent small 29324 / 2772853
-- 4 Old big 10722 / 4520854 | 5 Old small 42844 / 3964415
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
            WHEN days_since_last_order <= 180 AND total_spent >= 200 THEN '2. Recent big spenders (bought once)'
            WHEN days_since_last_order <= 180 THEN '3. Recent small spenders (bought once)'
            WHEN total_spent >= 200 THEN '4. Old big spenders (bought once)'
            ELSE '5. Old small spenders (bought once)' END AS segment,
       COUNT(*) AS customers,
       ROUND(SUM(total_spent), 0) AS total_revenue,
       ROUND(AVG(total_spent), 0) AS avg_spent
FROM with_days
GROUP BY segment
ORDER BY segment;
