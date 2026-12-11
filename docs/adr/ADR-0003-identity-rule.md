# ADR-0003 — One user = captures matched by pseudo ID, then email, then phone; a shared device becomes one user

**Status:** Accepted · **Date:** 2026-12-06 · **Revised:** 2026-12-11 · **Reversal cost:** Medium

Aligned with the whole team. Revised on 2026-12-11 after review: the matching order, the `has_multiple_emails`
flag, the reversal cost and the revisit trigger ([decision log](../decision-log.md)).

---

## Context

The CRM receives one row per capture: the same person can leave a contact many times (10% off popup, newsletter,
sign-up, abandoned cart, checkout), sometimes with a different email, sometimes from a different device. Silver has
to turn these captures into one row per user (`crm_users`) and link each user to all of their GA4 pseudo IDs
(`identity_map`).

The fields that can identify a person: name, email, phone and the pseudo ID captured by the form.

- **Email and phone** are strong: when they match, it is almost certainly the same person.
- **Pseudo ID** means the same browser on the same device: strong, but a shared computer belongs to more than one
  person.
- **Name** is weak: many people share a name, and the same person writes it in different ways.

Questions Q4 and Q5 measure per lead (never-buy rate, revenue per lead, lead-to-buyer rate). If two people become
one user, those rates count them as one.

## Options considered

### A. Email or phone, in that order; the pseudo ID only links devices

Captures join when the email matches, then when the phone matches. The pseudo ID links a device to a person already
identified, but never joins two people who have different emails. This is the usual pattern in identity resolution:
exact match, identifiers in priority order, the device identifier last (GA4 itself identifies users with User-ID
first and the device ID last). Two people on the same computer stay two users, and `identity_map` works as a bridge
where one pseudo ID can point to more than one user. **Rejected.**

### B. Pseudo ID, then email, then phone; the first key that matches wins

Each new capture is checked against the existing users by pseudo ID. If it matches, the capture joins that user and
the check stops there. If not, it is checked by email, then by phone. If no key matches, it becomes a new user. Two
people on the same computer become one user: a shared device. **Chosen.**

### C. Email and phone

Captures join only when both match. Almost no wrong merges, but many people stay split, because not every form asks
for a phone. **Rejected.**

Name is not used as a key in any option.

## Decision

I chose option B. I check the pseudo ID first. If it matches, the capture joins that user and I stop checking. If
not, I check the email; if the email does not match, I check the phone. If none of them matches, it is a new user.
I considered the market standard (option A) and went back to B.

The user is the core. `crm_leads` keeps every capture, and `crm_users` has one row per user, so one user can have
several leads: João and Maria on the same computer are two rows in `crm_leads` and one row in `crm_users`. The
pseudo ID is linked to the user, not to the contact. A `page_view` belongs to the user: I cannot know whether João
or Maria clicked, and I do not need to. `identity_map` links each user to all of their pseudo IDs; a new pseudo ID
that arrives through an email match becomes one more row in it.

`crm_users` has a column `has_multiple_emails`, true when the user has two or more different emails. It only marks
these cases and does not change any join. It is not called shared device, because two emails can also be the same
person with two emails.

When there are two records, `crm_leads` keeps the information of every capture, and `crm_users` is updated with the
latest information.

I do not use the name. It is a weak key: there can be many João Almeida, so it does not tell me much and can bring
wrong data.

## Consequences

**Positive**

- One more reliable source of matching: I can unify my base and understand the lead's journey.
- Users with two or more emails are marked by `has_multiple_emails`, so Q4 and Q5 can run with and without them.

**Negative** (what I gave up)

- Identifying the person. Two people can use the same computer and become one user. Instead of assuming it is
  rare, I measure it: Q4 and Q5 run with and without the users marked `has_multiple_emails`, and I show the size of
  the effect. The synthetic leads include shared devices on purpose, so the flag has cases to catch.
- Two users that are already separate never join later. João visits from P1 and becomes user X, with one lead.
  Maria visits from P2 and becomes user Y, with one lead. Then Maria visits from P1: the pseudo ID matches X, so her
  new lead joins X and X gets one more email. The result is three leads and two users: Y is only Maria, and X is
  João and Maria. I treat them as two cores, and I see no problem with it.

## Reversal cost

Medium. The rule lives in a single dbt model that builds `crm_users` and `identity_map`, and every other model reads
only its output. `crm_leads` stays untouched, so undoing the rule means redoing that one model.

## Revisit trigger

I revisit this rule if more than X% of users have `has_multiple_emails = true`. X is set when the synthetic leads
are generated, looking at the numbers.
