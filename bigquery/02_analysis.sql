-- =====================================================================
-- MEADOW & CO — BigQuery rebuild: analysis queries
-- Run after 01_clean_views.sql. Each query answers one business question.
-- =====================================================================

-- Q1. Channel ROI: revenue, spend and ROAS for the 4 paid channels
WITH revenue AS (
  SELECT channel, SUM(net_revenue) AS revenue, COUNT(DISTINCT order_id) AS orders
  FROM meadow.vw_orders
  GROUP BY channel
),
spend AS (
  SELECT channel, SUM(spend) AS spend, SUM(clicks) AS clicks
  FROM meadow.vw_marketing_spend
  GROUP BY channel
)
SELECT
  s.channel,
  ROUND(r.revenue, 2)                             AS revenue,
  r.orders,
  ROUND(s.spend, 2)                               AS spend,
  ROUND(SAFE_DIVIDE(r.revenue, s.spend), 2)       AS roas,
  ROUND(SAFE_DIVIDE(s.spend, s.clicks), 2)        AS cpc,
  ROUND(SAFE_DIVIDE(s.spend, r.orders), 2)        AS cost_per_order
FROM spend s
LEFT JOIN revenue r USING (channel)
ORDER BY roas DESC;

-- Q2. Funnel leakage by device (checkout -> purchase is the key step)
SELECT
  COALESCE(device, 'Unknown')                                                 AS device,
  SUM(sessions)                                                               AS sessions,
  ROUND(SAFE_DIVIDE(SUM(add_to_cart),    SUM(sessions))       * 100, 1)       AS pct_session_to_cart,
  ROUND(SAFE_DIVIDE(SUM(begin_checkout), SUM(add_to_cart))    * 100, 1)       AS pct_cart_to_checkout,
  ROUND(SAFE_DIVIDE(SUM(purchases),      SUM(begin_checkout)) * 100, 1)       AS pct_checkout_to_purchase
FROM meadow.vw_web_funnel
GROUP BY device
ORDER BY sessions DESC;

-- Q3. Customer value by skincare persona (segment)
SELECT
  segment,
  COUNT(DISTINCT customer_id)                                            AS customers,
  ROUND(SUM(net_revenue), 2)                                             AS revenue,
  ROUND(SAFE_DIVIDE(SUM(net_revenue), COUNT(DISTINCT customer_id)), 2)   AS revenue_per_customer
FROM meadow.vw_orders
WHERE customer_id IS NOT NULL
GROUP BY segment
ORDER BY revenue_per_customer DESC;

-- Q4. RFM scoring + segments (same method as the MySQL vw_customer_rfm)
--     Recency and monetary use NTILE(5). Frequency uses FIXED tiers, because
--     most customers ordered once, and NTILE would scatter tied values
--     across buckets at random.
CREATE OR REPLACE VIEW meadow.vw_customer_rfm AS
WITH customer_orders AS (
  SELECT
    customer_id,
    COUNT(DISTINCT order_id) AS frequency,
    SUM(net_revenue)         AS monetary,
    MAX(order_date)          AS last_order_date
  FROM meadow.vw_orders
  WHERE customer_id IS NOT NULL          -- guest-checkout orders can't be segmented
  GROUP BY customer_id
),
rfm_base AS (
  SELECT
    customer_id,
    DATE_DIFF((SELECT MAX(order_date) FROM meadow.vw_orders), last_order_date, DAY) AS recency_days,
    frequency,
    monetary
  FROM customer_orders
),
rfm_scored AS (
  SELECT
    *,
    NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,   -- most recent -> 5
    CASE WHEN frequency = 1 THEN 1
         WHEN frequency = 2 THEN 3
         ELSE 5 END                            AS f_score,
    NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score    -- highest spend -> 5
  FROM rfm_base
)
SELECT
  *,
  r_score + f_score + m_score AS rfm_total,
  CASE
    WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
    WHEN r_score >= 4 AND f_score >= 3                  THEN 'Loyal Customers'
    WHEN r_score >= 4 AND f_score <= 2                  THEN 'New / Promising'
    WHEN r_score BETWEEN 2 AND 3 AND f_score >= 3       THEN 'At Risk'
    WHEN r_score <= 2 AND f_score <= 2                  THEN 'Lost / Churned'
    ELSE 'Needs Attention'
  END AS rfm_segment
FROM rfm_scored;

-- Q4b. RFM segment summary
SELECT
  rfm_segment,
  COUNT(*)                    AS customers,
  ROUND(AVG(monetary), 2)     AS avg_lifetime_revenue,
  ROUND(AVG(frequency), 1)    AS avg_orders,
  ROUND(AVG(recency_days), 0) AS avg_days_since_last_order
FROM meadow.vw_customer_rfm
GROUP BY rfm_segment
ORDER BY avg_lifetime_revenue DESC;

-- Q5. Email A/B test: conversion by variant + two-proportion z-score
--     |z| < 1.96 means the difference is NOT significant at the 5% level.
WITH v AS (
  SELECT
    variant,
    SUM(emails_sent) AS sent,
    SUM(conversions) AS conv
  FROM meadow.email_ab_test
  GROUP BY variant
),
p AS (
  SELECT
    MAX(IF(variant = 'A', conv / sent, NULL)) AS p_a,
    MAX(IF(variant = 'B', conv / sent, NULL)) AS p_b,
    MAX(IF(variant = 'A', sent, NULL))        AS n_a,
    MAX(IF(variant = 'B', sent, NULL))        AS n_b,
    SUM(conv) / SUM(sent)                     AS p_pool
  FROM v
)
SELECT
  ROUND(p_a * 100, 2)                                                    AS conv_rate_a_pct,
  ROUND(p_b * 100, 2)                                                    AS conv_rate_b_pct,
  ROUND((p_b - p_a) / p_a * 100, 1)                                      AS relative_lift_pct,
  ROUND((p_b - p_a) / SQRT(p_pool * (1 - p_pool) * (1 / n_a + 1 / n_b)), 3) AS z_score
FROM p;
