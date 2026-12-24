# Feedback / cách làm việc Gunner đã dạy (dùng chung Claude Code + claude.ai chat)

> Nguồn sự thật DUY NHẤT cho feedback của Gunner. Học được điều mới (Gunner sửa cách làm, hoặc xác nhận 1 cách làm đúng) → thêm mục vào đây (kèm ngày + ticket), commit + push. Không chỉ ghi vào memory riêng của máy.
> Format mỗi mục: **Rule** · *Vì sao* (ticket/ngày) · *Áp dụng*.

## 1. "Đóng ticket / close jira" = cập nhật docs
- **Rule:** Gunner nói "close jira" / "đóng ticket" = chạy luồng `/dong-ticket` (ticket-index, file ticket, jira-context, domain ref / learnings, note Jira Tech + Non-tech), đánh dấu đóng. KHÔNG nói "bạn tự đóng trên Jira", không bàn quyền truy cập Jira.
- *Vì sao:* LKHS-336 (2026-11-20) Gunner giải thích chỉ muốn ghi lại thông tin theo rule.

## 2. Backup `_ORIG` + version trong `work\`
- **Rule:** sửa file Gunner đưa vào `work\<JiraID>\` → copy `<tên>_ORIG.<ext>` trước (v0). Mỗi lần gen lại / ghi đè → copy bản hiện tại sang `work\<JiraID>\_versions\<tên>_v<N>.<ext>` + 1 dòng `_versions\log.md`. KHÔNG để backup trong thư mục source web (bị biên dịch → trùng class, hỏng site).
- *Vì sao:* PLBPG-62 (2026-11-20) Claude ghi đè RDL tải từ Report Server, `work\` không có git nên không quay lại được. 2026-11-23 Gunner chốt giữ `_ORIG` (copy ~0 token) + thêm version.
- *Áp dụng:* rule chi tiết ở CLAUDE.md mục "Sửa / tạo file".

## 3. Chỉ sửa đúng chỗ, không làm hỏng phần khác
- **Rule:** mọi chỉnh sửa (RDL, SP, aspx, script config) chỉ đổi đúng chỗ ticket cần — không reformat, không đổi thứ tự, không đụng textbox/dataset/biểu thức khác, giữ encoding + line ending. Sửa xong diff với `_ORIG`, cho Gunner thấy diff chỉ gồm phần JiraID.
- *Vì sao:* PLBPG-62 (2026-11-20): "sửa gì file report hay bất kỳ cái gì thì k dc làm hỏng hoặc thay đổi các phần khác"; biểu thức RDL nhiều dòng lỗi compile khi upload (BC30277).
- *Áp dụng:* validate (XML parse / cú pháp) trước khi giao; biểu thức RDL theo style sẵn có (giữ trên 1 dòng).

## 4. Mỗi ticket 1 phiên (desktop app)
- **Rule:** Gunner dùng Claude desktop (tab Code), mỗi ticket 1 session riêng (sidebar đặt tên theo Jira). Đổi ticket = bấm **New** (phiên mới) — KHÔNG bảo `/clear`. Chỉ gợi ý `/compact` khi 1 phiên ticket quá dài. Phiên cũ còn trong sidebar để mở lại đúng ticket.
- *Vì sao:* 2026-11-24 Gunner bối rối khi được bảo `/clear` (đã mở phiên mới mỗi ticket rồi).

## 5. Note Jira phải có changeset hoặc danh sách file
- **Rule:** mọi note fix (Tech VÀ Non-tech) phải truy vết được: có commit TFS → liệt kê changeset theo nhánh (Dev / Rel). KHÔNG commit (fix đã có trên TFS chỉ port sang server client, hoặc sửa riêng server) → ghi rõ "no new TFS commit", fix lấy từ đâu (nhánh + path TFS), file server đã sửa (full path, hàm/vị trí, dòng thêm, marker JiraID), và vì sao không copy cả file TFS nếu liên quan. File ticket có bảng `## Changeset TFS`, ghi dòng "không commit" khi không commit.
- *Vì sao:* đã nhắc trước đó, phải nhắc lại ở SWHARTANAH-358 (2026-11-24) — note "applied the fix" không có changeset/file thì consultant / deploy / revert sau không lần được.
- *Áp dụng:* khi soạn note (`/dong-ticket` hoặc bản "FIXED Train"): kiểm có changeset / file chưa; chưa biết changeset thì hỏi Gunner trước khi chốt.

## 6. Report SSRS: dataset view hay SP — tự quyết, không hỏi
- **Rule:** RDL IFCA: dataset query view (vd `CB_DocumentStatusReport`: `exec('select ... from View_X a where a.CompanyID='+@CompanyID+' and '+@QueryCriteria)`) hoặc EXEC SP (`@CompanyID int, @QueryCriteria varchar(4000)`, vd LKHS-274). Data đơn giản → view; phức tạp/cần logic → SP. Tự chọn, nói lựa chọn 1 dòng, làm tiếp.
- Report MỚI (Sys_Report / Sys_ReportDefine / Sys_ReportFilter / CF_String UpdateScript): dùng template `tools/templates/UpdateScript_report_config_sample_TIMATCH.sql` + mục "Khai báo report MỚI" trong `docs/ifca-domain-reference.md`; chỉ hỏi cái thật sự thay đổi (node/menu nào).
- RDL mới dựa trên report mẫu cùng node Report Navigator (shared DS `PropertyNetMaster`, params CompanyID/Language/AsAtDate/DateFormatString/CompanyName/QueryCriteria, dataset Header từ `view_cf_company` + `getstring2(ReportFileName)`).
- *Vì sao:* LKHS-271 GIRO report (2026-11-25) Gunner khó chịu vì bị hỏi "view hay SP?" và hỏi lại cách khai báo report đã giải thích nhiều lần.

## 7. Tìm chuỗi lỗi trong source: kiểm kỹ trước khi kết luận "không có"
- **Rule:** zoom screenshot đọc đúng chính tả (message IFCA hay sai chính tả, vd "worlflow"); grep đoạn ngắn đặc trưng + biến thể (`wor.?l?flow`, `-i -F`, không chỉ `-P`); kiểm exit code (2 = lỗi, kết quả không tin được — `grep -P` có thể dừng ở file binary/UTF-8 lỗi). Grep `.cs/.aspx/.js` trước bằng `-F`, DLL riêng. Không kết luận "không có trong source local / lệch deploy" chỉ từ 1 lần grep trượt.
- *Vì sao:* CMSD-71 (2026-11-24) đọc nhầm "worlflow" thành "worflow", `grep -P` exit 2 → kết luận sai, bắt Gunner query + restore DB thừa; chuỗi nằm sẵn trong `ARChargeBillList_NAIMCAP.aspx.cs`.

## 8. Tin nhắn soạn cho Gunner gửi: dùng "I", không "we"
- **Rule:** tin nhắn / note tiếng Anh gửi Stanley, consultant, Jira nói với tư cách Gunner, ngôi thứ nhất số ít: "I", "I can adjust", không "we" / "our". Mô tả hệ thống trung tính ("the system ...") vẫn OK.
- *Vì sao:* LKHS-271 trả lời Stanley (2026-11-25) dùng "We check... We can adjust" → Gunner sửa.

## 9. Lỗi trên màn hình do mình viết: so DB với script config trong package TRƯỚC khi đoán
- **Rule:** màn hình/config Claude đã giao (có script `Sys_`/CF_String trong package) mà lỗi sau khi consultant chỉnh → (1) Grep docs theo đúng phần bị lỗi (ô search = `Sys_Filter`, cột lưới = `Sys_ListDt`, field = `Sys_BaseDt`), (2) 1 query lấy config bảng đó trên DB đem so với script config gốc → ra ngay dòng bị đổi. Không dò lần lượt từng bảng, không bắt Gunner chạy nhiều query.
- *Vì sao:* LKHS-271 GIRO Batch Listing (2026-11-27) lỗi `Invalid column name 'RecordStatusStringCode'` khi consultant đổi ô search Status sang dropdown. Claude Code dò `Sys_BaseDt` → `Sys_ListDt` → INFORMATION_SCHEMA → trace (4 lượt), trong khi docs đã ghi `Sys_Filter` = search; Claude chat so với `10_Config_CB_GIROBatchList.sql` thấy ngay `Sys_Filter` khác 2 dòng (Currency `FltType` S→L2, RecordStatus `FltDisMode` 0→1).
- *Áp dụng:* ô search dropdown (`FltType` L2/L3 hoặc `FltDisMode`=1) → framework đọc cột `<FltName>StringCode` từ BseReadTable; view không có cột đó → lỗi khi mở trang.

## 10. Sửa thẳng file TFS (`SourceCode`) khi Gunner đồng ý
- **Rule:** mặc định `SourceCode` chỉ đọc. Gunner đồng ý sửa trên TFS → (1) nhắc **Get Latest + Check Out for Edit** đúng file, đúng nhánh (LKHS: Dev SG / Rel SG), chờ Gunner báo xong; (2) kiểm file đã hết read-only (chưa → dừng, nhắc lại); (3) backup `_ORIG` vào `work\<JiraID>\`, sửa đúng chỗ, marker JiraID, giữ encoding/line ending, diff; (4) Gunner check in.
- *Vì sao:* LKHS-325 (2026-11-27): sửa script trong `work\` rồi Gunner phải tự copy/compare sang TFS → mất công; Gunner chốt quy trình check out trước rồi Claude sửa thẳng.
- *Áp dụng:* code Web Site client (`E:\IFCA Software\<client>`) vẫn theo rule cũ; nếu cùng thay đổi phải có ở cả source client và TFS → hỏi Gunner sửa bên nào (hoặc cả hai).

## 11. Thay đổi UI / chức năng mới: chốt rõ CÁCH LÀM với Gunner trước khi sửa
- **Rule:** yêu cầu thêm/đổi giao diện (ô search, nút, cột, popup…) → trước khi sửa file, nêu rõ: **page nào**, **vị trí trên màn hình**, **dùng control framework nào** (vd `SysCondition` + `Sys_Filter` có icon 🔍, `SysTabEdit`, toolbar `Sys_ContextMenu`) hay tự dựng, và khác gì với màn chuẩn → chờ Gunner "ok" mới làm. Ưu tiên cách chuẩn của framework (giống các màn có sẵn) trước khi tự chế.
- *Vì sao:* LKHS-325 T2 mục 5 (2026-12-01): consultant cần ô search ở popup GIRO Batch Generation; Claude tự làm section "Search" trong `SysTabEdit` header + nút Search + sửa view, trong khi Gunner muốn khung search chuẩn framework (`SysCondition`, icon kính lúp) → phải gỡ làm lại.

## 12. Deploy Train / Live: copy từ source client local, TFS chỉ là bản commit
- **Rule:** danh sách update Train/Live lấy file từ **source client local** (`E:\IFCA Software\<client>`, clone từ server), không lấy file TFS. TFS khác local → chỉ nêu lưu ý. Trước khi copy đè: so file server hiện tại với bản gốc trước khi sửa — giống → copy đè; khác (có code người khác) → lấy file server làm gốc + thêm khối JiraID. Update chuẩn xong → Gunner copy file từ môi trường đó về local. Chi tiết: CLAUDE.md mục "Deploy lên Train / Live".
- *Vì sao:* LKHS-320/325 (2026-12-01) Claude ghi nguồn deploy = TFS `Dev\BRANCHES\NET4.0_SG`, trong khi TFS có code chưa lên Train (`ACReceiptEdit.aspx.cs` ~340 dòng, fix `AL2.ReceiptID` trong `Allocation.aspx.cs`) → copy TFS sẽ mang theo thay đổi ngoài ticket.

## 13. Không tự format lại dữ liệu nghiệp vụ khi xuất file / hiển thị
- **Rule:** dữ liệu user nhập (số tài khoản, mã, tên…) xuất ra file / màn hình **giữ nguyên như đã lưu**. Không tự bỏ ký tự, đổi định dạng, cắt ghi chú… dù file mẫu / spec của bên ngoài (ngân hàng…) có yêu cầu format — data phải được **nhập đúng chuẩn từ lúc tạo**, đó là việc setup của user. Chỉ được đổi khi Gunner / Stanley / consultant yêu cầu rõ (ghi lại ai yêu cầu). So khớp nội bộ (vd khớp file trả về) có thể chuẩn hoá **làm khoá so sánh**, không đổi giá trị xuất ra. Khi nói "spec yêu cầu…" phải dẫn đúng dòng spec, chưa đối chiếu thì nói rõ là giả thuyết.
- *Vì sao:* LKHS-325 (2026-12-01): consultant hỏi nguồn cột D03 file DBS ("0039223900"). Claude trả lời "không ai yêu cầu chuẩn hoá" khi chưa mở spec → Gunner định bỏ chuẩn hoá; mở spec thì D03 ghi rõ "Dash and space should be excluded", ví dụ 0039223900 → code đúng spec, suýt sửa sai. **Bài học kép:** (1) không tự format data ngoài spec/yêu cầu; (2) trước khi kết luận "có/không ai yêu cầu", mở đúng dòng spec (`DBS_GIRO_Specification.xlsx` / spec Stanley) và trích dẫn.

## 14. Không để câu check / test trong file script, view, SP giao đi
- **Rule:** file `.sql` giao để chạy server / commit TFS (view, SP, function, UpdateScript config) chỉ chứa phần tạo object / ghi config. KHÔNG kèm khối `-- Check` / `SELECT TOP ...` / `EXEC` thử ở cuối file, kể cả dạng comment. Câu kiểm tra đưa riêng trong chat để Gunner chạy SSMS.
- *Vì sao:* LKHS-340 (2026-12-07): `View_CB_GIROStatusReport.sql` và `UpdateScript_CB_GIROStatusReport.sql` còn khối `-- Check` SELECT ở cuối khi đưa vào TFS → Gunner nhắc bỏ.
- *Áp dụng:* trước khi giao / copy vào folder TFS, xem lại cuối file `.sql` và Grep `-- Check`, `-- Test`.

## 15. So TFS: client có bản e-invoice thì xem gói riêng của client trước
- **Rule:** một số client có bản e-invoice, dev không customize (hậu tố `_<CLIENT>`) mà sửa thẳng vào `E-Invoice Client Deployment\<CLIENT>\Deployment Package` như 1 phiên bản riêng. So TFS → kiểm file trong gói này trước, không có mới so `PropertyNet` chuẩn.
- *Vì sao:* JBTNPSB-24 (2026-12-07) Claude so `PropertyNet` chuẩn trước, không thấy code của ticket; code đã commit nằm trong gói e-invoice JBTNPSB.
- *Áp dụng:* mọi lần so TFS / chọn chỗ commit; danh sách client xem thư mục `E-Invoice Client Deployment` ở từng nhánh.

## 16. Patch data đơn giản: 1 dòng, giá trị cũ trong comment
- **Rule:** patch 1 dòng theo khoá chính → viết đúng 1 câu UPDATE, giá trị cũ ghi ngay cạnh trong `/* */`, KHÔNG gói `BEGIN TRAN`/`@@ROWCOUNT`/`ROLLBACK`, không block comment dài. Vd: `UPDATE GL_VoucherMain SET RecordStatus = 'Active' /*Accounted*/ WHERE VoucherMainID = 1713499`.
- *Vì sao:* LKHS-344 (2026-12-10) Gunner: "k cần gói trans đâu vì cái này đơn giản".
- *Áp dụng:* mọi patch data đơn giản; patch nhiều dòng / nhiều bảng mới cân nhắc transaction.

## 17. TFS: Claude được tự Get Latest + Check Out khi Gunner bảo
- Gunner bảo → chạy `TF.exe get <file>` trước, rồi `TF.exe checkout <file>`, qua tab Terminal của Gunner (Bash phiên Claude không có đăng nhập TFS → TF30063). Đúng file, đúng nhánh.
- Vẫn cấm: `checkin`, `undo`, `rollback`, `delete`, `shelve`; không tự checkout khi chưa được bảo. Sau checkout: kiểm hết read-only → backup `_ORIG` → sửa → diff.
- **Why:** LKHS-138/344, 2026-12-11 — Gunner muốn đỡ thao tác tay, luôn get latest trước khi checkout.

## 18. Ghi vào `SourceCode` (TFS): luôn hỏi trước, được đồng ý mới sửa / copy
- **Rule:** trước khi sửa hoặc copy file vào `SourceCode`, nói rõ file nào, nhánh nào, thay đổi gì → chờ Gunner đồng ý. Gunner cho phép thì được sửa từng đoạn, hoặc copy cả file nếu cần (chỉ khi file TFS vừa Get Latest giống bản gốc đã dùng để sửa). Mỗi lần đồng ý chỉ cho đúng file đó.
- Settings của phiên vẫn có hiệu lực riêng: thao tác bị chặn thì báo ngay, không lách bằng script / terminal. Kiểm quyền TRƯỚC khi đề nghị Check Out, đừng để Gunner check out xong mới báo không sửa được.
- *Vì sao:* LKHS-304 (2026-12-20) Claude đề nghị check out để sửa, xong lại báo không ghi được và bắt Gunner tự copy; thực ra chỉ công cụ Write bị chặn, sửa từng đoạn được sau khi Gunner duyệt.

## 19. Xong ticket / ghi docs xong: mặc định commit + push luôn
- **Rule:** ghi docs xong (đóng ticket, changeset, feedback) → tự `git add` đúng file docs của việc đó, `git commit`, rồi chạy **`git push`** (không ghi tên nhánh). Không hỏi lại, không đưa lệnh cho Gunner tự chạy. Không gộp `.claude/settings.json` hay file ngoài docs / `tools/queries`.
- **Settings máy Gunner (`~/.claude/settings.json`, xem 2026-12-24):** `git push` thường nằm trong `ask` = được phép; `git push origin main`, `-u origin main`, `HEAD:main`, `--force*` nằm trong `deny`. Danh sách deny hiện đầu phiên KHÔNG có nghĩa là cấm push. Không đề nghị Gunner xoá rule.
- *Vì sao:* HUNZAPG-198 (2026-12-24) Claude chỉ nhắc "nhớ commit", sau đó báo "bị chặn" khi chưa đọc kỹ settings → mất thời gian của Gunner.

## 20. Kiểm cho đủ trước khi nói "không được" hoặc chốt cách sửa
- **Rule:** (1) báo bị chặn / không làm được → đọc đúng rule hoặc settings trước, nói rõ dòng nào chặn. (2) Lỗi ở trang chuẩn, Gunner đã đồng ý so TFS → xem đoạn đó ở CẢ Dev và Rel (kèm `tf history`) trước khi soạn fix. (3) Đưa phương án thì so đủ ưu / nhược (gồm đồng bộ Dev - Rel - client) rồi chốt 1 lần, không đổi khuyến nghị qua lại.
- *Vì sao:* HUNZAPG-198 (2026-12-24) Claude chỉ so Rel, soạn fix riêng, Gunner test xong mới thấy Dev đã có SPSVN-924 xử lý tốt hơn → sửa lại 3 nơi và test lại lần hai.

## 21. Object customize `_<CLIENT>`: commit vào Dev `Customization\<CLIENT>`, OK mới đưa sang Rel
- **Rule:** file mới hậu tố `_<CLIENT>` (report, script, view, SP, page) → `Dev\BRANCHES\NET4.0_REL\Customization\<CLIENT>\`: RDL vào `4.0 Reports`, script config vào `2.0 Database\Update Script\<JiraID>`, SP / view vào `2.0 Database\...`, page vào `3.0 Customization\PropertyNet`. Chỉ add ở Dev; test OK rồi mới đưa sang `Rel\IFCA.NET 4.0\Customization\<CLIENT>`. KHÔNG đưa vào `E-Invoice Client Deployment` (gói đó dành cho bản sửa thẳng, không hậu tố, xem mục 15).
- *Vì sao:* CMSD-116 (2026-12-24) Claude add report `_CMSD` vào gói e-invoice ở cả Dev và Rel → Gunner sửa lại.
- *Áp dụng:* trước khi add file mới vào TFS, xem folder `Customization\<CLIENT>` có sẵn chưa.
