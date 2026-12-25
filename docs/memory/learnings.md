# Gotcha IFCA ERP.NET đã học được (từ bộ nhớ claude.ai)

## Customization policy

- LKHS và TH_LIVE: fix trực tiếp trên Standard code/view — KHÔNG clone hậu tố client (policy của Stanley).
- Client khác: luôn clone view/SP/page với hậu tố client để tách khỏi update Standard.
- Copy trang ASP.NET: tên class phải khớp ở cả `Inherits` của `.aspx` và khai báo class trong `.aspx.cs` (`FolderName_PageName`).

## Chuẩn patch data

- Luôn kiểm tra lại trước khi đề xuất patch — verify bằng query bổ sung.
- Patch đơn giản: ghi giá trị cũ inline, vd `UPDATE t SET col=newval -- oldval WHERE id=x`.
- Patch phức tạp: sinh `UpdateScript` + `RevertScript` dạng cột chuỗi trong 1 `SELECT`.
- WHERE: ưu tiên business key (GRNNo, DocumentNo) hơn ID khi không mơ hồ.
- Có FK thì ưu tiên delete+reinsert thay vì chuỗi UPDATE phức tạp.
- Script patch idempotent: không lọc `WHERE col=OLDvalue` nếu script anh em có thể đã patch trước — lọc bằng so sánh với giá trị đích đúng.
- `PM_ProjectLedger` có trigger `TGR_ProjectLedger_InsertUpdate` tự tính lại `CodeDirect` qua `dbo.PMGetCodeDirect()` mỗi INSERT/UPDATE — không patch `CodeDirect` trực tiếp; patch `CreditAmount`/`BaseDebitAmount`... để trigger tự tính.

## Schema gotcha

- `Sys_Report` cột thật: `ReportNo`, `ApplicationCode`, `ReportNameStringCode` (KHÔNG có cột "ReportName"), `ReportFileName`, `ReadTable`... Luôn query theo `ReportFileName` hoặc `ReportNameStringCode`.
- Trước khi soi logic SP của report, kiểm tra `Sys_Report.ReportFileName` trỏ đúng RDLC (không phải bản `_Test`/nháp). Kiểm tra cả alias cột trùng trong SP cấp cho report.
- `AR_Trx` có trigger INSTEAD OF INSERT (`PREVENT_DUP_INSERT`) với danh sách cột hardcode. Cột thêm vào `AR_Trx` sau khi viết trigger (vd `IsRefundNote`) bị bỏ âm thầm. Triệu chứng: code/SP gửi đúng giá trị (thấy trong Profiler) nhưng cột NULL trong bảng. Fix: thêm cột vào cả `INSERT INTO(...)` và `SELECT(...)` trong trigger. Chẩn đoán: `SELECT name FROM sys.triggers WHERE parent_id=OBJECT_ID('AR_Trx')`.
- PS Invoice Adjustment (`PSAccount/ArAdjustFrame.aspx`): nút Allocation mở `ArAdjustmentEdit.aspx`, nút Edit mở `ArAdjustmentModify.aspx` — sửa 1 trang phải kiểm trang kia. Adjustment Type = `AR_Trx.IsDebit` (`Y` = Debit, `N`/NULL = Credit); CN sinh tự động (LAD) để NULL (JBTNPSB-48).
- Cùng trigger `PREVENT_DUP_INSERT` (kết thúc `SELECT BillID ... = scope_identity()`) làm hỏng LLBLGen `SaveEntity` khi tạo bill AR mới: INSERT thật chạy trong scope trigger → ORM nhận identity NULL → "Specified cast is not valid" (stack chỉ có `throw ex` trong `PMCommonBL.SaveARTrxMod`). Fix nhanh (PALMINGTONPG-4): `ALTER TABLE AR_TRX DISABLE TRIGGER PREVENT_DUP_INSERT`. Kiểm tra cái này đầu tiên với mọi lỗi "cast not valid" khi Save bill AR mới (SUMMERPG-24 cùng triệu chứng).
- `CF_Company` KHÔNG có `CompanyName` — tên nằm ở `CF_Account` (`CF_Company.AccountID` → `CF_Account.Name`). Tìm CompanyID theo tên: `SELECT c.CompanyID, a.Name FROM CF_Company c JOIN CF_Account a ON a.AccountID = c.AccountID WHERE a.Name LIKE '%...%'`.
- `Sys_TabDt` / Form Layout: user tự thêm field qua UI Form Layout, field mới mặc định editable kể cả khi nghiệp vụ cần readonly. Field bỗng editable → kiểm tra `Sys_TabDt` theo `TdtFldName` + `TdtTabNo`, patch `TdtFldEdit=0`. Cột đúng là `TdtFldDescStringCode` (không phải `TdtCaption`/`TdtStringCode`). TabNo thật khi set động: xem tham số URL khi mở màn hình.
- Bẫy tên field: label "Credit Note" trên `MC.AdjustmentEdit` map vào control `id="...TaxInvoice"` (field `TaxInvoice`), KHÔNG phải `IsContra` — `AR_Trx` không có cột `IsContra`. Không tin tên field; xem id control render thật.
- `dbo.GetUnitNo(@DebtorID)` / `GetUnitID(@DebtorID)` trả TẤT CẢ unit của debtor dạng chuỗi phẩy, không phải 1 unit. Dùng làm fallback khi UnitID của bill NULL — gate fallback theo cột ID NULL, không theo cột text hiển thị.
- Quy ước `SaleLoanID=0`: IFCA dùng 0 làm placeholder cho record mới, nên record migration có SaleLoanID=0 xung đột và phải gán lại (`IDENTITY_INSERT` + cập nhật FK).
- `CB_Receipt` dùng chung nhiều module với ID tự tăng độc lập — ID trùng ngẫu nhiên giữa module làm hỏng join (vd `AP_Allocation.RefundID = CB_Receipt.CBReceiptID`) nếu không lọc `ReceiptType`.
- AP > AP Transaction (Invoice/Adjustment/Misc) bảng chính = `AP_Journal` (PK `APJournalID`, `PayableType`, `DocumentNo`, `DocumentDate`, `TransactionDate`, `RefTable`/`RefRecordID`) — KHÔNG phải `AP_Trx`. Void tạo dòng `AP_Journal` thứ 2 (cùng DocumentNo, tiền âm, `RefTable='AP_Journal'`, `RefRecordID`=ID gốc) có thể mang ngày sai (ngày void). Ticket "patch doc date": patch theo `APJournalID`, không theo DocumentNo. Cột ngày nào patch là do consultant quyết — hỏi trước: SWIBRACO-674 patch `DocumentDate` + `TransactionDate`; SWSRIDATAI-495 chỉ `DocumentDate` (TransactionDate giữ vì quyết định kỳ GL). Kiểm tra `GL_VoucherMain WHERE RefTable='AP_Journal' AND RefRecordID IN (...)` xem status/kỳ voucher trước.
- `TransactionDate` của AP Adjustment chỉ được set lúc Approve, không set lúc tạo — join theo khoảng ngày với Adjustment chưa Approve sẽ fail do NULL và âm thầm bị loại khỏi report.

## Clone report và cấu trúc

- Clone report sang field ngày khác: thêm cột mới thật sự xuyên TOÀN BỘ chuỗi SP (DDL bảng tạm, danh sách cột INSERT, SELECT của SP con, bảng staging, GROUP BY, SELECT/ORDER BY ngoài). Giữ `Sys_ReportFilter.FldName` = tên field mới thật cho cả parse `@SDate`/`@EDate` lẫn match `@QueryCriteria`. KHÔNG alias field cũ thành tên mới — ra đúng tên cột nhưng sai data. `@QueryCriteria` được nối thô `WHERE 1=1 AND <criteria>` vào subquery cuối, nên FldName phải khớp cột thật có ở đó, nếu không lỗi "Invalid column name".
- Pattern report Opening+detail (Ledger/Statement): chia data thành bảng tạm CarryForward trước kỳ (gom thành 1 Opening) + MasterTable chi tiết trong kỳ. Chạy từ StartDate rất cũ đẩy gần hết lịch sử vào detail, che lỗi các cột tổng quên cộng CarryForward — bug chỉ lộ với StartDate gần thực tế. Kiểm tra MỌI cột tổng có cộng cả 2 bảng không. `Sum()` RDLC theo field từng dòng không bao giờ gồm CarryForward; fix cần 1 field scalar mới trong SP cộng cả 2 nguồn, RDLC trỏ vào hằng đó.
- Chuỗi report/letter âm thầm loại record thiếu entity tuỳ chọn: chuỗi view lồng nhau mỗi tầng INNER JOIN thêm (Unit, e-Invoice, Property Area…) làm record thiếu entity biến mất ở tầng có INNER JOIN. Debug: trace SQL thật lúc Print (Profiler), test từng view top-down với ID record tới khi 1 view trả 0 dòng. Fix: LEFT JOIN + fallback `ISNULL(x.Field, alt_source.Field)`. Thường phải sửa nhiều tầng.
- `Sys_ReportFilter` FldRange=3 truyền nguyên chuỗi `"Fld>='MM/dd/yyyy' AND Fld<='MM/dd/yyyy'"` vào tham số — SP phải parse và `CONVERT` format 101. ⚠ LKHS-271 (CBGIRO01, 25/11/2026) thấy thực tế `ProcessingDate>='2026/06/25'  AND ProcessingDate<='2026/11/25'` (yyyy/MM/dd) → format có thể khác theo report/version; đọc dòng CRITERIA cuối report trước khi parse.
- Report thiếu/sai record: đọc dòng **CRITERIA đỏ** cuối report trước — đó là `@QueryCriteria` SP nhận thật. SP aging PM/MC (`PMDebtorAgingDetail`...) parse As At bằng `CHARINDEX('<Fld><=', @QueryCriteria)`; không thấy → `@Temp=''` → điều kiện `<= ''` âm thầm loại receipt/allocation mà invoice vẫn hiện. Ô As At phải `FldRange=2` (FldRange=0 trên Date sinh `=`). 2 report chung 1 SP mà 1 đúng 1 sai → so `Sys_ReportFilter` 2 ReportNo trước khi soi SP (LKHS-336).
- Report Summary sai số mà Detail cùng SP đúng (CRITERIA giống) → data đúng, lỗi ở biểu thức RDL: so ô tổng với report anh em đang đúng (bản Doc Date / bản Malaysia). Field âm (vd `UnallocedAmt` của aging PM) phải CỘNG vào Owing (LKHS-337).
- LKHS dùng nhánh TFS SG riêng: fix ở nhánh Malaysia không tự sang SG. Bug report LKHS → so file cùng tên ở `Rel\IFCA.NET 4.0\Source\Reports`; Malaysia đúng thì chỉ port đoạn sửa, KHÔNG đè cả file (RDL SG khác chỗ khác, vd nhãn aging `PM_Company` vs `CF_Company`) (LKHS-337).

## e-Invoice (LHDN/MyInvois)

- Pattern CN/DN lệch: submit CN/DN yêu cầu Original Invoice `EInvoiceStatus='COMPLETED'` trước. Submit khi gốc còn pending → LHDN reject và handler lỗi của IFCA tự Inactive `AR_Allocation` của CN — trông như "CN tự unallocate". Debug: (1) BillID của CN; (2) `AR_Trx.InvoiceID` → BillID invoice gốc; (3) `SELECT * FROM AR_Allocation WHERE AdjustmentID=@CNBillID` tìm dòng Inactive; (4) `SELECT * FROM IRBM_Trx WHERE RefRecordID=@CNBillID AND RefTable='AR_TRX'` xem timestamp `FailedValidationReason` so với (5) `EInvoiceDate` của invoice gốc. Tự hết khi trigger lại sau khi invoice gốc completed.
- Câu hỏi còn mở cho Stanley: có nên chặn Approve CN khi Original Invoice chưa `COMPLETED`?
- Gotcha INNER JOIN IRBM: SP report/letter INNER JOIN `IRBM_DocumentNo_Summary` hoặc `IRBM_Trx` loại nhầm bill chưa có e-Invoice completed — kiểm tra đầu tiên khi SP ra rỗng bất thường cho template in không phải e-Invoice.

## QR code

- Field QR mail-merge Word phải là `{ MERGEBARCODE FieldName QR \s 50 }` KHÔNG có nháy quanh FieldName.
- SP report gộp nhiều dòng bằng `SUM` + `GROUP BY` thường comment bỏ field ID nguồn (như `BillID`) cần cho lookup QR/IRBM vì vướng GROUP BY — fix bằng `MAX()`, không bỏ; NULL ở đó làm hỏng cả chuỗi lookup IRBM_Trx.
- 2 lớp xử lý QR trùng trong SmartClient (`WordLetterProvider.MailMerge()` scan text thủ công + callback `HandleMergeField.FieldMerging`) xung đột. Fix: bỏ phần QR trong `WordLetterProvider.MailMerge()`, chỉ giữ ở `HandleMergeField.FieldMerging`.
- Fallback QR rỗng phải là `" "` (dấu cách), không phải `"DRAFT"`. Regex `GetSwitchValue` cho `\t` cần ít nhất 1 ký tự giữa nháy — `\t ""` không chặn được text.
- SP có thể có 2 cột cùng alias — ADO.NET chỉ giữ cột đầu; triệu chứng là QR hiện cho record không nên có, hoặc quét ra URL placeholder.

## Gotcha query khác

- GL Import Sub-Ledger: `PaymentTypeID`/`ElementCode` route tới class importer qua `GLPaymentImporterFactory`. DLL compile trên server có thể khác source TFS — debug không trúng breakpoint thì dùng dnSpy/ILSpy trên DLL thật của server.
- `clsClientScript`/`RegisterStartupScript`: tag `<%=...%>` KHÔNG render trong `RegisterStartupScript` — dùng `FormatObject` với `{0}`, `{1}`. Control trong `ContentPlaceHolder`: `objPage.Master.FindControl("ListContent")` rồi `.FindControl(controlId)`.
- SOA/deposit: loại contra receipt bằng `AND CB.DocumentAmt > 0`. Balance invoice mở dùng logic point-in-time theo AR_Allocation, không dùng `BalanceAmt` live.
- Lẫn data sale đã huỷ: lọc `AND SaleID IN (SELECT SaleID FROM PS_Sale WHERE RecordStatus IN ('Book','Sale','Sign'))`.

## Auto Code / Number Structure (SysCode)

- Reference đầy đủ: `docs/ifca-autocode-syscode-reference.md`.
- `SysCode.ToString()` trả "" (không exception) = không có dòng Number Structure trong `View_CF_DocCode` cho DocCode đó ở company đã resolve. Fix qua System Setup > Number Structure (`/System/SysAutoCodeAM.aspx`). `DocAnchorType` bị SysCode bỏ qua.
- Menu Template No = DocCode `017` (module Common), luôn anchor SystemOwner trong `SysMenuTemplateAM.aspx.cs`; setup: Serial, length 8, pad 0, fixed Yes (`0000000x`).
- Popup chỉ hiện "undefined": kiểm tra `sys_error()` gọi đủ 2 tham số `(title, message)`.

## Report "user không thấy chứng từ" (TIMATCH-443)

- Trước khi nghi quyền Company/Unit: so **Criteria** (dòng đỏ cuối report) + `ReportDefineID` trên URL của 2 login. Mỗi user lưu filter riêng; TIMATCH-443 `KSB/CN/00000132`: 1 login lọc TRANSACTIONDATE, 1 login lọc DOCUMENTDATE → chứng từ có TransactionDate = ngày sửa (sau khoảng lọc) bị loại. Xin screenshot report của cả 2 login.
- Lọc refund trên Debtor Ledger theo nguồn: xét cả 2 đường `AR_Allocation.ReceiptID` (receipt) và `AR_Allocation.AdjustmentID` (CN) — chỉ xét receipt `MC_Fee` sẽ bỏ sót refund của CN (Rental Rebate).

## Report trắng trang + SyntaxError (PLBPG-62, SWHARTANAH-358)

- View page source → tìm `alert(` → đọc stack trace thật trước khi nghi RDL/SP. Report thường đã render (`TotalPages`), chỉ JS vỡ do message không escape.
- Lỗi chỉ 1 user → nghi dữ liệu riêng của user (tên employee có `'`) bị ghép chuỗi SQL/JS. `RdlCommControl` dùng `SysContext.CurrentEmpName` (tên employee, không phải login) trong path Report History.

## Report filter / deploy (LKHS-274)

- Ô `Sys_ReportFilter` đổi `FldType` S → L (dropdown) thì criteria đổi từ `FLD LIKE '%..%'` sang `FLD='..'`. SP parse bằng `CHARINDEX('FLD LIKE ', @QueryCriteria)` sẽ âm thầm bỏ filter → report ra hết. Đối chiếu dòng CRITERIA đỏ với chuỗi CHARINDEX trong SP.
- Trước khi chạy file `.sql` deploy SP: kiểm dòng `USE` đầu file. Verify sau deploy bằng `sys.objects.modify_date` + đếm dấu JiraID trong `sys.sql_modules.definition`. Consultant restore DB Live xuống môi trường test → fix chỉ có ở Train/Live Testing bị mất.
## Workflow OA_ (CMSD-71)

- `OA_WorkflowEntity` cùng tên hiển thị có thể khác module: "AR Billing Approval" = 270 (Sale, `IFCA.PS.WF.WF_SaleArBillingService`) và 271 (Rental, `IFCA.MC.WF.WF_McArBillingService`). Trùng thật phải so cả `ApplicationCode` + `EntiInterface`, không chỉ tên.
- Submit tra template: `WorkflowHelper.GetOAWorkflowEntity(interface)` → `GetWorkflowTemplateHasFlows(EntiID, "CF_Company", CompanyID)` (`OA_WorkflowEntityTemplate`) → `WorkflowFlowCount(TempID)` (`OA_WorkflowFlow`). "Not exists worlflow" = template của entity code dùng không có flow → xem code hardcode interface nào.
- `Create workflow instance failed` (ArgumentException, `WorkflowEngine.StartWorkflow`) = `MakeWorkflow` không tạo được class `EntiInterface` (exception bị nuốt) → kiểm class có trong App_Code/Bin. Runtime đã tạo dở: `OA_WorkflowRuntime.RunState='Equipped'`, SubmitUserID NULL.
- Grep câu lỗi trong site: Git Bash `grep -r` có thể crash (exit 134/2) → dùng PowerShell `Select-String` / Grep tool; đọc kỹ chính tả (IFCA hay sai: "worlflow").

## SysTabEdit Save: cột NOT NULL bị NULL (CMSD-74)

- Code không gán cột → cột phải đến từ field trên form. So `Sys_TabDt` của TabNo thật (lấy từ thẻ `<IFCAUI:SysTabEdit TabNo=...>` trong aspx, đừng đoán bằng LIKE) với client chạy được, tìm theo **`BdtRelationName`** (dropdown tên `<X>StringCode`, relation `<X>ID`), không chỉ `TdtFldName`.
- Trang AR Refund (`ArRefundReceive*.aspx.cs`): từ SWIBRACO-9/IOI-8918 bỏ gán cứng `PurposeID` — Purpose phải là field editable `PurposeStringCode` trên form `AR.Journal`. Thiếu dòng `Sys_TabDt` → `Cannot insert NULL into AP_Journal.PurposeID`.
- Chạy script `Sys_` xong phải restart app (cache) mới thấy field mới.
- `Multiple controls with the same ID 'X'` khi `FindControl` trên `SysTabEdit`: 2 field cùng sinh ID X — field tên X **và** field dropdown khác có `BdtRelationName = X`. Dump toàn bộ `Sys_TabDt` của TabNo (không lọc tên). Local không tái hiện → lấy lại DB mới nhất từ server trước khi so DLL/web.config (CMSD-74 mất nhiều vòng vì DB clone cũ).

## Train đúng / Live sai: fix JiraID cũ sót file khi lên Rel (LKHS-338)

- Hash file trang Live vs Train → khối khác có marker JiraID (vd `//LHKS-115`) → xem changeset JiraID đó trên TFS Dev gồm những file nào → kiểm từng file ở Rel/Live (file: hash; view/SP: `OBJECT_DEFINITION LIKE '%đoạn đặc trưng%'`). Thường chỉ sót 1 file.
- Retention Release (`PMSubClaimRetentionReturnEdit.aspx.cs`): dòng lưu ở `PO_PurchaseItem` (RefTable `ap_journal`, RefRecordID = APJournalID = CurID) join `PM_SRetentionAlloc` (POItemID → CostAllocID); view mặc định `view_pm_CostRetentionAlloc`. GL interface: `View_GL_InterfacePayableRetentionRelease`.
- "Save không ăn" ở lưới: query giá trị đã lưu vs giá trị view hiển thị trước khi soi Save/JS.

## SP report chuẩn lệch TFS theo nhiều client (SWZECON-105)

- Report ẩn creditor/debtor có số dư 0: soi câu SELECT cuối SP (`WHERE OwingAmount <> 0`). TFS Rel `pro_AP_CreditorLedgerDetail_ByTrxDate` đã có ASPENPG-504 (`WHERE EXISTS #MasterTable UNION #CarryForward`).
- SP chuẩn trên DB client có thể chứa fix client khác chưa vào TFS (SWZECON có `--SWSRIDATAI-39` x21, TFS không có) → đếm marker JiraID 2 bên trước khi đề xuất "update bản TFS mới nhất"; chỉ port đúng khối.
- Creditor Type Closing ≠ tổng Closing từng creditor khi From ≠ 1900 (CMSD-157): `#tempCreditor` còn `AND mt.TransactionDate IS NOT NULL` → loại creditor chỉ có Opening khỏi type total. TFS Dev/Rel chuẩn đã comment. Kiểm nhanh bằng Excel consultant: type total = tổng Closing chỉ các creditor có giao dịch → đúng bệnh này. Áp tay bằng Find/Replace nhiều dòng trong SSMS dễ thay nhầm dòng bên cạnh (UAT mất dòng `@ReferenceNo`, dòng lỗi vẫn chạy) → sau khi ALTER luôn lấy SP về diff với bản gốc, hoặc Claude sửa file SP script rồi Gunner chạy nguyên file.

## Deploy sót file trong cùng ticket (JBTNPSB-24)

- Consultant báo fix không chạy dù "đã deploy Train": kiểm file trên server có marker JiraID chưa trước khi sửa code. `SaleManage.aspx/.cs` có ở local nhưng sót khỏi changeset và Train gần 4 tháng.
- Trước khi check in/deploy: grep marker JiraID trong source local → đối chiếu đủ file với Pending Changes và gói update.

## In séc nhiều ngân hàng chung 1 RDL (SWIBRACO-716, 744)

- Phôi mỗi ngân hàng có ô Date khác vị trí/độ rộng → không dời toạ độ chung (sửa ngân hàng này hỏng ngân hàng kia). Canh riêng theo `BankCode` (`View_AC_Payment`) bằng dataset phụ + hàm trong `<Code>` của RDL, không cần sửa SP standard `pro_AC_GetPaymentVoucherSummaryCheque`.
- Arial 10pt: 1 khoảng trắng ≈ 0.1cm; số + `Space(6)` ≈ 0.78cm, `Space(5)` ở 10.5pt ≈ 0.72cm.
- Đầu ticket xin ảnh séc gốc (chụp thẳng, có thước) của MỌI ngân hàng client đang dùng, canh 1 lượt; làm từng ngân hàng sẽ bị reopen (SWIBRACO-744).
- Cùng RDL mà vị trí in lệch vài mm giữa các lần là do đặt giấy/máy in: nhờ user in 2 lần cùng 1 séc trước khi sửa report.
- Mã ngân hàng RHB ở SWIBRACO còn dùng mã Bank Utama cũ (`BU*`), phải nhận diện thêm theo `BankName`.

## DLL mới hơn DB: `Invalid column name` từ SQL inline (CMSD-130)

- Nút "no response": F12 > Network > Response của request 500. `Invalid column name` + stack trong DLL → tìm tên cột trong `.sql` của TFS (`Database Definition/Table` VÀ `Table Change`, file trùng tên có thể khác nội dung), kiểm DB bằng `COL_LENGTH`.
- `IF NOT EXISTS (sys.columns ...) SELECT ... ELSE SELECT <cột mới>` trong cùng batch không bảo vệ được khi bảng có sẵn mà thiếu cột.

## Report SSRS lỗi dataset chỉ ở 1 kỳ: bảng tạm trong RDL ngắn hơn SP (LKHS-341)

- `Query execution failed for dataset ...` ở 1 kỳ, kỳ khác OK → xem CommandText của dataset. Có `CREATE TABLE #... ` + `INSERT ... EXEC <SP>` thì so độ dài cột bảng tạm với cột SP trả ra; chạy SP vào bảng tạm rộng rồi lọc `LEN(cột) > giới hạn` để ra đúng phiếu gây lỗi.
- RDL cùng tên ở nhánh SG và Malaysia có thể khác hẳn (query, data source). Trước khi check out / chép đè: kiểm đường dẫn có `_SG` cho LKHS, không chép RDL LKHS sang nhánh Malaysia.

## NullReference từ `SysTabEdit1.FindControl`: TabNo đổi trong code-behind, DB thiếu form (CMSD-141)

- Control lấy bằng `FindControl` ra null → xem TabNo thật mà `OnInit` gán (thường đổi theo QueryString / CodeType), không tin TabNo trong `.aspx`; kiểm `Sys_Tab`/`Sys_TabDt` của TabNo đó. Thiếu → grep TFS `Update Script` theo TabNo, chỉ lấy khối của form đó (script chuẩn có thể kèm `delete` field khác).
- CMSD có 2 server/DB song song: script đầu tiên luôn `SELECT DB_NAME()`; lỗi FK `FK_Sys_Tab_Sys_Base` = DB đó thiếu cả `Sys_Base`.

## Khung aging lệch Balance đúng bằng 1 chứng từ: so điều kiện từng cột AgingN (JESSELTON-291)

- SOA Property Sales (`sp_rpt_PS_StatementOfAccount`): RDL chỉ `Sum(AgingN)`; SP có 2 nhánh (`@WhereHasBalance`). Cột lỗi thường viết khác 6 cột còn lại (client Live có `Aging3 ... NOT IN ('STAKEHOLDER','CUSTOMER')`, TFS `<>'STAKEHOLDER'`).
- Criteria thật của report nằm ở `ReportPrint\Log\<ReportFileName>.txt` trên site (ghi đè mỗi lần chạy) — dùng để EXEC SP test.
- SP lấy bằng copy kết quả grid SSMS mất xuống dòng → `--` nuốt code; luôn Script As > To File.
- Report có ngày As At: kiểm aging tính tới đâu — `sp_rpt_PS_StatementOfAccount` (cả TFS) dùng `getdate()`, chỉ lọc chứng từ theo As At → As At ngày cũ dồn cột. Test 2 kịch bản: As At ngày cũ và không As At.
- Đối chiếu nhanh: tính số ngày từng invoice tới hôm nay vs tới As At; cột ra khớp "hôm nay" = aging chưa theo As At.
- **TFS SG: Rel khác Dev về tên thư mục Data Definition** — Rel SG `$/Property/Rel/IFCA.NET 4.0_SG` dùng `View` / `Table` (+ `Table Change`, `Update Script\<Jira>`), Dev SG dùng `Views` / `Create Table`. Merge Dev → Rel: tìm file theo TÊN trong cả cây Rel (`find -iname`), không theo đường dẫn Dev — LKHS-271 (15/12) add nhầm 14 view vào `Views` (6 view chuẩn thành bản trùng) + 4 bảng vào `Create Table`, phải undo.
- Report SP + `@QueryCriteria` (vd `PMProjectCostAnalyse`, CMSD-151): SP hardcode tên field ngày (`@DetailType='TransactionDate'`) để cắt điều kiện ngày; `Sys_ReportFilter.FldName` khác tên đó (vd `DocumentDate`) → điều kiện bị nối thô vào WHERE bảng tạm → `Invalid column name`. Sửa config xong phải tạo lại điều kiện đã lưu trên lưới report (giữ FldName cũ). RDL + SP report deploy theo cặp (lệch số tham số → `too many arguments`).

## Report trống không lỗi: đọc nguồn dòng + điều kiện cấu trúc của SP (CMSD-152)

- `pro_PM_RPTProjectCostAnalysisByActivity` (ENrpt19) bản client (dòng JBSYSB/Ibraco/`Rel\IFCA.NET 3.0`) lọc `ParentID IS NOT NULL` → công ty chỉ có project gốc ra trống. Nguồn dòng = BOQ Approved UNION ProjectLedger (Active, không Summary) → không có budget vẫn phải ra dòng nếu có ledger.
- SP cùng tên có nhiều dòng trong TFS (4.0 chuẩn vs 3.0/customize): `find -iname` cả cây, file UTF-16 phải `iconv` trước khi grep; không đè bản 4.0 nếu client đang dùng dòng có customize (mất JBSYSB-458/737).

## Report cost PM lệch hệ thống cũ: kiểm CodeType trước (CMSD-153)

- Report PM chuẩn (EN325 Project Cost Summary, EN302 Project Cost Analysis, ENrpt19 by WBS) lấy ledger mọi `CodeType` (Cost/Revenue/Memorandum) vào Total Amount, nhân dấu `PMGetCodeDirect` (Revenue ×-1 → tiền Có thành dương, cộng vào). Hệ thống cũ (Cplus) / Project Ledger Report filter `CODETYPE='COST'` chỉ có Cost → lệch đúng bằng mã Revenue (vd `PB0001 PROGRESS BILLING`). Thiết kế chuẩn, không phải bug.
- Cách dò nhanh: so từng cost code report vs ledger filter Cost; lệch đúng 1 mã → `SELECT ... FROM PM_AccountCode WHERE AccountCode=...` xem `CodeType`.
- ENrpt19 SP có sẵn đoạn đọc `CODETYPE` từ `@QueryCriteria` → muốn chỉ Cost chỉ cần thêm filter config.

## Sửa currency chứng từ AR đã import GL (LKHS-347)
- `AR_Trx` chỉ có `CurrencyID` + `ExchangeRate` (float), KHÔNG có cột base — base = `DocumentAmt × ExchangeRate`. Nhập nhầm currency mà rate/amount đúng → chỉ đổi `CurrencyID`.
- Bill đã import GL (`AR_Trx.GLRefTable1='GL_VoucherMain'`, `GLRefRecordID1`=VoucherMainID): cách sạch = consultant **reverse voucher Import** (voucher → `Inactive`, bill tự xoá GLRef) → patch `AR_Trx` → import lại. Hệ thống tự cập nhật `GL_Balance`; LKHS đã có nhiều tiền lệ reverse + import lại (`GL_VoucherMain` Import `Inactive`).
- `GL_Balance` (AccountSettingID + AccountCodeID + CurrencyID + Year + Month, cả nguyên tệ và base, FirstAmt chuyển kỳ) + `GL_BalanceItem` cập nhật real-time; patch tay `GL_Voucher.CurrencyID` là lệch số dư. Recalc: `GLReCalulateBalance @AccountSettingID` (xoá + dựng lại toàn bộ từ `GL_Voucher` Accounted). **KHÔNG dùng `GLReCalulateBalanceByPeriod`**: chỉ xoá từ kỳ bắt đầu nhưng insert mọi kỳ từ #BalanceByPeriod (không lọc kỳ) → nhân đôi số dư kỳ trước. Trước khi recalc, so `GL_Balance` vs SUM `GL_Voucher` (mismatch phải = 0, opening ngoài voucher = 0). `GL_Assistant` LKHS không dùng (0 dòng).

## SOA Opening / Closing đổi theo Start Date (LKHS-240)
- Opening phải tính theo ngày chứng từ; lọc bằng số dư HIỆN TẠI (`BalanceAmt>0`, `AllocBalance>0`) là sai vì chứng từ trả sau Start Date sẽ biến mất. Bỏ receipt đã allocate hết mà vẫn giữ bill → Opening phình to (fix CS 95824 sai kiểu này).
- 1 loại chứng từ phải được xử lý giống nhau ở nhánh Opening và nhánh trong kỳ; khác nhau → Closing đổi theo Start Date.
- Test bắt buộc cho report có Opening: (a) cùng End Date, 2 Start Date khác nhau → Closing bằng nhau; (b) Closing kỳ N = Opening kỳ N+1. Test 1 kỳ từ 1900 không đủ.
- Test SP không cần ALTER: chạy thân SP dạng batch (DECLARE tham số, hứng `EXEC(@sql)` vào bảng tạm) trên DB clone. Không `INSERT ... EXEC` cả SP được nếu bên trong đã có `INSERT ... EXEC`.
- Số lệch không giải thích được bằng SP → chạy cùng 1 SP trên cả Live clone và Train clone trước: khác nhau = lệch data (LKHS-328: 297.50 chỉ có trên Train vì receipt `OR109354` Inactive).

## Dropdown bị khoá trên SysTabEdit: Save ghi nhầm người (HUNZAPG-198)
- `SysTabEdit1.ReadOnly = true` chỉ khoá trên màn hình; field có `TdtFldEdit = 1` vẫn bị `SaveData()` ghi lại. Dropdown bị khoá không được gửi lên, server tự khôi phục lựa chọn; nguồn `Sys_Select` không `ORDER BY` thì có thể ra người khác, lúc bị lúc không.
- Dấu hiệu: chỉ sửa Description mà debtor / field dropdown khác đổi. Kiểm: `Request.Form[...]` = null và `SelectedValue` khác DB ngay đầu hàm save.
- Fix: chỉ update đúng cột user được sửa (cách SPSVN-924), không gọi `SaveData()` cho cả form. `RentalCommon.UpdateSQL` bản Rel cũ không có `N'...'` → chữ Hoa / Việt có thể hỏng.
- Audit `AR_Trx` ghi debtor ở cột `Debtor` (tên), không phải `DebtorID`.

## Aging Rental: bill thành "Adjustment" hoặc biến mất (PALMINGTONPG-13)
- Data migrate thường có `AR_Trx.IsRebate`, `IsDebit`, `RefTable` NULL. Điều kiện kiểu `ISNULL(IsRebate,'N')='N'` biến mọi bill thành credit note. Credit note thật: `RefTable='AR_Trx'` và `IsDebit` khác `Y`.
- Report aging Rental (`RR_DebtorAging...DueDate`, `Pro_MC_BillAge_SQL`) lấy số ngày từ `View_MC_AgingBucketByProperty` = `AR_Spec` của module **MCorp** (không phải Rental), theo project → company → company cha. Thiếu setup → bill quá hạn mất khỏi report, không báo lỗi. Site mới / vừa migrate: kiểm view này trước.
- Test SP khi chưa có bucket: chọn As At trước DueDate, bill vào `AGE0` (Not Due), cột duy nhất không cần bucket.
- Consultant nói "data đúng" mới chỉ là số tiền / allocation; vẫn phải so các cột phân loại với bill của debtor khác.
- Không `SELECT *` bảng `CF_Company`: có `ClientID` / `SecretKey` e-Invoice. Tên công ty: `CF_Company.AccountID` → `CF_Account.Name`.

## RDL chuẩn: thư mục Dev thiếu file, line trùng giữa 2 dòng (CMSD-117)
- `Dev\BRANCHES\NET4.0_REL\Reports` không đủ report chuẩn (local 2026-12-24: 266 RDL, Rel `Source\Reports` 1531). Không thấy file ở Dev → kiểm Rel; đưa vào Dev là **add**, lên Rel là **edit**.
- Đổi line dưới 1 dòng tablix (vd thành `Double`) → xem `TopBorder` của dòng ngay dưới, 2 border nằm cùng chỗ có thể đè nhau.
