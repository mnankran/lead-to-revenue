# ADR-0002 — BigQuery, not Databricks, for Project 1

**Status:** Accepted · **Date:** 2026-10-14 · **Reversal cost:** Pending

Decided with my mentor when the study plan was set.

---

## Context

Project 1 needs a warehouse: the place where the data lives and where the SQL runs. What matters:

1. **Where the GA4 data is.** GA4 exports natively to BigQuery, and the public sample already lives there.
2. **What the jobs I am aiming for ask for.** Brazilian marketing data jobs ask for BigQuery.
3. **What I already use.** My server-side GTM already sends data to BigQuery.

## Options considered

### A. BigQuery

Native home of GA4 data, asked for by Brazilian marketing jobs, and already part of my server-side GTM setup.
**Chosen.**

### B. Databricks Free Edition

The platform my study map points to. It does not hold the GA4 data natively, and it fits better later, once I have
SQL and Python. **Rejected for Project 1.** It comes in Project 2, on the same gold layer.

### C. Supabase (Postgres)

A database I already use, but not where GA4 exports and not what marketing data jobs ask for. **Rejected.**

## Decision

I chose BigQuery for Project 1: GA4 exports natively to it, Brazilian marketing jobs ask for it, and my GTM already
sends data there. Databricks comes in Project 2, which takes the same gold layer to Databricks.

## Consequences

**Positive**

- The GA4 sample is queried where it already lives, with no data movement.
- The stack matches the jobs of Track A (marketing data analyst in Brazil).

**Negative** (what I gave up)

- Using Databricks from the start, as my study map suggests.

## Reversal cost

Pending. Not assessed yet.

## Revisit trigger

If the jobs I read in my job radar until January ask for Databricks more than for BigQuery.
