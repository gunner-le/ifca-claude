# JBTNPSB-48 — LAD Credit Note: e-Refund Note không theo Billing Item, màn Edit hiển thị sai

**Trạng thái:** FIXED Train — chờ consultant (WP Lim) test lại. Gunner báo đã update Train 2026-12-08. Live/Rel (phần reopen): chưa.

## Bối cảnh
- Client JBTNPSB, module Property Sales. Menu tạo CN: Property Sales > Post Sales > Liquidated Damages > Actual LAD, nút Generate Credit Note (Unit) / (Common) — cả hai gọi `LADPayment.aspx.cs` `GenerateCreditNoteUnit()`.
- CN hiện ở màn Invoice Adjustment (`PSAccount/ArAdjustFrame.aspx`): nút **Allocation** mở `ArAdjustmentEdit.aspx`, nút **Edit** mở `ArAdjustmentModify.aspx` (2 trang khác nhau, cùng `TabNo = PS.ArAdjustment`).

## Giai đoạn 1 (07–08/2026)
- CN tạo ra luôn `IsRefundNote = N`: `GenerateCreditNoteUnit()` không đọc/ghi `IsRefundNote`. Fix: CS 97486.
- Test 10/08 NOT OK. 12/08 tắt trigger trên Train: `ALTER TABLE AR_TRX DISABLE TRIGGER PREVENT_DUP_INSERT` (trigger hardcode cột, làm mất `IsRefundNote`).

## Reopen 2026-08-28
WP Lim: nút Allocation OK, màn Edit còn 3 lỗi: hiện lưới Invoice Allocation, e-Refund Note không tick, Adjustment Type trống.

### Root cause (đã xác nhận bằng code + data Train)
Data CN 4676 `PINE/ARCN00000036`: `IsRefundNote = Y`, Billing Item `IsRefundNote = Y`, `IsDebit = NULL` → CN tạo đúng, lỗi ở màn Edit.
1. **Adjustment Type trống:** CN LAD không lưu `IsDebit`; `ArAdjustmentModify.aspx.cs` trên Train thiếu đoạn coi trống là Credit (MRCB-264). TFS Dev + Rel đã có → lệch deploy.
2. **e-Refund Note mất tick:** hệ quả của 1, `SetRefundNote()` chỉ tick khi Adjustment Type là Credit.
3. **Lưới Allocation vẫn hiện:** `showList()` của `ArAdjustmentModify.aspx` không kiểm tra Refund Note. Thiếu ở cả standard Dev và Rel (màn `ArAdjustmentEdit.aspx` đã có).

### Fix
| File | Dòng mốc | Thay đổi | TFS |
|---|---|---|---|
| `PSAccount/ArAdjustmentModify.aspx.cs` | `Page_Load`, sau `_UnitNo.ReadOnly = true;` | Nạp `IsDebit`, khác `Y` = `N` (port từ TFS Rel) | Đã có sẵn, không commit |
| `PSAccount/ArAdjustmentModify.aspx` | `showList()`, trước `if(billitemid!="" && debtorid!=""){` | Refund Note được tick → `fm.src = ""; return;` | CS 99997 |

Không copy cả `ArAdjustmentModify.aspx.cs` từ TFS: còn JBAMED-156, GPSB-871, GPSB-351.

### TFS
So `ArAdjustmentModify.aspx/.cs`, `LADPayment.aspx.cs` với Dev + Rel `PropertyNet` ngày 2026-12-08, mức B. Gói e-invoice JBTNPSB (Dev) chỉ có `ArAdjustmentEdit.aspx` (giống Train), không có `ArAdjustmentModify` → commit standard.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| Dev / Rel (theo note Jira) | 97486 | 2026-07-22 | `PSSale/LADPayment.aspx.cs` | Giai đoạn 1 |
| `Dev\BRANCHES\NET4.0_REL\PropertyNet` | 99997 | 2026-12-08 | `PSAccount/ArAdjustmentModify.aspx` | Reopen, ẩn lưới khi Refund Note |
| `Rel\IFCA.NET 4.0\Source\PropertyNet` | chưa | | `PSAccount/ArAdjustmentModify.aspx` | Chờ consultant OK |

## Test
- Gunner test cơ bản OK (2026-12-08): chọn Credit → tick Refund Note + ẩn lưới; ngược lại → bỏ tick + hiện lưới.
- Chưa có kết quả test Save ở màn Edit, và chưa có kết quả test trên Train.

## Việc còn mở
1. WP Lim confirm → commit Rel `ArAdjustmentModify.aspx`.
2. Lên Live: `ArAdjustmentModify.aspx` + `.cs`, `LADPayment.aspx.cs`, kiểm trigger `PREVENT_DUP_INSERT`.
3. Lưới ẩn nên Refund Note phải gắn E-Invoice No mới Save được ở màn Edit (`PS.AllocateOrTagInvoice`, kiểm tra có sẵn). Consultant không muốn vậy → sửa riêng trong gói e-invoice JBTNPSB, không sửa standard (standard Dev bắt buộc, JBLHSB-461).
4. Ngoài phạm vi: Save ở `ArAdjustmentModify.aspx.cs` luôn ghi số tiền âm kể cả khi chọn Debit.

## Bài học
- Cùng 1 record nhưng nút Edit và Allocation mở 2 trang khác nhau: fix 1 trang phải kiểm trang còn lại.
- Chỉ sửa đúng yêu cầu của consultant. Đoạn nới kiểm tra Save đã thêm rồi phải gỡ; trước khi nới 1 validation phải xem bản standard.
