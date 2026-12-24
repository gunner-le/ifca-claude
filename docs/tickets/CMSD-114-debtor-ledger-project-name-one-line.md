# CMSD-114 — Rental > AR Reporting > Debtor Ledger Report: Project Name hiện trên 1 dòng

- Client: CMSD
- Report: `Sys_Report` **401** (Rental, EN), RDL `MC_DebtorInforTotalTwo`, view `view_Report_DebtorLedgerReport`. Cùng RDL: 101 (Rental), 532 và 66 (MCorp) → sửa 1 lần đổi cả 4 report.
- Ngày: 2026-12-23

## 1. Yêu cầu
Phần đầu nhóm debtor, tên project dài (`RIVERVALE CONDOMINIUM`) xuống 2 dòng; consultant muốn 1 dòng như Name / Unit No. Số liệu không bị báo sai.

## 2. Root cause (đã xác nhận trên RDL của CMSD)
Textbox `PropertyName` chỉ chiếm 1 cột (2.2 cm), trong khi `DebtorName` và `Textbox120` (Unit No) có `ColSpan` 5 (11.3 cm). `CanGrow = true` nên chữ dài tự xuống dòng.

## 3. Fix (chỉ RDL, không đụng view / config)
Dòng Project của tablix `table1`:
- Sau `</Textbox>` của `PropertyName`: thêm `<ColSpan>5</ColSpan>`.
- 4 ô trống bên phải (`Textbox52`, `Textbox53`, `Textbox54`, `Textbox57`) thay bằng `<TablixCell />`.

Tên dài hơn 11.3 cm vẫn xuống dòng, giống Name.

## 4. Test
- Đã kiểm XML, ColSpan và diff với `_ORIG`: chỉ đổi dòng Project.
- 2026-12-23 Gunner update RDL lên Train; 2026-12-24 Gunner xác nhận Train OK (tên project trên 1 dòng). Chờ consultant test, chưa lên Live.

## TFS Live
TFS Live: so `MC_DebtorInforTotalTwo.rdl` ngày 2026-12-23, mức B (dòng Project / Name / Unit No) → bản chuẩn (`Dev\BRANCHES\NET4.0_REL\Reports` = `Rel\IFCA.NET 4.0\Source\Reports`) **cũng còn lỗi này, chưa sửa** (Gunner chọn chỉ commit gói e-invoice CMSD). Bản chuẩn khác bản CMSD: có Due Date thay cho Reference No, thêm Debtor Type và Debtor Type Total, cần cột `DueDate` / `DebtorTypeString` trong view → không đè lẫn nhau.

Client khác gặp lỗi này: sửa cùng chỗ; trên bản chuẩn 4 ô trống là `Textbox52`, `Textbox53`, `Textbox22`, `Textbox57`.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_REL/E-Invoice Client Deployment/CMSD/Deployment Package/Reports` | 100364 | 2026-12-23 | `MC_DebtorInforTotalTwo.rdl` (file mới, bản CMSD đã sửa) | thư mục `Reports` mới trong gói e-invoice CMSD |
| `$/Property/Rel/IFCA.NET 4.0/E-Invoice Client Deployment/CMSD/Deployment Package/Reports` | 100364 | 2026-12-23 | `MC_DebtorInforTotalTwo.rdl` (cùng file) | 1 changeset cho cả Dev + Rel |

## Bài học
- RDL/SP bản CMSD khác bản chuẩn → commit vào gói e-invoice CMSD (giống CMSD-152), xem gói này trước khi check out bản chuẩn.

## Note Jira
**Tech:** Root Cause: In the report file `MC_DebtorInforTotalTwo.rdl` (Sys_Report 401), the Project Name cell used only one column (2.2 cm), while Name and Unit No use five columns, so a long project name wrapped to a second line. Fix: I merged the Project Name cell across five columns, same as Name and Unit No. No change to the view, the data or the report setup. The CMSD version of this report is different from the TFS standard, so I committed it to the CMSD e-invoice package: TFS changeset 100364, `E-Invoice Client Deployment/CMSD/Deployment Package/Reports/MC_DebtorInforTotalTwo.rdl` in both `Dev/BRANCHES/NET4.0_REL` and `Rel/IFCA.NET 4.0`. Status: Fixed on Train and tested OK. Not on Live yet.

**Non-tech:** Root Cause: The space for the Project Name on the Debtor Ledger Report was too narrow, so a long name went to a second line. Fix: I made the Project Name space wider, same as Name and Unit No. The amounts are not changed (TFS changeset 100364). Status: Fixed on Train and tested OK. Please run the Debtor Ledger Report again on Train and check. I will update Live after you confirm.
