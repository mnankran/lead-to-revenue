-- =============================================================================
-- nulls.sql · Null checks on the raw GA4 data
-- Requirement: QLT-002 in specs/REQUIREMENTS.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- =============================================================================


-- -----------------------------------------------------------------------------
-- V02 · Null values in the user, the session and the channel
-- Question: How many events have no user_pseudo_id, no ga_session_id, no source or no medium?
-- Expected: zero in the four fields. By default, GA4 gives every event a user_pseudo_id and a ga_session_id, and the
--           channel had no nulls in F23. The number of events matches the V01 total (4,295,584).
-- What it catches, and why it matters: an event that cannot be linked to a user, a session or a channel.
--           In a real property, events from people who refuse cookies may come without these IDs.
-- Finding:  4,295,584 events and zero nulls in the four fields. Also answers F12: 0% of events with no ga_session_id.
--           Zero nulls does not mean every channel is known: <Other> and (data deleted) are text, not NULL. They are
--           checked in QLT-004.
-- Bytes processed: 980.63 MB (event_params is the heaviest column: ga_session_id is read from it)
-- Run on:   2026-12-28
--
-- Why no _TABLE_SUFFIX filter here: the check covers the whole period.
-- Why a subquery for ga_session_id: when the event does not have the key, it returns NULL and the event is counted.
--           Joining UNNEST(event_params) and filtering the key would drop that event instead.
-- -----------------------------------------------------------------------------
SELECT
  COUNT(*) AS count_events,
  COUNTIF(user_pseudo_id IS NULL) AS count_user_pseudo_id_null,
  COUNTIF((SELECT
    value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id'
  ) IS NULL) AS count_ga_session_id_null,
  COUNTIF(traffic_source.source IS NULL) AS count_source_null,
  COUNTIF(traffic_source.medium IS NULL) AS count_medium_null
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`;
