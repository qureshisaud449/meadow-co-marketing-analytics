-- =====================================================================
-- MEADOW & CO — BigQuery rebuild: cleaning layer (views)
-- Dataset: meadow   (raw CSVs uploaded with schema auto-detect)
-- Raw tables: spend_raw, orders_raw, web_funnel_raw, customers, email_ab_test
--
-- Run each statement separately in the BigQuery console.
-- CAST(... AS STRING) is used defensively because auto-detect can type
-- a column differently depending on what it sees in the file.
-- =====================================================================

-- 1) Reusable channel-cleaning function (replaces the MySQL dim_channel_map)
--    Normalises case, underscores and repeated spaces, then maps variants.
CREATE OR REPLACE FUNCTION meadow.clean_channel(raw STRING)
RETURNS STRING AS (
  CASE LOWER(TRIM(REGEXP_REPLACE(REPLACE(raw, '_', ' '), r'\s+', ' ')))
    WHEN 'google search'          THEN 'Google Search'
    WHEN 'google shopping'        THEN 'Google Shopping'
    WHEN 'meta ads'               THEN 'Meta Ads'
    WHEN 'fb/ig ads'              THEN 'Meta Ads'
    WHEN 'facebook/instagram ads' THEN 'Meta Ads'
    WHEN 'affiliate'              THEN 'Affiliate'
    WHEN 'email'                  THEN 'Email'
    WHEN 'email marketing'        THEN 'Email'
    WHEN 'organic search'         THEN 'Organic Search'
    WHEN 'seo'                    THEN 'Organic Search'
    WHEN 'direct'                 THEN 'Direct'
    WHEN '(direct)'               THEN 'Direct'
    ELSE 'Unmapped'
  END
);

-- 2) Marketing spend: strip the "£" sign BEFORE converting to a number.
--    SAFE_CAST returns NULL (not 0) if a value still can't be converted,
--    so bad rows are visible instead of silently becoming zero.
CREATE OR REPLACE VIEW meadow.vw_marketing_spend AS
SELECT
  SAFE.PARSE_DATE('%Y-%m-%d', CAST(date AS STRING))                    AS spend_date,
  meadow.clean_channel(CAST(channel AS STRING))                        AS channel,
  campaign,
  SAFE_CAST(impressions AS INT64)                                      AS impressions,
  SAFE_CAST(clicks AS INT64)                                           AS clicks,
  SAFE_CAST(REPLACE(TRIM(CAST(spend AS STRING)), '£', '') AS NUMERIC)  AS spend
FROM meadow.spend_raw;

-- 3) Orders: de-duplicate by order_id, parse two date formats
--    (ISO yyyy-mm-dd and UK dd/mm/yyyy), clean channel, boolean flag.
CREATE OR REPLACE VIEW meadow.vw_orders AS
SELECT
  order_id,
  NULLIF(TRIM(CAST(customer_id AS STRING)), '')                        AS customer_id,
  COALESCE(
    SAFE.PARSE_DATE('%Y-%m-%d', CAST(order_date AS STRING)),
    SAFE.PARSE_DATE('%d/%m/%Y', CAST(order_date AS STRING))
  )                                                                    AS order_date,
  meadow.clean_channel(CAST(channel AS STRING))                        AS channel,
  device,
  TRIM(region)                                                         AS region,
  TRIM(segment)                                                        AS segment,
  product_category,
  SAFE_CAST(quantity AS INT64)                                         AS quantity,
  SAFE_CAST(gross_revenue AS NUMERIC)                                  AS gross_revenue,
  SAFE_CAST(discount_amount AS NUMERIC)                                AS discount_amount,
  SAFE_CAST(net_revenue AS NUMERIC)                                    AS net_revenue,
  LOWER(CAST(is_new_customer AS STRING)) = 'true'                      AS is_new_customer
FROM meadow.orders_raw
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_id) = 1;

-- 4) Web funnel: clean channel, blank device -> NULL
CREATE OR REPLACE VIEW meadow.vw_web_funnel AS
SELECT
  SAFE.PARSE_DATE('%Y-%m-%d', CAST(date AS STRING))                    AS session_date,
  meadow.clean_channel(CAST(channel AS STRING))                        AS channel,
  NULLIF(TRIM(CAST(device AS STRING)), '')                             AS device,
  SAFE_CAST(sessions AS INT64)                                         AS sessions,
  SAFE_CAST(add_to_cart AS INT64)                                      AS add_to_cart,
  SAFE_CAST(begin_checkout AS INT64)                                   AS begin_checkout,
  SAFE_CAST(purchases AS INT64)                                        AS purchases
FROM meadow.web_funnel_raw;
