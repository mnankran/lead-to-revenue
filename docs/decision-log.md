# Decision log

Chronological and append-only. One entry each time the plan changed, with what forced the change.
Contested decisions get a full record in [adr/](adr/); this log records **when** and **why** things moved.

Entry format:

```
### YYYY-MM-DD — <the outcome, as a sentence>

**Forced by:** <one line: the evidence or event that triggered it>

<2–5 short paragraphs: what happened, what was rejected and why, numbers if any.>

See: <ADR or finding link>
```

Prefixes in the title when they apply: **Reversal:** · **Correction:** · **Deferred:**.
Corrections never overwrite: the original entry stays, and a new one explains what changed.

---

The first decision of the project, the data source, is recorded in
[ADR-0001](adr/ADR-0001-dataset-ga4-plus-synthetic-leads.md).

### 2026-12-06 — GA4 bronze is the GA4 export as stored in BigQuery, with a backup copy in Cloud Storage (designed, not built)

**Forced by:** drawing the bronze layer (Onda 0), treating the project as a real company. The GA4 export does not
re-send past days: a raw table that is lost is gone for good.

This project simulates a real company. The public sample plays the role of the company's GA4 export. BigQuery
already has the integration with GA4: bronze is simply the GA4 data stored in BigQuery, and the storage cost is low.
Silver is where I work the data to keep only what I want.

On top of that, the raw data gets a second copy in another place, Cloud Storage, to have duplicate raw data and give
the operation security. This part is theoretical: I am not building it. It would need billing turned on, outside
the BigQuery Sandbox.

I rejected keeping the backup in another BigQuery dataset. It would sit in the same project as the original, so one
failure could take both, and in the Sandbox every table I create expires after 60 days.

See: [layer-design.md](architecture/layer-design.md)

### 2026-12-06 — A lead is anyone who left a contact, not a `generate_lead` event

**Forced by:** Finding 3 (the GA4 sample has no `generate_lead` event) and how an ecommerce store captures contacts.

I am not using `generate_lead`. In an ecommerce store, a lead is anyone who left a contact: the 10% off popup, the
newsletter, a sign-up, an abandoned cart with an email. And every buyer becomes a contact, because the checkout asks
for an email.

Some leads will have no pseudo ID, on purpose. The cookie only reaches the CRM if the form captures it, and even with
a well-built GTM setup part of it escapes: Meta lead ads (the person fills the form inside Instagram and never
visits the site), a sign-up on the phone and a purchase on the desktop, a refused cookie, an ad blocker. So a slice
of leads with no match is realistic.

See: [Finding 3](architecture/dataset-findings.md#finding-3) · [ADR-0001](adr/ADR-0001-dataset-ga4-plus-synthetic-leads.md)

### 2026-12-06 — Bronze has three tables: GA4 events, lead captures and survey responses

**Forced by:** designing the bronze layer (Onda 0): one table per source, and the grain of each.

GA4 stays as exported: one row per event.

Leads are one row per capture, not one row per contact. I need to work the pseudo IDs of the same person: each form
brings the pseudo ID of the device it was filled on, so a person who left a contact on the computer and bought on the
phone has two rows with two pseudo IDs. Each capture is also a touchpoint. I rejected one row per contact, the way
ActiveCampaign exports contacts: the pseudo IDs would have to fit in a list inside one row, and the order of the
touchpoints would be lost.

The survey is one row per lead who answered, with one column per question. I keep the survey the way survey tools
and CRMs export it. Bronze stores data as it arrives; if an analysis needs one row per answer, silver can reshape it.
The survey is validated: its questions are already validated, so they will hardly change, and a new question
turning into a new column is not a real risk.

The two CRM tables get load columns, `_loaded_at` and `_source_file`. The project simulates a real company that
loads the CRM every day, and these columns say which load brought each row, so a bad load can be found and redone.
The lead ID says who the lead is, not when the row arrived. GA4 does not need them: each export table already
carries its date.

See: [layer-design.md](architecture/layer-design.md)

### 2026-12-06 — Gold: orders and order items as two facts, leads by capture, and the unified user

**Forced by:** designing the gold layer (Onda 0), and the open decision on order vs. order-item grain
(north star §11).

Orders and order items are two facts. Inside one order there are many items, so with two facts I can identify more
easily everything requested in a single order. A question like "how many orders did this user make?" uses the
orders fact; the items a user bought need only a join. I rejected keeping only the order-item grain.

The leads fact is one row per capture, so I can identify a user inside each capture. I rejected one row per user.

The user in gold is the unified user, the CRM user. Through the pseudo IDs linked to João, I can see that he signed
up today but has been browsing the site for longer, so I find his first contact even after the lead was made (at
checkout or add to cart, for example). Buyers by channel (Q1) use that first contact, and time to purchase (Q3)
starts at the first contact of the pseudo IDs attributed to João. I rejected counting by pseudo ID, the way GA4
counts, where João on two devices is two users.

Gold also gets a user journey fact (`fct_user_journey`), an accumulating snapshot: one row per unified user with the
date of each milestone (first visit, first lead, first purchase), orders and revenue. It is not required: every
question can be answered from the other facts and `dim_users`. I include it because the lead's journey is the
central question of the project, and the dashboard reads one table instead of joining several, which matters in
Looker Studio. I rejected keeping the milestone dates only in `dim_users`.

See: [layer-design.md](architecture/layer-design.md) · [ADR-0003](adr/ADR-0003-identity-rule.md)

### 2026-12-10 — Each user's channel is the first channel they arrived by, keeping `(data deleted)`

**Forced by:** F23. Google documents `traffic_source` as fixed per user, but in this sample 42,260 users (15.64%)
carry two or more values, so one row per user in the funnel needs a rule to pick one channel.

I ran an analysis of the first channel each user arrived by: the `traffic_source` whose first event is the earliest
(F07). `(data deleted)` is only about 1% of users: 2,848 (1.05%) arrive by `(data deleted) / (data deleted)`, and
2,901 (1.07%) have it in the source or the medium. It is not a significant value, but it has to be known when the
funnel is read.

I am going ahead with the first-entry values, without discarding `(data deleted)`. I rejected taking the next
channel that is not `(data deleted)`: it could give me a purchase before the first contact, or a purchase with no
traffic on the site at all, with no first-access channel.

See: [data-context.md, F07](data-context.md#52-traffic) · `sql/exploration/facts_02_traffic.sql` (F07, F23)

### 2026-12-10 — Q1 and Q3 count unified users, and visitors who never left a contact are estimated as people

**Forced by:** reviewing the north star. Q1's metric counted users by pseudo ID, the way GA4 counts, while §8 defines
the user as the unified user ([ADR-0003](adr/ADR-0003-identity-rule.md)).

Q1 asks which channels bring buyers, not just visitors. I cannot answer which channel brought a buyer if I don't
know whether a pseudo ID belongs to a contact: one person can have two pseudo IDs. So Q1 counts unified users, and
the channel is the first touch across all of the user's pseudo IDs. Q3 follows the same idea: the first visit is the
unified user's first visit.

For visitors who never left a contact, I can't unify their pseudo IDs. But from the people I can identify, I can
estimate how many people the anonymous pseudo IDs represent, using the number of pseudo IDs per identified user.

See: [north star §3 and §7](00-north-star.md#3-the-business-stated-as-decisions)

### 2026-12-11 — The identity rule is first match wins, with a `has_multiple_emails` flag

**Forced by:** the review of [ADR-0003](adr/ADR-0003-identity-rule.md). It said "pseudo ID, then email, then phone"
and also "in a chain". In a chain the order changes nothing, so the ADR described two different rules.

The rule is a sequence. First I try the pseudo ID: if it matches, that's it, no more checking. If not, I try the
email, and then the phone. If the phone doesn't match either, it is a new user.

The user is the core: one user in `crm_users` can have several leads in `crm_leads`, and the pseudo ID is linked to
the user. `crm_users` gets a `has_multiple_emails` flag (true or false). It only marks these cases, so Q4 and Q5 can
run with and without them; it does not change any join. The synthetic leads will include shared devices on purpose,
so the flag has cases to catch.

Also changed in the ADR: "household" became "shared device", because a cookie belongs to a browser, not to a house;
the reversal cost went from high to medium, because the rule lives in a single dbt model; and the revisit trigger is
now a threshold on `has_multiple_emails`.

See: [ADR-0003](adr/ADR-0003-identity-rule.md) · [layer-design.md](architecture/layer-design.md#the-hard-part-lead--user-identity)

### 2026-12-11 — Self-referral and `(data deleted)` stay as they are; their effect on purchases is checked later

**Forced by:** the review of F07. `shop.googlemerchandisestore.com / referral` is the store itself as the origin of
its own traffic (self-referral), a classic tracking configuration error, in 5.46% of first channels.

I keep the self-referral as it is, to know later if it is a problem to identify the purchases. I also accept
`(data deleted)` at 1.05% of first channels as it is, and I don't change it either, because the number is not that
relevant. I could pick up the next source and bring it to the first visit, but it is not right. So I use the data
as it is, and later I check how it affected the data.

**Check later:** when purchases are profiled (EXP-004), the buyers whose first channel is the self-referral or
`(data deleted)`.

See: [data-context.md, F07](data-context.md#52-traffic) · [decision log, 2026-12-10](#2026-12-10--each-users-channel-is-the-first-channel-they-arrived-by-keeping-data-deleted)

### 2026-12-22 — `begin_checkout` and `add_shipping_info` count as one step in the funnel

**Forced by:** Finding 5. Both events reach the same number of users on 89 of the 92 days, but `begin_checkout` fires more times per user on some
dates.

I am treating the two events as the same step, because they happen for the same user.

Some configuration is making `begin_checkout` fire more than once, or something in how it fires is different. The proportion
was the same from Nov 1 to 11, went up, was the same again from Nov 21 to 28, and then went up again. I would validate this
with the GTM team, to understand how and why the event started firing more times for the same user.

See: [Finding 5](architecture/dataset-findings.md#finding-5) · [data-context.md, V01d](data-context.md#57-data-quality-checks-raw-ga4-data)

### 2026-12-22 — Funnel conversion rates use only the days from Nov 26 on

**Forced by:** Finding 6. `add_to_cart` has no event on 18 days of November and is incomplete on 7 others.

Whenever I talk about funnel conversion rates, I consider only the period from Nov 26 on, because that is when the
`add_to_cart` event is being fired.

The data itself keeps all 92 days, to make these problems clear. The filter from Nov 26 on is applied only when I get to the
funnel analysis.

See: [Finding 6](architecture/dataset-findings.md#finding-6)

### 2026-12-22 — The funnel starts at the visit, measured in two ways

**Forced by:** Finding 2 left open where the funnel starts, and Finding 1 shows that 1.1% of users never fired `session_start`.

`view_item` is not necessarily the first entry. Someone who enters the home page has not seen any item yet, but has already
started a session and had contact with the site. Any event fired by a pseudo ID already shows that contact, so the funnel does
not necessarily start at `view_item`.

The question is whether the 1.1% changes the conversion rates. The visit is measured by any event and also by
`session_start`, and then I check whether there is a difference.

See: [Finding 1](architecture/dataset-findings.md#finding-1) · [Finding 2](architecture/dataset-findings.md#finding-2)

### 2026-12-28 — Masked values are checked with the accepted values, not with the nulls

**Forced by:** V02 returned zero nulls in source and medium, while `<Other>` is in the first channel of 30.02% of the users (F07).

QLT-002 asked for null and masked values together. They are not the same: `<Other>` and `(data deleted)` are text that Google
put in the place of a value, so they are not empty. They are values outside the list of known channels, which is what QLT-004
checks. QLT-002 now covers nulls only.

See: [data-context.md, V02](data-context.md#57-data-quality-checks-raw-ga4-data) · [REQUIREMENTS.md](../specs/REQUIREMENTS.md)

### 2026-12-29 — One order is one distinct `transaction_id`

**Forced by:** Finding 7. 318 ids appear in more than one purchase event, with 324 records too many.

Each repeated `transaction_id` has only duplicated events: the same user, the same day and the same value. No id is mixed with
another user, so there is no confusion in the data. That is why the `transaction_id` alone can identify an order, and I am
using distinct ids: one row per `transaction_id`.

See: [Finding 7](architecture/dataset-findings.md#finding-7) · [data-context.md, V03](data-context.md#57-data-quality-checks-raw-ga4-data)

### 2026-12-29 — Purchases with no order id stay out of orders and revenue

**Forced by:** Finding 7. 450 of the 5,692 purchases have no `transaction_id` and no value.

I am leaving these 450 purchases out of orders and revenue. I do not know whether they really happened, and counting them
would increase the number of orders without changing the revenue, which would lower the average order value.

I may be leaving out real purchases, mainly from Jan 26 to 31. It is a risk I am taking.

I would already validate this with the GTM team: they are 7.9% of the purchases, and went from 4% to 82% from Jan 26 on. If
the team confirms they are real purchases, I will review the decision.

See: [Finding 7](architecture/dataset-findings.md#finding-7) · [data-context.md, V03](data-context.md#57-data-quality-checks-raw-ga4-data)

### 2026-12-29 — Masked channels stay as they are in silver

**Forced by:** V04b. 31.08% of users have a masked value, `<Other>` or `(data deleted)`, in their first channel.

I am keeping the first source as it is. Even with this problem, it is something we have to deal with. The alternative would be
to take the source of the second contact, and that could falsify the data. So I am going on with the data in the format it has
today.

See: [Finding 8](architecture/dataset-findings.md#finding-8) · [data-context.md, V04](data-context.md#57-data-quality-checks-raw-ga4-data)

<!-- Entries to write (in first person, in English). The title and "Forced by" are drafted; the reasoning is yours.

### 2026-11-22 — The product question (Q6) is core, with a fallback if repeat purchase is too rare
**Forced by:** the brainstorm of business questions; entry products matter for ad offers.

### 2026-11-23 — Total events and calendar months dropped from the dataset profile
**Forced by:** running F01–F03; no business question uses those numbers.

### 2026-11-23 — Sessions are counted by user_pseudo_id + ga_session_id, not by session_start
**Forced by:** Finding 1 — 3,038 users (1.1%) never fired session_start.
See: architecture/dataset-findings.md#finding-1

### 2026-11-23 — The dataset overview is by user; the session funnel waits for Q2
**Forced by:** wanting general numbers first; the funnel unit is still an open decision.

### 2026-11-23 — Channel is the user's first source (first touch), not the session's source
**Forced by:** Q1 needs one channel per buyer; a buyer who arrived by Organic Search and bought from an email visit
counts for a different channel under each rule.

### 2026-11-23 — Business questions aligned with the Onda 0 card; the product question removed
**Forced by:** reviewing the card's five starting questions: two were missing, two of mine overlapped (revenue by channel
and revenue per lead), data trust became an extra question for now, and the product question (old Q6) was dropped,
with its exploration fact F21 (entry products).

-->
