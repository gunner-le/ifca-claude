# CMSD-153 — PM > Report > Project Cost Summary: Amount không khớp Cplus (gồm mã Revenue)

- Client: CMSD (data UAT, SPD CompanyID 16, As At 30/09/2026). SP so bằng bản `CMSD_Train` local.
- Report: Project Cost Summary **EN325** (RDL `PM_ProjectCostSummary`, `EXEC Pro_PM_RPTProjectCostSummary @CompanyID,@AsAtDate,@QueryCriteria`, ReadTable `VIEW_PM_ProjectCostSummary_rpt`); Project Cost Analysis **EN302** (`PMProjectCostAnalyse`); Project Cost Code Analysis by WBS **ENrpt19** (`pro_PM_RPTProjectCostAnalysisByActivity`).
- Ngày: 2026-12-16 → 2026-12-17. File consultant: `work\CMSD-153\PM_ProjectCostSummary.xlsx` (sheet IFCA.net, Cplus, ledger P002-PH1/P007/P008), `SDP PM_ProjectCostAnalysisByActivity.xlsx`.

## 1. Bối cảnh
Consultant so Total Amount của 3 report với số Cplus (hệ thống cũ, sheet `Cplus`: `todate_amt`) → lệch ở P002-PH1, P007, P008. Project Ledger Report lọc `CODETYPE='COST'` thì khớp Cplus ("Tally with Cplus").

## 2. Root cause (đã xác nhận: data Excel + `PM_AccountCode` + code SP)
- Lệch đúng bằng mã `PB0001 PROGRESS BILLING` (`CodeType = 'Revenue'`, `IsProgressive = Y`; 5 dòng: chung + 4 ProjectType):
  - P002-PH1: 49,189,159.91 vs Cplus 24,648,259.91 → 24,540,900.00
  - P007: 77,766,652.94 vs 32,648,177.94 → 45,118,475.00
  - P008: 18,513,874.70 vs 19,431,424.70 → -917,550.00
  - Project không có PB0001 → khớp. So từng cost code WBS report vs ledger Cost: chỉ PB0001 thừa.
- Cả 3 SP lấy ledger `ac.CodeType in ('Cost','Revenue','Memorandum')` — **thiết kế chuẩn**, TFS Live cũng vậy.
- Total Amount nhân dấu `dbo.PMGetCodeDirect` (Cost → D ×1, Revenue → C ×-1): Revenue ghi Có thành số dương → **cộng** vào cost. EN325 bản TFS Live đã comment bỏ phép nhân (Revenue thành âm → trừ ra) — vẫn không khớp Cplus.

## 3. So TFS Live (2026-12-16, mức A/B, bản `CMSD_Train`)
- `PMProjectCostAnalyse`: giống TFS Live (đã chạy ở CMSD-151).
- `pro_PM_RPTProjectCostAnalysisByActivity`: giống gói e-invoice CMSD (CS 100188) trừ dòng CMSD-152 (Train chưa chạy fix 152); khác TFS chuẩn (nhánh code khác). Cả 2 bản có sẵn đoạn đọc `CODETYPE` từ `@QueryCriteria` → lọc được bằng filter.
- `Pro_PM_RPTProjectCostSummary`: khác TFS 2 chỗ — (1) Train nhân TodateAmount với dấu `PMGetCodeDirect`, TFS comment bỏ; (2) Commited TFS thêm RefTable `PM_Subcontract`, `PM_SubcontractVO`. Không ảnh hưởng kết luận.

## 4. Kết quả
- Gửi consultant giải thích + hỏi khách có cần chỉ Cost không. Consultant (2026-12-17): "IFCA.net reports include all category code - revenue, cost and memorandum, while CPlus solely for category cost" → **JIRA Closed**. Không sửa code, không patch.
- Nếu sau này khách muốn chỉ Cost: (a) thêm filter Code Type (ENrpt19 hỗ trợ sẵn trong SP; EN325/EN302 phải sửa SP), hoặc (b) sửa SP riêng CMSD — cần Stanley chốt.

## 5. Bài học
- Report cost lệch hệ thống cũ → so theo từng cost code giữa report và Project Ledger Report (filter CodeType) trước; lệch đúng 1 mã → kiểm `CodeType` mã đó.
- Report PM chuẩn tính cả Revenue/Memorandum vào Total Amount — không phải bug.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | 2026-12-17 | — | Thiết kế chuẩn, consultant close Jira, không sửa |

## Note Jira
**Tech:** Root Cause: The 3 reports (Project Cost Summary EN325 `Pro_PM_RPTProjectCostSummary`, Project Cost Analysis EN302 `PMProjectCostAnalyse`, Project Cost Code Analysis by WBS ENrpt19 `pro_PM_RPTProjectCostAnalysisByActivity`) take project ledger amounts for all code types (Cost, Revenue, Memorandum), which is the standard design (same in TFS Rel 4.0). Cplus and the Project Ledger Report filtered by Code Type = Cost only include cost codes, so the difference equals revenue code PB0001 PROGRESS BILLING (P002-PH1 24,540,900.00; P007 45,118,475.00; P008 -917,550.00). Fix: none, no new TFS commit, no server file changed. Status: Explained to consultant, confirmed as standard behaviour, Jira closed.

**Non-tech:** Root Cause: These 3 IFCA reports show cost, revenue and memorandum codes together in Total Amount, while Cplus shows cost codes only. The difference is the Progress Billing (PB0001) amount. Fix: No change needed; this is how the reports are designed. Status: Confirmed by consultant, closed.
