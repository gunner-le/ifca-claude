# LKHS-238 — Rental SOA (Opening Balance) without Deposit

- **Client:** LKHS
- **Màn hình:** Rental Mgt > Reporting > "Statement Of Account (Opening Balance) - Without Deposit" — `Sys_Report` `559_NODEP`, RDL SSRS `TA_StatementOfAccountOpeningBalanceNoDeposit` + subreport `TA_StatementOfAccountOpeningBalanceNoDepositSubAge`
- **Trạng thái:** Đã áp Live 2026-12-22 (Train test OK). CS Dev SG: 100295 · Rel SG: 100340 (đều chung với LKHS-240, theo Gunner).

## Yêu cầu
- Report mới dựa trên SOA (Opening Balance) 559, bỏ phần Deposit nhưng đưa số deposit vào bảng aging.
- 07/Sep/2026: bỏ ngày/giờ in ("System Generate") ở góc trên trái, thay bằng logo vì report gửi cho tenant. Consultant xác nhận logo **theo từng công ty**.

## Giải pháp (tất cả object mới, không sửa report 559)
| Object | Nội dung |
|---|---|
| `SP_RPT_MC_SOADepositHeld @CompanyID, @DebtorID, @Date` | Deposit đang giữ tới End Date = receipt `MC_Deposit` − offset `MC_Fee` có `ContraID` − refund `MCDepositRefund` (`View_MC_ApJournal`), tất cả `DocumentDate <= @Date`; không phụ thuộc Start Date, không trừ vào aging / Balance |
| `TA_StatementOfAccountOpeningBalanceNoDeposit.rdl` | Clone 559: ẩn Deposit Billing (`table4`), dòng trống, Deposit Amount Paid (`table5`); bỏ ngày/giờ in; thêm logo; gọi subreport mới. Vẫn dùng SP `SP_RPT_MC_SOAOpeningBalance` |
| `TA_StatementOfAccountOpeningBalanceNoDepositSubAge.rdl` | Clone SubAge: thêm cột "Deposit Amount" sau Balance Amount |
| `UpdateScript_LKHS-238_SOA_NoDeposit_config.sql` | `Sys_Report`, `Sys_ReportDefine` (template 61/79/80/81), `Sys_ReportFilter` (copy 559), CF_String tên menu |

**Logo:** `CF_Company_Image.ImageData` (base64), khớp `ImageRefID = CF_Company.HeaderLogoID`, `Reftype = 'CF_Company_HeaderLogo'`, giải mã bằng `xs:base64Binary` trong `CompanyDataSet`. Upload ở màn Company > Company Logo Setup; công ty chưa có logo thì để trống. Không dùng `CF_Company.FirstLogo` (NULL ở mọi công ty LKHS).

Script/RDL: `work/LKHS-238/` (gốc `*_RelSG_ORIG.rdl`, gói `update/2026-12-21/`).

## Test
- Clone Live, GKE Retails (DebtorID 2060): End 04/06/2026 → 59,203.57 (khớp Deposit Amount Paid của 559); End 30/11/2025 → 64,909.94.
- Clone Live, DebtorID 1736: End 05/11/2026 → 37,859.38; End 06/11/2026 (có refund) → 9,133.52.
- Local, Cold Storage (DebtorID 1730), 04/06–08/07/2026: Opening / Closing 0.00 như 559, Deposit Amount 636,183.21.
- Query logo chạy đúng trên 2 DB clone (công ty 1, 182 có ảnh; 195 trống).
- 2026-12-22: Gunner báo Train test OK, đã update Live.

## So TFS
RDL gốc lấy từ Rel SG, cùng hash với Dev SG (2026-12-21, mức A).

## Việc còn lại
- Kiểm 4 file mới đã có trong TFS chưa: 2026-12-22 không thấy SP `SP_RPT_MC_SOADepositHeld` và 2 RDL `...NoDeposit*` trong `Reports` / `Data Definition` của SourceCode local, cả Dev SG và Rel SG; 100295 (18/12) có trước ngày tạo file (21/12). Chưa xem danh sách file của changeset.
- Consultant upload logo thật cho từng công ty. Trên DB clone, công ty 1 và 181 đang là logo IFCA, 182 là ảnh "Screenshot" 1 KB, còn lại trống.
- Tiêu đề trong report vẫn là "Statement Of Account (Opening Balance)" (chung CF_String với 559).

## Bài học
- Test local ra Opening 18,475,419.09 vì SP local còn fix sai của LKHS-240 (CS 95824), không phải do report mới → report clone dùng chung SP thì kiểm version SP trước.
- Report 559 in rất nhiều vì các nhánh deposit không lọc theo ngày, và không chọn debtor thì in mọi debtor.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Rel/IFCA.NET 4.0_SG` | 100340 | 2026-12-22 | Chung changeset LKHS-240 (Gunner báo) | Chưa xác nhận có 4 file mới |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100295 | 2026-12-18 | Chung changeset LKHS-240 (Gunner báo) | Chưa xác nhận có 4 file mới |

## Note Jira
**Tech:** Root Cause: This is a new report request; the existing Statement Of Account (Opening Balance) always prints the Deposit Billing and Deposit Amount Paid sections and has no deposit column in the aging table. Fix: I added a new report, Statement Of Account (Opening Balance) - Without Deposit (Sys_Report 559_NODEP), based on the existing one. The two deposit sections and the print date/time are removed, and the aging table has a new Deposit Amount column from the new SP SP_RPT_MC_SOADepositHeld (deposit received less offset and refund, up to the end date). The logo comes from Company Logo Setup (Header Logo) of the company being printed. The existing report is not changed. TFS changeset 100295 (Dev SG), 100340 (Rel SG). Files: SP_RPT_MC_SOADepositHeld.sql, TA_StatementOfAccountOpeningBalanceNoDeposit.rdl, TA_StatementOfAccountOpeningBalanceNoDepositSubAge.rdl, UpdateScript_LKHS-238_SOA_NoDeposit_config.sql. Status: Tested on Train and updated on Live on 22/12/2026.

**Non-tech:** Root Cause: The existing Statement Of Account (Opening Balance) always shows the deposit sections, so a separate report was needed for sending to tenants. Fix: I added a new report in Rental > Reporting: Statement Of Account (Opening Balance) - Without Deposit. It has no deposit sections and no print date/time, the aging table shows the deposit amount held up to the end date, and the company logo is at the top left. The existing report is not changed. TFS changeset 100295 (Dev SG), 100340 (Rel SG). Status: Tested on Train and updated on Live on 22/12/2026. Please upload the correct logo for each company in Company > Company Logo Setup (Header Logo); if a company has no logo, that space is blank.
