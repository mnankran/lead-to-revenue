# Traceability matrix

> Every requirement in [REQUIREMENTS.md](REQUIREMENTS.md) has exactly one row here.
> "I ran some queries" and "each requirement has evidence" are different claims. Only the second one is worth anything.

**Status legend:** `PASSING` (evidence exists and meets the acceptance criterion) · `PLANNED` (row registered,
evidence not yet produced) · `WAIVED` (not possible with this data; the reason is written down).

**Evidence** points to a query block (`file::fact`) or a document section.

| Requirement | Evidence | Kind | Status |
|---|---|---|---|
| EXP-001 | `sql/exploration/facts_01_scope.sql::F01,F02,F04,F05,F06` | exploration | PASSING |
| EXP-002 | `sql/exploration/facts_02_traffic.sql::F07-F10` | exploration | PLANNED |
| EXP-003 | `sql/exploration/facts_03_funnel.sql::F11,F12,F22` | exploration | PLANNED |
| EXP-004 | `sql/exploration/facts_04_purchases.sql::F13-F18` | exploration | PLANNED |
| EXP-005 | `sql/exploration/facts_05_products.sql::F19-F20` | exploration | PLANNED |
| QLT-001 | `sql/validations/volume.sql::V01, V01b, V01c, V01d` | validation | PLANNED |
| QLT-002 | `sql/validations/nulls.sql::V02` | validation | PLANNED |
| QLT-003 | `sql/validations/uniqueness.sql::V03` | validation | PLANNED |
| QLT-004 | `sql/validations/accepted_values.sql::V04` | validation | PLANNED |
| QLT-005 | `sql/validations/consistency.sql::V05` | validation | PLANNED |

## Notes

- **EXP-003 is partly done:** F22 (users per funnel step) is measured; F11 and F12 are not. It stays `PLANNED` until all three are.
- **QLT-001 is partly done:** events per day (V01), per month (V01b) and per day and event name (V01c) are measured. V01c found gaps in `add_to_cart` and a change in how `begin_checkout` counts; the second was checked per user (V01d, Finding 5). The gaps set the funnel period (Finding 6). It stays `PLANNED` until the remaining changes in event volume are reviewed.
- **QLT-002 to QLT-005:** their files in `sql/validations/` do not exist yet; each one is created when its check is written.
- **Rows for later phases** are added when their requirements are written (see "Domains still to be written" in REQUIREMENTS.md).
