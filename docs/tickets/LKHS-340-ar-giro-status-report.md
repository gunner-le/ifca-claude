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

## Feedback consultant 2026-12-08
1. Header batch thêm dòng 2: Reference No, Purpose Code, Created By, Create Date — cùng nguồn màn GIRO Batch Reset / Import (`View_CB_ReceiptGroup_GIRO`). View thêm `ReferenceNo`, `PurposeCode`, `CreatedBy`, `CreateDate` (marker `LKHS-340 feedback 08/12`). Create Date luôn trùng Processing Date (cùng `CB_ReceiptGroup.CreateDate`), Gunner đồng ý hiện cả hai.
2. Bỏ dòng "No. of Record Selected"; dòng Total từng batch thêm "Total No Debtor" = `CountDistinct(DebtorID)` trên các dòng đang hiện (theo filter).
3. Thêm dòng trống 0.6cm sau dòng Total mỗi batch (chỉ RDL).
- Deploy: view → upload RDL; không chạy lại UpdateScript. Mục 1, 2 đã chạy trên Train 08/12 (Paya Lebar Square: nhiều batch, Cancel / Failed vẫn hiện bill + Reason). Mục 3 chưa có xác nhận trên Train.
- 2026-12-10: consultant verified OK #1 & #2.

## Feedback consultant 2026-12-10
- Sort batch: GIRO Batch No (desc) → Payment Date (desc) → Reference No (asc) — CS Dev SG 100065. Chỉ đổi `SortExpressions` của group `BatchGroup` trong RDL (v7); dòng chi tiết trong batch giữ thứ tự dataset. Batch No là chuỗi → sort theo ký tự (vd `S36/CB/RP/26-0001` đứng trước `00005`). Chờ consultant.
- Report ra 0 dòng ở Prodev Pte Ltd (07/12) = công ty đó chưa có batch GIRO, không phải lỗi. Data test trên Train: Paya Lebar Square (195), Glopeak (201), LOW KENG HUAT (182).

## Feedback consultant 2026-12-09 (ảnh `GIRO Import.png` của LKHS-325, "to sync as entry")
- Cột GIRO Return Status hiện "Exported" cho batch chưa import → để trống giống màn GIRO Batch Pre-Check (LKHS-325 item 11). View: `CASE ... WHEN r.GIRORecordStatus IN ('Generated','Exported') THEN ''` (marker `LKHS-340 feedback 09/12`); Success / Failed / Cancel giữ nguyên. UpdateScript: dropdown filter GIRO Return Status chỉ còn Success / Failed / Cancel (batch chưa import → lọc GIRO File Status = Exported); CF_String giữ. RDL không đổi.
- Test OK local 10/12. CS Dev SG 100066. Train: chạy view + UpdateScript (re-runnable), không upload RDL — nằm trong gói `work\LKHS-271\update\2026-12-10`, chưa lên Train.

## Feedback consultant 2026-12-11 (Valerie) — bỏ thay đổi 09/12
- Chưa import → GIRO Return Status = **Exported** (khớp GIRO File Status; để trống thì report phải thêm trạng thái trống). Màn GIRO Batch Pre-Check (LKHS-325 #11) cũng hiện Exported. View về lại logic trước 100066 (+1 dòng comment lý do), UpdateScript = bản trước 100066 (filter có lại Generated / Exported). Bài học: "to sync as entry" lần trước mình tự suy ra là để trống — chữ mơ hồ trên ảnh thì hỏi lại consultant trước khi sửa.
- CS Dev SG 100082 (chung LKHS-325), đã update Train 11/12. **14/12 consultant verified OK #11 & #12**, chờ phản hồi tiếp.

## Feedback consultant 2026-12-14 (T3.png)
- #3 sort batch: verified OK.
- #4 Batch bị Reset: GIRO Return Status = **Generated** (khớp pop-up Reset: phiếu về Generated — spec `SPEC_GIRO_Batch_v01.01.md` Reset), không còn Cancel. View: `CASE WHEN gd.RecordStatus = 'Cancel' THEN 'Generated'` (marker `LKHS-340 feedback 14/12`). GIRO File Status của batch vẫn Cancel; phiếu GIRO Cancel thật vẫn Cancel.
- #5 Sort dòng chi tiết trong batch: Receipt Date → Receipt No → Document Date → Document No (tăng dần), thêm `SortExpressions` cho group `Details` trong RDL (v8). Sort batch giữ như #3.
- `gd.RecordStatus = 'Cancel'` chỉ xảy ra khi Reset (dòng phiếu bị gỡ khỏi batch); nút GIRO Cancel chỉ dùng cho phiếu Generated chưa vào batch nên không tạo dòng `gd`. Không lấy `r.GIRORecordStatus` cho batch đã Reset vì phiếu có thể đã vào batch mới (Exported/Success…).
- CS Dev SG 100110 (Claude check out bằng TF.exe qua tab Terminal; `tf get /noprompt` lỗi TF30063, checkout chạy được sau khi Gunner đăng nhập). Deploy Train: chạy view + upload RDL, không chạy UpdateScript. **14/12 consultant verified OK #4 & #5.**

## Bài học
- Lỗi import RDL "RepeatOnNewPage" — static member cạnh `Details` không được RepeatOnNewPage=true.
- "Invalid object name" khi preview = data source SSRS trỏ DB khác.
- Chi tiết chung đã ghi `ifca-domain-reference.md` mục "Khai báo report MỚI".

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_SG` | chưa có số | 2026-12-07 | `Data Definition/Views/View_CB_GIROStatusReport.sql`, `Data Definition/Update Script/LKHS-340/UpdateScript_CB_GIROStatusReport.sql`, `Reports/CB_GIROStatusReport.rdl` | Bản đầu (3 file mới) |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100007 | 2026-12-08 | `Data Definition/Views/View_CB_GIROStatusReport.sql`, `Reports/CB_GIROStatusReport.rdl` | Feedback 08/12: header + Total No Debtor |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100013 | 2026-12-08 | `Reports/CB_GIROStatusReport.rdl` | Feedback 08/12: dòng trống giữa các batch |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100065 | 2026-12-10 | `Reports/CB_GIROStatusReport.rdl` | Feedback 10/12: sort batch GroupNo desc, PaymentDate desc, ReferenceNo |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100066 | 2026-12-10 | `Data Definition/Views/View_CB_GIROStatusReport.sql`, `Data Definition/Update Script/LKHS-340/UpdateScript_CB_GIROStatusReport.sql` | Feedback 09/12: GIRO Return Status trống khi chưa import, filter chỉ Success/Failed/Cancel |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100082 | 2026-12-11 | `PropertyNet/CashFlow/ARGIROBatchPreCheck.aspx.cs`, `Data Definition/Update Script/LKHS-325/LKHS-325_03_Config_CB_GIROBatchImport.sql`, `Data Definition/Views/View_CB_GIROStatusReport.sql`, `Data Definition/Update Script/LKHS-340/UpdateScript_CB_GIROStatusReport.sql` | Changeset chung LKHS-325 #11/#12 + LKHS-340 (Valerie 11/12): chưa import hoặc file DBS lỗi → GIRO Return Status = Exported (khớp GIRO File Status), không Return Reason / Success / Failed; report về lại Exported, filter có lại Generated / Exported (bỏ 100066). Gói `update\2026-12-11`, đã update Train 11/12, chờ consultant |
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100110 | 2026-12-14 | `Data Definition/Views/View_CB_GIROStatusReport.sql`, `Reports/CB_GIROStatusReport.rdl` | Feedback 14/12: #4 batch Reset → GIRO Return Status Generated, #5 sort chi tiết Receipt Date / Receipt No / Document Date / Document No |
