# PALMINGTONPG-13 — Rental Debtor Aging By Due Date: billing hiện "Adjustment", số dư sai

- Client: PALMINGTONPG, DB `PMT_LIVE`, company TNC CAPITAL SDN BHD (CompanyID 26), project TNC-GENERAL (PropertyID 9). Data migrate từ PPLUS. Consultant: Heah Pei Juin (PJ).
- Màn hình: Rental Management > Report > Debtor Aging Report By Due Date. SP `RR_DebtorAgingDetailDueDate` (Detail), `RR_DebtorAgingSumDueDate` (Summary). ReportNo / RDL chưa kiểm.
- Triệu chứng: đúng phải là 125,400.00 (PPLUS, 3 bill). Detail ra -17,300,137.80 (301 dòng "Adjustment", Due Date trống, Outstanding 0), Summary ra -17,299,987.80.

## Root cause (đã xác nhận bằng code SP + data)
1. **SP lấy mọi billing làm credit note.** Khối `UNION ALL` cuối của `#RECEIPTTABLE` có `ISNULL(IsRebate,'N')='N'`; bill migrate có `AR_Trx.IsRebate` NULL nên đều lọt vào. Nhánh này ghi cứng `'Adjustment'`, không lấy DueDate, chỉ trừ allocation theo `AdjustmentID` (không trừ receipt) → bill đã trả hết vẫn âm đủ tiền.
   - Detail còn kiểm nhầm `ISNULL(IsRebate,'N')<>'Y'` thay vì `IsDebit<>'Y'` (MRCB-265) → lấy cả debit note `RN10000001` (IsDebit = Y) → lệch Summary 150.00.
2. **Thiếu Aging Bucket module MCorp.** `View_MC_AgingBucketByProperty` đọc `AR_Spec` (ApplicationCode `MCorp`), tìm theo project → company → company cha. DB chỉ có setup của `Sale` cho company 18 → Age1..6 NULL → bill quá hạn không vào cột nào, SP bỏ dòng tổng = 0 mà không báo lỗi. Cả 10 project rental đều bị.
- Lỗi phụ: filter deposit ghi `T.Deposit` thay vì `RT.Deposit` (cả 2 SP).
- 2 SP trên Live có modify_date 23/12/2026 15:10 / 15:15; chưa xác định ai sửa (Gunner quyết định bỏ qua).

## Fix (Live 2026-12-24)
- `RR_DebtorAgingDetailDueDate`, thay 2 dòng điều kiện credit note:
```sql
  --AND ISNULL(IsRebate,'N')='N' --PALMINGTONPG-13
  --AND (ISNULL(IsRebate,'N')<>'Y' OR IsDebit IS NULL) --MRCB-265 remove debit adjustment
  AND (IsRebate='N' OR (IsRebate IS NULL AND RefTable='AR_Trx')) --PALMINGTONPG-13 bills with IsRebate NULL are not credit notes
  AND (IsDebit<>'Y' OR IsDebit IS NULL) --MRCB-265 remove debit adjustment --PALMINGTONPG-13 was checking IsRebate
```
- `RR_DebtorAgingSumDueDate`: chỉ thay dòng `ISNULL(IsRebate,'N')='N'` như trên (dòng `IsDebit` vốn đúng).
- Cả 2 SP: `''T.Deposit''` → `''RT.Deposit''`.
- Setup: PJ set aging 30/60/90/120/150/180 cho company 1 (PMT LIVE), module Residential (MCorp) → 10/10 project nhận.
- File: `work\PALMINGTONPG-13\*.sql`, bản gốc `*_ORIG.sql` (có sẵn `USE [PMT_LIVE]`). Revert = chạy `_ORIG`.

## Test
- 2026-12-24 `PMT_LIVE`, As At 23/12/2026, company 26, chạy thẳng 2 SP: Detail 3 dòng CB10000265 61,600.00 / CB10000266 60,500.00 / CB10000267 3,300.00, đều ở AGE3, có DueDate, ItemType "Rental Charges"; Summary cùng số, tổng **125,400.00** = PPLUS.
- Chưa làm: kiểm trên web, project khác, Train (SP Train chưa so với Live, lưu bản cũ trước khi chạy đè).
- Report chia cột theo Due Date, PPLUS theo Document Date → tổng khớp nhưng cột có thể khác ở As At khác.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | 2026-12-24 | `RR_DebtorAgingDetailDueDate`, `RR_DebtorAgingSumDueDate` | TFS Dev = Rel, đã dùng `IsRebate='N'`, `IsDebit` đúng, `RT.Deposit` |

- TFS Live: so 2 SP ngày 2026-12-24, mức B (đoạn credit note) → TFS đúng, client khác. Không đè cả file: TFS mới hơn, dùng `@SDate`/`@EDate` thay `@AsAtDate`. TFS bỏ sót CN migrate có `IsRebate` NULL (DB này 172 CN) → có thể hỏi Stanley đưa vào standard.

## Note Jira
**Tech:** Root Cause: In `RR_DebtorAgingDetailDueDate` and `RR_DebtorAgingSumDueDate` on PMT_LIVE, the credit note block used `ISNULL(IsRebate,'N')='N'`. The migrated billings have `AR_Trx.IsRebate` = NULL, so all billings were picked up as credit notes and shown as "Adjustment". The Detail procedure also checked `IsRebate` instead of `IsDebit`, so debit note RN10000001 (150.00) was included in the Detail only. In addition, there was no aging period setup (`AR_Spec`) for the MCorp module, so overdue billings did not fall into any aging column and were dropped. Fix: I changed the condition in both procedures to take only real credit notes (`IsRebate='N'`, or `IsRebate` NULL with `RefTable='AR_Trx'`), corrected the `IsDebit` check in the Detail, and corrected the deposit filter from `T.Deposit` to `RT.Deposit`. The aging periods 30/60/90/120/150/180 were set up for company PMT LIVE in the MCorp module. No new TFS commit: the standard version in TFS (`Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures`) does not have this issue. Only these 2 procedures were changed on PMT_LIVE, marked PALMINGTONPG-13. Status: Applied on Live on 24/12/2026. For TNC as at 23/12/2026, both procedures return 125,400.00 (3 billings), same as PPLUS. Pending consultant confirmation.

**Non-tech:** Root Cause: The report program read normal billings as credit notes, so they were shown as Adjustment with a negative balance. The aging periods were also not set up in the Residential (MCorp) module, so overdue billings did not show. The billing data was correct. Fix: I corrected the Detail and Summary report programs on Live (procedures RR_DebtorAgingDetailDueDate and RR_DebtorAgingSumDueDate, no new TFS commit), and the aging periods 30/60/90/120/150/180 days were set up for PMT LIVE, which covers all 10 rental projects. Status: Updated on Live on 24/12/2026. The TNC balance as at 23/12/2026 is now 125,400.00 in both Detail and Summary, same as PPLUS. Please check the report and confirm. Note: this report counts the days from Due Date, while the PPLUS report uses Document Date, so the aging column may differ for some billings.
