-- =============================================================================
-- facts_03_funnel.sql · C · Funnel
-- Answers F11, F12, F22 to F27 in docs/data-context.md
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
-- Finding:
-- Bytes processed:
-- Run on:
-- -----------------------------------------------------------------------------
-- your query here


-- -----------------------------------------------------------------------------
-- F23 · Users with more than one first-visit channel
-- Question: Does every user carry exactly one traffic_source (source / medium)?
-- Why: the funnel by channel has one row per user; it only works if each user has one channel.
-- Finding: 42,260 of 270,154 users (15.64%) carry two or more traffic_source values; 227,894 carry one;
--          none carry zero. traffic_source is not fixed per user in this sample, so one row per user
--          needs a rule to pick one channel. Why it varies: see F25.
--          Rule chosen: the channel whose first event is the earliest, (data deleted) kept
--          (F07 in facts_02_traffic.sql; decision log, 2026-12-10).
--          Google documents the opposite: traffic_source is the source that first acquired the user and
--          does not change with later campaigns (https://support.google.com/analytics/answer/7029846,
--          section traffic_source).
-- Bytes processed:
-- Run on: 2026-12-08
-- -----------------------------------------------------------------------------
-- One row per user with how many distinct channels they carry: the check is on this count
WITH channels_per_user AS (
  SELECT
    user_pseudo_id,
    COUNT(DISTINCT CONCAT(traffic_source.source, ' / ', traffic_source.medium)) AS channels
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY user_pseudo_id
)

SELECT
  COUNT(*) AS users,
  COUNTIF(channels = 1) AS users_with_one_channel,
  COUNTIF(channels > 1) AS users_with_two_or_more,
  COUNTIF(channels = 0) AS users_with_no_channel,  -- CONCAT returns NULL if source or medium is NULL
  ROUND(SAFE_DIVIDE(COUNTIF(channels > 1), COUNT(*)) * 100, 2) AS pct_two_or_more
FROM channels_per_user;


-- -----------------------------------------------------------------------------
-- F25 · Channel combinations of users with more than one first-visit channel
-- Question: Which channels does the same user carry, and is a masked value (<Other>, (data deleted)) involved?
-- Why: the rule to pick one channel per user depends on why traffic_source varies (F23).
-- Finding:
-- Bytes processed:
-- Run on:
-- -----------------------------------------------------------------------------
-- One row per user with the list of their channels, so the combinations can be counted
WITH channels_per_user AS (
  SELECT
    user_pseudo_id,
    COUNT(DISTINCT CONCAT(traffic_source.source, ' / ', traffic_source.medium)) AS channels,
    STRING_AGG(
      DISTINCT CONCAT(traffic_source.source, ' / ', traffic_source.medium), ' | '
      ORDER BY CONCAT(traffic_source.source, ' / ', traffic_source.medium)
    ) AS channel_list
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY user_pseudo_id
)

SELECT
  channels,
  channel_list,
  COUNT(*) AS users,
  -- Does the combination include a value Google masked in the sample?
  REGEXP_CONTAINS(channel_list, r'<Other>|\(data deleted\)') AS has_masked_value
FROM channels_per_user
WHERE channels > 1
GROUP BY channels, channel_list
ORDER BY users DESC
LIMIT 20;


-- -----------------------------------------------------------------------------
-- F26 · Channels that show up after a user's first one
-- Question: Among users with more than one traffic_source (F23), which channels appear as the 2nd, 3rd... channel?
-- Why: the rule to pick one channel per user depends on which values make users carry more than one.
-- Finding: 63,234 later channels across the 42,260 users with more than one, so many users carry three or more
--          (63,234 - 42,260 = 20,974 channels beyond the 2nd). Top later channels: (data deleted) / (data deleted)
--          15,100 (23.88%), (direct) / (none) 11,842 (18.73%), shop.googlemerchandisestore.com / referral
--          11,302 (17.87%), google / organic 10,446 (16.52%), <Other> / referral 7,624 (12.06%).
--          With "(data deleted)" in source or medium: 15,443 (24.42%); with "<Other>": 13,297 (21.03%);
--          with neither: 34,835 (55.09%). (data deleted) / (data deleted) is the first channel of 2,848 users
--          (F07) but a later channel of 15,100. No constant pattern of (data deleted) in the later accesses of
--          the same user found so far.
-- Bytes processed:
-- Run on: 2026-12-10
-- -----------------------------------------------------------------------------
-- Every channel a user carries, ranked by when it first shows up: the sample has users with more than one (F23)
WITH user_channels_ranked AS (
  SELECT
    user_pseudo_id,
    CONCAT(traffic_source.source, ' / ', traffic_source.medium) AS channel,
    ROW_NUMBER() OVER (
      PARTITION BY user_pseudo_id
      ORDER BY MIN(event_timestamp)
    ) AS channel_order
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY user_pseudo_id, channel
)

-- Channels that show up after a user's first one: which values make users carry more than one channel
SELECT
  channel AS later_channel,
  COUNT(*) AS users,
  SUM(COUNT(*)) OVER () AS total_later_channels,
  ROUND(SAFE_DIVIDE(COUNT(*), SUM(COUNT(*)) OVER ()) * 100, 2) AS pct_later_channels
FROM user_channels_ranked
WHERE channel_order > 1
GROUP BY later_channel
ORDER BY users DESC;


-- -----------------------------------------------------------------------------
-- F27 · (data deleted) channels by week
-- Question: Does (data deleted) concentrate in a period, as if Google masked values from a date on?
-- Why: (data deleted) is a later channel far more often than a first one (F26 vs. F07); a date pattern would explain it.
-- Finding: No. The weekly share of channels that first show up as (data deleted) stays between 3.86% and 6.98%,
--          with no jump: about 7% in November, a slow fall to 3.86% in the week of 2020-12-27, back to about 5%
--          in late January. The week of 2021-01-31 has a single day (2,654 channels). (data deleted) is not
--          concentrated in a period.
-- Bytes processed:
-- Run on: 2026-12-10
-- -----------------------------------------------------------------------------
-- One row per user + channel, with the first day that channel shows up
WITH user_channels AS (
  SELECT
    user_pseudo_id,
    CONCAT(traffic_source.source, ' / ', traffic_source.medium) AS channel,
    MIN(PARSE_DATE('%Y%m%d', event_date)) AS first_date
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY user_pseudo_id, channel
)

-- Share of channels that first show up as (data deleted), week by week
SELECT
  DATE_TRUNC(first_date, WEEK) AS week,
  COUNTIF(channel LIKE '%(data deleted)%') AS deleted_channels,
  COUNT(*) AS all_channels,
  ROUND(SAFE_DIVIDE(COUNTIF(channel LIKE '%(data deleted)%'), COUNT(*)) * 100, 2) AS pct_deleted
FROM user_channels
GROUP BY week
ORDER BY week;


-- -----------------------------------------------------------------------------
-- F24 · Funnel events per day
-- Question: On which days is a funnel step missing or barely tracked?
-- Why: study task 005 found almost no add_to_cart in the first week of November;
--      the month chosen for the funnel must not fall on a tracking gap.
-- Finding:
-- Bytes processed:
-- Run on:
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
-- The query lives in facts_01_scope.sql (F05 block): one scan answers F04, F05 and F22.
-- Session-level funnel (did this visit reach the step) comes later, with Q2.
-- -----------------------------------------------------------------------------
