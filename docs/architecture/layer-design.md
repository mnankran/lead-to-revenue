# Layer design (bronze → silver → gold)

**Status:** Draft · **Owner:** Marco · **Phase:** Onda 0

## Goal

Draw, on paper first, which tables exist in each layer, the **grain** of each table (what one row means)
and how the layers connect. Take a photo of the drawing and save it in `docs/architecture/img/`.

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

| Table | Grain (1 row = ...) | Main transformations |
|---|---|---|
| | | |

## Gold — star schema for the funnel

| Table | Type (fact / dimension) | Grain (1 row = ...) | Answers which question (Q1–Q5, Extra) |
|---|---|---|---|
| | | | |

## The hard part: lead ↔ user identity

GA4 has `user_pseudo_id` and no email. The CRM has email and phone. How will a lead be linked to a GA4 user?
Write the options here and open an ADR ([docs/adr/](../adr/)).

Not every lead will match. The pseudo ID only reaches the CRM if the form captures the cookie, and part of it always
escapes: Meta lead ads, a sign-up on one device and a purchase on another, a refused cookie, an ad blocker. A slice
of leads with no pseudo ID is realistic. See the [decision log](../decision-log.md).

## Open decisions

- [x] Bronze as a view over the public dataset vs. a copy in my own dataset: neither. Bronze is the GA4 export as stored in BigQuery, read from the source, with a backup copy in Cloud Storage that is designed, not built (decision log, 2026-12-06)
- [ ] Date window: all 92 days vs. a smaller window (cost)
- [ ] Channel, lead ↔ user identity and order vs. order-item grain: see [north star §11](../00-north-star.md#11-open-decisions)
