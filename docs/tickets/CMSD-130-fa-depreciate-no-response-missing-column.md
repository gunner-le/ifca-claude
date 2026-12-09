# CMSD-130 — FA Depreciation: bấm Confirm không phản ứng (thiếu cột `ProcessDateTime`)

- **Client:** CMSD (báo lỗi trên Train, company TB)
- **Module:** Fixed Assets Management > FA Transactions > Depreciation Transaction > Depreciate (`FAProcess/DepreciationMainList.aspx`)
- **Ngày:** 2026-12-09
- **Trạng thái:** FIXED (Gunner báo OK 2026-12-09), script đã chạy Train, UAT, Live — chờ consultant

## 1. Bối cảnh
Tick asset > Depreciate > Confirm: màn hình đứng im. F12: POST `DepreciationMainList.aspx/CalcaluateDepreciation` trả 500, `SqlException: Invalid column name 'ProcessDateTime'` (2 lần).

## 2. Root cause (đã xác nhận bằng query trên `CMSD_Train`)
- `FACardBLL.GetAssetCollectionByAssetCardNos` (`IFCA.Business.Finance.FA.dll`) chạy SQL inline đọc `FA_Asset.ProcessDateTime` (cờ "đang xử lý", chống tính trùng). DB thiếu cột này ở cả `FA_Asset` và `FA_Depreciation`.
- Code có `IF NOT EXISTS (sys.columns ...)` nhưng vô tác dụng: SQL Server kiểm tên cột của cả batch trước khi chạy.
- Giả thuyết nguồn gốc: DLL FA theo bản clone NAIM PS (local `CMSD_Train` cùng hash với `Naim_PS_Live`, file 2024-01-18), DB chưa chạy script. Không thấy liên quan e-Invoice: gói CMSD, NAIMCAP và `MYMULTI-3081` không có DLL FA hay script cột này.

## 3. Fix (chỉ DB, không sửa code)
Script chuẩn ở `$/Property/Rel/IFCA.NET 4.0/Source/Database Definition/Table/`:
- `FA_Asset.TableChange.sql` (khối cuối thêm `ProcessDateTime`; bản trùng tên trong thư mục `Table Change` KHÔNG có khối này)
- `FA_Depreciation.sql`

Đã chạy (theo Gunner): Train 1 file, UAT và Live cả 2 file. Gunner đoán file còn lại trên Train đã được dev khác chạy ở Jira khác.

Trên Train gặp `Msg 2714 There is already an object named 'CK_FA_Asset'`: vô hại, constraint cũ đã đúng chuẩn.

## 4. Lưu ý
- UDF `GetFADepreciation` trên Train là bản cũ, không có `ProcessDateTime`: không bắt buộc cập nhật (trang TFS kiểm `Columns.Contains`). Bản TFS có thêm TWCB-309, SPS-14672, có thể ảnh hưởng số liệu.
- Báo "Record Being Processed": lỗi giữa chừng có thể để lại giá trị ở `FA_Asset.ProcessDateTime`; tìm lỗi đầu tiên trước khi xoá giá trị.

## TFS Live
So ngày 2026-12-09, mức B (các đoạn dùng `ProcessDateTime`) → TFS có script, client chưa chạy.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| (không commit) | — | 2026-12-09 | 2 script ở mục 3 | Script đã có sẵn trên TFS Rel |

## Bài học
Nút "no response" → xem Response của request lỗi trong F12 Network. Không mở URL WebMethod ở tab mới: GET chạy `Page_Load` và ra lỗi khác (`QueryString["companyId"]` null).
