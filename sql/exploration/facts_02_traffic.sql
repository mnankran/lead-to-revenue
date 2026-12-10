-- =============================================================================
-- facts_02_traffic.sql · B · Traffic
-- Answers F07 to F10 in docs/data-context.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- Model: see facts_01_scope.sql (F01–F02)
-- =============================================================================


-- -----------------------------------------------------------------------------
-- F07 · Traffic sources (user first-touch)
-- Question: Distinct traffic_source.medium and traffic_source.source, and the share of "(data deleted)", "<Other>", "(none)"?
-- Finding: 11 first channels (source / medium) over 270,154 users. google / organic 34.44%, (direct) / (none)
--          23.73%, <Other> / <Other> 17.43%. Fully deleted, (data deleted) / (data deleted): 2,848 users (1.05%);
--          with "(data deleted)" in source or medium: 2,901 (1.07%). With "<Other>" in source or medium:
--          81,110 (30.02%). Because 15.64% of users carry more than one traffic_source (F23, facts_03), the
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
