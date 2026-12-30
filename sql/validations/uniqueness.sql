-- =============================================================================
-- uniqueness.sql · Uniqueness checks on the raw GA4 data
-- Requirement: QLT-003 in specs/REQUIREMENTS.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- =============================================================================


-- -----------------------------------------------------------------------------
-- V03 · Order ids recorded more than once
-- Question: Which transaction_id appear in more than one purchase event, and are they copies of the same order?
-- Expected: no rows: one purchase event per order.
-- What it catches, and why it matters: the same order recorded more than once. It would count orders and revenue
--           that do not exist.
-- Finding:  318 ids are repeated: 313 appear twice, 4 three times and 1 four times. 324 records too many.
--           All 318 have one user, one day and one value, so they are copies. Finding 7.
-- Bytes processed: 1.49 GB
-- Run on:   2026-12-29
--
-- Why COALESCE: the id is in int_value until Nov 12 and in string_value from Nov 11 on (V03b).
-- Why no _TABLE_SUFFIX filter here: a copy could be on another day, so the check needs the whole period.
-- -----------------------------------------------------------------------------
WITH cte_transaction_id AS (
SELECT
  event_date AS day,
  user_pseudo_id AS user,
  ecommerce.purchase_revenue AS revenue,
  COALESCE(
      (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'transaction_id'),
      CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'transaction_id') AS STRING)
  ) AS transaction_id
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE event_name = 'purchase'
)

SELECT
  transaction_id,
  COUNT(*) AS count_transaction,
  COUNT(DISTINCT day) AS count_different_days,
  COUNT(DISTINCT user) AS count_different_users,
  COUNT(DISTINCT revenue) AS count_different_prices
FROM cte_transaction_id
WHERE
  transaction_id IS NOT NULL
GROUP BY transaction_id
HAVING
  COUNT(*) > 1
ORDER BY count_transaction DESC;


-- -----------------------------------------------------------------------------
-- V03b · Order ids per day and per field
-- Question: Where is the transaction_id, and on which days is it repeated or missing?
-- Expected: 92 rows. On each day, purchases = ids in int_value + ids in string_value + purchases with no id.
-- What it catches, and why it matters: days when the id is repeated, missing or in another field. Reading only one
--           field would lose orders.
-- Finding:  5,692 purchases: 5,242 with an id and 450 with none. 278 of the 324 copies are from Nov 18 to 25.
--           232 of the 450 with no id are from Jan 26 to 31. ecommerce.transaction_id has no id on 456 purchases
--           from Nov 1 to 12 that have one in event_params. Table by period: docs/data-context.md, section 5.7.
-- Bytes processed: 1.41 GB
-- Run on:   2026-12-29
--
-- Why COUNT and COUNT DISTINCT: COUNT(*) minus COUNT(id) gives the purchases with no id, and COUNT(id) minus
--           COUNT(DISTINCT id) gives the copies.
-- -----------------------------------------------------------------------------
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNT(*) AS count_purchase,
  COUNT(DISTINCT (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'transaction_id')) AS count_transaction_id_int,
  COUNT((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'transaction_id')) AS count_total_transaction_id_int,
  COUNT(DISTINCT (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'transaction_id')) AS count_transaction_id_string,
  COUNT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'transaction_id')) AS count_total_transaction_id_string,
  COUNT(DISTINCT ecommerce.transaction_id) AS count_ecommerce_transaction_id,
  COUNTIF(ecommerce.transaction_id = '(not set)') AS count_not_set_ecommerce_transaction_id,
  COUNTIF(ecommerce.transaction_id IS NULL) AS count_null_ecommerce_transaction_id
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE event_name = 'purchase'
GROUP BY day
ORDER BY day;


-- -----------------------------------------------------------------------------
-- V03c · Purchases with no id in any field
-- Question: Do the purchases with no id in int_value or string_value have it in another field?
-- Expected: one row: "(not set)", 450 purchases, 0 ids in float_value or double_value.
-- What it catches, and why it matters: an id stored in a field that V03 does not read. Those orders would be counted
--           as missing.
-- Finding:  as expected. The 450 purchases have no id anywhere.
-- Bytes processed: not noted
-- Run on:   2026-12-29
-- -----------------------------------------------------------------------------
SELECT
  ecommerce.transaction_id AS ecommerce_id,
  COUNT(*) AS count_purchase,
  COUNTIF((SELECT COALESCE(value.float_value, value.double_value)
    FROM UNNEST(event_params) WHERE key = 'transaction_id') IS NOT NULL) AS count_id_float_double
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE event_name = 'purchase'
  AND (SELECT COALESCE(value.string_value, CAST(value.int_value AS STRING))
    FROM UNNEST(event_params) WHERE key = 'transaction_id') IS NULL
GROUP BY ecommerce_id;


-- -----------------------------------------------------------------------------
-- V03d · Revenue of the purchases with no id
-- Question: How much revenue do the purchases with no id have?
-- Expected: two rows, with 5,242 and 450 purchases (V03b).
-- What it catches, and why it matters: purchases with no value. Counted as orders, they would lower the average
--           order value without adding revenue.
-- Finding:  none of the 450 has revenue, and all of the 5,242 with an id do (362,165, copies included).
--           Also run with the key "value" of event_params in the place of purchase_revenue: the 450 have no value
--           there either.
-- Bytes processed: 1.37 GB
-- Run on:   2026-12-29
-- -----------------------------------------------------------------------------
WITH cte_transaction_id AS (
SELECT
  event_date AS day,
  user_pseudo_id AS user,
  ecommerce.purchase_revenue AS revenue,
  COALESCE(
      (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'transaction_id'),
      CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'transaction_id') AS STRING)
  ) AS transaction_id
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE event_name = 'purchase'
)

SELECT
  transaction_id IS NULL AS is_missing_id,
  COUNT(*) AS count_purchase,
  COUNTIF(revenue IS NULL OR revenue = 0) AS count_no_revenue,
  SUM(revenue) AS sum_revenue
FROM cte_transaction_id
GROUP BY is_missing_id;
