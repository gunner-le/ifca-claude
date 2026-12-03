# SWZECON-105 — Creditor Ledger Detail By Trx Date: creditor có số dư 0 bị ẩn

- Client: SWZECON — Company 230 (Zecon Kimlun Consortium Sdn Bhd)
- Màn hình: AP > Report > Creditor Ledger Detail By Trx Date — `Sys_Report` 270 / **EN270** (ReportDefineID 80161), RDL `AP_CreditorLedgerDetailByTrxDate`, ReadTable `VIEW_AP_CreditorLedgerDetailByTrxDate`, SP chuẩn `pro_AP_CreditorLedgerDetail_ByTrxDate` (@CompanyID, @QueryCriteria) — không có bản `_SWZECON`.
- Yêu cầu consultant: lọc K0925(SC) 01/01/1990–02/12/2026 ra "No. of Record Selected: 0" (report `AP_CreditorControlDetail` ra 11 giao dịch, số dư 0) → "Should show all", kể cả khi outstanding = 0.

## Root cause (đã xác nhận bằng data)
- Câu SELECT cuối SP: `) AA WHERE OwingAmount <> 0` → ẩn cả creditor khi số dư cuối = 0.
- EXEC SP trên SWZECON_Live (clone = Live: modify_date 2025-12-21 19:33:14, Len 81905, giống Live server): đến 02/12/2026 → 0 dòng; đến 30/10/2026 → 2 dòng, owing -5,687.70.
- TFS Live (`Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\pro_AP_CreditorLedgerDetail_ByTrxDate.sql`) đã có fix **ASPENPG-504**: `WHERE EXISTS(#MasterTable UNION #CarryForward)` → client chưa được deploy.
- File TFS khác client nhiều chỗ (TFS có JESSELTON-211, OSK-873/904, JBAMED-68/173, BDBPG-218, JBBCB-413, `@EndDateRange`, SupplierType `LIKE '%..%'`; client có 21 chỗ `--SWSRIDATAI-39` tính BaseAmt = DocumentAmt*ExchangeRate khi BaseAmt=0, TFS KHÔNG có) → **không copy cả file TFS**, chỉ port đúng dòng WHERE. Nghi `SWSRIDATAI-39` = SWSRIDATAI-390 (Cheng Jee Fatt "update latest SP" Live 08/2025) — giả thuyết, chưa xác nhận.

## Fix (SP `pro_AP_CreditorLedgerDetail_ByTrxDate`, cuối SP, sau `) AA`)
```sql
--WHERE OwingAmount <> 0 -- SWZECON-105
WHERE (EXISTS(SELECT TOP 1 1 FROM #MasterTable WHERE #MasterTable.CreditorID = AA.CreditorID UNION SELECT TOP 1 1 FROM #CarryForward WHERE #CarryForward.CreditorID = AA.CreditorID)) -- SWZECON-105: port ASPENPG-504 from TFS Rel, show creditor with transactions even if balance is zero
```
- Train trước sửa: modify_date 2025-11-08, Len 81905, cùng vị trí dòng (81738).
- Backup bản gốc Live: `work\SWZECON-105\pro_AP_CreditorLedgerDetail_ByTrxDate_ORIG_SWZECON_Live.sql`. Revert = trả lại `WHERE OwingAmount <> 0`.

## Test
- 2026-12-03 Gunner áp thẳng **Live**: đến 02/12/2026 → 11 dòng K0925(SC), owing 0 (khớp `AP_CreditorControlDetail`); đến 30/10/2026 → 2 dòng, owing -5,687.70 (không đổi so với trước).
- Train: chưa xác nhận đã áp.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | 2026-12-03 | `pro_AP_CreditorLedgerDetail_ByTrxDate` | Fix đã có trên TFS Rel (ASPENPG-504); chỉ port 1 dòng WHERE lên DB SWZECON Live |

## Note Jira
**Tech:** Root Cause: SP `pro_AP_CreditorLedgerDetail_ByTrxDate` on SWZECON Live ended with `WHERE OwingAmount <> 0`, so a creditor whose closing balance is zero (e.g. K0925(SC) up to 02/12/2026) was removed together with all its transactions. Fix: no new TFS commit — the fix already exists in TFS `$/Property/Rel/IFCA.NET 4.0/Source/Database Definition/Stored Procedures/pro_AP_CreditorLedgerDetail_ByTrxDate.sql` (ASPENPG-504). I ported only that last WHERE line to the SWZECON Live database (old line kept as comment, tagged SWZECON-105): the creditor is shown when it has transactions in the period or an opening balance. The full TFS file was not copied because it differs from the SWZECON version in other places (SWZECON has the SWSRIDATAI-39 base amount logic that TFS does not have). Status: applied on Live 03/12/2026, K0925(SC) now shows 11 transactions with balance 0; pending consultant test.

**Non-tech:** Root Cause: the Creditor Ledger Detail By Trx Date report hid a creditor when the outstanding balance was zero, so K0925(SC) showed no records. Fix: the report now shows all transactions of a creditor in the selected period, even when the balance is zero (standard fix ASPENPG-504, applied to the SWZECON Live database only, no new TFS commit). Status: done on Live 03/12/2026, please check the report.
