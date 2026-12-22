# LKHS-240 — Rental SOA (Opening Balance): Closing khác nhau khi đổi Start Date

- **Client:** LKHS, CompanyID 195 (Paya Lebar Square)
- **Màn hình:** Rental Mgt > Reporting > Statement Of Account (Opening Balance) — `Sys_Report` 543 / 559, RDL SSRS `TA_StatementOfAccountOpeningBalance` (+ `...SubAge` cho khung aging), SP `SP_RPT_MC_SOAOpeningBalance @StartDate, @EndDate, @CompanyID, @QueryCriteria`
- **Trạng thái:** FIXED Live 2026-12-22 (Train 2026-12-18, test OK) — chờ consultant verify Live. CS Dev SG: 100295 · Rel SG: 100340.

## Triệu chứng
- Kopitiam Investment (DebtorID 1837): cùng End Date 04/06/2026, Start 01/03/1970 và 01/01/2026 ra Closing khác nhau; số đúng 172,546.03 (Valerie).
- Reopen: Spore Donut (DebtorID 1992): Closing tháng 7 = 9.86 nhưng Opening tháng 8 = 0.33.

## Diễn biến
- 2026-06-11: fix lần 1 (CS Dev 95824) thêm `AND ISNULL(a.AllocBalance, 0) > 0` vào nhánh receipt của Opening. Valerie test Train vẫn lệch. **Fix này sai**: bỏ receipt đã allocate hết nhưng vẫn cộng đủ bill của chúng → Opening phình to (Kopitiam 9,847,771.65). Chưa lên Live (bản clone Live 15/12 không có).
- 2026-10-08 (Valerie), 2026-12-17 (LKHS): thêm case Spore Donut → làm lại.

## Root cause (xác nhận bằng code + data `LKHS_Live` restore 2026-12-15)
1. **Opening bỏ sót debit note đã trả hết:** nhánh `'0'` của bill, điều kiện cho adjustment (`RefTable='AR_Trx'`) có `a.BalanceAmt>0` = số dư HIỆN TẠI, không phải tại Start Date. `S36/CT/GSTD/26-0018` (9.53, 01/07/2026) trả ngày 07/08 (OR/26-1081) → mất khỏi Opening tháng 8 trong khi receipt vẫn bị trừ.
2. **Credit note trong kỳ luôn vào `3_Unpaid`** (RDL: "Deposit Billing", không cộng vào Closing) dù không phải deposit; cùng credit note nếu trước Start Date lại được trừ ở Opening → Closing đổi theo Start Date. Kopitiam kỳ từ 1970 lệch đúng bằng tổng credit note 1,211,005.16.

`DataType` trong RDL: `0` = Opening, `1` = Details, `3_Unpaid` = Deposit Billing, `3_Paid` = Deposit Amount Paid; Closing = `0` + `1`. Không cần sửa RDL.

## Fix (`SP_RPT_MC_SOAOpeningBalance`, marker `--LKHS-240 start/end`, dòng cũ giữ comment)
1. Nhánh credit note trong kỳ (`isDebit <> 'Y' OR IS NULL`): `select '3_Unpaid'` → `case when a.ElementCode in('RT.DestineEarnest','RT.Deposit') then '3_Unpaid' else '1' end`.
2. Nhánh Opening của bill: bỏ `AND a.BalanceAmt>0`.
3. Comment fix cũ `AND ISNULL(a.AllocBalance, 0) > 0`.
4. Comment 1 dòng `union` dư ngay sau fix cũ (chỉ có ở file TFS Dev SG, làm SP lỗi cú pháp).

Bản gốc Dev SG: `work/LKHS-240/SP_RPT_MC_SOAOpeningBalance_DevSG_ORIG.sql`. Live / Rel SG chỉ cần mục 1 + 2.

## Test
Chạy thân SP đã sửa dạng SELECT trên DB clone (`work/LKHS-240/test_run_devsg.sql`), Opening / Closing:

| Debtor, kỳ | SP cũ (Live clone) | Đã sửa, Live clone | Đã sửa, Train clone |
|---|---|---|---|
| 1837, 01/03/1970–04/06/2026 | 0 / 1,383,551.19 | 0 / 172,546.03 | 0 / 172,546.03 |
| 1837, 01/01–04/06/2026 | 0 / 176,470.03 | 0 / 172,546.03 | 0 / 172,546.03 |
| 1992, 01/07–31/07/2026 | 16.81 / 9.86 | 16.81 / 9.86 | 16.81 / 9.86 |
| 1992, 01/08–31/08/2026 | 0.33 / -9.18 | 9.86 / 0.35 | 9.86 / 0.33 |
| 1992, 01/08–31/10/2026 | 0.33 / -8.65 | 9.86 / 0.78 | 9.86 / 0.33 |

- 2026-12-22: Gunner báo Train test OK.

## So TFS
TFS Live: so `SP_RPT_MC_SOAOpeningBalance.sql` ngày 2026-12-18, mức B → Rel SG = Live (không lệch deploy); cả Rel/Dev SG và Rel/Dev Malaysia đều còn 2 lỗi gốc. HUNZAPG-189 (Malaysia Dev) vẫn dùng điều kiện sai, không port. Malaysia: chưa sửa, hỏi Stanley sau khi LKHS OK.

## Việc còn lại
- LKHS-328 dùng chung fix này (credit note Greendot) → deploy Live một lần cho cả 2 ticket.
- Consultant verify trên Live (Gunner đã update 2026-12-22; chưa có xác nhận kết quả in report trên Live).
- Malaysia Dev + Rel còn 2 lỗi gốc: hỏi Stanley có sửa bản chuẩn không.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 95824 | 2026-06-11 | `Data Definition/Stored Procedures/SP_RPT_MC_SOAOpeningBalance.sql` | Fix lần 1, SAI, đã thay |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100295 | 2026-12-18 | như trên | Fix lần 2 |
| `$/Property/Rel/IFCA.NET 4.0_SG` | 100340 | 2026-12-22 | `Data Definition/Store Procedure/SP_RPT_MC_SOAOpeningBalance.sql` | Mục 1 + 2 |

## Note Jira
**Tech:** Root Cause: In SP SP_RPT_MC_SOAOpeningBalance, (1) the opening balance only included debit notes whose current balance is still above zero, so a debit note paid after the start date was missing from the opening (e.g. S36/CT/GSTD/26-0018, 9.53), and (2) every credit note inside the period was returned as Deposit Billing, so it was not deducted from the closing balance. The earlier fix (changeset 95824) was not correct and is now removed. Fix: I removed the current balance condition from the opening, and only deposit credit notes now go to Deposit Billing; other credit notes are shown in Details Transaction. No change to the report layout or data. TFS changeset 100295 (Dev SG), 100340 (Rel SG), SP_RPT_MC_SOAOpeningBalance.sql. Status: Updated on Train and Live, pending verification on Live.

**Non-tech:** Root Cause: The opening balance missed debit notes that were paid after the start date, and credit notes in the period were shown under Deposit Billing and not deducted from the closing balance, so the closing balance changed with the start date. Fix: I corrected the opening balance, and credit notes that are not for deposits are now shown in Details Transaction and deducted from the closing balance. TFS changeset 100295 (Dev SG), 100340 (Rel SG), SP_RPT_MC_SOAOpeningBalance.sql. Status: Updated on Train and Live. Please verify on Live: (1) Kopitiam Investment, end date 04/06/2026, start date 01/03/1970 and 01/01/2026 should show the same closing balance; (2) Spore Donut and Coffee Venture, the July 2026 closing balance should equal the August 2026 opening balance.
