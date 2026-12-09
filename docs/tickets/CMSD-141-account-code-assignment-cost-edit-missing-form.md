# CMSD-141 — Account Code Assignment: Edit tab Cost Code ra yellow page (thiếu form `PM.AccountCodeAssign_Cost`)

- **Client:** CMSD (tái hiện trên `CMSD_UAT`, DB `CMSD_Uat`)
- **Module:** Project Management > Project Accounting > Account Code Assignment > tab Cost Code > Edit (`PMProjectAccount/AccountCodeAM.aspx`)
- **Ngày:** 2026-12-09
- **Trạng thái:** FIXED UAT — chờ consultant (script đã chạy `CMSD_Uat`, Gunner test OK)

## 1. Bối cảnh
Chọn dòng tab Cost Code (vd `AF0001 SURVEY FEES`) > Edit → popup `AccountCodeAM.aspx?...EditType=Modify` lỗi `NullReferenceException` tại `ClearAllocMethod(DropDownList ddam)` dòng 311 (`ddam.Items.Count`).

## 2. Root cause (đã xác nhận: code + data + test sau fix)
- `AccountCodeAM.aspx.cs` `OnInit` (dòng 63–81): có `ProjectTypeID` → TabNo `PM.AccountCodeAssign`; thêm `CodeType=Cost` → `PM.AccountCodeAssign_Cost`. Không có ProjectTypeID + Cost → `PM.AccountCode_Cost`.
- Nhánh Modify (dòng 250–253) và Add (221–224): `SysTabEdit1.FindControl("AllocMethod") as DropDownList` rồi gọi `ClearAllocMethod(ddam)` không check null.
- DB `CMSD_Uat` **không có `Sys_Tab` `PM.AccountCodeAssign_Cost`** (có `PM.AccountCode`, `PM.AccountCode_Cost`, `PM.AccountCodeAssign`) → form không tạo control `AllocMethod` → null. Base `PM.AccountCode_Cost` đủ 7 field form cần.
- Config chuẩn có trên TFS nhưng CMSD chưa chạy (giả thuyết nguồn gốc: clone NAIM PS thiếu script).

## 3. Fix (chỉ DB config, không sửa code)
Script `work\CMSD-141\UpdateScript_PM.AccountCodeAssign_Cost.sql` (chạy lại được, DELETE+INSERT theo TabNo), lấy từ TFS `Rel\IFCA.NET 4.0\Source\Database Definition\Update Script\`:
- `AQRS-580.sql` dòng 259–270: `Sys_Tab`, `Sys_TabClass`, `Sys_TabDt` (7 field: AccountCode, CodeName, AllocMethodStringCode, IsProgressive, ParentCode, Remark, CostCodeClassStringCode).
- `GPSB-152\Missing_Cf_string_PM.AccountCodeAssign_Cost.sql`: CF_String nhãn field + tên tab.
- KHÔNG chạy nguyên AQRS-580: có 4 lệnh `delete` field `IsReimbursement` của Base/form `PM.AccountCode_Cost` (dòng 16, 135, 152, 251).

Đã chạy: `CMSD_Uat` → test Edit tab Cost OK.

## 4. Lưu ý
- CMSD có 2 server chạy song song; DB khác nhau. Lần đầu script chạy nhầm `CMSD_Train` → lỗi FK `FK_Sys_Tab_Sys_Base`: `CMSD_Train` **không có cả `Sys_Base` `PM.AccountCode_Cost`** (chỉ phần CF_String đã ghi, 15 dòng xoá + insert lại bản chuẩn). Nếu `CMSD_Train` đang dùng thật thì màn Account Code tab Cost trên đó cũng lỗi — cần bổ sung Base (AQRS-580 khối `PM.AccountCode_Cost`) trước, chưa làm.
- Trước khi chạy script luôn kiểm `SELECT DB_NAME()`.
- Live / server còn lại: chạy cùng script sau khi kiểm `Sys_Base` `PM.AccountCode_Cost` có (query ở mục 2).
- Code vẫn không check null `ddam` — chưa sửa (đúng hành vi khi config đủ).

## TFS Live
Grep `Rel\IFCA.NET 4.0` ngày 2026-12-09 theo `AccountCodeAssign` → TFS có script config (AQRS-580, GPSB-152), client chưa chạy. Chưa so `AccountCodeAM.aspx.cs`.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| (không commit) | — | 2026-12-09 | Config `PM.AccountCodeAssign_Cost` | Script lấy từ AQRS-580 + GPSB-152 đã có trên TFS Rel |

## Bài học
Yellow page NullReference ở control lấy bằng `SysTabEdit1.FindControl(...)` → xem TabNo code-behind gán (thường đổi theo QueryString trong `OnInit`) và kiểm `Sys_Tab`/`Sys_TabDt` của đúng TabNo đó, không phải TabNo trong `.aspx`.
