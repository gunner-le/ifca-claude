# LKHS-338 — Retention Release: Tax Code đổi rồi Save, mở lại vẫn hiện IE7 (Live)

- **Client:** LKHS (Singapore, nhánh TFS `_SG`)
- **Màn hình:** CM > Sub-Contract Management > Retention Release — `PMSubContract/PMSubClaimRetentionReturnEdit.aspx(.cs)`
- **Chứng từ:** LKHS/CM/SCRR/27-0005, SC S136-039 (CurID / APJournalID 1034917, ContractID 1354)
- **Trạng thái:** FIXED Live 2026-12-02 (đã test IE9) — chờ consultant. TFS Rel SG: file đã thay, chờ Gunner check in.

## Bối cảnh
Trên Live đổi Tax Code ở lưới (IE7 9%) rồi Save → mở lại Tax Code không đổi. Train đổi được (Add và Edit). Consultant yêu cầu tìm chỗ Train khác Live và sync.

## Điều tra
1. Hash file trang Live vs Train (bản lấy từ server 02/12): `.aspx` chỉ khác 1 dòng trống; JS lib (`SysCommon/System/SysMain/SysInput.js`) giống; **`.aspx.cs` khác đúng 1 khối** — nhánh Edit trong `Page_Load` dựng `listEdit.SelectCommandText`.
2. Data Live (đã xác nhận): `PO_PurchaseItem` (RefTable `ap_journal`, RefRecordID 1034917) dòng POItemID 8347408 / CostAllocID 11789 lưu **TaxID 9 = IE9**, nhưng `view_pm_CostRetentionAlloc` trả TaxID 6 = IE7 → Save đúng, chỉ hiển thị sai.

## Root cause (đã xác nhận)
Query lưới chế độ Edit trên Live: subquery `mix` (từ `po_purchaseItem`) chỉ lấy `TaxAmt, TaxRate`, còn `TaxId, TaxCode` lấy từ `view_pm_CostRetentionAlloc` (tax mặc định của cost alloc) → mở lại luôn thấy IE7.
Fix có sẵn: changeset **LKHS-115** (Dev SG, marker trong code ghi nhầm `LHKS-115`) gồm 3 phần:
| # | Phần | Dev SG | Rel SG | Train | Live |
|---|---|---|---|---|---|
| 1 | `PMSubClaimRetentionReturnEdit.aspx.cs` — `mix` lấy `pt.TaxID` + join `CF_Tax` → `mix.TaxId, mix.TaxCode` | Có | **Không** | Có | **Không** |
| 2 | `Retention.aspx.cs` (khối `//LKHS-115`) | Có | Có | Có | Có |
| 3 | View `View_GL_InterfacePayableRetentionRelease` — `poi.TaxId, poi.TaxRate` (GL dùng tax đã lưu) | Có | Có | DB có | DB có |
→ Khi đưa LKHS-115 sang Rel SG / Live đã **sót file (1)**. GL post vẫn đúng tax đã lưu nhờ view (3).

## Fix
- Không sửa code mới, không patch data, không script DB.
- Live: copy `PMSubContract/PMSubClaimRetentionReturnEdit.aspx.cs` từ source `LKHS_Train` (md5 `7db53d76…`) đè bản Live (md5 `9bd67c4d…`, = Rel SG). Khác nhau đúng khối: dòng 78 thêm `/*` (comment query cũ), dòng 93–175 thêm `*/` + khối `//LHKS-115 … //end LHKS-115`. `.aspx` không đổi.
- Gói: `work/LKHS-338/update/2026-12-02/` (web\, LKHS_Live\ backup, README).
- TFS Rel SG: file Rel SG = bản gốc Live → thay nguyên file Train (diff xác nhận chỉ khối trên). Dev SG đã có.

## Test
- Live 2026-12-02: mở CurID 1034917 → dòng CostAllocID 11789 hiện **IE9** ✔.

## So TFS
- TFS Rel SG + Dev SG: so `PMSubClaimRetentionReturnEdit.aspx(.cs)`, `Retention.aspx.cs`, `View_GL_InterfacePayableRetentionRelease.sql` ngày 2026-12-02, mức A + B → Rel SG = Live (thiếu file 1); Dev SG = Train về logic (chỉ khác khoảng trắng).
- Ngoài ticket: `.aspx` Dev SG thiếu dòng `documentdate = documentdate ?? new Date();` (Train + Live có) — có người sửa server không commit Dev SG.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_SG` | (LKHS-115, có sẵn) | — | 3 phần trên | không commit mới |
| `$/Property/Rel/IFCA.NET 4.0_SG` | chưa | 2026-12-02 | `PropertyNet/PMSubContract/PMSubClaimRetentionReturnEdit.aspx.cs` | port phần sót của LKHS-115 |

## Bài học
- Train đúng / Live sai cùng 1 màn → hash file trang 2 môi trường trước, rồi tra changeset của marker JiraID trong khối khác để biết fix gồm những file nào; kiểm từng file ở Rel/Live — thường chỉ sót 1 file.
- "Save không ăn" ở lưới chưa chắc là lỗi Save: query `PO_PurchaseItem` xem giá trị đã lưu vs view hiển thị.

## Note Jira
**Tech:** Root Cause: On Live, the Retention Release edit grid (PMSubContract/PMSubClaimRetentionReturnEdit.aspx.cs, Page_Load edit mode) read TaxId/TaxCode from view_pm_CostRetentionAlloc (default tax) instead of the saved line in PO_PurchaseItem, so the saved tax code (e.g. IE9 on CostAllocID 11789) was shown as IE7 after reopening; the save itself was correct. This file is part of the earlier fix LKHS-115 (Dev SG), but it was missed when LKHS-115 was moved to Rel SG / Live (Retention.aspx.cs and View_GL_InterfacePayableRetentionRelease were already on Live). Fix: no new code and no data patch; copied PMSubContract/PMSubClaimRetentionReturnEdit.aspx.cs from Train (LKHS-115 block) to the Live server, and committed the same file to $/Property/Rel/IFCA.NET 4.0_SG/PropertyNet/PMSubContract (changeset <CS>). Status: Applied on Live 02/12/2026, verified LKHS/CM/SCRR/27-0005 shows IE9; pending consultant confirmation.

**Non-tech:** Root Cause: On Live, the Retention Release screen saved the new Tax Code correctly, but when the document was opened again it showed the default Tax Code (IE7) instead of the saved one. Train already had the correction from LKHS-115, but one file of that correction was not updated on Live. Fix: I updated that file on Live (PMSubContract/PMSubClaimRetentionReturnEdit.aspx.cs, TFS Rel SG changeset <CS>); no data change was needed. Status: Fixed on Live – LKHS/CM/SCRR/27-0005 now shows the saved Tax Code (IE9). Please help to verify.
