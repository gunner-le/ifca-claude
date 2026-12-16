# CMSD-152 — PM > Report > Project Cost Analysis By WBS: report trống

- Client: CMSD (bug trên `CMSD_UAT`, SPD CompanyID 16; local chỉ có `CMSD_Train`, không có data SPD)
- Report: `Sys_Report` **ENrpt19** (ApplicationCode `Cost`), RDL `PM_ProjectCostAnalysisByActivity`, ReadTable `VIEW_PM_ProjectCostAnalysisByActivity`
- Dataset RDL (TFS Live): `EXEC pro_PM_RPTProjectCostAnalysisByActivity @CompanyID,'TransactionDate',@QueryCriteria`
- Ngày: 2026-12-16

## 1. Bối cảnh
Consultant chạy Project Cost Analysis By WBS cho công ty SPD với `TransactionDate<='2026/09/30'` → `No. of Record Selected: 0`, không lỗi. Project ví dụ: P003 "40 ACRES LAND AT LOT 3140 & 4059" (Workplan Approved WBS 1.0, Budget 0).

## 2. Root cause (đã xác nhận: data UAT + code SP client)
- SP client `pro_PM_RPTProjectCostAnalysisByActivity` (DB, modify 2021-12-27, dòng có `JBSYSB-458` / `JBSYSB-737`) lấy project qua CTE `GetChildProject` rồi lọc `WHERE pm.ParentID IS NOT NULL` trong subquery `a` → **chỉ project con**.
- Data UAT: cả 31 project SPD là project gốc (`ParentID NULL`), đều có `PM_ProjectLedger` theo WBS (P003: 4 dòng), 0 BOQ Approved → SP loại hết → report trống. Không phải lỗi data/config.
- Bản client cùng dòng với TFS `Rel\IFCA.NET 3.0\Source` + gói e-invoice Ibraco (đều có ParentID IS NOT NULL). TFS Live `Rel\IFCA.NET 4.0\Source` (Mct-838, KLK-219/544) dùng `View_PM_Project`, không lọc ParentID, nhưng KHÔNG có JBSYSB-458/737 và cách tính version/Revised Budget/Balance khác (Revised Budget cứng VersionNo=1, mặc định version 0–999 group theo version, Balance=0 khi có BOQ — đọc code, chưa chạy) → không lấy nguyên bản TFS.

## 3. Fix (sửa tối thiểu SP client, không commit TFS)
SP `pro_PM_RPTProjectCostAnalysisByActivity`, trong khối `EXEC(...)`, subquery `a` ngay trước `) AS a` — thay:
```sql
	WHERE pm.ParentID IS NOT NULL	
```
bằng:
```sql
	--WHERE pm.ParentID IS NOT NULL -- CMSD-152: include root projects (CMSD projects have no parent project)
```
Sửa thẳng (không clone `_CMSD`): SP client vốn đã khác chuẩn; nếu sau này bị deploy đè bằng TFS 4.0 thì bản đó cũng lấy project gốc.

**Train / Live thêm 1 patch config** (UAT đã đúng sẵn): `Sys_ReportFilter` ENrpt19 dòng ngày có `FldName = DocumentDate` (NameStringCode `Sys.ReportFilter_ENrpt19_TransactionDate`), RDL truyền `@DetailType='TransactionDate'` → SP không cắt được điều kiện ngày (cùng pattern CMSD-151). Train: ReportFilterID 8995 (Active) + 8542 (Inactive).
```sql
UPDATE Sys_ReportFilter SET FldName = 'TransactionDate' /*DocumentDate*/ WHERE ReportNo = 'ENrpt19' AND FldName = 'DocumentDate' -- CMSD-152
```
Sau patch: xoá điều kiện đã lưu của report, chọn lại Filter Criteria rồi Preview. Live: kiểm FldName trước khi chạy.

## 4. Test
- UAT 2026-12-16: ALTER SP xong, `EXEC ... 16,'TransactionDate','TransactionDate<=''2026/09/30'''` và Preview ra dữ liệu (Gunner xác nhận).
- Kiểm rủi ro cấu trúc cha/con: query project gốc vừa có project con vừa có ledger riêng → 0 dòng → fix không làm ra thừa dòng ở công ty khác.
- UI UAT (ENrpt19, SPD, As At 30/09/2026): ra 14 trang. Đối chiếu P001 (ProjectID 202) với `PM_ProjectLedger` Actual ≤ 2026-09-30 theo AccountCode: khớp từng dòng, tổng 4,602,656.18 = Total For Project. Các dòng toàn 0 = account có ledger nhưng Debit/Credit bù trừ về 0 (không có phát sinh sau As At) — hành vi sẵn có của SP. Header "Project No:" trống với project gốc (RDL nhóm theo parent project) — chỉ hiển thị.
- Consultant từng báo "still empty" sau fix: ảnh là report **EN302 Project Cost Analysis** (CMSD-151), không phải ENrpt19.
- ĐÓNG 2026-12-16 (Gunner xác nhận xong). Train / Live: chạy SP từ gói e-invoice CMSD (CS 100188) + patch `Sys_ReportFilter` ENrpt19 nếu FldName còn `DocumentDate`.

## TFS Live
TFS Live: so `pro_PM_RPTProjectCostAnalysisByActivity` ngày 2026-12-16, mức B (đoạn ParentID + khối tính toán) → TFS 4.0 khác dòng (không ParentID, không JBSYSB-458/737); client cùng dòng `Rel\IFCA.NET 3.0` / Ibraco → sửa riêng client, không lấy TFS.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_REL/E-Invoice Client Deployment/CMSD/Deployment Package/Database/Stored Procedures` | 100188 | 2026-12-16 | `pro_PM_RPTProjectCostAnalysisByActivity.sql` (file mới, SP bản UAT + dòng CMSD-152) | thư mục `Stored Procedures` mới trong gói e-invoice CMSD |
| `$/Property/Rel/IFCA.NET 4.0/E-Invoice Client Deployment/CMSD/Deployment Package/Database/Stored Procedures` | 100188 | 2026-12-16 | `pro_PM_RPTProjectCostAnalysisByActivity.sql` (cùng file) | 1 changeset cho cả Dev + Rel |
| — | không commit | 2026-12-16 | `Sys_ReportFilter` ENrpt19 FldName (Train/Live) | data config, chạy tay từng môi trường |

## Bài học
- Report trống không lỗi: đọc nguồn dòng của SP (UNION BOQ + ProjectLedger) và các điều kiện cấu trúc (`ParentID IS NOT NULL`) trước khi kết luận "không có data".
- SP client có thể là dòng customize khác TFS 4.0 (JBSYSB/Ibraco/3.0) → so cả các bản TFS cùng tên (`find -iname`, file UTF-16 phải `iconv`) để biết bản client lấy từ đâu; không đè bản TFS 4.0 khi mất logic customize.
- Cùng pattern CMSD-151: `Sys_ReportFilter.FldName` ngày (`DocumentDate`) ≠ `@DetailType` RDL truyền (`TransactionDate`).

## Note Jira
**Tech:** Root Cause: The stored procedure `pro_PM_RPTProjectCostAnalysisByActivity` on the CMSD database only included child projects (`WHERE pm.ParentID IS NOT NULL`). All projects of company SPD are top-level projects (no parent), so the report returned no records even though they have project ledger entries by WBS. Fix: I commented out the line `WHERE pm.ParentID IS NOT NULL` in the project subquery (marker CMSD-152); no other logic changed. The CMSD version of this SP is a customized version (different from the TFS Rel 4.0 standard), so I committed it to the CMSD e-invoice package: TFS changeset 100188, `E-Invoice Client Deployment/CMSD/Deployment Package/Database/Stored Procedures/pro_PM_RPTProjectCostAnalysisByActivity.sql` in both `Dev/BRANCHES/NET4.0_REL` and `Rel/IFCA.NET 4.0`. For Train/Live: run this SP script, and update `Sys_ReportFilter` (ReportNo ENrpt19) FldName from `DocumentDate` to `TransactionDate` (already correct on UAT), then re-select the filter. Status: Applied on UAT and tested OK (P001 totals match the project ledger, 4,602,656.18); pending consultant confirmation.

**Non-tech:** Root Cause: The Project Cost Analysis By WBS report only showed sub-projects. All projects under SAMALAJU PROPERTIES are main projects without sub-projects, so the report was empty. Fix: I updated the report logic so that main projects are also included; the amount calculation is not changed (TFS changeset 100188). Status: Fixed on UAT and tested OK. Please test "Project Cost Analysis By WBS" again on UAT (company SPD, Transaction Date). Budget columns show 0 because SPD projects have no approved budget yet.
