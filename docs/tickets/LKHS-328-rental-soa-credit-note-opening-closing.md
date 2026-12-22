# LKHS-328 — Rental SOA: credit note nằm ở Deposit Billing, Closing sai

- **Client:** LKHS, CompanyID 195 (Paya Lebar Square). Tenant: Greendot Gourmet, DebtorAcct `AL02021Z08C020310124`, DebtorID 2045
- **Trạng thái:** không sửa code riêng — dùng chung fix [LKHS-240](LKHS-240-rental-soa-opening-balance.md) (SP `SP_RPT_MC_SOAOpeningBalance`, đã lên Train 2026-12-18). Live: đã áp 2026-12-22 cùng LKHS-240 (CS Dev SG 100295 · Rel SG 100340), chờ consultant.

## Yêu cầu
1. Opening / Closing sai khi chọn kỳ 01/09–01/11/2026 (chạy từ 1900 thì đúng).
2. `S36/CT/GSTA/26-0040/41/42` (credit note 294.09 + 73.52 + 12.97 = 380.58) phải nằm ở phần chính, không phải Deposit Billing.

## Report → SP
| Report | `Sys_Report` (EN, Rental) | RDL | SP |
|---|---|---|---|
| Statement Of Account (Opening Balance) | 559 | `TA_StatementOfAccountOpeningBalance` | `SP_RPT_MC_SOAOpeningBalance` |
| Statement Of Account (Details) | 410 | `MC_Report_StatementofAccount` | `sp_rpt_MC_StatementOfAccountDetail` (view `View_MC_Report_StatementofAccount`) |
| Statement Of Account (Open Invoice) | 414 | `TA_MonthlyBillingSummary` | `SP_RPT_MC_SOAOpenInvoice` |

SP của Details / Open Invoice đọc từ RDL trong TFS Rel SG, chưa đối chiếu RDL trên Report Server. `SP_RPT_MC_SOADetails` không phải SP của report Details.

## Root cause
- **Đã xác nhận (code + data):** cùng lỗi LKHS-240 — credit note trong kỳ luôn vào `3_Unpaid` nên không trừ Closing. Chỉ có ở report Opening Balance.
- **297.50 là lệch data Train, không phải lỗi SP:** receipt `OR109354` (CBReceiptID 53314, 20/05/2020, 297.50) `Verified` trên Live clone nhưng `Inactive` trên Train clone; 2 allocation (65.81 + 231.69) vẫn `Active`.
- Chưa rõ: ảnh trong Jira (gửi 11/11/2026) có Opening 297.50 cùng chứng từ tháng 9–10, trong khi Train clone 09/11 không có chứng từ nào của tenant từ 01/09 → chưa biết ảnh in từ môi trường nào.

## Test (thân SP chạy dạng batch trên DB clone, `work/LKHS-328/compare.sql`) — Opening / Closing
| Kỳ | Live clone 15/12, SP cũ | Live clone, SP fix | Train clone 09/11, SP fix |
|---|---|---|---|
| 01/09–31/10/2026 | 0 / 380.58 | 0 / 0 | 297.50 / 297.50 |
| 01/09–01/11/2026 | 0 / 380.58 | 0 / 0 | 297.50 / 297.50 |
| 01/01/1900–01/11/2026 | 0 / 8,108.40 | 0 / 0 | 0 / 297.50 |

Với SP fix, 3 credit note về `DataType='1'` (Details Transaction).

- Details (410): 3 credit note đã ở `MC_Receive` (Details Transaction), tổng = 0 → đúng, không sửa. Chưa kiểm khung aging.
- Open Invoice (414): trống vì bill đã trả hết → đúng, không sửa.
- Chưa in report nào trên UI.

## Phát hiện ngoài ticket (chưa sửa)
Open Invoice: SP tính tiền theo `@Date`, nhưng lọc tenant bằng `View_RT_SOA_OpeningInvoice` (số dư hiện tại) → As At ngày cũ thì thiếu tenant đã trả sau ngày đó. Query đếm riêng, As At 01/11/2026 trên Live clone 15/12: 86/105 tenant còn nợ không có trong view, khoảng 1,378,668.80. Gunner chốt để ngoài ticket; consultant muốn sửa thì mở Jira mới. Hướng sửa: chỉ đổi bước lọc trong SP thành "tenant còn bill nợ tại As At", không đụng view (là `ReadTable` của report 414), không bỏ hẳn bước lọc (tenant chỉ còn deposit sẽ hiện ra).

## Việc còn lại
- Consultant test Train, nên refresh data từ Live trước (không thì vẫn ra 297.50 và có thể không có 3 credit note).
- OK → sửa Rel SG + áp Live một lần cho cả LKHS-240 và LKHS-328.

## So TFS
TFS Live: `SP_RPT_MC_SOAOpeningBalance` đã so ở LKHS-240 (2026-12-18, mức B). SP Details / Open Invoice: không so (không sửa).

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100295 | 2026-12-18 | `SP_RPT_MC_SOAOpeningBalance.sql` | Chung changeset fix lần 2 của LKHS-240 |
| `$/Property/Rel/IFCA.NET 4.0_SG` | 100340 | 2026-12-22 | `SP_RPT_MC_SOAOpeningBalance.sql` | Chung changeset LKHS-240 |
| `$/Property/Rel/IFCA.NET 4.0_SG` | chưa | | như trên | Chờ Train OK |

## Note Jira (điền changeset trước khi gửi)
**Tech:** Root Cause: Same cause as LKHS-240. In SP SP_RPT_MC_SOAOpeningBalance, every credit note inside the period was returned as Deposit Billing, so S36/CT/GSTA/26-0040, 26-0041 and 26-0042 (total 380.58) were not deducted from the closing balance. Fix: No separate change for this ticket. The LKHS-240 fix covers it: only deposit credit notes go to Deposit Billing, other credit notes go to Details Transaction. TFS changeset <ID> (Dev SG), SP_RPT_MC_SOAOpeningBalance.sql. Statement Of Account (Details) and (Open Invoice) do not have this issue and are not changed. Status: Updated on Train, pending consultant test. Not yet on Live.

**Non-tech:** Root Cause: The 3 credit notes were shown under Deposit Billing and not deducted from the closing balance, the same cause as LKHS-240. Fix: Credit notes that are not for deposits are now shown in Details Transaction and deducted from the closing balance. TFS changeset <ID> (Dev SG), SP_RPT_MC_SOAOpeningBalance.sql. Status: Updated on Train. Using a copy of Live data, the opening and closing balances for 01/09/2026 - 01/11/2026 are both 0.00. Train may still show 297.50 because receipt OR109354 is inactive there but verified on Live, so please test with refreshed Live data.
