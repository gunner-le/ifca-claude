# LKHS-340 — AR GIRO Status Report (sub-task LKHS-271)

- **Client:** LKHS (nhánh TFS SG, sửa thẳng standard, không hậu tố). Jira cha: LKHS-271 (GIRO DBS) — xem `docs/lkhs-271/00-HANDOFF-LKHS-271.md`.
- **Menu:** Cash Management > Cashiering Report (Report Navigator: Standard Report > Cash Management > Cashiering) — Valerie/Gunner chốt.
- **Layout:** spec Excel mục 8 "Cash Mgmt > Reporting > AR GIRO Status Report" (header batch: GIRO Filename / Processing Date / Payment Date / GIRO File Status; chi tiết 15 cột tới từng bill).
- **DB local:** `LKHS_Train`.

## Deliverable (`work\LKHS-340\`)
| File | Loại | Ghi chú |
|---|---|---|
| `Views\View_CB_GIROStatusReport.sql` | Mới | ReadTable + nguồn data. 1 dòng = 1 bill (`AR_Allocation` → `AR_Trx`) của phiếu GIRO trong batch (`CB_ReceiptGroup` → `CB_ReceiptGroupDetail` → `CB_Receipt`) |
| `Update Script\UpdateScript_CB_GIROStatusReport.sql` | Mới | `Sys_Report` CBGIRO01 (Cashiering / `RPT_Type_Cash_Report`), `Sys_ReportDefine` template 61/80/81 (Order = MAX+1), 8 `Sys_ReportFilter`, CF_String (tên report, label, 10 giá trị dropdown) |
| `CB_GIROStatusReport.rdl` | Mới | SSRS, khung từ `CB_DocumentStatusReport`; A4 ngang; group theo batch + Total |

Thứ tự deploy: view → UpdateScript → upload RDL lên SSRS (data source `PropertyNetMaster` trỏ đúng DB). Prerequisite: script GIRO của LKHS-320/325 (`CB_Receipt` GIRO columns, `CB_ReceiptGroup*`).

## Quyết định
- Processing Date = `CB_ReceiptGroup.CreateDate`; Payment Date = `CB_ReceiptGroup.DocumentDate` (D08 popup batch) — cả 2 date-only. Không phải Payment Date bước 6 trên phiếu.
- Phiếu Failed/Cancel: vẫn hiện bill (lấy allocation đã Inactive của chính phiếu). Batch Reset (detail Cancel) → Return Status = Cancel.
- Dataset query thẳng view + `@QueryCriteria` (như CBDoc01), không SP. Processing Date `FldNeed=Y` để criteria không rỗng.
- Batch No / Debtor A/c: 1 ô text (`FldRange 0`, LIKE). Dropdown Module / Status dùng `dbo.GetString2` + CF_String (RefDataSource bị lowercase). FldName `ReceiptModule` (tránh `Module` — bug SWIBRACO-681).

## Test
- 25/11 LKHS_Train: report ra đúng batch 00001 (OR, 1 bill 1,500.00, Success), criteria thực tế `ProcessingDate>='2026/06/25'  AND ProcessingDate<='2026/11/25'`.
- Còn: batch có phiếu Failed / Cancel, batch Reset, nhiều batch + module, từng filter (Bank Account dropdown), đối chiếu Total với Batch Listing.

## Bài học
- Lỗi import RDL "RepeatOnNewPage" — static member cạnh `Details` không được RepeatOnNewPage=true.
- "Invalid object name" khi preview = data source SSRS trỏ DB khác.
- Chi tiết chung đã ghi `ifca-domain-reference.md` mục "Khai báo report MỚI".

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
