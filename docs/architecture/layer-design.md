# Layer design (bronze → silver → gold)

**Status:** Designed (2026-12-06), not built · **Owner:** Marco · **Phase:** Onda 0

## Goal

Draw which tables exist in each layer, the **grain** of each table (what one row means) and how the layers
connect.

![Bronze, silver and gold layers](img/layers.png)

Source file: [img/layers.excalidraw](img/layers.excalidraw) (open it at excalidraw.com to edit).

## Sources

| Source | Where | Notes |
|---|---|---|
| GA4 events | `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` | Nested schema, one table per day, 2020-11-01 to 2021-01-31 |
| CRM leads | Synthetic, generated in Python (December 2026) | Anyone who left a contact: 10% off popup, newsletter, sign-up, abandoned cart with an email. Every buyer becomes a contact at checkout. Name, email and phone. Some leads have no pseudo ID, on purpose. Dirty on purpose: emails, phones, duplicates |
| CRM survey | Synthetic, generated in Python with the leads | Answered right after the sign-up or later, linked to the lead in the CRM. Shows who the good, buying leads are |

## Bronze — raw, untouched

The public sample plays the role of the company's GA4 export. Bronze reads it where it is stored, in BigQuery.

**Backup of the raw data (designed, not built).** A second copy of the GA4 raw tables, exported as files to Cloud
Storage, so the raw data exists in two places. The GA4 export does not re-send past days, so this copy is what
would protect the operation from losing data. Not built: it needs billing, outside the BigQuery Sandbox.

| Table | Grain (1 row = ...) | Notes |
|---|---|---|
| `events_*` (the GA4 export, read in place) | One event | One table per day (`events_YYYYMMDD`). Nested: event parameters and purchased items come as lists inside the row. No copy, no load columns: each table already carries its date |
| `crm_lead_captures` | One capture: each time someone left a contact (10% off popup, newsletter, sign-up, abandoned cart, checkout) | The same person can appear in several rows. Each row carries the lead ID, the form, the source, the date and the pseudo ID of the device the form was filled on (empty when it escaped). Dirty on purpose. Load columns: `_loaded_at`, `_source_file` |
| `crm_survey_responses` | One lead who answered the survey | One column per question, linked to the lead by the lead ID. Load columns: `_loaded_at`, `_source_file` |

## Silver — clean, typed, deduplicated

Draft: the set is checked again when gold is designed. Every gold table has to come from a silver table.

| Table | Grain (1 row = ...) | Main transformations |
|---|---|---|
| `ga4_events` | One event | Event parameters unnested into columns; timestamp from microseconds to date and time; session key = `user_pseudo_id` + `ga_session_id` |
| `ga4_sessions` | One session (`user_pseudo_id` + `ga_session_id`) | Source, device and start time of each session ([Finding 1](dataset-findings.md#finding-1)) |
| `ga4_users` | One pseudo ID | First visit date and first source (channel = first touch): the `traffic_source` of the user's earliest event, since 15.6% of users carry more than one ([Finding 4](dataset-findings.md#finding-4)); masked values kept as they are ([Finding 8](dataset-findings.md#finding-8)) |
| `ga4_orders` | One order (`transaction_id`) | Id read from `event_params` (`string_value` or `int_value`); one row per `transaction_id`; purchases with no id left out; value and date ([Finding 7](dataset-findings.md#finding-7)) |
| `ga4_order_items` | One product in one order | The `items` list unnested |
| `crm_leads` | One capture | Emails lowercased and trimmed; phones as digits with country code; dates typed; empty pseudo ID set to null |
| `crm_users` | One user (a person, or the people who share a device) | Captures matched by pseudo ID, then email, then phone; the first key that matches wins ([ADR-0003](../adr/ADR-0003-identity-rule.md)); latest name, email and phone; first capture date and first source; `has_multiple_emails` flag |
| `identity_map` | One pair: CRM user + pseudo ID | Links each user to all of their pseudo IDs, the bridge to the GA4 tables. A new pseudo ID that arrives through an email match becomes one more row |
| `crm_survey_responses` | One lead who answered the survey | Typed; linked to the CRM user |

## Gold — star schema for the funnel

Sketch level: tables and grain. Columns and the detailed star schema come in January.

| Table | Type (fact / dimension) | Grain (1 row = ...) | Answers which question (Q1–Q5, Extra) |
|---|---|---|---|
| `fct_sessions` | Fact | One session, with a yes/no for each funnel step | Q2; visitors for Q1 |
| `fct_orders` | Fact | One order | Q1 (buyers), Q3 (days to purchase), Q5 (revenue, average order value) |
| `fct_order_items` | Fact | One product in one order | Q5 (category, items per order) |
| `fct_leads` | Fact | One capture | Q4, Q5 (per lead) |
| `fct_user_journey` | Fact (accumulating snapshot) | One unified user, with the date of each milestone: first visit, first lead, first purchase; plus orders, revenue and first-contact channel | Q3, Q4 (never-buy), Q5 (lead-to-buyer rate, revenue per lead, days from lead to purchase) |
| `dim_users` | Dimension | One unified user: the CRM user when known, the pseudo ID when the person never left a contact | All |
| `dim_channel` | Dimension | One channel, shared by GA4 and the CRM (grouping rule still open) | Q1–Q5 |
| `dim_campaign` | Dimension | One campaign | Q4, Q5 |
| `dim_product` | Dimension | One product | Q5 |
| `dim_date` | Dimension | One day (a generated calendar) | All |

The extra question (can we trust these numbers?) is answered by data quality tests, not by a table in the star.

**Unified user.** A user's first contact is the earliest session among all the pseudo IDs linked to them, even
sessions from before the lead was captured. Buyers by channel (Q1) use that first contact, and time to purchase (Q3)
starts there.

Every gold table comes from silver tables (`dim_date` is generated), so the silver set holds.

## The hard part: lead ↔ user identity

GA4 has `user_pseudo_id` and no email. The CRM has email and phone. How will a lead be linked to a GA4 user?

Rule: each capture is checked by pseudo ID first, then email, then phone. The first key that matches wins: the
capture joins that user and the check stops. If no key matches, it is a new user. Two people on the same computer
become one user (a shared device), and `has_multiple_emails` marks users with two or more emails, so Q4 and Q5 can
run with and without them. `crm_leads` keeps every capture; `crm_users` keeps the latest information. Name is not
used. The rule lives in a single dbt model that builds `crm_users` and `identity_map`; every other model reads only
its output. See [ADR-0003](../adr/ADR-0003-identity-rule.md).

The path from a person to GA4: `crm_users` → `identity_map` → pseudo IDs → `ga4_sessions`.

Not every lead will match. The pseudo ID only reaches the CRM if the form captures the cookie, and part of it always
escapes: Meta lead ads, a sign-up on one device and a purchase on another, a refused cookie, an ad blocker. A slice
of leads with no pseudo ID is realistic. See the [decision log](../decision-log.md).

## Open decisions

- [x] Bronze as a view over the public dataset vs. a copy in my own dataset: neither. Bronze is the GA4 export as stored in BigQuery, read from the source, with a backup copy in Cloud Storage that is designed, not built (decision log, 2026-12-06)
- [ ] Date window: all 92 days vs. a smaller window (cost)
- [x] Lead ↔ user identity: [ADR-0003](../adr/ADR-0003-identity-rule.md)
- [x] Order vs. order-item grain: both, as two facts (decision log, 2026-12-06)
- [ ] Channel grouping rule: see [north star §11](../00-north-star.md#11-open-decisions)
