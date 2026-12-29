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
| QLT-003 | `sql/validations/uniqueness.sql::V03` | validation | PLANNED |
| QLT-004 | `sql/validations/accepted_values.sql::V04` | validation | PLANNED |
| QLT-005 | `sql/validations/consistency.sql::V05` | validation | PLANNED |

## Notes

- **EXP-003 is partly done:** F22 (users per funnel step) is measured and F12 is answered by V02 (0%); F11 is not. It stays `PLANNED` until all three are.
- **QLT-001:** no day is missing (V01, V01b). Two rules added on 2026-12-28 return no rows: no day below 15,000 events (V01e) and no day without events (V01f). The peaks of Dec 8 and Jan 20, the days with no `add_to_cart` and the high purchases of Nov 19–24 are listed in [data-context.md §5.7](../docs/data-context.md#57-data-quality-checks-raw-ga4-data). `PASSING` means the check was made and its results listed, not that the data has no problem: the cause of these changes is not known. They led to Findings 5 and 6.
- **QLT-002:** zero nulls in the four fields (V02). The masked values moved to QLT-004 on 2026-12-28 ([decision log](../docs/decision-log.md)).
- **QLT-003 to QLT-005:** their files in `sql/validations/` do not exist yet; each one is created when its check is written. QLT-003 also checks the purchases of Nov 19–24, which are high compared with `add_payment_info` (V01c).
- **Rows for later phases** are added when their requirements are written (see "Domains still to be written" in REQUIREMENTS.md).
