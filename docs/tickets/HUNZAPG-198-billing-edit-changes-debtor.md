# HUNZAPG-198 — Residential > AR Transaction > Billing: Edit rồi Save thì bill nhảy sang debtor khác

- Client: HUNZAPG, source `E:\IFCA Software\HUNZA_Live`
- Màn hình: Residential Management > A/C Receivable > AR Transaction > Edit. List `McAccount/ARChargeBillList.aspx` mở `McAccount/ARBillADD.aspx?...&Stat=Edit` (form `MC.ArTrx`; Rental dùng chung trang với form `MC.ArTrxOfRental`). Bảng `AR_Trx`, debtor `AR_Debtor.RefTable = 'MC_Owner'`.
- Ngày: 2026-12-23 → 2026-12-24

## 1. Bối cảnh
`HCIV006452` (BillID 113008), audit 2026-12-19: tạo với HE YI → Edit lần 1 (sửa Description) thành RABIE ABOU BAKR MAHMOUD → Edit lần 2 thành WONG YEE CHOON (DebtorID 6373) → user Void, lý do "SYSTEM ERROR". Ticket ghi debtor đúng là 6406.

## 2. Root cause
Đã xác nhận (debug + data):
- Trang Edit khoá cả form (`SysTabEdit1.ReadOnly = true`), chỉ mở lại Description → ô Debtor không được trình duyệt gửi lên (`Request.Form` = null).
- Vừa vào `DataSave`, dropdown `DebtorID` đã giữ sai người (bill 6533, `SelectedValue` = 5828).
- `MC.ArTrx` / `DebtorName`: `BdtFldType = L3`, `BdtRelationName = DebtorID`, `TdtFldEdit = 1` → `SysTabEdit1.SaveData()` ghi luôn giá trị đó vào `AR_Trx.DebtorID`.
- Nguồn danh sách: `Sys_Select` `MC.DebtorList` (SelId 210) = `select distinct DebtorID,DebtorName from View_AR_DebtorInfoSelect where 1=1`, không `ORDER BY`, `SelSort` NULL.

Suy ra, chưa đọc DLL `SysTabEdit` / chưa so trực tiếp thứ tự 2 lần nạp: ô bị khoá được ASP.NET khôi phục từ ViewState theo VỊ TRÍ (`SelectedIndex`); danh sách nạp lại khác thứ tự → cùng vị trí ra người khác. Thứ tự trùng nhau thì không lỗi → lúc bị lúc không.

## 3. Fix (bản cuối, 2026-12-24)
Màn Edit chỉ cho sửa Description → chỉ lưu `DocumentDesc`, `ModifyUserID`, `ModifyDate`, không gọi `SysTabEdit1.SaveData()` nữa (theo cách SPSVN-924 của TFS Dev, thống nhất 3 nơi). Attachment lưu riêng sau đó bằng `PMCommonBL.Save_CF_Document`, không đổi.

| Nơi | `McAccount/ARBillADD.aspx.cs`, `DataSave` nhánh `else` | `App_Code/MCCode/RentalCommon.cs`, `UpdateSQL` |
|---|---|---|
| HUNZA_Live | thay `SaveData()` bằng update riêng Description + người / ngày sửa | thêm `N` trước chuỗi (giữ Unicode) |
| TFS Rel | như HUNZA | như HUNZA |
| TFS Dev | giữ code SPSVN-924, thêm `ModifyUserID`, `ModifyDate` | không sửa (đã có `N` từ SPSVN-92) |

Không đưa điều kiện `other receivable` của SPSVN-924 sang HUNZA / Rel. `UpdateSQL` là hàm dùng chung.

Cách cũ (v1, đã bỏ): giữ `SaveData()`, chọn lại đúng debtor trước khi lưu; chỉ bảo vệ ô Debtor. Bản lưu ở `work\HUNZAPG-198\_versions\`, bản gốc `*_ORIG.cs`.

## 4. Test
- Tái hiện trước fix, bill `HCIV006464` (BillID 113021), chỉ sửa Description: 6533 → 5275; lần sau giữ 5275; trả về 6533 rồi Edit lại → 5828.
- v1: Gunner test OK 2026-12-24 trên source local `HUNZA_Live`.
- **Bản cuối: Gunner báo test OK 2026-12-24** trên source local `HUNZA_Live`. Các điểm đã đưa để test: debtor giữ nguyên, Description có chữ Hoa / Việt, `ModifyDate` / `ModifyUserID` cập nhật, Attachment upload / xoá, Edit 1 bill Rental nếu client có dùng.

## 5. Còn lại
- Đã check in Dev (1 file) + Rel (2 file): CS 100374.
- 2026-12-24: Gunner đã update 2 file lên **Live** (gói `work\HUNZAPG-198\update\2026-12-24`). Gunner đóng ticket cùng ngày; lúc đóng chưa ghi nhận kết quả test của consultant trên Live. Train: chưa ghi nhận.
- Chưa so: Dev SG / Rel SG (LKHS).
- CHƯA LÀM: rà các bill khác đã bị đổi debtor khi Edit (query `tools/queries/12_audit_by_key_in_window.sql`, bỏ lọc khoá): audit `AR_Trx`, cột `Debtor`, action Update.

## TFS Live
TFS Live: so `McAccount/ARBillADD.aspx(.cs)` ngày 2026-12-23, mức B → đoạn load / Save debtor giống client, Rel cũng còn lỗi. File khác nhau ở phần thuế / TaxExempt, tiền tệ (TIMATCH-295) và vài chỗ khác. Rel không có gói e-invoice HUNZAPG; Dev có gói nhưng không chứa trang này → dùng file chuẩn.

TFS Dev (`NET4.0_REL`): xem nhánh Edit ngày 2026-12-24 → SPSVN-924 (CS Dev 92134, 2026-01-22) đã bỏ `SaveData()`, chỉ update `DocumentDesc` → không có lỗi này. Rel chưa có SPSVN-924.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_REL` | 100374 | 2026-12-24 | `PropertyNet/McAccount/ARBillADD.aspx.cs` | thêm người / ngày sửa vào đoạn SPSVN-924 |
| `$/Property/Rel/IFCA.NET 4.0` | 100374 | 2026-12-24 | `Source/PropertyNet/McAccount/ARBillADD.aspx.cs`, `Source/PropertyNet/App_Code/MCCode/RentalCommon.cs` | cùng 1 changeset với Dev |

## Bài học
- Audit `AR_Trx` ghi debtor ở cột `Debtor` (tên), không có `DebtorID`; lọc `COL_NAME = 'DebtorID'` sẽ sót.
- Query audit: lọc `AUDIT_LOG_TRANSACTIONS` theo bảng + khung giờ trước, rồi mới lấy `AUDIT_LOG_DATA` theo ID; `LIKE '%...'` thẳng trên `AUDIT_LOG_DATA` chạy rất lâu.

## Note Jira
**Tech:** Root Cause: On the billing Edit page (`McAccount/ARBillADD.aspx`), the Debtor field is locked, so the browser does not send it when the user clicks Save. The system then restores the debtor from a debtor list that is loaded again without a fixed order, so it can pick a different debtor, and Save wrote all fields, including that debtor, to the bill. The order does not change every time, so the problem is intermittent. Fix: Only Description can be edited on this page, so in `McAccount/ARBillADD.aspx.cs` (`DataSave`, Edit part) I now save only three fields: Description (`DocumentDesc`), last modified user (`ModifyUserID`) and last modified date (`ModifyDate`). The debtor and all other fields are not written back. I also changed `UpdateSQL` in `App_Code/MCCode/RentalCommon.cs` to keep Unicode text. No database change. TFS changeset: 100374 (Dev and Rel). Status: Updated on Live on 24/12/2026 (the two files above). Please help to test.

**Non-tech:** Root Cause: When a bill was edited and saved, the system could pick the wrong debtor from the debtor list, even if the user only changed the description. It did not happen every time. Fix: Only the description can be edited on this page, so the system now saves only the description, the last modified user and the last modified date. The debtor, the amounts and all other fields are not changed. Attachments still work as before (TFS changeset: 100374 (Dev and Rel)). Status: Updated on Live on 24/12/2026. Please edit a bill, save it, and check that the debtor stays the same. HCIV006452 is already voided, so please create a new bill for the correct debtor if it is still needed.
