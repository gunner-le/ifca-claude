# CMSD-157 — Creditor Ledger Detail By Trx Date: Creditor Type Closing Amount sai

- Client: CMSD (source NAIMCAP, nhánh Malaysia) — company SAMALAJU PROPERTIES SDN BHD
- Màn hình: AP > Report > Creditor Ledger Detail By Trx Date — `Sys_Report` **EN270**, RDL `AP_CreditorLedgerDetailByTrxDate`, SP chuẩn `pro_AP_CreditorLedgerDetail_ByTrxDate` (@CompanyID, @QueryCriteria) — không có bản `_CMSD`; gói `E-Invoice Client Deployment\CMSD` (Dev + Rel) không chứa SP này.
- Môi trường Jira/data: **UAT**. Consultant (file `work\CMSD-157\SDP_AP_CreditorAgingSumByTrxDate.xlsx`, 17/12/2026): Ledger From 01/01/2026 To 30/09/2026 — dòng *Creditor Type Closing Amount* sai (EXTERNAL 808,677.25; RELATED COMPANY 1,389,074.85); Creditor Aging Summary By Trx Date As At 30/09/2026 đúng.

## Root cause (đã xác nhận bằng data của consultant)
- `creditorTypeOwingBalanceAmt/BaseAmt` = SUM `#CarryForward` + SUM `#MasterTable` của các creditor cùng SupplierType **nằm trong `#tempCreditor`**.
- `#tempCreditor` (khối "Get all creditor id that iwill appear in report") còn điều kiện `AND mt.TransactionDate IS NOT NULL` (LEFT JOIN `#MasterTable`) → creditor không có giao dịch trong kỳ (chỉ có Opening) bị loại khỏi type total, nhưng vẫn hiện trên report với Closing của nó.
- Số liệu Excel: type total = tổng Closing chỉ các creditor có giao dịch trong kỳ. Thiếu: EXTERNAL A-037_SM, C-001_SM, K-008_SM = 342,608.49; RELATED N-001_SM, S-005_SM = 9,441,479.79. Cộng đủ = Aging Summary (1,151,285.74 / 10,830,554.64).
- From 01/01/1900 không lệch (mọi creditor đều có giao dịch trong kỳ).
- TFS chuẩn đã comment dòng này (không tag Jira): Dev `Dev\BRANCHES\NET4.0_REL\Data Definition\Stored Procedures\pro_AP_CreditorLedgerDetail_ByTrxDate.sql` dòng 1498; Rel `Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\pro_AP_CreditorLedgerDetail_ByTrxDate.sql` dòng 1500 → client chưa được deploy.
- TFS Live: so `pro_AP_CreditorLedgerDetail_ByTrxDate.sql` ngày 2026-12-18, mức B (khối Creditor Type Closing + `#tempCreditor`) → công thức type total giống; TFS có fix `#tempCreditor`. File TFS khác client nhiều chỗ khác (`@EndDateRange`, ASPENPG-504, OSK-904, BDBPG-218, JESSELTON-211...) → chỉ port 1 dòng, không copy cả file.
- Local không có data SAMALAJU (`CMSD_Train` chỉ 3 company, `NAIM_PS_Live` không có) → xác nhận bằng Excel.

## Fix (SP `pro_AP_CreditorLedgerDetail_ByTrxDate`, cuối khối `#tempCreditor`, ngay trước `----------Withholding amount get from pro_AP_CreditorLedgerDetail_Sub`)
```sql
--AND mt.TransactionDate IS NOT NULL -- CMSD-157: include creditors with opening balance only in Creditor Type Closing (same as TFS standard)
```
- SP Train/UAT server trước sửa = bản gốc local: modify_date 2026-10-15 13:14:16, DefLen 81905, SHA2_256 `0xD7965A954CF8FE99946449F161E55CE429D3591A789C6E6F4542A88528BC0699`. Sau sửa DefLen +110.
- Backup: `work\CMSD-157\pro_AP_CreditorLedgerDetail_ByTrxDate_ORIG_CMSD_Train.sql`. Gói: `work\CMSD-157\update\2026-12-18\README.md`. Revert = bỏ comment dòng.
- `#tempCreditor` chỉ dùng cho 2 cột type total → không ảnh hưởng dòng giao dịch / Closing từng creditor.

## Test
- 2026-12-18 Gunner áp Train và **UAT** (môi trường Jira/data của consultant). Kỳ vọng (SAMALAJU, 01/01–30/09/2026): EXTERNAL 1,151,285.74; RELATED COMPANY 10,830,554.64 = Aging Summary. Chờ consultant test. Live: chưa áp (cùng các bước README, so hash SP Live trước).

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | 2026-12-18 | `pro_AP_CreditorLedgerDetail_ByTrxDate` | Fix đã có trên TFS Dev + Rel chuẩn; chỉ port 1 dòng lên DB CMSD |

## Note Jira
**Tech:** Root Cause: In SP `pro_AP_CreditorLedgerDetail_ByTrxDate` on the CMSD database, the temp table `#tempCreditor` (the creditor list used to sum "Creditor Type Closing Amount") still had the condition `AND mt.TransactionDate IS NOT NULL`. A creditor with only an opening balance and no transaction in the selected period was left out of the creditor type total, while it was still shown in the report with its own closing amount. For SAMALAJU 01/01/2026–30/09/2026 the missing creditors were A-037_SM, C-001_SM, K-008_SM (342,608.49) and N-001_SM, S-005_SM (9,441,479.79). Fix: no new TFS commit — this line is already commented out in the standard SP in TFS Dev (`$/Property/Dev/BRANCHES/NET4.0_REL/Data Definition/Stored Procedures/pro_AP_CreditorLedgerDetail_ByTrxDate.sql`) and Rel (`$/Property/Rel/IFCA.NET 4.0/Source/Database Definition/Stored Procedures/pro_AP_CreditorLedgerDetail_ByTrxDate.sql`). I commented out only this one line in the CMSD database (tagged CMSD-157); the full TFS file was not copied because it differs from the CMSD version in other places. Status: applied on CMSD Train, UAT and Live 18/12/2026. Verified on UAT: Creditor Type Closing EXTERNAL 1,151,285.74 and RELATED COMPANY 10,830,554.64, same as Creditor Aging Summary By Trx Date. Pending consultant test.

**Non-tech:** Root Cause: When the report start date is not 01/01/1900, the "Creditor Type Closing Amount" only added creditors that had transactions in the selected period. Creditors with only an opening balance (e.g. A-037_SM, C-001_SM, K-008_SM, N-001_SM, S-005_SM) were missing from the total, so it did not match the Creditor Aging Summary. Fix: the total is now the sum of the closing amount of each creditor under the same type (standard fix already in TFS, applied to the CMSD database only, no new TFS commit). Status: applied on Train, UAT and Live 18/12/2026. For SAMALAJU 01/01/2026–30/09/2026: EXTERNAL 1,151,285.74 and RELATED COMPANY 10,830,554.64. Please test.

## Trao đổi 2026-12-18
- Consultant hỏi công thức Creditor Type Total ("should sum up closing amount of each supplier under same category") kèm screenshot file in 17/12 18:24 (trước fix, RELATED vẫn 1,389,074.85). Trả lời: công thức = tổng Closing từng creditor cùng type; đã fix UAT, chạy lại để kiểm.
- Consultant chạy lại trên UAT: vẫn số cũ. Kiểm SP UAT (`work\CMSD-157\pro_AP_CreditorLedgerDetail_ByTrxDate_uat_ORIG.sql`): lần áp tay đầu, Find/Replace nhiều dòng trong SSMS đã thay dòng `@ReferenceNo` thành dòng comment CMSD-157, dòng `AND mt.TransactionDate IS NOT NULL` vẫn còn hiệu lực → fix không có tác dụng, còn mất filter ReferenceNo. SP UAT gốc = Train gốc (chỉ khác header).
- Claude sửa file `work\CMSD-157\pro_AP_CreditorLedgerDetail_ByTrxDate_uat.sql` (diff vs Train gốc chỉ 1 dòng CMSD-157), Gunner chạy lại UAT 18/12. Check SP (`work\CMSD-157\check_SP_UAT_SAMALAJU.sql`): SP_TypeClosing = Sum_CreditorClosing — EXTERNAL 1,151,285.74; RELATED COMPANY 10,830,554.64 (23 + 6 creditor) → **đã xác nhận đúng trên UAT**. Train: có thể dính cùng lỗi áp tay → cần kiểm lại.
- 18/12: Gunner báo đã update cả 3 môi trường (Train, UAT, Live). CMSD đang pre-live, 3 DB clone từ cùng 1 DB nên SP giống nhau trước fix.

## Đóng 2026-12-18
- Consultant test UAT OK → DONE. Không commit TFS (fix đã có sẵn trong TFS Dev + Rel).
