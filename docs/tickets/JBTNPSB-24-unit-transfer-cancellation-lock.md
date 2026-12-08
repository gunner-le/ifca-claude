# JBTNPSB-24 — Unit Transfer / Sales Cancellation: khoá unit và chặn record trùng

**Trạng thái:** FIXED Train — chờ consultant (WP Lim) test lại. Gunner báo đã update Train 2026-12-08. Live/Rel: chưa.

## Bối cảnh
- Client JBTNPSB, module Property Sales, có bản e-invoice riêng trên TFS.
- Menu: `sale-05-02` Property Sales > Sales Administration > Sales Registration (`PSSale/SaleManage.aspx`); `sale-05-11` Lot Transfer Management (`PSSale/ChangeAndCancelManage.aspx`).
- Luồng: Sales Registration > Cancel Sales / Transfer Unit → `PS_UnitChange` Active → Submit (Submitted) → duyệt (Approved) → Execute (Completed).
- Giai đoạn 1 (06/2026): lỗi `CK_PS_Unit` khi Execute lần 2, record kẹt Approved → đã patch data (`RecordStatus='Completed'` + `NewSaleID`).
- Giai đoạn 2 (07–08/2026): chặn submit trùng trong `WorkflowStart.aspx.cs`, CS 97468, deploy Train 2026-08-11.
- WP Lim test 2026-08-13 (A-7-08, A-8-08) NOT OK khi record Approved: (a) nút Cancel Sales/Transfer vẫn bấm được; (b) mất icon khoá ở Unit Maintenance.

## Root cause
1. **Nút vẫn bấm được (đã xác nhận):** source lấy từ server Train 2026-12-08 cho thấy `SaleManage.aspx/.cs` vẫn là bản 2025-03-24. Phần chặn chỉ có ở local, không nằm trong CS 97468. Nút Transfer Unit thì ở local cũng chưa có check.
2. **Mất icon khoá (đã xác nhận):** `WF_SalesCancellationService.cs` `Achieve()` (code chuẩn) set NULL các cột Lock của `PS_Unit` khi duyệt. Icon vẽ theo `PS_Unit.LockStatus`.
3. **Lỗi gốc `CK_PS_Unit` (chưa sửa code):** Execute Transfer lưu sale mới trước, rồi mới set `PS_UnitChange` Completed riêng (`ChangeUnit.aspx.cs`). Lỗi ở giữa → record kẹt.

## Fix
| File (gốc site) | Dòng mốc | Thay đổi |
|---|---|---|
| `App_Code/Workflow/PSSale/WF_SalesCancellationService.cs` | `Achieve()` | Comment 2 dòng `update PS_Unit set LockType=NULL,...`. Khoá được mở khi Execute |
| `PSSale/SaleManage.aspx` | `f_changeunit()`, `f_quit()`, `f_changename()`; đầu `Content3` | Trước khi mở form gọi `PageMethods.CheckUnitChangeConflict`; thêm `ScriptManager EnablePageMethods="true"` |
| `PSSale/SaleManage.aspx.cs` | Trước region `ICallbackEventHandler` | WebMethod `CheckUnitChangeConflict(int unitID)`: đếm record Submitted/Approved của unit |
| `Workflow/WorkflowStart.aspx.cs` | Khối JBTNPSB-24 | Chặn cả Submitted (trước chỉ Approved), hỗ trợ nhiều ID |
| DB: `JBTNPSB-24.sql` | `CF_String` | Message `PS.UnitChange.ConflictApproved` |

`ChangeUnit.aspx.cs`: không đổi, server là bản chuẩn.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `Dev\BRANCHES\NET4.0_REL\E-Invoice Client Deployment\JBTNPSB\Deployment Package` | 97468 | 2026-08 | `WorkflowStart.aspx.cs` [add], `JBTNPSB-24.sql` [add] | Thiếu `SaleManage` |
| như trên | 99991 | 2026-12-08 | `WF_SalesCancellationService.cs` [add], `SaleManage.aspx` + `.cs` [add], `WorkflowStart.aspx.cs` [edit] | |
| Rel | chưa | | | Local chưa thấy package JBTNPSB ở Rel, hỏi Stanley khi lên Live |

## Test
- Local (Gunner, 2026-12-08): OK. A-3-05 bấm Transfer Unit / Cancel Sales bị chặn đúng message; unit duyệt xong còn khoá, Execute xong hết khoá và về Available.
- Train: đã update; kết quả test chờ WP Lim. Phải dùng **unit mới**: unit duyệt trước fix không tự có lại icon khoá.

## Việc còn mở
1. WP Lim confirm → lên Live (lấy file server Live về so trước), commit Rel.
2. Gộp bước lưu sale và set Completed vào 1 transaction (root cause 3): đề xuất làm riêng, Gunner chưa chốt.

## Bài học
- Commit/deploy thiếu file: JS gọi WebMethod phải đi đủ cặp `.aspx` + `.aspx.cs`. Trước khi báo deploy xong, đối chiếu danh sách file có marker JiraID ở local với changeset.
- Lấy source server mới về trước khi soạn gói: bản local cũ của `SaleManage.aspx` bị VS reformat cả file, chép đè sẽ khó so về sau.
