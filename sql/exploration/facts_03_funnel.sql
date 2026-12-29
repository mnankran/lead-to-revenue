-- =============================================================================
-- facts_03_funnel.sql · C · Funnel
-- Answers F11, F12, F22 and F24 in docs/data-context.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- Model: see facts_01_scope.sql (F01–F02)
-- =============================================================================


-- -----------------------------------------------------------------------------
-- F11 · Funnel steps
-- Question: Do add_shipping_info and add_payment_info exist? How many events of each funnel step?
-- Hint: you may already have this from F06.
-- Finding:
-- Bytes processed:
-- Run on:
-- -----------------------------------------------------------------------------
-- your query here


-- -----------------------------------------------------------------------------
-- F12 · Missing session id
-- Question: What share of events has no ga_session_id?
-- Finding:  Answered by V02 (sql/validations/nulls.sql, run 2026-12-28): 0% of the 4,295,584 events.
-- Bytes processed: see V02
-- Run on:   not run here
-- -----------------------------------------------------------------------------


-- -----------------------------------------------------------------------------
-- F24 · Funnel events per day
-- Question: On which days is a funnel step missing or barely tracked?
-- Why: study task 005 found almost no add_to_cart in the first week of November;
--      the month chosen for the funnel must not fall on a tracking gap.
-- Finding:  Answered by V01c (sql/validations/volume.sql, run 2026-12-20), which counts every event per day.
--           add_to_cart is missing or incomplete on 25 days, all before Nov 26: see Finding 6 in
--           docs/architecture/dataset-findings.md. This query was not run.
-- Bytes processed: not run
-- Run on:   not run
-- -----------------------------------------------------------------------------
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNTIF(event_name = 'session_start') AS session_start,
  COUNTIF(event_name = 'view_item') AS view_item,
  COUNTIF(event_name = 'add_to_cart') AS add_to_cart,
  COUNTIF(event_name = 'begin_checkout') AS begin_checkout,
  COUNTIF(event_name = 'purchase') AS purchase,
  -- A cart step that works has more add_to_cart than begin_checkout: below 1 means a gap
  ROUND(SAFE_DIVIDE(COUNTIF(event_name = 'add_to_cart'), COUNTIF(event_name = 'begin_checkout')), 2) AS cart_per_checkout
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND event_name IN ('session_start', 'view_item', 'add_to_cart', 'begin_checkout', 'purchase')
GROUP BY day
ORDER BY day;


-- -----------------------------------------------------------------------------
-- F22 · Users per funnel step (dataset overview, user level)
-- Already measured: run on 2026-11-23, 949.09 MB.
-- Query:  facts_01_scope.sql, F05 block. One scan answers F04, F05 and F22.
-- Result: docs/data-context.md, section 5.3, table "F22 · Users per funnel step".
-- Session-level funnel (did this visit reach the step) comes later, with Q2.
-- -----------------------------------------------------------------------------
