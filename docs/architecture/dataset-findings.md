# Dataset findings

What profiling the GA4 sample showed that **changed a decision**. Numbers that only describe the data live in
[data-context.md](../data-context.md); a finding is recorded here only when it changes a number in Q1 to Q5 or a rule of the
silver layer.

Each finding has three parts: **Measured** (exact numbers and the query), **Interpretation** (what it means, including
what is not yet known) and **What changed** (the requirement, definition or decision it affects).
A finding that turns out wrong is corrected in a dated note, never silently rewritten.

---

<a id="finding-1"></a>
## Finding 1 — 1.1% of users never fired `session_start`, so sessions are counted by key

**Measured.** One scan of all 92 days (`sql/exploration/facts_01_scope.sql`, F05 block, 949.09 MB, run 2026-11-23):

| | Users |
|---|---:|
| Distinct `user_pseudo_id` | 270,154 |
| … with at least one `session_start` | 267,116 |
| … with none | **3,038 (1.1%)** |

Distinct `user_pseudo_id` + `ga_session_id` pairs: **360,129 sessions**.

**Interpretation.** These users have other events, so they did visit. Only the event marking the start of the visit is
missing. The cause is not known yet. Two hypotheses:

- their session started on 2020-10-31, before the sample begins, so the `session_start` sits outside the data;
- the event was lost in collection or in Google's obfuscation of the sample.

The first predicts that their first event falls on 2020-11-01; the second predicts dates spread across the period.
Not yet checked.

**What changed.** A session is defined as a distinct `user_pseudo_id` + `ga_session_id` pair, not as a
`session_start` event ([north star §8](../00-north-star.md#8-definitions-filled-as-decisions-are-made)).
The gap itself is a data-quality fact for the extra question (data trust).

> **Update, 2026-12-22:** does this gap change the conversion rates? With the F22 users, over the 92 days, very little:
>
> | Rate | Visit = `session_start` (267,116) | Visit = any event (270,154) | Difference |
> |---|---:|---:|---:|
> | Visit → `view_item` | 22.93% | 22.67% | 0.26 pp |
> | Visit → `purchase` | 1.65% | 1.64% | 0.02 pp |
>
> The other step rates do not use the visit, so they do not change. This is by user; by session it is not measured yet.
> The funnel analysis will measure the visit in both ways and compare them
> ([decision log, 2026-12-22](../decision-log.md)).
>
> On the cause, still not tested: Nov 1 has 2,594 `session_start` events in the whole day (V01c), fewer than the 3,038 users
> with none. Sessions that were already open when the sample begins are unlikely to explain all of them.

---

<a id="finding-2"></a>
## Finding 2 — `view_item_list` is barely tracked, so the funnel cannot start at the list page

**Measured.** Same query, users per step over 92 days (F22):

| Step | Users |
|---|---:|
| `view_item_list` | **44** |
| `select_item` | 13,180 |
| `view_item` | 61,252 |

**Interpretation.** A user cannot click a product in a list (`select_item`) without seeing the list. Each of the first
three steps has more users than the one before, so they do not nest: the list step is almost never recorded in this sample.
`select_item` is also below `view_item`, because users reach product pages without a list (search, direct links, ads).

**What changed.** Opened a decision: where the analysis funnel starts
([north star §11](../00-north-star.md#11-open-decisions)). Not decided yet.

> **Update, 2026-12-22:** decided. The funnel starts at the visit, and the product step is `view_item`
> ([decision log](../decision-log.md)). V01c (`sql/validations/volume.sql`) also shows that
> `select_item` has no event before Nov 23, and that `view_item_list` is missing on 59 of the 92 days.

---

<a id="finding-3"></a>
## Finding 3 — GA4 has no lead event, so leads must come from a separate source

**Measured.** All 17 event names in the sample (`sql/exploration/facts_01_scope.sql`, F06, 53.36 MB, run 2026-11-23).
None of `generate_lead`, `sign_up` or `login` is among them.

**Interpretation.** In this store, a visitor goes straight from browsing to buying. There is no step where a visitor
becomes a known contact, so "leads that become buyers" cannot be measured from GA4 alone.

**What changed.** Confirms with data why the project needs a separate leads table
([ADR-0001](../adr/ADR-0001-dataset-ga4-plus-synthetic-leads.md)).

---

<a id="finding-4"></a>
## Finding 4 — 15.6% of users carry more than one `traffic_source`, so each user's channel needs a rule

**Measured.** Distinct source / medium values per user over all 92 days (`sql/exploration/facts_02_traffic.sql`,
F23 block, run 2026-12-08):

| | Users |
|---|---:|
| Distinct `user_pseudo_id` | 270,154 |
| … with one `traffic_source` | 227,894 |
| … with two or more | **42,260 (15.64%)** |
| … with none | 0 |

Google documents the opposite: `traffic_source` is the source that first acquired the user, and its values do not
change with later campaigns ([GA4 BigQuery Export schema](https://support.google.com/analytics/answer/7029846),
section `traffic_source`).

Three follow-up queries, same period:

- **Which channels come after the first one** (F26): 63,234 later channels across the 42,260 users, so many carry
  three or more. 24.42% have `(data deleted)` in the source or the medium, 21.03% have `<Other>`, and **55.09% have
  no masked value**.
- **How often `(data deleted)` is the first channel** (F07): 2,848 users (1.05%) arrive by
  `(data deleted) / (data deleted)`, against 15,100 who have it as a later channel (F26).
- **Whether `(data deleted)` concentrates in a period** (F27): its weekly share stays between 3.86% and 6.98%, with
  no jump.

**Interpretation.** The documented rule does not hold in this obfuscated sample. Masking explains part of it, not
all of it:

- 55% of the later channels are real values (direct, organic, referral), so some users carry two real channels.
- `(data deleted)` shows up far more often when the channel changes: in 15,442 later channels (24.42% of 63,234)
  against 2,901 first channels (1.07% of 270,154). That is about five times more in count and about 23 times more
  in share, because each percentage has its own base. It is not tied to a period (F27) and is not a constant in the
  later accesses of the same user. No relation has been found so far.
- One explanation fits all of this: Google masked values at random, event by event. The first channel comes from a
  single event, so it is rarely masked; a user who comes back has many more events, and one masked event is enough
  to add a `(data deleted)` channel. Not checked directly.

Not yet known: which channel turns into which (F25, not run).

**What changed.**

- Each user's channel is the `traffic_source` of their earliest event, keeping `(data deleted)`
  ([decision log, 2026-12-10](../decision-log.md)). With one channel per user, the funnel by channel counts each
  user once; grouping events by channel would count these users once per channel.
- The first source in `ga4_users` follows this rule ([layer-design.md](layer-design.md)).
- [data-context.md](../data-context.md) corrected: `traffic_source` "never changes" now carries a dated correction.
- The gap between the documentation and the data is a data-quality fact for the extra question (data trust).

---

<a id="finding-5"></a>
## Finding 5 — `begin_checkout` and `add_shipping_info` reach the same users, so they count as one step

**Measured.** Both events per user and per day over all 92 days (`sql/validations/volume.sql`, V01d block, run 2026-12-22):

| Period | `begin_checkout` per user | `add_shipping_info` per user |
|---|---:|---:|
| Nov 1–11 | 1.60 | 1.60 |
| Nov 12–20 | 2.85 | 1.70 |
| Nov 21–28 | 1.66 | 1.66 |
| Nov 30 – Dec 17 | **3.89** | 1.96 |
| Dec 18 – Jan 25 | **5.80** | 1.97 |
| Jan 26–31 | 4.54 | 1.97 |

The number of users is the same in both events on 89 of the 92 days, and differs by 1 on the other 3. Nov 29 is a
transition day (2.02 and 1.65). The query compares the number of users, not their IDs, one by one.

**Interpretation.** Both events happen for the same users, so the data cannot show who starts checkout and gives up before
shipping. The event that changed is `begin_checkout`: it fires more times for the same users, and the change starts and
stops on specific dates. A person can come back to checkout, but that should raise both events, not only one.

Not yet known: why. It can be a duplicated trigger or another difference in how the event fires. In a real company I would
check it with the team that manages Google Tag Manager: what changed around Nov 12, Nov 21, Nov 29–30, Dec 17–18 and Jan 26.
On Nov 21 `add_to_cart` also stops (V01c), so one tracking change may have affected both events that day. Not checked.

**What changed.**

- The two events count as one checkout step in the funnel ([north star, Q2](../00-north-star.md)). As two steps, they would
  always show close to 100% conversion.
- The funnel cannot count events: `begin_checkout` would be inflated from Nov 30 on. Q2 already counts sessions.
- [data-context.md](../data-context.md) corrected: `add_shipping_info` does not prove that the user filled in shipping (F22).

---

<a id="finding-6"></a>
## Finding 6 — `add_to_cart` is not reliable before Nov 26, so funnel conversion rates start on that day

**Measured.** Events per day and event name over all 92 days (`sql/validations/volume.sql`, V01c block, 94.33 MB, run
2026-12-20):

| Days | `view_item` | `add_to_cart` | Carts per 100 product views | `begin_checkout` | `purchase` |
|---|---:|---:|---:|---:|---:|
| No cart event: Nov 2–15 and Nov 21–24 (18 days) | 85,077 | **0** | 0 | 4,728 | 1,071 |
| Incomplete: Nov 1, Nov 16–20 and Nov 25 (7 days) | 37,567 | 1,744 | 4.6 | 2,756 | 559 |
| From Nov 26 (67 days) | 263,424 | 56,799 | 21.6 | 31,273 | 4,062 |

**Interpretation.** People kept starting checkout and buying on days with no cart event at all, so the event was not being
recorded. On the 7 incomplete days it fired, but no day passes 11.6 carts per 100 product views; from Nov 26 on, no day is
below 13.2. The cause is not known.

**What changed.**

- Every funnel conversion rate uses only Nov 26, 2020 to Jan 31, 2021: 67 of the 92 days
  ([decision log, 2026-12-22](../decision-log.md)).
- The dataset profile and the quality checks keep all 92 days, so the gap stays visible. The filter belongs to the funnel
  analysis.
- The step rates in F22 cover all 92 days, so they are not used as conversion rates
  ([data-context.md](../data-context.md), dated correction).

---

<a id="finding-7"></a>
## Finding 7 — 5.7% of purchases are copies and 7.9% have no order id, so orders need three rules

**Measured.** Purchase events over all 92 days (`sql/validations/uniqueness.sql`, V03 to V03d, run 2026-12-29):

| Days | Purchases | Copies | No id | Orders with an id |
|---|---:|---:|---:|---:|
| Nov 1–17 | 836 | 5 | 2 | 829 |
| **Nov 18–25** | 794 | **278** | 32 | 484 |
| Nov 26 – Jan 25 | 3,780 | 41 | 184 | 3,555 |
| **Jan 26–31** | 282 | 0 | **232** | 50 |
| **Total** | **5,692** | **324 (5.7%)** | **450 (7.9%)** | **4,918** |

- **Copies:** 318 ids are repeated, and every one has the same user, the same day and the same value. No id is shared by two
  users.
- **No id:** the 450 purchases have no id in any field and no revenue. All of the 5,242 with an id have revenue.
- **Where the id is:** in `event_params`, in `int_value` until Nov 12 and in `string_value` from Nov 11 on.
  `ecommerce.transaction_id` has no id on 456 purchases from Nov 1 to 12 that have one in `event_params`.

**Interpretation.** The copies are one order recorded more than once. They also explain the high purchases of Nov 19–24. The
purchases with no id are uncertain: the data does not show whether they happened. They went from 4% of the purchases until
Jan 25 to 82% from Jan 26 to 31, so something changed on that date. The cause is not known.

**What changed.**

- **Silver reads the id from `event_params`**, joining `string_value` and `int_value`, never from `ecommerce.transaction_id`.
- **Silver keeps one row per `transaction_id`.** The id alone identifies an order, because no id is mixed between users
  ([decision log, 2026-12-29](../decision-log.md)).
- **Purchases with no id stay out of orders and revenue**, and their share is reported
  ([decision log, 2026-12-29](../decision-log.md)). They stay in the funnel, which does not use the order id.
- **Still open:** whether a user whose only purchase has no id counts as a buyer (Q1, Q3 and Q4).

---

<a id="finding-8"></a>
## Finding 8 — 31.08% of users have a masked first channel, and it stays as it is

**Measured.** First channel of each user (`sql/exploration/facts_02_traffic.sql`, F07 block, run 2026-12-10). The list of
channels was checked over all events (`sql/validations/accepted_values.sql`, V04b block, 84.9 MB, run 2026-12-29):

| First channel | Users | % of users |
|---|---:|---:|
| Source and medium known | 186,195 | 68.92% |
| Source masked, medium known | 33,958 | 12.57% |
| Medium masked | 50,001 | 18.51% |
| **Total** | **270,154** | **100%** |

**Interpretation.** `<Other>` and `(data deleted)` are values Google hid in this public sample, so they cannot be recovered.
When only the source is masked, the medium still says how the person arrived (a link or a search). When the medium is masked
too, the channel cannot be identified.

**What changed.**

- **Silver keeps the first channel as it is**, masked values included. Taking the source of the second contact could falsify the
  data ([decision log, 2026-12-29](../decision-log.md)).
- The analysis by channel (Q1) shows the channels that cannot be identified, with their share.

---

## Net effect on the plan

| Original plan | Revised |
|---|---|
| Count sessions by `session_start` or by key, either way | By key only (Finding 1) |
| Funnel from `view_item_list` to `purchase` | Funnel from the visit to `purchase`, with `view_item` as the product step (Finding 2) |
| Leads table planned in the study plan | Confirmed by data: GA4 has no lead step (Finding 3) |
| `traffic_source` taken as one fixed channel per user, as Google documents | A rule picks one: the channel of the earliest event, `(data deleted)` kept (Finding 4) |
| `begin_checkout` and `add_shipping_info` as two funnel steps | One checkout step (Finding 5) |
| Funnel conversion rates over the 92 days | From Nov 26 only, 67 days (Finding 6) |
| Orders from `ecommerce.transaction_id` | Id read from `event_params`, one row per id, purchases with no id left out (Finding 7) |
| Every user has a channel with a name | Masked channels kept as they are, and shown with their share (Finding 8) |
