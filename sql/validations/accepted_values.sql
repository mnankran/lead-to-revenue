-- =============================================================================
-- accepted_values.sql · Accepted values checks on the raw GA4 data
-- Requirement: QLT-004 in specs/REQUIREMENTS.md
-- Source: bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
-- =============================================================================


-- -----------------------------------------------------------------------------
-- V04 · Event names outside the expected list
-- Question: Is there any event name that is not one of the 17 in F06?
-- Expected: no rows. The list comes from this same data, so the check is an alert for new data.
-- What it catches, and why it matters: anything out of the normal. These are the events that usually happen, and the
--           check gives an alert if something different happens.
-- Finding:  no rows. Alarm test: without 'purchase' in the list, it returns only purchase, with 5,692 events (V03b).
-- Bytes processed: 53.36 MB
-- Run on:   2026-12-29
--
-- Why IS NULL: NOT IN ignores NULL, so an event with no name would not show up.
-- -----------------------------------------------------------------------------
SELECT
  event_name,
  COUNT(*) AS count_event
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE
  event_name NOT IN (
    'first_visit',
    'session_start',
    'page_view',
    'user_engagement',
    'scroll',
    'click',
    'view_search_results',
    'view_promotion',
    'select_promotion',
    'view_item_list',
    'select_item',
    'view_item',
    'add_to_cart',
    'begin_checkout',
    'add_shipping_info',
    'add_payment_info',
    'purchase'
  )
  OR event_name IS NULL
GROUP BY event_name;


-- -----------------------------------------------------------------------------
-- V04b · Channels outside the expected list
-- Question: Is there any channel (source / medium) that is not one of the 12 in F07 and F26?
-- Expected: no rows. The list comes from this same data, so the check is an alert for new data.
-- What it catches, and why it matters: anything out of the normal. These are the sources that usually happen, and the
--           check gives an alert if something different happens.
-- Finding:  no rows. Alarm test: without 'google / cpc' in the list, it returns only google / cpc, with 176,963 events.
--           8 of the 12 channels have a masked value, <Other> or (data deleted). They are in the list because they are
--           known; their share is in docs/data-context.md, section 5.7.
-- Bytes processed: 84.9 MB
-- Run on:   2026-12-29
--
-- Why IS NULL: CONCAT returns NULL when the source or the medium is NULL, and NOT IN ignores NULL.
-- -----------------------------------------------------------------------------
WITH cte_channel AS (
SELECT
  CONCAT(traffic_source.source, ' / ', traffic_source.medium) AS channel
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
)

SELECT
  channel,
  COUNT(*) AS count_event
FROM cte_channel
WHERE
  channel NOT IN (
    'google / organic',
    '(direct) / (none)',
    'google / cpc',
    'shop.googlemerchandisestore.com / referral',
    '<Other> / <Other>',
    '<Other> / referral',
    '<Other> / organic',
    '<Other> / cpc',
    '<Other> / (data deleted)',
    'google / <Other>',
    '(data deleted) / (data deleted)',
    '(data deleted) / referral'
  )
  OR channel IS NULL
GROUP BY channel;
