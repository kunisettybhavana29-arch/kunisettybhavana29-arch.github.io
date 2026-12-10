-- Retail CRM customer segmentation: Online Retail II (UCI), Dec 2009 to Dec 2011
-- Run in SQLite (DB Browser for SQLite) after importing online_retail_II.csv as table "sales".

-- 1. Clean the data: drop exact duplicate rows, cancellations (invoice starts with C),
--    rows with no customer ID, and rows with zero or negative quantity or price.
CREATE VIEW clean_sales AS
SELECT DISTINCT invoice, stock_code, description, quantity, invoice_date, price, customer_id, country
FROM sales
WHERE customer_id IS NOT NULL
  AND invoice NOT LIKE 'C%'
  AND quantity > 0
  AND price > 0;

-- 2. Data overview
SELECT COUNT(*)                     AS line_items,
       COUNT(DISTINCT invoice)      AS orders,
       COUNT(DISTINCT customer_id)  AS customers,
       ROUND(SUM(quantity * price)) AS revenue_gbp
FROM clean_sales;

-- 3. One row per customer: recency, frequency, monetary (RFM).
--    Reference date = the day after the last order in the data (2011-12-10).
CREATE VIEW customer_rfm AS
SELECT customer_id,
       CAST(julianday('2011-12-10') - julianday(MAX(invoice_date)) AS INT) AS recency_days,
       COUNT(DISTINCT invoice)                                             AS orders,
       ROUND(SUM(quantity * price), 2)                                     AS revenue_gbp
FROM clean_sales
GROUP BY customer_id;

-- 4. Segment rules (these become the CRM business rules BR-R01 to BR-R03)
CREATE VIEW customer_segments AS
SELECT *,
  CASE
    WHEN recency_days <= 90  AND orders >= 10 THEN 'Champions'
    WHEN recency_days <= 90  AND orders >= 2  THEN 'Loyal'
    WHEN recency_days <= 90                   THEN 'New / one-time'
    WHEN recency_days <= 365 AND orders >= 2  THEN 'At risk'
    WHEN recency_days <= 365                  THEN 'Drifting one-time'
    ELSE 'Lost'
  END AS segment
FROM customer_rfm;

-- 5. Segment sizes and revenue share
SELECT segment,
       COUNT(*)                                                     AS customers,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM customer_segments), 1) AS pct_customers,
       ROUND(SUM(revenue_gbp))                                      AS revenue_gbp,
       ROUND(100.0 * SUM(revenue_gbp) / (SELECT SUM(revenue_gbp) FROM customer_segments), 1) AS pct_revenue,
       ROUND(AVG(revenue_gbp))                                      AS avg_revenue_gbp,
       ROUND(AVG(orders), 1)                                        AS avg_orders
FROM customer_segments
GROUP BY segment
ORDER BY revenue_gbp DESC;

-- 6. Repeat purchase rate
SELECT ROUND(100.0 * SUM(orders >= 2) / COUNT(*), 1) AS repeat_rate_pct
FROM customer_rfm;

-- 7. Revenue concentration: share of revenue from the top 20% of customers
WITH ranked AS (
  SELECT revenue_gbp, NTILE(5) OVER (ORDER BY revenue_gbp DESC) AS quintile
  FROM customer_rfm
)
SELECT quintile,
       COUNT(*) AS customers,
       ROUND(100.0 * SUM(revenue_gbp) / (SELECT SUM(revenue_gbp) FROM customer_rfm), 1) AS pct_revenue
FROM ranked
GROUP BY quintile
ORDER BY quintile;
