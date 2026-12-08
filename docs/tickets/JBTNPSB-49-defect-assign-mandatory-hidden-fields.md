# JBTNPSB-49 — Defect Assign: "Assign To, Assignment Type: Is Mandatory Column!" dù field không có trên form

**Trạng thái:** FIXED Train — chờ consultant (WP Lim) test lại. Gunner test OK trên DB Train local và đã chạy patch trên server Train (2026-12-08). Live: chưa.

## Bối cảnh
- Property Sales > Post Sales > Customer Service Centre > Defects List > Detail > Assign. Trang `PSContract/PSDefectAssign.aspx(.cs)`, `TabNo = PS.DefectAssign`, `BseNo = PS.DefectItem`, view `View_PS_DefectItem`, bảng `PS_DefectItem`.
- Tiong Nam không mua module Project Management, không setup contractor.

## Lần 1 (2026-07-21)
Insert `AssignTypeStringCode` (order 6) và `AssignToName` (order 8) vào `Sys_TabDt`, deploy Train + Live. Script làm trùng order 8 với `AssignDate`.

## Reopen 2026-09-10
WP Lim: bỏ Default Contractor ở `Common/SysTabEditSet.aspx` thì lỗi, thêm field lại không hết.

### Root cause (đã xác nhận bằng code + DB Train mới)
1. `AssignTypeStringCode`, `AssignToName` là field cũ: `Sys_BaseDt` có `BdtTabDisplay = 0` nhưng `BdtFldBEmpty = 1` (bắt buộc, user không bỏ tick được). Form hiện dùng Contractor 1 / Contractor 2 / Internal Staff; JS của field cũ trong `PSDefectAssign.aspx` đã comment, `f_Assign()` không có trên trang này.
2. Fix lần 1 không bền: `SysTabEditSet.aspx.cs` chỉ liệt kê field `BdtTabDisplay = '1'` (dòng 97), khi Save xoá `Sys_TabDt` của nhóm (dòng 154) rồi insert lại theo danh sách trên màn hình (dòng 195) → 2 field bị mất, cờ bắt buộc vẫn còn → lỗi quay lại.

Chưa xem 2 file rar đính kèm: "error page" của WP Lim được hiểu là lỗi mandatory này, chưa đối chiếu ảnh.

### Fix (chỉ config, không sửa code)
```sql
UPDATE Sys_BaseDt
SET BdtFldBEmpty = 0,    -- was 1
    BdtFldUEmpty = NULL  -- was 1
WHERE BdtBseNo = 'PS.DefectItem' AND BdtFldName = 'AssignTypeStringCode'

UPDATE Sys_BaseDt
SET BdtFldBEmpty = 0,    -- was 1
    BdtFldUEmpty = NULL  -- was 1
WHERE BdtBseNo = 'PS.DefectItem' AND BdtFldName = 'AssignToName'
```
Contractor1Name, Contractor2Name có `BdtFldUEmpty = 1` (bắt buộc do user tick): không patch, consultant bỏ tick ở `SysTabEditSet` nếu client không dùng.

## Test
Gunner báo test OK trên DB Train local 2026-12-08 (không ghi chi tiết từng bước).

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | | `Sys_BaseDt` (2 dòng) | Patch config trên DB client. Chưa so TFS |

## Việc còn mở
1. WP Lim test lại trên Train và chốt contractor có bắt buộc không.
2. Live: query lại `Sys_TabDt` / `Sys_BaseDt` trước; 2 field của fix lần 1 có thể còn trên form → cần gỡ kèm.
3. Ngoài phạm vi: nhánh `assignall` trong `PSDefectList.aspx.cs` và `PSDefect.aspx.cs` luôn gán lại `infor = "OK"` ở cuối nên kiểm tra `AssignTo` thất bại vẫn trả OK. Chưa kiểm nhánh này còn được gọi không.

## Bài học
- "Field bắt buộc nhưng không hiện": xem `BdtTabDisplay` và `BdtFldBEmpty` trước khi insert `Sys_TabDt`. `BdtTabDisplay = 0` thì insert sẽ mất ở lần lưu layout kế tiếp.
