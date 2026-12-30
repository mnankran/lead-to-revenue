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
| QLT-001 | `sql/validations/volume.sql::V01, V01b, V01c, V01d, V01e, V01f` | validation | PASSING |
| QLT-002 | `sql/validations/nulls.sql::V02` | validation | PASSING |
| QLT-003 | `sql/validations/uniqueness.sql::V03, V03b, V03c, V03d` | validation | PASSING |
| QLT-004 | `sql/validations/accepted_values.sql::V04, V04b` | validation | PASSING |
| QLT-005 | `sql/validations/consistency.sql::V05, V05b` | validation | PASSING |

## Notes

- **EXP-003 is partly done:** F22 (users per funnel step) is measured and F12 is answered by V02 (0%); F11 is not. It stays `PLANNED` until all three are.
- **QLT-001:** no day is missing (V01, V01b). Two rules added on 2026-12-28 return no rows: no day below 15,000 events (V01e) and no day without events (V01f). The peaks of Dec 8 and Jan 20, the days with no `add_to_cart` and the high purchases of Nov 19–24 are listed in [data-context.md §5.7](../docs/data-context.md#57-data-quality-checks-raw-ga4-data). `PASSING` means the check was made and its results listed, not that the data has no problem: the high purchases are copies of the same orders (V03); the cause of the other changes is not known. They led to Findings 5 and 6.
- **QLT-002:** zero nulls in the four fields (V02). The masked values moved to QLT-004 on 2026-12-28 ([decision log](../docs/decision-log.md)).
- **EXP-004 is partly done:** F13, F14 and F15 are answered by V03 to V03c; F16 to F18 are not. It stays `PLANNED` until all six are.
- **QLT-003:** 318 repeated ids, 324 records too many, and 450 purchases with no id (V03 to V03d). `PASSING` means the check was made and its result recorded, not that the raw data has no duplicates: the cleaning rules are in [Finding 7](../docs/architecture/dataset-findings.md#finding-7).
- **QLT-004:** no event name outside the 17 (V04) and no channel outside the 12 (V04b). The masked channels are in the list, and their share is recorded: 31.08% of users in the first channel ([Finding 8](../docs/architecture/dataset-findings.md#finding-8)).
- **QLT-005:** no purchase on a day before the user's first other event (V05) and no event outside the period (V05b). The comparison is by day, not by time.
- **Rows for later phases** are added when their requirements are written (see "Domains still to be written" in REQUIREMENTS.md).
