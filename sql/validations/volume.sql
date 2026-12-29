-- =============================================================================
-- volume.sql · Volume checks on the raw GA4 data
-- Requirement: QLT-001 in specs/REQUIREMENTS.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- =============================================================================


-- -----------------------------------------------------------------------------
-- V01 · Total events per day
-- Question: Is any day missing, or far from what is usual for that weekday?
-- Expected: 92 rows, one per calendar day (F02).
-- What it catches, and why it matters: it shows whether any day has no events and how the events are
--           distributed over time, so a peak or a drop can be told apart from the normal movement of the season.
-- Finding:  92 days, 4,295,584 events. No missing day and no day close to zero. Saturdays and Sundays are lower
--           every week. Volume is high from 2020-11-30 to 2020-12-17 and low from 2020-12-23 to early January.
--           Read on a line chart as normal: high traffic in the Black Friday season, then the end of the year.
--           Highest day: 2020-12-08 (92,199). Lowest day: 2020-12-25 (21,355).
--           Chart and table by month: docs/data-context.md, section 5.7.
-- Bytes processed: 40.97 MB
-- Run on:   2026-12-20
--
-- Why no _TABLE_SUFFIX filter here: the check needs every day, and only event_date is read.
-- -----------------------------------------------------------------------------
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  FORMAT_DATE('%A', PARSE_DATE('%Y%m%d', event_date)) AS weekday,
  COUNT(*) AS events_per_day
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
GROUP BY day, weekday
ORDER BY day;


-- -----------------------------------------------------------------------------
-- V01b · Total events per month, with the lowest and the highest day
-- Question: How does the daily volume from V01 look in each month?
-- Expected: 3 rows, with 30, 31 and 31 days; the events add up to the V01 total (4,295,584).
-- What it catches, and why it matters: the lowest and the highest day are a reference for an alert: a day
--           below the lowest or above the highest may mean a problem.
-- Finding:  November 1,472,712, December 1,612,725 and January 1,210,147 events. They add up to the V01 total.
--           30, 31 and 31 days: no month has a missing day.
--           Full table: docs/data-context.md, section 5.7.
-- Bytes processed: 40.97 MB
-- Run on:   2026-12-20
--
-- Why no _TABLE_SUFFIX filter here: same reason as V01.
-- -----------------------------------------------------------------------------
-- One row per day: the month needs daily totals before it can have an average, a lowest and a highest day
WITH cte_event_per_day AS (
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNT(*) AS events_per_day
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
GROUP BY day
)

SELECT
  DATE_TRUNC(day, MONTH) AS month,
  COUNT(*) AS days,
  SUM(events_per_day) AS events,
  ROUND(AVG(events_per_day)) AS avg_events,
  MIN_BY(day, events_per_day) AS min_day_events,
  MIN(events_per_day) min_events,
  MAX_BY(day, events_per_day) max_day_events,
  MAX(events_per_day) max_events
FROM cte_event_per_day
GROUP BY month
ORDER BY month;


-- -----------------------------------------------------------------------------
-- V01c · Events per day and event_name
-- Question: Does any event disappear, or change its volume, on some days while the others stay normal?
-- Expected: at most 1,564 rows (92 days × 17 event names, F02 and F06). A missing row means the event
--           did not fire that day: the query does not return zeros.
-- What it catches, and why it matters: it shows how each event behaves, and caught add_to_cart not firing on
--           some days. A funnel by day would break there: checkout with no cart before it gives no valid conversion rate.
-- Finding:  1,465 rows; the 17 events add up to the V01 total (4,295,584). 99 rows are missing:
--           add_to_cart has no event on 18 days (Nov 2–15, Nov 21–24) while 1,071 purchases happened;
--           select_item starts on Nov 23 (22 days missing); view_item_list has 71 events and is missing on 59 days.
--           begin_checkout per add_shipping_info steps from 1 to about 2 (Nov 30) and about 3 (Dec 18).
--           Details and chart: docs/data-context.md, section 5.7.
-- Bytes processed: 94.33 MB (reads event_name besides event_date)
-- Run on:   2026-12-20
--
-- Why no _TABLE_SUFFIX filter here: same reason as V01.
-- -----------------------------------------------------------------------------
SELECT
  event_name,
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNT(*) AS event_per_day
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
GROUP BY event_name, day
ORDER BY event_name, day;


-- -----------------------------------------------------------------------------
-- V01d · begin_checkout and add_shipping_info per user, per day
-- Question: V01c shows more begin_checkout than add_shipping_info. Are they different users, or more events per user?
-- Expected: 92 rows; the event totals match V01c (38,757 and 19,722).
-- What it catches, and why it matters: begin_checkout fires far more than add_shipping_info, but for the same
--           number of users. Something is happening with begin_checkout, to be analysed with the GTM team.
-- Finding:  Same number of users in both events on 89 of 92 days, and 1 user apart on the other 3.
--           begin_checkout goes from 1.60 events per user (Nov 1–11) to 3.89 (from Nov 30) and 5.80 (from Dec 18).
--           add_shipping_info stays between 1.60 and 1.97. The event that changed is begin_checkout.
--           Details: docs/data-context.md, section 5.7, and Finding 5 in docs/architecture/dataset-findings.md.
-- Bytes processed: 179.02 MB
-- Run on:   2026-12-22
--
-- Why no _TABLE_SUFFIX filter here: same reason as V01.
-- Why the user columns must not be added up: a user who starts checkout on two days counts once on each day.
-- -----------------------------------------------------------------------------
SELECT
  (PARSE_DATE('%Y%m%d', event_date)) AS day,
  COUNT(DISTINCT IF(event_name = 'begin_checkout', user_pseudo_id, NULL)) AS user_begin_checkout,
  COUNT(IF(event_name = 'begin_checkout', event_name, NULL)) AS event_begin_checkout,
  ROUND(SAFE_DIVIDE(
    COUNT(IF(event_name = 'begin_checkout', event_name, NULL)),
    COUNT(DISTINCT IF(event_name = 'begin_checkout', user_pseudo_id, NULL))
    ),2) AS event_per_user_begin_checkout,
  COUNT(DISTINCT IF(event_name = 'add_shipping_info', user_pseudo_id, NULL)) AS user_add_shipping_info,
  COUNT(IF(event_name = 'add_shipping_info', event_name, NULL)) AS event_add_shipping_info,
  ROUND(SAFE_DIVIDE(
    COUNT(IF(event_name = 'add_shipping_info', event_name, NULL)),
    COUNT(DISTINCT IF(event_name = 'add_shipping_info', user_pseudo_id, NULL))
    ),2) AS event_per_user_add_shipping_info
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
GROUP BY day
ORDER BY day;


-- -----------------------------------------------------------------------------
-- V01e · Rule: no day below 15,000 events
-- Question: Did any day fall far below the lowest day already recorded?
-- Expected: no rows. A row means a day to look at.
-- What it catches, and why it matters: a warning when a day falls far below the lowest value already recorded, so I
--           can check whether something is wrong.
-- Why 15,000: the lowest day in the data has 21,355 events (2020-12-25, V01). 15,000 is about 30% below it, so a day
--           only a little weaker than Christmas does not fire the warning.
-- Finding:  No day below 15,000. Test of the rule: with 22,000 as the limit it returns only 2020-12-25, as expected.
-- Bytes processed: 40.97 MB
-- Run on:   2026-12-28
--
-- Why no _TABLE_SUFFIX filter here: same reason as V01.
-- A day with no events at all has no row to count, so this rule cannot see it: that is V01f.
-- -----------------------------------------------------------------------------
-- One row per day: the limit applies to the daily total, not to each event
WITH cte_events_per_day AS (
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNT(*) AS events_per_day
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
GROUP BY day
)

SELECT
  day
FROM cte_events_per_day
WHERE events_per_day < 15000;


-- -----------------------------------------------------------------------------
-- V01f · Rule: no day without events
-- Question: Is there any calendar day in the period with no event at all?
-- Expected: no rows. A row means a missing day.
-- What it catches, and why it matters: a day with zero events, which should be an alert.
-- Finding:  No missing day: the 92 days of the period have events, as in V01.
-- Bytes processed: 40.97 MB
-- Run on:   2026-12-28
--
-- Why no _TABLE_SUFFIX filter here: same reason as V01.
-- Why the dates are written by hand: taken from the table, a gap on the first or the last day would go unnoticed.
-- -----------------------------------------------------------------------------
-- The calendar comes from outside the data: a day with no events leaves no row to be found in the table
WITH cte_tab_day AS (
SELECT day
FROM UNNEST(GENERATE_DATE_ARRAY('2020-11-01', '2021-01-31')) AS day
),
-- One row per day that has events, to compare with the calendar
cte_count_events_per_day AS (
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNT(*) AS events_per_day
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
GROUP BY day
)

SELECT
  td.day
FROM cte_tab_day AS td
LEFT JOIN cte_count_events_per_day AS ce
ON td.day = ce.day
WHERE ce.events_per_day IS NULL;
