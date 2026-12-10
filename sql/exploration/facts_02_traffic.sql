-- =============================================================================
-- facts_02_traffic.sql · B · Traffic
-- Answers F07 to F10, F23 and F25 to F27 in docs/data-context.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- Model: see facts_01_scope.sql (F01–F02)
-- =============================================================================


-- -----------------------------------------------------------------------------
-- F07 · Traffic sources (user first-touch)
-- Question: Distinct traffic_source.medium and traffic_source.source, and the share of "(data deleted)", "<Other>", "(none)"?
-- Finding: 11 first channels (source / medium) over 270,154 users. google / organic 34.44%, (direct) / (none)
--          23.73%, <Other> / <Other> 17.43%. Fully deleted, (data deleted) / (data deleted): 2,848 users (1.05%);
--          with "(data deleted)" in source or medium: 2,901 (1.07%). With "<Other>" in source or medium:
--          81,110 (30.02%). Because 15.64% of users carry more than one traffic_source (F23, below), the
--          first channel is the one whose first event is the earliest; (data deleted) is kept, not skipped
--          (decision log, 2026-12-10).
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

-- Users by first channel: channel_order = 1 keeps one row per user, so the counts add up to the total
SELECT
  channel AS first_channel,
  COUNT(*) AS users,
  SUM(COUNT(*)) OVER () AS total_users,
  ROUND(SAFE_DIVIDE(COUNT(*), SUM(COUNT(*)) OVER ()) * 100, 2) AS pct_users
FROM user_channels_ranked
WHERE channel_order = 1
GROUP BY first_channel
ORDER BY users DESC;


-- -----------------------------------------------------------------------------
-- F23 · Users with more than one first-visit channel
-- Question: Does every user carry exactly one traffic_source (source / medium)?
-- Why: the funnel by channel has one row per user; it only works if each user has one channel.
-- Finding: 42,260 of 270,154 users (15.64%) carry two or more traffic_source values; 227,894 carry one;
--          none carry zero. traffic_source is not fixed per user in this sample, so one row per user
--          needs a rule to pick one channel. Why it varies: see F25.
--          Rule chosen: the channel whose first event is the earliest, (data deleted) kept
--          (F07, above; decision log, 2026-12-10).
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
-- F08 · Session-level source
-- Question: Are source, medium, campaign present in event_params? On which events?
-- Hint: UNNEST(event_params) and look at the distinct keys per event_name. Filter a few days with _TABLE_SUFFIX.
-- Finding:
-- Bytes processed:
-- Run on:
-- -----------------------------------------------------------------------------
-- your query here


-- -----------------------------------------------------------------------------
-- F09 · Devices
-- Question: Which device.category values exist and what share of users each?
-- Finding:
-- Bytes processed:
-- Run on:
-- -----------------------------------------------------------------------------
-- your query here


-- -----------------------------------------------------------------------------
-- F10 · Countries
-- Question: How many countries (geo.country)? Top 5 by users?
-- Finding:
-- Bytes processed:
-- Run on:
-- -----------------------------------------------------------------------------
-- your query here
