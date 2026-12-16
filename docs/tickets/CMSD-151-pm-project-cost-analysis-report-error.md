# CMSD-151 — PM > Report > Project Cost Analysis: `Query execution failed for dataset 'ProjectCostAnalyse'`

- Client: CMSD (bug trên `CMSD_UAT`, tái hiện local `CMSD_Train`)
- Report: `Sys_Report` **EN302**, RDL `PM_ProjectCostAnalyse`, ReadTable `VIEW_PM_ProjectCostAnalyse`, dataset `ProjectCostAnalyse` → SP `dbo.PMProjectCostAnalyse`
- Ngày: 2026-12-16

## 1. Bối cảnh
Project Management > Project Reports > Project Cost Analysis, Preview báo `rsProcessingAborted / Query execution failed for dataset 'ProjectCostAnalyse'`. SSRS không trả câu lỗi SQL (log SSRS local không đọc được). RDL client: `exec dbo.[PMProjectCostAnalyse] @CompanyID ,@QueryCriteria`.

## 2. Root cause (đã xác nhận trên local: data + SP + RDL, test OK sau fix)
1. **Lệch deploy SP/RDL so với TFS Live.** SP trên DB client là bản 2021-12-27, 2 tham số (`@CompanyID, @QueryCriteria`). TFS Live `Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\PMProjectCostAnalyse.sql` có thêm `@AppCode` (PM.Property / PM.Construction), parse `TransactionDate<=`, GROUP BY/SUM, join `ProjectTypeID`, `View_PM_ScheduleVersion`, fix `mcsb-32`, `TWCB-525`, `KLK-219`. RDL TFS `Rel\IFCA.NET 4.0\Source\Reports\PM_ProjectCostAnalyse.rdl` gọi 3 tham số → dùng RDL TFS với SP cũ báo `Procedure or function PMProjectCostAnalyse has too many arguments specified`.
2. **Config filter sai tên field.** `Sys_ReportFilter` EN302 dòng ngày có `FldName = DocumentDate` (NameStringCode vẫn `Sys.ReportFilter_302_TransactionDate`, label "Transaction Date"), trong khi chuẩn TFS (`Update Script/PM/2010-08-25/SPS-1876_zyf.sql`) là `TransactionDate`. SP (cả cũ lẫn TFS) hardcode `@DetailType = 'TransactionDate'`, chỉ cắt điều kiện TransactionDate khỏi `@QueryCriteria` → `DocumentDate='...'` còn nguyên, bị nối vào `SELECT ... FROM #tempproject WHERE ...` → `Invalid column name 'DOCUMENTDATE'`.
3. Điều kiện đã lưu trên lưới Project Reports giữ FldName cũ → sau khi sửa config phải tạo lại điều kiện (Filter Criteria).

## 3. Fix (không sửa code, không commit TFS mới)
Thứ tự áp:
1. Chạy SP TFS Live: `Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\PMProjectCostAnalyse.sql`
2. Upload RDL TFS Live: `Rel\IFCA.NET 4.0\Source\Reports\PM_ProjectCostAnalyse.rdl` (phải đi CÙNG SP — RDL 3 tham số)
3. Patch config:
```sql
UPDATE Sys_ReportFilter SET FldName = 'TransactionDate' /*DocumentDate*/ WHERE ReportNo = 'EN302' AND FldName = 'DocumentDate' -- CMSD-151
```
(local `CMSD_Train`: ReportFilterID 8805)
4. Xoá điều kiện cũ của report, chọn lại Filter Criteria rồi Preview.

## 4. Test
- Local `CMSD_Train` (CompanyID 5): sau 3 bước + tạo lại filter → report chạy OK.
- Gunner đã update UAT (`CMSD_UAT`) 2026-12-16, consultant test OK → ĐÓNG 2026-12-16.
- Lỗi chung cho mọi môi trường CMSD (Train / UAT / Live): áp cùng gói (SP + RDL TFS Live + patch `Sys_ReportFilter` theo business key) rồi tạo lại điều kiện đã lưu.

## TFS Live
TFS Live: so `PMProjectCostAnalyse` (SP) + `PM_ProjectCostAnalyse.rdl` ngày 2026-12-16, mức B → TFS có bản mới hơn (client chưa deploy) → lấy nguyên bản TFS.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | 2026-12-16 | SP `PMProjectCostAnalyse`, RDL `PM_ProjectCostAnalyse.rdl`, `Sys_ReportFilter` EN302 | SP + RDL lấy nguyên từ `$/Property/Rel/IFCA.NET 4.0/Source`; filter là data config riêng CMSD |

## Bài học
- Lỗi SSRS `Query execution failed` không có câu lỗi SQL → lấy criteria thật ở `ReportPrint\Log\<ReportFileName>.txt` rồi EXEC SP trong SSMS, hoặc Extended Events `error_reported` + `rpc_completed`.
- Report dùng SP + `@QueryCriteria`: `Sys_ReportFilter.FldName` của field ngày phải khớp đúng tên SP parse (`@DetailType`), nếu không điều kiện ngày bị nối thô vào WHERE bảng tạm → `Invalid column name`.
- RDL và SP của report phải deploy theo cặp (số tham số).

## Note Jira
**Tech:** Root Cause: The report used an outdated stored procedure `PMProjectCostAnalyse` (2021 version, 2 parameters), not in sync with the TFS Live version (adds `@AppCode` and fixes mcsb-32, TWCB-525, KLK-219). In addition, the date filter of report EN302 in `Sys_ReportFilter` was set to `DocumentDate`, but the SP only handles `TransactionDate`, so the date condition was passed into the final query and caused "Invalid column name 'DOCUMENTDATE'". Fix: No new TFS commit. I ran SP `PMProjectCostAnalyse` and uploaded RDL `PM_ProjectCostAnalyse.rdl` from TFS `$/Property/Rel/IFCA.NET 4.0/Source` (`Database Definition/Stored Procedures/PMProjectCostAnalyse.sql`, `Reports/PM_ProjectCostAnalyse.rdl`), and updated `Sys_ReportFilter` (ReportNo EN302) FldName from `DocumentDate` to `TransactionDate`. Status: Applied on UAT and tested OK. The same issue applies to all CMSD environments (Train/UAT/Live) and uses the same fix. After the fix, delete the old saved condition, select the filter again, then preview.

**Non-tech:** Root Cause: The Project Cost Analysis report on this environment was using an old version of the report logic, and its date filter was set up with the wrong field name, so the report could not run. Fix: I updated the report and its logic to the latest standard version and corrected the date filter setup. Status: Fixed on UAT and tested OK. The same issue and fix apply to all CMSD environments. After the fix, please remove the old saved condition in Project Reports, select the filter again (Transaction Date, Project), and preview the report.
