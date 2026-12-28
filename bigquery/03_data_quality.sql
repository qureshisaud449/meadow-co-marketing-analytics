-- =====================================================================
-- MEADOW & CO — BigQuery rebuild: data quality checks
-- =====================================================================

-- DQ1. How much spend sits in rows written with a "£" sign?
--      (In the original MySQL build these rows were converted to 0,
--       which under-stated total paid spend.)
SELECT
  CASE WHEN STRPOS(CAST(spend AS STRING), '£') > 0 THEN 'has £ sign' ELSE 'plain number' END AS spend_format,
  COUNT(*)                                                                              AS row_count,
  ROUND(SUM(SAFE_CAST(REPLACE(TRIM(CAST(spend AS STRING)), '£', '') AS NUMERIC)), 2)   AS spend
FROM meadow.spend_raw
GROUP BY spend_format;

-- DQ2. Any channel names the cleaning function did not recognise?
SELECT CAST(channel AS STRING) AS raw_channel, COUNT(*) AS rows_
FROM meadow.orders_raw
WHERE meadow.clean_channel(CAST(channel AS STRING)) = 'Unmapped'
GROUP BY raw_channel;

-- DQ3. Duplicate order rows removed by the QUALIFY de-duplication
SELECT
  (SELECT COUNT(*) FROM meadow.orders_raw)                    AS raw_rows,
  (SELECT COUNT(DISTINCT order_id) FROM meadow.orders_raw)    AS unique_orders,
  (SELECT COUNT(*) FROM meadow.vw_orders)                     AS rows_in_clean_view;

-- DQ4. Orders whose date could not be parsed in either format
SELECT COUNT(*) AS unparsed_dates
FROM meadow.vw_orders
WHERE order_date IS NULL;
