-- ============================================================
-- Order Return Risk Predictor — In-Depth SQL Analysis
-- Dataset: ShopIN (public synthetic e-commerce data, CC0)
--   16,091 orders, 1 Jan 2023–31 Dec 2024; 1,891 returns.
--   Modelling table: 14,121 delivered orders.
-- Dialect: Google BigQuery Standard SQL
-- Replace `shopin.` with your dataset name before running.
-- Verified results (from the notebook, 163 cells):
--   return rate 9.56% of all orders, 10.90% of delivered orders
--   (1,539 of 14,121). Approved returns only count as returned;
--   266 orders with only rejected / pending returns count as not returned.
--   LightGBM tuned AUC 0.687, PR-AUC 0.213; top 10% riskiest
--   orders capture 23.5% of returns. Section 7: demand forecast
--   seasonal-naive MAPE 4.6%, cost per order INR 383,
--   DS-1 Delhi / DS-2 Mumbai city proxies.
--   No discount column exists in ShopIN — price band is used instead.
-- ============================================================

-- ------------------------------------------------------------
-- 1. DATA UNDERSTANDING — row counts, date range, status mix
-- ------------------------------------------------------------

-- 1.1 Row counts for every table
SELECT 'orders' AS table_name, COUNT(*) AS rows FROM `shopin.orders`
UNION ALL SELECT 'order_items', COUNT(*) FROM `shopin.order_items`
UNION ALL SELECT 'customers', COUNT(*) FROM `shopin.customers`
UNION ALL SELECT 'sellers', COUNT(*) FROM `shopin.sellers`
UNION ALL SELECT 'products', COUNT(*) FROM `shopin.products`
UNION ALL SELECT 'payments', COUNT(*) FROM `shopin.payments`
UNION ALL SELECT 'returns', COUNT(*) FROM `shopin.returns`;

-- 1.2 Date range and order status
SELECT
  MIN(order_purchase_timestamp) AS first_order,
  MAX(order_purchase_timestamp) AS last_order,
  order_status,
  COUNT(*) AS orders
FROM `shopin.orders`
GROUP BY order_status
ORDER BY orders DESC;

-- 1.3 Return status mix — approved is the target, rejected / pending are not
SELECT
  return_status,
  COUNT(*) AS returns,
  COUNT(DISTINCT order_id) AS orders_affected
FROM `shopin.returns`
GROUP BY return_status
ORDER BY returns DESC;

-- 1.4 Missing delivery dates — delivery_date_raw is 17.4% null;
-- use the clean delivered / estimated date columns, not delivery_date_raw.
SELECT
  COUNT(*) AS orders,
  SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivered_date,
  SUM(CASE WHEN order_estimated_delivery_date IS NULL THEN 1 ELSE 0 END) AS missing_estimated_date,
  SUM(CASE WHEN delivery_date_raw IS NULL THEN 1 ELSE 0 END) AS missing_delivery_date_raw
FROM `shopin.orders`;

-- ------------------------------------------------------------
-- 2. RETURN DIAGNOSIS — who returns, what, and why
-- ------------------------------------------------------------

-- 2.1 Return rate overall and of delivered orders only
-- Verified: 9.56% of all orders, 10.90% of delivered orders.
SELECT
  COUNT(DISTINCT o.order_id) AS total_orders,
  COUNT(DISTINCT CASE WHEN o.order_status = 'delivered' THEN o.order_id END) AS delivered_orders,
  COUNT(DISTINCT r.order_id) AS orders_with_approved_return,
  ROUND(100.0 * COUNT(DISTINCT r.order_id) / COUNT(DISTINCT o.order_id), 2) AS return_rate_all_pct,
  ROUND(100.0 * COUNT(DISTINCT r.order_id) / COUNT(DISTINCT CASE WHEN o.order_status = 'delivered' THEN o.order_id END), 2) AS return_rate_delivered_pct
FROM `shopin.orders` o
LEFT JOIN `shopin.returns` r
  ON o.order_id = r.order_id AND r.return_status = 'approved';

-- 2.2 Return rate by product category
-- Verified: fashion_women 24.5%, fashion_men 23.2%, footwear 20.2%, grocery 0.8%.
SELECT
  p.product_category_name,
  COUNT(DISTINCT i.order_id) AS orders,
  COUNT(DISTINCT r.order_id) AS orders_with_approved_return,
  ROUND(100.0 * COUNT(DISTINCT r.order_id) / COUNT(DISTINCT i.order_id), 2) AS return_rate_pct
FROM `shopin.order_items` i
JOIN `shopin.products` p ON i.product_id = p.product_id
LEFT JOIN `shopin.returns` r
  ON i.order_id = r.order_id AND i.product_id = r.product_id AND r.return_status = 'approved'
GROUP BY p.product_category_name
HAVING COUNT(DISTINCT i.order_id) >= 50
ORDER BY return_rate_pct DESC;

-- 2.3 Why do orders come back? Share of approved returns by reason
-- Verified: size issue 33.1% of approved returns.
SELECT
  return_reason,
  COUNT(*) AS approved_returns,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS share_pct
FROM `shopin.returns`
WHERE return_status = 'approved'
GROUP BY return_reason
ORDER BY approved_returns DESC;

-- 2.4 How fast do customers ask for a return? Delivery -> return request
-- Verified: median 9.1 days from delivery to return request.
SELECT
  APPROX_QUANTILES(DATE_DIFF(r.return_requested_date, o.order_delivered_customer_date, DAY), 2)[OFFSET(1)] AS median_days_delivery_to_return,
  APPROX_QUANTILES(DATE_DIFF(r.return_requested_date, o.order_delivered_customer_date, DAY), 100)[OFFSET(90)] AS p90_days_delivery_to_return,
  COUNT(*) AS approved_returns
FROM `shopin.returns` r
JOIN `shopin.orders` o ON r.order_id = o.order_id
WHERE r.return_status = 'approved'
  AND o.order_delivered_customer_date IS NOT NULL
  AND r.return_requested_date >= o.order_delivered_customer_date;

-- 2.5 Return rate by basket size — 1 item 6.5% vs 3 items 17.5%
SELECT
  basket.n_items,
  COUNT(*) AS delivered_orders,
  ROUND(100.0 * SUM(CASE WHEN r.order_id IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct
FROM (
  SELECT order_id, COUNT(*) AS n_items FROM `shopin.order_items` GROUP BY order_id
) basket
JOIN `shopin.orders` o ON basket.order_id = o.order_id
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON basket.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY basket.n_items
ORDER BY basket.n_items;

-- 2.6 Return rate by payment method — COD 9.1%, EMI highest at 11.1%
SELECT
  pay.payment_method,
  COUNT(DISTINCT o.order_id) AS delivered_orders,
  COUNT(DISTINCT r.order_id) AS orders_with_approved_return,
  ROUND(100.0 * COUNT(DISTINCT r.order_id) / COUNT(DISTINCT o.order_id), 2) AS return_rate_pct
FROM `shopin.orders` o
JOIN `shopin.payments` pay ON o.order_id = pay.order_id
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY pay.payment_method
ORDER BY return_rate_pct DESC;

-- 2.7 Return rate by month — Oct–Nov hold 38.8% of orders, but return rate is flat
-- Verified: Oct–Nov return rate 9.7% vs 9.5% in other months.
SELECT
  FORMAT_DATE('%Y-%m', DATE(order_purchase_timestamp)) AS order_month,
  COUNT(*) AS orders,
  ROUND(100.0 * SUM(CASE WHEN r.order_id IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct
FROM `shopin.orders` o
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
GROUP BY order_month
ORDER BY order_month;

-- 2.8 Return rate by customer state / city — where is the risk?
SELECT
  c.customer_state,
  COUNT(DISTINCT o.order_id) AS delivered_orders,
  COUNT(DISTINCT r.order_id) AS orders_with_approved_return,
  ROUND(100.0 * COUNT(DISTINCT r.order_id) / COUNT(DISTINCT o.order_id), 2) AS return_rate_pct
FROM `shopin.orders` o
JOIN `shopin.customers` c ON o.customer_id = c.customer_id
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY return_rate_pct DESC;

-- ------------------------------------------------------------
-- 3. FEATURE ENGINEERING — the modelling table, in SQL
-- Target: approved return (1) vs not (0), one row per delivered order.
-- Customer history uses EARLIER orders only (no future leakage).
-- ------------------------------------------------------------

-- 3.1 One row per delivered order, with basket, price band and return flag
SELECT
  o.order_id,
  o.customer_id,
  o.order_purchase_timestamp,
  DATE_DIFF(o.order_delivered_customer_date, o.order_purchase_timestamp, DAY) AS delivery_days,
  CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END AS is_late,
  basket.n_items,
  basket.total_price,
  basket.total_freight,
  CASE
    WHEN basket.total_price < 1000 THEN 'under 1000'
    WHEN basket.total_price < 5000 THEN '1000-5000'
    WHEN basket.total_price < 20000 THEN '5000-20000'
    ELSE 'over 20000'
  END AS price_band,
  pay.payment_method,
  CASE WHEN r.order_id IS NOT NULL THEN 1 ELSE 0 END AS is_returned
FROM `shopin.orders` o
JOIN (
  SELECT order_id, COUNT(*) AS n_items, SUM(price) AS total_price, SUM(freight_value) AS total_freight
  FROM `shopin.order_items` GROUP BY order_id
) basket ON o.order_id = basket.order_id
JOIN `shopin.payments` pay ON o.order_id = pay.order_id
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered';

-- 3.2 Customer history — past orders and past returns, earlier orders only
SELECT
  o.order_id,
  o.customer_id,
  o.order_purchase_timestamp,
  COUNT(*) OVER (
    PARTITION BY o.customer_id
    ORDER BY o.order_purchase_timestamp
    ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
  ) AS customer_prev_orders,
  SUM(CASE WHEN r.order_id IS NOT NULL THEN 1 ELSE 0 END) OVER (
    PARTITION BY o.customer_id
    ORDER BY o.order_purchase_timestamp
    ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
  ) AS customer_prev_returns
FROM `shopin.orders` o
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered';

-- 3.3 Time-based train / test split — the split the model actually uses
-- Train: before 1 Oct 2024 (10,653 orders). Test: Oct–Dec 2024 (3,468 orders, base rate 11.2%).
SELECT
  CASE WHEN order_purchase_timestamp < '2024-10-01' THEN 'train' ELSE 'test' END AS split,
  COUNT(*) AS orders,
  MIN(order_purchase_timestamp) AS first_order,
  MAX(order_purchase_timestamp) AS last_order
FROM `shopin.orders`
WHERE order_status = 'delivered'
GROUP BY split;

-- ------------------------------------------------------------
-- 4. SECTION 7 — OPS KPIs: demand, delivery, cost, city stores
-- ------------------------------------------------------------

-- 4.1 Demand by month — the series the forecast is built on
-- Seasonal naive MAPE 4.6%, WAPE 3.7% on Oct–Dec 2024 holdout.
-- Forecast Jan–Mar 2025: 390 / 380 / 425 = 1,195 orders.
SELECT
  FORMAT_DATE('%Y-%m', DATE(order_purchase_timestamp)) AS order_month,
  COUNT(*) AS orders,
  COUNT(DISTINCT customer_id) AS customers
FROM `shopin.orders`
GROUP BY order_month
ORDER BY order_month;

-- 4.2 Demand by category and month — which categories drive the forecast?
SELECT
  FORMAT_DATE('%Y-%m', DATE(o.order_purchase_timestamp)) AS order_month,
  p.product_category_name,
  COUNT(DISTINCT o.order_id) AS orders
FROM `shopin.orders` o
JOIN `shopin.order_items` i ON o.order_id = i.order_id
JOIN `shopin.products` p ON i.product_id = p.product_id
GROUP BY order_month, p.product_category_name
ORDER BY order_month, orders DESC;

-- 4.3 Delivery lag — does late delivery drive returns?
-- Verified: mean lag 7.45 days, median 7.41, 53.9% late (7,611 of 14,121).
-- Returned orders 7.48 days vs non-returned 7.45 — delivery does NOT drive returns.
-- Only 85 approved returns (5.3%) cited late delivery.
SELECT
  CASE WHEN r.order_id IS NOT NULL THEN 'returned' ELSE 'not_returned' END AS return_status,
  COUNT(*) AS delivered_orders,
  ROUND(AVG(DATE_DIFF(o.order_delivered_customer_date, o.order_purchase_timestamp, DAY)), 2) AS mean_delivery_days,
  APPROX_QUANTILES(DATE_DIFF(o.order_delivered_customer_date, o.order_purchase_timestamp, DAY), 2)[OFFSET(1)] AS median_delivery_days,
  ROUND(100.0 * SUM(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_rate_pct
FROM `shopin.orders` o
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY return_status;

-- 4.4 Cost per order — freight is measured; packaging INR 40 and labour INR 60 are stated assumptions
-- Verified: mean fulfilment cost INR 383 = freight INR 283 + packaging 40 + labour 60.
SELECT
  p.product_category_name,
  COUNT(DISTINCT o.order_id) AS delivered_orders,
  ROUND(AVG(i.freight_value), 2) AS mean_freight_inr,
  ROUND(AVG(i.freight_value) + 40 + 60, 2) AS mean_fulfilment_cost_inr
FROM `shopin.orders` o
JOIN `shopin.order_items` i ON o.order_id = i.order_id
JOIN `shopin.products` p ON i.product_id = p.product_id
WHERE o.order_status = 'delivered'
GROUP BY p.product_category_name
ORDER BY mean_fulfilment_cost_inr DESC;

-- 4.5 City-proxy dark stores — Delhi and Mumbai, 1,474 orders each
-- Proxies only, not real dark stores. Delhi: return 11.62%, AOV INR 21,406.
-- Mumbai: return 11.43%, AOV INR 19,383.
SELECT
  c.customer_city,
  COUNT(DISTINCT o.order_id) AS orders,
  COUNT(DISTINCT CASE WHEN o.order_status = 'delivered' THEN o.order_id END) AS delivered_orders,
  COUNT(DISTINCT r.order_id) AS orders_with_approved_return,
  ROUND(100.0 * COUNT(DISTINCT r.order_id) / COUNT(DISTINCT CASE WHEN o.order_status = 'delivered' THEN o.order_id END), 2) AS return_rate_delivered_pct,
  ROUND(AVG(i.price), 2) AS mean_item_price_inr,
  ROUND(AVG(DATE_DIFF(o.order_delivered_customer_date, o.order_purchase_timestamp, DAY)), 2) AS mean_delivery_days
FROM `shopin.orders` o
JOIN `shopin.customers` c ON o.customer_id = c.customer_id
JOIN `shopin.order_items` i ON o.order_id = i.order_id
LEFT JOIN (
  SELECT DISTINCT order_id FROM `shopin.returns` WHERE return_status = 'approved'
) r ON o.order_id = r.order_id
WHERE c.customer_city IN ('Delhi', 'Mumbai')
GROUP BY c.customer_city
ORDER BY orders DESC;

-- ------------------------------------------------------------
-- 5. BUSINESS RESULT — the model, in SQL terms
-- LightGBM tuned: AUC 0.687, PR-AUC 0.213, precision 0.192, recall 0.615.
-- Top 10% riskiest orders capture 23.5% of returns, precision 26.3%, 2.36x base rate.
-- Cheap in-app prompt at threshold 0.60: net saving INR 11,421 in the 3-month test.
-- Phone calls lost money at every threshold. Prompt breaks even at ~29% prevention.
-- These numbers come from the Python model run, not from SQL alone —
-- SQL builds the table; LightGBM scores it. Do not quote SQL as the model.
-- ------------------------------------------------------------

-- 5.1 The riskiest orders, ranked — what the model output looks like
-- Replace `test_predictions` with your scored table: order_id, return_probability, is_returned.
SELECT
  order_id,
  return_probability,
  is_returned
FROM `shopin.test_predictions`
ORDER BY return_probability DESC
LIMIT 20;
