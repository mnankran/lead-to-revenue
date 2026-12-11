# ADR-0001 — Public GA4 sample plus a synthetic CRM leads table

**Status:** Accepted · **Date:** 2026-12-06 · **Reversal cost:** Low

---

## Context

The project asks which channels and campaigns bring buyers, not just leads. To answer it I need leads: without
them I cannot measure lead-to-revenue at all.

The public GA4 sample has no lead event. None of its 17 event names is `generate_lead`, `sign_up` or `login`
([Finding 3](../architecture/dataset-findings.md#finding-3)). A visitor goes straight from browsing to buying.

GA4 also knows a user only by a pseudo ID and a session ID. It tells me that "someone" did something, never who
that person is: there is no email. If the same person shows up under two different pseudo IDs, GA4 sees two people.

What the data has to give me:

1. **Leads.** Without them there is no lead-to-revenue metric.
2. **A link from a lead to a purchase.** A lead I captured, with its email and phone, has to connect to what that
   person bought.
3. **The lead's source.** So I can see where each lead came from, and where to invest more or work better.
4. **One person across pseudo IDs.** Different pseudo IDs with the same email or phone have to come together under
   one CRM ID, so a visit and a purchase made on different devices still belong to the same person.

## Options considered

### A. GA4 public sample alone

It holds traffic data from inside the platform only. I can follow a pseudo ID and a session, but not a person: no
email, no way to know that this person did that, and no way to unify two pseudo IDs that belong to the same
person. Questions Q4 and Q5 (leads that never buy, revenue per lead) would have no answer. **Rejected.** The
information is incomplete for lead-to-revenue.

### B. GA4 public sample plus a synthetic CRM leads table

GA4 gives the visits, the funnel and the purchases. A leads table generated in Python, dirty on purpose like an
ActiveCampaign export (wrong emails, phones with and without a mask, duplicates), gives the leads, their source and
the contact data. Through the email or the phone, the pseudo IDs of one person link to a single ID in the CRM:
if João visited from his computer and from his iPhone, he has two pseudo IDs and one CRM ID. **Chosen.**

### C. A real export from a former client, anonymised

My former clients sell infoproducts: a different operation from an ecommerce store. And because of LGPD I cannot
use or publish their data. **Rejected.** Not viable.

### D. Another public dataset that already has leads (Kaggle, Base dos Dados)

It is very hard to find a dataset that matches the GA4 sample and still makes a minimally real case.
**Rejected.** Generating the leads is easier.

## Decision

I chose option B: the public GA4 sample plus a synthetic CRM leads table. With lead data I can look for exactly
what this project is about, lead to revenue. I can link the source of a lead I captured, with its email and phone,
to what that person bought, and see where the lead came from and where I could invest more or work better.

Linking pseudo IDs to an email or a phone also lets me unify one person across devices. A person may first visit
the store from a computer and get one pseudo ID, then come back from a phone, get another pseudo ID, and buy there.
The purchase is in GA4, but under the second pseudo ID. Through the CRM I can still attribute that sale to the same
person. GA4 alone could not do this.

## Consequences

**Positive**

- I can unify one person and get a more complete journey: a timeline of each lead across platforms.
- From that timeline I can see platform usage patterns, time to purchase, the touchpoints before the purchase and
  LTV: how many products the person bought, even when they come back much later, as long as they use the same email
  or phone.
- Email and phone give me a double check: either one can confirm that two visits belong to the same person.

**Negative** (what I gave up)

- Realistic metrics. The leads are invented, so they will not be right, and that is expected. What I cannot be
  sure of is whether the metrics will be realistic. I choose the inputs myself: a conversion rate, how many leads
  that rate requires, and how many pseudo IDs belong to each contact. The conversion rate and the other metrics
  come out of those choices, so I cannot claim they match a real conversion rate.
- I cannot prove whether this is a realistic simulation or something I invented that has nothing to do with
  reality.

## Reversal cost

If I switched to real lead data later, the structure would already be validated. Bronze only receives the data,
so I would adapt it to bring in everything I need: where the real data comes from and in what format. The biggest
cost would be in silver, where the cleaning happens. If the formats differ (a date that arrives as a timestamp, or
in another format), the cleaning would need more work. The logic would already be built, and gold would already be
shaped to give the information I want.

That is why the cost is low. It is not a money cost: it is the work of one person adapting the silver cleaning so
that gold receives what it needs.

At the same time, the switch would be valuable: real leads arriving with real website traffic would validate
whether the data I generated matches reality.

## Revisit trigger

Unrealistic metrics, above all an unrealistic conversion rate. For example: I assumed that many pseudo IDs belonged
to the same lead, but that is not realistic, and it gave me a conversion rate much higher, or much lower, than it
should be.

To build the leads table I have to reverse-engineer it from the purchases: start from conversion and work back to
leads. That means choosing the conversion rate I adopt, to know how many leads would have to exist for the
purchases to make sense. If that rate turns out to be far from reality, this decision needs to be revisited.
