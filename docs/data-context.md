# Data context — read this before analysing anything

**Who this is for:** anyone who joins this project, technical or not. After reading it you should know
what data we have, what period it covers, how big it is, where the traffic comes from, how many purchases
happened, and what every metric in the dashboard means.

**Status:** structure ready, results pending (the queries run in the execution phase).
Every `—` below is a number that will come from a query.

| Section | What you'll find |
|---|---|
| [1. The dataset in one minute](#1-the-dataset-in-one-minute) | What the data is and where it comes from |
| [2. At a glance](#2-at-a-glance) | The key numbers on one table |
| [3. Concepts](#3-concepts-the-vocabulary-of-this-project) | Event, user, session, source, channel… in plain words |
| [4. Metrics](#4-metrics-what-we-measure-and-why) | Each metric: formula, why we use it, which question it answers |
| [5. Results](#5-results-what-the-data-looks-like) | The tables behind the numbers: period, traffic, funnel, purchases, products |
| [6. Limitations](#6-limitations-what-this-data-cannot-tell-us) | What this data cannot tell us |
| [7. Surprises](#7-surprises) | What contradicted what we expected. Those that change a number in Q1 to Q5 or a silver rule are in [dataset-findings.md](architecture/dataset-findings.md) |

---

## 1. The dataset in one minute

- **What it is:** the event data that Google Analytics 4 (GA4) collected from the **Google Merchandise Store**,
  an online shop that sells Google-branded products (t-shirts, mugs, bags).
- **Where it lives:** `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, a public dataset
  anyone can query for free in BigQuery Sandbox.
- **"Obfuscated":** Google masked part of the values to protect the store's data. Some fields show
  placeholders like `(data deleted)` or `<Other>`. See [Concepts](#placeholders-not-set-data-deleted-other).
- **Shape:** one table per day (`events_20201101`, `events_20201102`…). Each row is one **event**.
- **Plus, in a later phase (December 2026):** a synthetic CRM leads table I generate in Python, dirty on purpose, to simulate the
  leads a marketing team collects in forms (GA4 has no leads).

## 2. At a glance

| Item | Value | Details |
|---|---|---|
| Period covered | 2020-11-01 to 2021-01-31 | [5.1 Scope](#51-scope) |
| Days covered | 92 (every calendar day, no gaps) | [5.1 Scope](#51-scope) |
| Users | 270,154 | [5.1 Scope](#51-scope) |
| Sessions | 360,129 (1.33 per user) | [5.1 Scope](#51-scope) |
| Orders (distinct transactions) | — | [5.4 Purchases](#54-purchases) |
| Revenue (USD) | — | [5.4 Purchases](#54-purchases) |
| Buyers | — | [5.4 Purchases](#54-purchases) |
| Repeat buyers (2+ orders) | — | [5.4 Purchases](#54-purchases) |
| Products / categories | — / — | [5.5 Products](#55-products) |
| Countries | — | [5.2 Traffic](#52-traffic) |

---

## 3. Concepts: the vocabulary of this project

Short definitions, in the order you meet them. "In the data" says where the concept lives in the GA4 tables.

### Event
Any interaction GA4 records: a page view, a product view, an add to cart, a purchase.
- **In the data:** one row = one event. `event_name` says which one, `event_timestamp` says when.
- **Why it matters:** everything else (sessions, funnels, purchases) is built by grouping events.

### User
A browser or device that visited the store, identified by an anonymous cookie.
- **In the data:** `user_pseudo_id`.
- **Careful:** a user is not a person. The same person on a phone and on a laptop counts as two users.
  Clearing cookies also creates a new user.

### Session
One visit to the store: the group of events of the same user until they stop interacting for
30 minutes (or the day changes).
- **In the data:** there is no session table. A session is the pair `user_pseudo_id` + `ga_session_id`
  (the second one is hidden inside `event_params`).
- **Why it matters:** it's the base of the funnel (Q2). "Of 100 visits, how many reached checkout?"

### First visit
The first time a user appears on the site.
- **In the data:** the `first_visit` event.
- **Why it matters:** it's the starting point of "how long until the first purchase" (Q3).

### Source, medium and campaign
Three labels that say where a visit came from:
- **Source:** the specific origin, e.g. `google`, `newsletter`, `instagram`.
- **Medium:** the type of traffic, e.g. `organic` (unpaid search), `cpc` (paid ads), `referral` (a link on
  another site), `email`, `(none)` (typed the address directly).
- **Campaign:** the name of the marketing action, e.g. `black_friday_2020`.

They usually come from **UTM parameters** in the link (`?utm_source=…&utm_medium=…&utm_campaign=…`).
- **In the data:** two levels, and they are not the same thing:
  - `traffic_source.*` = how the **user** arrived the very first time (first touch). By Google's documentation
    it never changes: the values stay the same if the user interacts with later campaigns
    ([GA4 BigQuery Export schema](https://support.google.com/analytics/answer/7029846), section `traffic_source`).
    **Correction (2026-12-10):** in this sample it does change. 15.64% of users carry two or more
    `traffic_source` values (F23, [5.2 Traffic](#52-traffic)); see [Finding 4](architecture/dataset-findings.md#finding-4).
  - `source` / `medium` / `campaign` inside `event_params` = how **this session** arrived. *(To confirm in [5.2 Traffic](#52-traffic).)*

### Channel
A bucket that groups source and medium into something a marketing team talks about:
Organic Search, Paid Search, Direct, Referral, Email, Social…
- **In the data:** it doesn't exist as a column. We build it with rules.
- **Why it matters:** it's the main cut of all the business questions. **Decided:** the channel is the user's first source (first touch): the `traffic_source` whose first event is the earliest, keeping `(data deleted)` (F07, 2026-12-10). **Still open:** the grouping rule (which source / medium goes into each channel).

### Funnel and funnel step
The ordered path to a purchase. In this project:
`visit → view_item → add_to_cart → begin_checkout → add_shipping_info → add_payment_info → purchase`.
- **Visit:** measured in two ways, any event and `session_start`, to see whether there is a difference (decision log, 2026-12-22).
- **Careful:** `begin_checkout` and `add_shipping_info` count as one step ([Finding 5](architecture/dataset-findings.md#finding-5), 2026-12-22).
- **Period:** funnel conversion rates use only the days from Nov 26 on ([Finding 6](architecture/dataset-findings.md#finding-6), 2026-12-22).
- **Why it matters:** comparing how many sessions reach each step shows where people give up (Q2).

### Transaction (order)
One completed purchase.
- **In the data:** a `purchase` event with a `transaction_id` in `event_params`. Corrected on 2026-12-29: this line pointed to
  `ecommerce.transaction_id`, which has no id from Nov 1 to 10 and only part of them on Nov 11 and 12.
- **Careful:** the same transaction can be recorded more than once, and 450 purchases have no id
  ([Finding 7](architecture/dataset-findings.md#finding-7)).

### Item (product)
A product inside an event. One order can have several items.
- **In the data:** the `items` array (`item_id`, `item_name`, `item_category`, `price`, `quantity`).
- **Why it matters:** items per order and the product-category cut (Q5) are counted from this array.

### Buyer and first purchase
- **Buyer:** a user with at least one transaction.
- **First purchase:** a buyer's earliest transaction.

### Lead
A person who left their contact (email, phone) in a form. Leads live in the **CRM**, not in GA4.
- **In the data:** the synthetic leads table (later phase).
- **Identity match:** linking a lead to a GA4 user. GA4 has no email, so this link is designed
  (Decision Log, decided when the leads table is built).

### Placeholders: `(not set)`, `(data deleted)`, `<Other>`
- `(not set)`: GA4 didn't receive the value (e.g. a link without UTM).
- `(data deleted)` and `<Other>`: values Google masked in this public sample.
- **Why it matters:** they are not channels or products. They are measured, never hidden (extra question).

### Project vocabulary
- **Grain:** what one row of a table means ("one row = one order"). The first question about any table.
- **Bronze / silver / gold:** the three layers of the warehouse. Bronze = raw, as received.
  Silver = clean and deduplicated. Gold = ready for analysis, in a star schema.
- **Fact table vs. this document:** a *fact table* (`fct_*`) is a gold-layer table of measurable events,
  like orders. This document is something else: a guide to the raw data.

---

## 4. Metrics: what we measure and why

| Metric | Formula | Why we use it | Question |
|---|---|---|---|
| Sessions | Count of distinct `user_pseudo_id` + `ga_session_id` | The volume of visits; denominator of most rates | Q2, Q5 |
| Step conversion rate | Sessions that reached step N ÷ sessions that reached step N−1 | Shows exactly where people give up | Q2 |
| Session conversion rate | Sessions with a purchase ÷ all sessions | One number to compare channels | Q2 |
| Buyer rate | Unified users who purchased ÷ unified users who arrived through the channel. Visitors who never left a contact are estimated as people ([north star §7](00-north-star.md#7-known-caveats)). Changed on 2026-12-10, see the [decision log](decision-log.md) | Separates channels that bring traffic from channels that bring buyers | Q1 |
| Revenue | Sum of `purchase_revenue_in_usd` over distinct transactions | What the channel brings in money | Q5 |
| Orders | Count of distinct `transaction_id`. Purchases with no id are left out and reported in the incomplete purchase share ([decision log](decision-log.md), 2026-12-29) | Volume of purchases, without duplicates | Q5 |
| Average order value (AOV) | Revenue ÷ orders | A small channel with a high AOV can be worth more than a big one | Q5 |
| Revenue per session | Revenue ÷ sessions | Joins volume and value in one number | Q5 |
| Items per order | Items bought ÷ orders | Shows whether people buy one thing or a basket | Q5 |
| Time to first purchase | Days between the unified user's first visit (the earliest session across all of their pseudo IDs) and their first purchase. We report the **median**. Changed on 2026-12-10, see the [decision log](decision-log.md) | How long nurturing should last. Median because a few very slow buyers would distort the average | Q3 |
| Lead-to-buyer rate | Leads that became buyers ÷ all leads | The central question: channels that bring buyers, not just leads | Q4, Q5 |
| Never-buy rate | Leads with no purchase within the data window ÷ all leads, by campaign | Shows campaigns that fill the CRM but not the sales. "Never" means "not within the 92 days" | Q4 |
| Days from lead to purchase | Days between lead creation and first purchase (median) | Same logic as Q3, starting from the lead | Q5 |
| Unknown source share | Sessions with `(not set)`, `(data deleted)` or `<Other>` source ÷ all sessions | How much of the traffic we can't attribute | Extra |
| Incomplete purchase share | Purchases missing `transaction_id`, value, currency or items ÷ all purchases | How much of the revenue we can trust | Extra |
| Duplicate transactions | Transaction ids recorded in more than one purchase event | Duplicates inflate revenue | Extra |
| Identity match rate | Leads matched to a GA4 user ÷ all leads | Below a threshold, Q4 and Q5 aren't reliable | Q4, Q5, Extra |

---

## 5. Results: what the data looks like

Each block shows the result table, a one-line reading, and the SQL file that produced it.
Result tables are filled in the execution phase.

> **What are F01, F02…?** A short code for each number, like a label. The same code appears in the SQL file,
> so if you doubt a number you can find the exact query behind it. Example: F01 here = the query marked
> `F01` in `sql/exploration/facts_01_scope.sql`.
> Codes are never renumbered: a dropped fact leaves a gap (F03, total events, was dropped as not needed).

### 5.1 Scope

Query: `sql/exploration/facts_01_scope.sql`

| Fact | Question | Result |
|---|---|---|
| F01 | First and last day | 2020-11-01 to 2021-01-31 |
| F02 | Days covered | 92 |
| F04 | Distinct users | 270,154 |
| F05 | Distinct sessions | 360,129 |
| F05 | Sessions per user (sessions ÷ users) | 1.33 |
| F05 | Users with no `session_start` event | 3,038 (1.1% of users) |

**Reading (F04, F05):** most users visit once: 1.33 sessions per user on average. About 1% of users never fired
`session_start`, so sessions are counted by the key (`user_pseudo_id` + `ga_session_id`), not by `session_start` events.


**F06 · Event names (17)**

| Group | event_name | What it means |
|---|---|---|
| Automatic | `first_visit` | The user's first visit ever to the site |
| Automatic | `session_start` | A new session started |
| Automatic | `page_view` | A page was loaded |
| Automatic | `user_engagement` | The page stayed in focus for a while (used to measure engaged time) |
| Automatic | `scroll` | The user scrolled to the bottom of a page (90% depth) |
| Automatic | `click` | The user clicked a link that leaves the site |
| Discovery | `view_search_results` | The user searched the store and saw results |
| Discovery | `view_promotion` | A promotion banner was shown |
| Discovery | `select_promotion` | The user clicked a promotion banner |
| Funnel 1 | `view_item_list` | A list of products was shown (category page, search results) |
| Funnel 2 | `select_item` | The user clicked a product in a list |
| Funnel 3 | `view_item` | The user opened a product page |
| Funnel 4 | `add_to_cart` | A product was added to the cart |
| Funnel 5 | `begin_checkout` | The user started checkout |
| Funnel 6 | `add_shipping_info` | The user filled in shipping |
| Funnel 7 | `add_payment_info` | The user filled in payment |
| Funnel 8 | `purchase` | The order was completed |

**Reading:** every step of the purchase funnel is tracked, including shipping and payment, so Q2 can show
exactly where people drop off. There is no lead event (`generate_lead`, `sign_up`, `login`): GA4 here has no leads,
which is why the project adds a CRM leads table. There is no `refund` or `remove_from_cart`, so revenue is gross
and cart abandonment can only be seen as "added but never bought". Event counts are in [5.3 Funnel](#53-funnel).

### 5.2 Traffic

Query: `sql/exploration/facts_02_traffic.sql`

**F07 · Where users first came from (first touch)**

One channel per user: the `traffic_source` whose first event is the earliest. 15.64% of users carry more than one
value (F23), so a rule is needed; see the [decision log](decision-log.md) (2026-12-10).

| First channel (source / medium) | Users | % of users |
|---|---|---|
| google / organic | 93,041 | 34.44% |
| (direct) / (none) | 64,109 | 23.73% |
| `<Other>` / `<Other>` | 47,100 | 17.43% |
| `<Other>` / referral | 25,256 | 9.35% |
| shop.googlemerchandisestore.com / referral | 14,763 | 5.46% |
| google / cpc | 14,282 | 5.29% |
| `<Other>` / organic | 8,701 | 3.22% |
| (data deleted) / (data deleted) | 2,848 | 1.05% |
| `<Other>` / (data deleted) | 52 | 0.02% |
| google / `<Other>` | 1 | 0.00% |
| (data deleted) / referral | 1 | 0.00% |
| **Total** | **270,154** | **100%** |

**Reading:** organic search and direct bring more than half of the users (58.2%). `(data deleted)` is small: 2,901
users (1.07%) have it in the source or the medium of their first channel. Not significant, but it stays in the data
as its own value, so it must be known when reading the funnel. `<Other>` is large: 30.02% of users, a value Google
masked in the sample, so about a third of the users have a first channel that cannot be named.

**Self-referral** (added 2026-12-11): `shop.googlemerchandisestore.com / referral` is the store itself as the origin
of its own traffic, for 14,763 users (5.46%). Nobody arrives at the store from the store: the tracking lost the
person and found them again on one of the store's own pages, a classic tracking configuration error (pages without
the tag, domains not configured, tracking that starts only after cookie consent). The real first channel of these
users is lost. The channel is kept as it is, and whether it hides buyers is checked when purchases are profiled
(see the [decision log](decision-log.md), 2026-12-11).

**F23 · Users with more than one channel**

Query: `sql/exploration/facts_02_traffic.sql` (F23 block).

| | Users |
|---|---:|
| Distinct `user_pseudo_id` | 270,154 |
| … with one `traffic_source` (source / medium) | 227,894 |
| … with two or more | **42,260 (15.64%)** |
| … with none | 0 |

**F26 · Channels that show up after a user's first one**

Query: `sql/exploration/facts_02_traffic.sql` (F26 block). Each row counts users who have that channel as their 2nd,
3rd… channel. A user with three channels counts in two rows, so the total is channels, not users.

| Later channel (source / medium) | Users | % of later channels |
|---|---|---|
| (data deleted) / (data deleted) | 15,100 | 23.88% |
| (direct) / (none) | 11,842 | 18.73% |
| shop.googlemerchandisestore.com / referral | 11,302 | 17.87% |
| google / organic | 10,446 | 16.52% |
| `<Other>` / referral | 7,624 | 12.06% |
| `<Other>` / `<Other>` | 3,937 | 6.23% |
| `<Other>` / organic | 1,394 | 2.20% |
| google / cpc | 1,245 | 1.97% |
| `<Other>` / (data deleted) | 341 | 0.54% |
| (data deleted) / referral | 2 | 0.00% |
| `<Other>` / cpc | 1 | 0.00% |
| **Total later channels** | **63,234** | **100%** |

**Reading (F23, F26):** 63,234 later channels across 42,260 users: many users carry three channels or more.
`(data deleted)` is the most frequent later channel (24.42% with it in the source or the medium), but 55.09% of the
later channels have no masked value at all, so masking does not explain every extra channel. `(data deleted)` looks
random: it is not a constant in the later accesses of the same user, and no relation has been found so far.

**F27 · `(data deleted)` channels by week**

Query: `sql/exploration/facts_02_traffic.sql` (F27 block). Each user + channel counted in the week that channel first
shows up for the user.

| Week (starting Sunday) | `(data deleted)` channels | All channels | % `(data deleted)` |
|---|---:|---:|---:|
| 2020-11-01 | 1,690 | 24,196 | 6.98% |
| 2020-11-08 | 1,442 | 20,739 | 6.95% |
| 2020-11-15 | 1,611 | 23,228 | 6.94% |
| 2020-11-22 | 1,604 | 25,028 | 6.41% |
| 2020-11-29 | 1,715 | 28,346 | 6.05% |
| 2020-12-06 | 2,003 | 35,225 | 5.69% |
| 2020-12-13 | 1,543 | 30,950 | 4.99% |
| 2020-12-20 | 986 | 21,257 | 4.64% |
| 2020-12-27 | 741 | 19,214 | 3.86% |
| 2021-01-03 | 1,146 | 27,009 | 4.24% |
| 2021-01-10 | 1,153 | 25,842 | 4.46% |
| 2021-01-17 | 1,210 | 25,452 | 4.75% |
| 2021-01-24 | 1,364 | 24,248 | 5.63% |
| 2021-01-31 *(one day)* | 136 | 2,654 | 5.12% |

**Reading:** there is no period of higher concentration. The share stays between 3.86% and 6.98% every week, with no
jump, so `(data deleted)` was not applied from a date on.

**F08 · Is there a session-level source?** — (yes/no, on which events)

**F09 · Devices**

| device.category | Users | % of users |
|---|---|---|
| — | — | — |

**F10 · Top 5 countries**

| Country | Users | % of users |
|---|---|---|
| — | — | — |

**Reading:** —

### 5.3 Funnel

Query: `sql/exploration/facts_03_funnel.sql`

**F11 · Events per funnel step**

| Step | event_name | Events | Sessions |
|---|---|---|---|
| 1 | session_start | — | — |
| 2 | view_item | — | — |
| 3 | add_to_cart | — | — |
| 4 | begin_checkout | — | — |
| 5 | add_shipping_info | — | — |
| 6 | add_payment_info | — | — |
| 7 | purchase | — | — |

| Fact | Question | Result |
|---|---|---|
| F12 | Events with no `ga_session_id` | 0% (V02, [5.7](#57-data-quality-checks-raw-ga4-data)) |

**F22 · Users per funnel step (whole period)**

Counts distinct users who did the step **at any time in the 92 days**, not necessarily in the same visit.
Query: `sql/exploration/facts_01_scope.sql` (F05 block).

| Step | event_name | Users | % of previous step | % of all users |
|---|---|---|---|---|
| 1 | view_item_list | 44 | — | 0.02% |
| 2 | select_item | 13,180 | n/a | 4.9% |
| 3 | view_item | 61,252 | n/a | 22.7% |
| 4 | add_to_cart | 12,545 | 20.5% | 4.6% |
| 5 | begin_checkout | 9,715 | 77.4% | 3.6% |
| 6 | add_shipping_info | 9,714 | 100.0% | 3.6% |
| 7 | add_payment_info | 5,751 | 59.2% | 2.1% |
| 8 | purchase | 4,419 | 76.8% | 1.6% |

**Reading:** 1.6% of users bought something. The biggest loss is from product page to cart: about 4 in 5 users who
viewed a product never added it. The second is at payment: 41% of users who filled shipping did not fill payment.
Steps 1 to 3 don't nest (each has more users than the one before), so the funnel for analysis starts at `view_item`.
`add_shipping_info` matches `begin_checkout` almost exactly (9,714 vs. 9,715): the two may fire together. To check.

> **Correction, 2026-12-22:** checked in V01d. The two events reach the same number of users on 89 of the 92 days, so `add_shipping_info` does not
> prove that the user filled in shipping. The 41% loss is between checkout and payment, not after shipping
> ([Finding 5](architecture/dataset-findings.md#finding-5)).
>
> **Correction, 2026-12-22:** these step rates cover all 92 days, and `add_to_cart` was not reliable before Nov 26. The rate
> from product page to cart (20.5%) is too low and the rate from cart to checkout (77.4%) is too high, because carts are
> missing. Neither is used as a conversion rate; the table stays as it is, and the rates are measured from Nov 26 on in the funnel analysis ([Finding 6](architecture/dataset-findings.md#finding-6)).
>
> **Correction, 2026-12-22:** the funnel for analysis starts at the visit, not at `view_item`. `view_item` is the product step
> (decision log, 2026-12-22).

**Reading (F12):** every event has a `ga_session_id`, so every event belongs to a session.

**Reading (F11):** —

### 5.4 Purchases

Query: `sql/exploration/facts_04_purchases.sql`

| Fact | Question | Result |
|---|---|---|
| F13 | `purchase` events | 5,692 (V03b, [5.7](#57-data-quality-checks-raw-ga4-data)) |
| F14 | Distinct transactions / purchases with no id | 4,918 / 450 (V03b, V03c) |
| F15 | Duplicated transaction ids | 318, with 324 records too many (V03) |
| F16 | Revenue and currency | — USD |
| F17 | Buyers | — |
| F18 | Buyers with 2+ orders | — (— % of buyers) |

**Orders per month**

| Month | Orders | Revenue (USD) | Buyers |
|---|---|---|---|
| — | — | — | — |

**Reading:** —

### 5.5 Products

Query: `sql/exploration/facts_05_products.sql`

| Fact | Question | Result |
|---|---|---|
| F19 | Distinct products / categories | — / — |
| F20 | Items bought with no category | — % |

**Top 10 products by revenue**

| Product | Category | Units | Revenue (USD) |
|---|---|---|---|
| — | — | — | — |

**Reading:** —

### 5.6 CRM leads (later phase)

Query: `sql/exploration/facts_06_leads.sql`

| Fact | Question | Result |
|---|---|---|
| F30 | Rows in the raw leads table | — |
| F31 | Duplicated leads (same normalized email) | — |
| F32 | Leads with no match to a GA4 user | — |

**Reading:** —

### 5.7 Data quality checks (raw GA4 data)

Queries: `sql/validations/`. Requirements: QLT-001 to QLT-005 in [REQUIREMENTS.md](../specs/REQUIREMENTS.md). A result that
creates a cleaning rule for silver becomes a finding in [dataset-findings.md](architecture/dataset-findings.md); the
others stay here.

**V01 · Total events per day**

Query: `sql/validations/volume.sql` (V01 block). Run on 2026-12-20, 40.97 MB.

![GA4 events per day, 2020-11-01 to 2021-01-31](img/v01-events-per-day.png)

By month: V01b block of the same file, run on 2026-12-20, 40.97 MB. The Total row comes from V01.

| Month | Days | Events | Events per day (average) | Lowest day | Highest day |
|---|---:|---:|---:|---|---|
| November 2020 | 30 | 1,472,712 | 49,090 | 30,137 (Nov 8) | 70,614 (Nov 30) |
| December 2020 | 31 | 1,612,725 | 52,023 | 21,355 (Dec 25) | 92,199 (Dec 8) |
| January 2021 | 31 | 1,210,147 | 39,037 | 22,096 (Jan 1) | 64,109 (Jan 20) |
| **Total** | **92** | **4,295,584** | **46,691** | | |

**Reading (V01):** nothing here looks different from usual. No day is missing. Traffic is high in the season around Black
Friday, as expected, and drops at the end of the year. Weekends are lower every week. The cause of the peaks on Dec 8 and
Jan 20 is not known; V01c shows which events moved on those days.

**V01c · Events per day and event name**

Query: `sql/validations/volume.sql` (V01c block). Run on 2026-12-20, 94.33 MB.

The query returned 1,465 rows out of 1,564 possible (92 days × 17 event names); the events add up to the V01 total. A
missing row means the event did not fire that day. 99 rows are missing, from three events: `view_item_list` (59),
`select_item` (22) and `add_to_cart` (18).

![Cart, checkout and purchase events per day, 2020-11-01 to 2021-01-31](img/v01c-cart-checkout-purchase-per-day.png)

*`add_to_cart` compared with product views*

| Days | `view_item` | `add_to_cart` | Carts per 100 product views | `purchase` |
|---|---:|---:|---:|---:|
| No cart event: Nov 2–15 and Nov 21–24 (18 days) | 85,077 | 0 | 0 | 1,071 |
| Incomplete: Nov 1, Nov 16–20 and Nov 25 (7 days) | 37,567 | 1,744 | 4.6 | 559 |
| From Nov 26 (67 days) | 263,424 | 56,799 | 21.6 | 4,062 |

The 1,071 purchases on the days with no cart event are 19% of the 5,692 purchases in the period.

The 7 incomplete days are separate because the event did fire, but far less than usual: on Nov 20 there are 15 carts and 118
purchases. Day by day, they have 0.1 to 11.6 carts per 100 product views; from Nov 26 on, no day is below 13.2.

*`begin_checkout` per `add_shipping_info`, by period*

F22 found almost the same users in both steps (9,715 and 9,714) over the whole period. Counted as events, they differ:

| Period | `begin_checkout` | `add_shipping_info` | Ratio |
|---|---:|---:|---:|
| Nov 1–11 | 2,268 | 2,266 | 1.00 |
| Nov 12–20 | 3,846 | 2,300 | 1.67 (1.24 to 2.00 a day) |
| Nov 21–28 | 2,236 | 2,234 | 1.00 |
| Nov 30 – Dec 17 | 13,819 | 6,973 | 1.98 |
| Dec 18–31 | 5,308 | 1,796 | 2.96 |
| Jan 1–31 | 11,034 | 3,952 | 2.79 (about 3 until Jan 25, then 2.15 to 2.46) |

On Nov 21 both change on the same day: `add_to_cart` stops and this ratio goes back to 1. The other changes are days apart:
`add_to_cart` returns on Nov 16 and Nov 25, and the ratio rises on Nov 12 and Nov 29.

*`purchase` compared with `add_payment_info`*

| Days | `add_payment_info` | `purchase` | Purchases per 100 `add_payment_info` |
|---|---:|---:|---:|
| Nov 1–18 | 2,891 | 904 | 31 |
| **Nov 19–24** | **872** | **618** | **71** |
| From Nov 25 | 10,136 | 4,170 | 41 |

From Nov 20 to 23 the daily value is between 76 and 86; outside Nov 19–24, no day is above 60. The 618 purchases are 11% of
the 5,692 in the period. **To validate:** either some purchases were recorded more than once, or some `add_payment_info` events
were not recorded. The uniqueness check (QLT-003) looks for repeated `transaction_id` on these days.

> **Answered on 2026-12-29 (V03):** the purchases were recorded more than once. 261 of the 618 are copies of an order already
> recorded and 26 have no id. The 331 distinct orders are 38 per 100 `add_payment_info`, in line with the other days.

*Other events with missing days*

Of the 99 missing rows, 18 are from `add_to_cart` (first table above). The other 81 are from the two events below. They do not
affect the funnel, whose product step is `view_item`.

| Event | Days with events | Missing days | Events | Note |
|---|---:|---:|---:|---|
| `select_item` | 70 | 22 | 31,007 | No event before Nov 23 |
| `view_item_list` | 33 | 59 | 71 | Barely tracked in the whole period |

*The two peaks, against the same weekday two weeks before and after*

| Measure | Dec 8 | Base | Change | Jan 20 | Base | Change |
|---|---:|---:|---:|---:|---:|---:|
| All events | 92,199 | 63,017 | +46% | 64,109 | 50,094 | +28% |
| `first_visit` (new visitors) | 5,483 | 3,187 | +72% | 3,455 | 3,741 | −8% |
| `session_start` | 7,526 | 4,639 | +62% | 4,727 | 4,900 | −4% |
| `add_to_cart` | 1,775 | 1,175 | +51% | 925 | 632 | +46% |
| `begin_checkout` | 990 | 617 | +60% | 804 | 423 | +90% |
| `purchase` | 122 | 113 | +8% | 96 | 40 | +138% |

Base for Dec 8: Nov 24, Dec 1, Dec 15 and Dec 22. Base for Jan 20: Jan 6, Jan 13 and Jan 27 only, because the sample ends on
Jan 31. The `begin_checkout` numbers are affected by the ratio above.

**Reading (V01c):** `add_to_cart` failed to be recorded in November: there are purchases on days with no cart event, and
`begin_checkout` and `add_shipping_info` were still firing. Funnel conversion rates start on Nov 26 ([Finding 6](architecture/dataset-findings.md#finding-6)).
`view_item_list` and `select_item` were already known not to work well, and this confirms it. The two peaks are recorded with
no conclusion yet.

**V01d · `begin_checkout` and `add_shipping_info` per user, per day**

Query: `sql/validations/volume.sql` (V01d block). Run on 2026-12-22, 179.02 MB.

| Period | `begin_checkout` per user | `add_shipping_info` per user | Difference in daily users (sum) |
|---|---:|---:|---:|
| Nov 1–11 | 1.60 | 1.60 | 1 |
| Nov 12–20 | 2.85 | 1.70 | 0 |
| Nov 21–28 | 1.66 | 1.66 | 1 |
| Nov 29 | 2.02 | 1.65 | 0 |
| Nov 30 – Dec 17 | 3.89 | 1.96 | 0 |
| Dec 18 – Jan 25 | 5.80 | 1.97 | −1 |
| Jan 26–31 | 4.54 | 1.97 | 0 |

Users are counted once per day. The number of users is the same in both events on 89 of the 92 days, and differs by 1 on
the other 3.

**Reading (V01d):** both events happen for the same users, so they are treated as the same step. The proportion was equal
from Nov 1 to 11 and again from Nov 21 to 28; outside these dates `begin_checkout` fires more times for the same users. It can
be a duplicated trigger or another change in the configuration: the data does not show which. Recorded as
[Finding 5](architecture/dataset-findings.md#finding-5).

**V01e and V01f · Volume rules**

Query: `sql/validations/volume.sql` (V01e and V01f blocks). Run on 2026-12-28, 40.97 MB each.

V01 to V01d show what is normal. These two say what is not, and return rows only when the rule breaks.

| Rule | Result | Why |
|---|---|---|
| V01e · No day below 15,000 events | No rows | About 30% below the lowest day (21,355 on Dec 25), so only a strong drop fires it |
| V01f · No day without events | No rows | A missing day leaves no row in the data, so it is compared with a calendar |

With 22,000 as the limit, V01e returns only Dec 25: the rule fires when it should.

**V02 · Null values in the user, the session and the channel**

Query: `sql/validations/nulls.sql` (V02 block). Run on 2026-12-28, 980.63 MB.

| Field | Null | Expected |
|---|---:|---:|
| `user_pseudo_id` | 0 | 0 |
| `ga_session_id` | 0 | 0 |
| `traffic_source.source` | 0 | 0 |
| `traffic_source.medium` | 0 | 0 |

The query read 4,295,584 events, the same total as V01.

**Reading (V02):** by default, GA4 gives every event a `user_pseudo_id` and a `ga_session_id`, and the channel had no nulls in
F23, so zero was expected. Silver needs no cleaning rule for nulls in these fields. In a real property, events from people who
refuse cookies may come without these IDs. Zero nulls does not mean every channel is known: `<Other>` and `(data deleted)` are
text, not NULL, and are checked in QLT-004.

**V03 to V03d · Repeated and missing order ids**

Query: `sql/validations/uniqueness.sql`. Run on 2026-12-29: V03 1.49 GB, V03b 1.41 GB, V03d 1.37 GB (V03c not noted).

| Days | Purchases | Copies | No id | Orders with an id |
|---|---:|---:|---:|---:|
| Nov 1–17 | 836 | 5 | 2 | 829 |
| **Nov 18–25** | 794 | **278** | 32 | 484 |
| Nov 26 – Jan 25 | 3,780 | 41 | 184 | 3,555 |
| **Jan 26–31** | 282 | 0 | **232** | 50 |
| **Total** | **5,692** | **324 (5.7%)** | **450 (7.9%)** | **4,918** |

| Check | Result |
|---|---|
| V03 · Are the repeated ids copies? | Yes: all 318 have one user, one day and one value |
| V03c · Is the missing id in another field? | No: the 450 have no id in any field |
| V03d · Do the purchases with no id have revenue? | No: none of the 450 does, and all of the 5,242 with an id do |

*Where the id is*

| Days | `int_value` | `string_value` | `ecommerce.transaction_id` |
|---|---|---|---|
| Nov 1–10 | Yes | No | No: `(not set)` or NULL |
| Nov 11–12 | Part | Part | Only the ids in `string_value` |
| From Nov 13 | No | Yes | Yes |

**Reading (V03):** the duplicates exist, but they have the same pseudo ID, the same date and the same value: one order recorded
more than once. They can be cleaned by keeping one row per `transaction_id`. This also explains the high purchases of
Nov 19–24. `(not set)` does not mean the id is missing: 433 purchases with `(not set)` have their id in `int_value`. The rules
for silver are in [Finding 7](architecture/dataset-findings.md#finding-7).

**V04 and V04b · Accepted values**

Query: `sql/validations/accepted_values.sql`. Run on 2026-12-29: V04 53.36 MB, V04b 84.9 MB.

| Rule | Result | Alarm test |
|---|---|---|
| V04 · No event name outside the 17 in F06 | No rows | Without `purchase` in the list, only `purchase` shows up (5,692 events) |
| V04b · No channel outside the 12 in F07 and F26 | No rows | Without `google / cpc` in the list, only `google / cpc` shows up (176,963 events) |

*Masked values in the user's first channel (from F07)*

| First channel | Users | % of users |
|---|---:|---:|
| Source and medium known | 186,195 | 68.92% |
| Source masked, medium known (`<Other> / referral`, `<Other> / organic`, `(data deleted) / referral`) | 33,958 | 12.57% |
| Medium masked | 50,001 | 18.51% |
| **Total** | **270,154** | **100%** |

**Reading (V04):** these are the events and the sources that usually happen, and the checks give an alert if something different
happens. The masked values are in the list because they are known. 31.08% of users have one in their first channel, but for
12.57% the medium still says how they arrived. Silver keeps the masked values as they are
([Finding 8](architecture/dataset-findings.md#finding-8)).

**V05 and V05b · Consistency**

Query: `sql/validations/consistency.sql`. Run on 2026-12-30: V05 179.02 MB, V05b 40.97 MB.

| Rule | Result | How it was checked |
|---|---|---|
| V05 · No purchase on a day before the user's first other event | No rows | Without the filter, 4,419 rows, the buyers in F05. With `<=`, 2,563 buyers on the same day |
| V05b · No event dated outside 2020-11-01 to 2021-01-31 | No rows | V01 shows the same 92 days |

**Reading (V05):** no purchase happens before the first contact we have of the person. That contact may not be the real first
one, because the person may have visited the site before Nov 1. But every purchase has another event on the same day or before,
so part of the path to it can be seen. For 2,563 of the 4,419 buyers (58.0%) both are on the same day, so by pseudo ID the
median of days to purchase (Q3) is 0.

---

## 6. Limitations: what this data cannot tell us

- **No cost data:** no CAC, no ROAS.
- **92 days only:** time to purchase is biased for users who arrived late.
- **Obfuscated values:** part of sources, campaigns and products are masked.
- **Users are not people:** cross-device journeys are split into different users. The CRM joins the pseudo IDs of
  everyone who left a contact; visitors who never did are estimated as people ([north star §7](00-north-star.md#7-known-caveats)).
- **Leads are synthetic:** Q4 and Q5 test the pipeline, not a real market.
- **List views barely tracked:** only 44 users have `view_item_list`, so the funnel can't start at the category page.
- **Orders and revenue may be low from Jan 26 to 31:** 232 of the 282 purchases have no id and no value, and are left out
  ([Finding 7](architecture/dataset-findings.md#finding-7)).
- **Where, not why:** the funnel shows where people give up, not the reason (no shipping or payment data).

## 7. Surprises

Every surprise goes through one question: **does it change a number in Q1 to Q5, or a rule of the silver layer?**

- **Yes:** it becomes a numbered finding in [architecture/dataset-findings.md](architecture/dataset-findings.md), with the
  number and the rule. Example: `add_to_cart` missing before Nov 26 changes the funnel in Q2 (Finding 6).
- **No:** it gets one line here, and the work moves on.

<!-- Date + fact + one line. Example:
     2026-11-28 · F14 · 40% of purchases have transaction_id "(not set)". Q5 needs a rule for that. -->

- 2026-11-23 · F05 · 3,038 users (1.1%) never fired `session_start`. Sessions must be counted by the key, not by that event.
  Cause not known yet. Hypotheses: (a) their session started on 2020-10-31, before the sample begins;
  (b) the event was lost in collection or in the obfuscation of the sample. To check: date of their first event
  and which events they have.
- 2026-12-29 · V03d · Revenue adds up to 362,203.66 in `event_params` and 362,165 in `ecommerce.purchase_revenue`: a 0.01% difference.
- 2026-12-11 · F07, F26 · The store shows up as the source of its own traffic (`shop.googlemerchandisestore.com / referral`):
  5.46% of first channels and 17.87% of later channels. Self-referral, a tracking configuration error. Kept as it is;
  its effect on purchases is checked in 5.4.
- 2026-11-23 · F22 · Only 44 users have `view_item_list`, but 13,180 have `select_item`. The list step is barely tracked.
- 2026-11-23 · F22 · `add_shipping_info` (9,714 users) ≈ `begin_checkout` (9,715). They may fire together; check with events per session.

---

### How to update this document

1. Run the query in `sql/exploration/facts_*.sql` (or `sql/validations/*.sql` for a quality check) and write the finding, bytes processed and date in its header.
2. Fill the result table here and write one line of **Reading** (what it means, in plain words).
3. If something surprised you, ask the question in [Surprises](#7-surprises): a finding if it changes a number in Q1 to Q5 or a silver rule, one line in Surprises if not.
4. If a number changes later, update it and note the date. Don't silently overwrite.
