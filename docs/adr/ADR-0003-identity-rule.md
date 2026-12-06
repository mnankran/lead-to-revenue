# ADR-0003 — One user = captures that share a pseudo ID, an email or a phone; a household becomes one user

**Status:** Accepted · **Date:** 2026-12-06 · **Reversal cost:** High

Aligned with the whole team.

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
first and the device ID last). Two people on the same computer stay two users, and the household is not visible.
**Rejected.**

### B. Pseudo ID, then email, then phone; any of them joins

Captures join when the pseudo ID matches, then the email, then the phone. If any key matches, the captures belong to
the same user, in a chain. A shared computer turns two people into one user: a household. **Chosen.**

### C. Email and phone

Captures join only when both match. Almost no wrong merges, but many people stay split, because not every form asks
for a phone. **Rejected.**

Name is not used as a key in any option.

## Decision

I chose option B. I check the pseudo ID first, then the email, then the phone. If the pseudo ID matches, everything
is unified under the same user. I considered the market standard (option A) and went back to B, because this format
makes it easier to identify a household and to unify the actions of one user.

When there are two records, `crm_leads` keeps the information of every capture, and `crm_users` is updated with the
latest information.

I do not use the name. It is a weak key: there can be many João Almeida, so it does not tell me much and can bring
wrong data.

## Consequences

**Positive**

- One more reliable source of matching: I can unify my base and understand the lead's journey.
- It is easier to identify a household.

**Negative** (what I gave up)

- Identifying the person. Two people can use the same computer and become one user. It is not that common: today
  each person logs in on their own computer or phone. I work with this situation knowing it can happen.

## Reversal cost

High. `crm_leads` stays untouched, so I could go back and redo the identification by email only. But it would change
the whole silver structure, including how `identity_map` identifies users. I would have to rebuild all of it, and it
would be a lot of work.

## Revisit trigger

This is not a rule that can be wrong: it is a foundational definition, made knowing its effect. For example, if I
filter one user in `crm_leads`, I can find João and Maria in two lead rows under the same user. Knowing they were
joined by pseudo ID, the case is identified, and it is not a problem.
