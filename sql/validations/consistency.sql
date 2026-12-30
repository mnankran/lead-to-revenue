-- =============================================================================
-- consistency.sql · Consistency checks on the raw GA4 data
-- Requirement: QLT-005 in specs/REQUIREMENTS.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- =============================================================================


-- -----------------------------------------------------------------------------
-- V05 · Purchases before the user's first contact
-- Question: Is there any user whose first purchase is on a day before their first other event, or with no other event?
-- Expected: no rows. Without the WHERE, 4,419 rows: the buyers in F05.
-- What it catches, and why it matters: a purchase before the first contact we have of the person. That contact may not be
--           the real first one, because the person may have visited the site before Nov 1. But every purchase has another
--           event on the same day or before, so part of the path to it can be seen.
-- Finding:  no rows. Without the WHERE, 4,419 rows: the join did not lose or repeat any buyer.
--           Alarm test: with <= in the place of <, it returns the 2,563 buyers whose first contact and first purchase
--           are on the same day.
-- Bytes processed: 179.02 MB
-- Run on:   2026-12-30
--
-- Why purchase is left out of the first contact: with it, the first contact could never be after the purchase, and the
--           check would never fire.
-- Why LEFT JOIN and IS NULL: a user with only a purchase has no first contact, and would not show up without them.
-- Limit: the comparison is by day. It does not check the order of the events within the same day.
-- -----------------------------------------------------------------------------
WITH cte_date_first_purchase AS (
SELECT
  user_pseudo_id,
  MIN(PARSE_DATE('%Y%m%d', event_date)) AS first_purchase
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE event_name = 'purchase'
GROUP BY user_pseudo_id
),

cte_date_first_touch AS (
SELECT
  user_pseudo_id,
  MIN(PARSE_DATE('%Y%m%d', event_date)) AS first_touch
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE NOT event_name = 'purchase'
GROUP BY user_pseudo_id
)

SELECT
  user_pseudo_id,
  fp.first_purchase,
  ft.first_touch
FROM cte_date_first_purchase AS fp
LEFT JOIN cte_date_first_touch AS ft
USING (user_pseudo_id)
WHERE
  fp.first_purchase < ft.first_touch
  OR ft.first_touch IS NULL;


-- -----------------------------------------------------------------------------
-- V05b · Events dated outside the period
-- Question: Is there any event dated before 2020-11-01, after 2021-01-31, or with no date?
-- Expected: no rows.
-- What it catches, and why it matters: an event outside the 92 days of the project. It would change every total.
-- Finding:  no rows, in line with V01, which shows the 92 days of the period and no other.
-- Bytes processed: 40.97 MB
-- Run on:   2026-12-30
--
-- Why compare text: event_date is written as year, month and day, so the alphabetical order is the order in time.
-- -----------------------------------------------------------------------------
SELECT
  event_date,
  COUNT(*) AS count_event
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE
  event_date < '20201101'
  OR event_date > '20210131'
  OR event_date IS NULL
GROUP BY event_date
ORDER BY event_date;
