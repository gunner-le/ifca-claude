# JESSELTON-291 — SOA khung aging thiếu cột 61-90 (bill của customer)

## Ticket

Property Sales > AR Reporting > Statement of Account: khung "AGING OF AMOUNT DUE" ra 263,484.32, trong khi SOA Balance / Lot Ledger / Lot Aging Detail = 264,923.64. Lot JTT A-23A-01 (company JP 184), As At 08/12/2026. Thiếu JP/IV000269 (30/09/2026, 1,439.32, interest billing) ở cột 61-90.

## Report và SP

| Report | ReportNo | RDL | SP |
|---|---|---|---|
| Statement Of Account | 721 (EN) / 63 | `PS_AR_StatementOfAccount_EN` / `PS_AR_StatementOfAccount` | `sp_rpt_PS_StatementOfAccount @CompanyID,@QueryCriteria,@Language` |

- Tiêu đề "STATEMENT OF ACCOUNT JESSELTON" lấy từ `GetString('View_PS_StatementOfAccount_Title', ..., 'Field','Sys_BaseDt')`, không phải CF_String theo tên file.
- RDL: khung aging chỉ `Sum(Fields!Aging1..7)`, Total = `UnAllocated` + Aging. Không có logic.
- Criteria report (log `ReportPrint\Log\PS_AR_StatementOfAccount_EN.txt` trên site): dạng `UnitNo LIKE '%..%' AND ProjectNo='..'`. Test tay: `EXEC sp_rpt_PS_StatementOfAccount 184, 'UnitNo LIKE ''%A-23A-01%'' AND ProjectNo=''JTT''', 'EN'`.

## Root cause (đã xác nhận code + data)

SP có 2 nhánh tính aging (`IF(@WhereHasBalance = '')` = SOA thường, và nhánh có lọc balance). Ở nhánh thường, bản Live của client:

```sql
Aging3=CASE WHEN ... and AnalysisType NOT IN (''STAKEHOLDER'',''CUSTOMER'') and datediff(...)<=age3 ...
```

6 cột còn lại chỉ `AnalysisType<>''STAKEHOLDER''`. Bill của purchaser có `AnalysisType='CUSTOMER'` → mọi bill customer có tuổi 61-90 ngày bị ép 0 trong khung aging; phần chi tiết + Balance không qua điều kiện này nên vẫn đúng.

- Data: kết quả SP gốc, JP/IV000269 `AccountType=Trx`, `AnalysisType=CUSTOMER`, BalanceAmt 1,439.32, Aging1..7 = 0. Các invoice cùng loại ở cột khác (IV000303 Aging1, IV000300 Aging2, IV000228 Aging4) vẫn lên.
- **TFS Live** (`Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\sp_rpt_PS_StatementOfAccount.sql`) so mức B ngày 2026-12-09: cả 2 nhánh đều `<>''STAKEHOLDER''` (dòng 833 / 1011) → client sửa riêng / sai, không marker Jira. TFS còn khối HUNZAPG-114 mà client không có → không chép đè cả file.
- Phạm vi: mọi SOA purchaser có bill 61-90 ngày chưa trả, không riêng lot này.
- Ngoài phạm vi: aging dùng `getdate()` chứ không theo As At (chạy As At ngày cũ sẽ lệch cột) — chưa sửa.

## Fix

Chỉ 1 chỗ trong `sp_rpt_PS_StatementOfAccount`, nhánh `IF(@WhereHasBalance = '')`, dòng `Aging3=CASE`:

```sql
-- tìm:
AnalysisType NOT IN (''STAKEHOLDER'',''CUSTOMER'')
-- thay:
AnalysisType<>''STAKEHOLDER'' /*JESSELTON-291 was: AnalysisType NOT IN (''STAKEHOLDER'',''CUSTOMER'')*/
```

Comment dạng `/* */` vì nằm trong chuỗi `@Sql` động. Đưa SP client về giống TFS ở dòng này.

## Test

1. Bản copy `sp_rpt_PS_StatementOfAccount_hoanglt` trên Live (file `work\JESSELTON-291\sp_rpt_PS_StatementOfAccount_hoanglt.sql`, chỉ khác tên proc + dòng Aging3): JP/IV000269 Aging3 = 1,439.32, mọi dòng khác giống bản gốc.
2. SP chính sau patch (2026-12-09): JP/IV000269 Aging3 = 1,439.32. Khung aging: 1,439.32 / 1,487.30 / 1,439.32 / 1,487.30 / 1,487.30 / 1,439.32 / 256,143.78 = 264,923.64, khớp Balance.
- Chưa xác nhận: chạy lại report SOA trên UI; drop `_hoanglt`.

## Changeset TFS

| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| — | không commit | 2026-12-09 | `sp_rpt_PS_StatementOfAccount` | TFS `Rel\IFCA.NET 4.0` đã đúng; chỉ sửa SP trên server client |
| `$/Property/Dev/BRANCHES/NET4.0_REL/Data Definition/Stored Procedures` + `$/Property/Rel/IFCA.NET 4.0/Source/Database Definition/Stored Procedures` | 100077 | 2026-12-10 | `sp_rpt_PS_StatementOfAccount.sql` | Fix #2 aging theo As At (`@AgingDate`), 1 changeset cho cả Dev + Rel; Julia test OK |

## Bài học

- Khung aging lệch với Balance đúng bằng 1 chứng từ → so điều kiện của từng cột AgingN trong SP; cột lỗi thường viết khác các cột còn lại.
- File SP lấy từ SSMS grid (OBJECT_DEFINITION copy) mất xuống dòng → không dùng tạo SP được (comment `--` nuốt code). Dùng Script As > CREATE To > File.

## Jira note (English)

**Tech:**
Root Cause: In SP `sp_rpt_PS_StatementOfAccount` on the client server (normal SOA branch, `@WhereHasBalance = ''`), the 61-90 days column (Aging3) used `AnalysisType NOT IN ('STAKEHOLDER','CUSTOMER')`, while all other aging columns use `AnalysisType <> 'STAKEHOLDER'`. Purchaser bills have AnalysisType = 'CUSTOMER', so every purchaser bill aged 61-90 days was dropped from the SOA aging box (A-23A-01: JP/IV000269, 1,439.32). The detail lines and balance were not affected. TFS standard (`Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\sp_rpt_PS_StatementOfAccount.sql`) is already correct; this was a local change on the server without a Jira marker. Fix: changed only the Aging3 condition to `AnalysisType <> 'STAKEHOLDER'` (marked `JESSELTON-291`), same as TFS. No new TFS commit. Status: Tested at SP level, A-23A-01 aging box now totals 264,923.64 and matches the balance.

**Non-tech:**
Root Cause: The SOA aging box skipped purchaser invoices that are 61-90 days old, so the aging total was lower than the statement balance (A-23A-01 missed JP/IV000269, 1,439.32). Fix: I corrected the SOA calculation so the 61-90 days column includes these invoices, the same as the standard version. Status: Tested, the aging total for A-23A-01 is now 264,923.64 and matches the balance. Please re-run the SOA to confirm.

## Feedback consultant 2026-12-09/10 — fix #2: aging theo ngày As At

### Feedback
1. SOA As At 31/10/2026: cột "<= 30 Days" và "31-60 Days" trống ("should not be empty").
2. "Total outstanding for A-23A-01 as at 31/10/26 should be RM 263,484.32".

### Root cause (đã xác nhận code + data)
- SP đọc ngày As At từ criteria (`DocumentDate<='yyyymmdd'`, khối ASPENPG-227 → `@ToDate`) nhưng chỉ dùng để lọc chứng từ (WHERE cuối SP). Cả 2 khối aging (2 nhánh) tính `datediff(dd,DocumentDate,getdate())` → As At ngày cũ thì mọi bill dồn sang cột già hơn, cột đầu trống.
- **TFS Rel cũng dùng `getdate()`** → hành vi của bản standard, không phải lệch deploy.
- Feedback 2: JP/IV000300 (BillID 45983) có DocumentDate/TransactionDate/DueDate/CreateDate = 06/11/2026 → đúng là không thuộc As At 31/10. Tổng đúng as at 31/10 = **261,997.02** = Balance SOA. 263,484.32 chính là tổng aging SAI trước fix #1. Đã hỏi lại consultant report nào ra 263,484.32.

### Fix #2 (trong `sp_rpt_PS_StatementOfAccount`)
1. Sau dòng `--end --ASPENPG-227` thêm:
```sql
-- JESSELTON-291: aging counted to the As At date (DocumentDate<= in criteria) instead of today; no As At = today
DECLARE @AgingDate VARCHAR(8) = CONVERT(VARCHAR(8), ISNULL(@ToDate, GETDATE()), 112)
```
2. Thay toàn bộ `getdate()` (chữ thường, Match case — 48 chỗ, đều nằm trong 2 khối aging kể cả dòng `--DaysN` đã comment) → `'''+@AgingDate+'''`.
- Không As At → giống cũ (hôm nay).

### Test
- Bản test `_hoanglt` v2 trên Live, criteria `UnitNo LIKE '%A-23A-01%' AND ProjectNo='JTT' AND DocumentDate<='20261031'`: <=30 = 0 · 31-60 = 1,439.32 (IV000269) · 61-90 = 1,487.30 (IV000228) · 91-120 = 1,487.30 (IV000216) · 121-150 = 2,926.62 (IV000214 + IV000200) · 151-180 = 0 · >180 = 254,656.48 → tổng 261,997.02 = Balance. IV000300/303 không lên.
- 2026-12-10: SP chính Live được ALTER bằng nội dung `_hoanglt` v2 (= Live sau fix #1 + fix #2), chạy lại ra đúng kết quả trên.
- Cột <=30 trống là ĐÚNG (không có bill tháng 10) — đã giải thích trong note gửi consultant.
- Chưa xác nhận: SOA trên UI; drop `_hoanglt`; Train chưa patch (SP Train có thể khác Live → sửa bằng Ctrl+H, không đè file Live).

### TFS / policy
- Fix #2 đổi hành vi standard → đã soạn tin hỏi Stanley: commit standard (Dev + Rel, chỉ 2 thay đổi, không đè file vì TFS có HUNZAPG-114) hay chỉ riêng JESSELTON (khi đó phải clone `sp_rpt_PS_StatementOfAccount_JESSELTON` + trỏ report, vì client không thuộc nhóm sửa thẳng Standard). Chờ trả lời.
- 2026-12-10: Julia test OK → commit standard Dev + Rel, CS 100077. Chỉ áp 2 thay đổi lên file TFS (DECLARE `@AgingDate` sau `--end --ASPENPG-227`; 48 `getdate()` trong 2 khối aging, bọc `--JESSELTON-291 start/end` trong chuỗi `@Sql`), đã kiểm đảo ngược = file gốc từng byte. Bản sửa + `_ORIG` ở `work\JESSELTON-291\tfs\`.

### Sự cố phụ
- Server Live đầy ổ C: do SQL Profiler để chạy lâu (`Prf*.tmp` 325 MB trong `%TEMP%\2` của Administrator) → SSMS báo "There is not enough space on the disk". Xoá Temp, tắt Profiler.

### Jira note fix #2 (English)

**Tech:**
Root Cause: `sp_rpt_PS_StatementOfAccount` reads the As At date from the criteria (`DocumentDate<=`, variable `@ToDate`) but only uses it to filter documents; both aging blocks calculate `datediff(dd, DocumentDate, getdate())`, so an SOA as at a past date shifts every bill to older columns and the first columns are empty. TFS standard has the same logic. Fix: added `@AgingDate = ISNULL(@ToDate, GETDATE())` and replaced `getdate()` in the aging blocks with `@AgingDate` (marked `JESSELTON-291`); without an As At date the result is the same as before. Status: Applied on Live SP; A-23A-01 as at 31/10/2026 gives 0 / 1,439.32 / 1,487.30 / 1,487.30 / 2,926.62 / 0 / 254,656.48 = 261,997.02, matching the SOA balance. Not committed to TFS yet, pending Stanley's decision.

**Non-tech:**
Root Cause: The SOA aging columns were always calculated up to today's date, even when an As At date was selected, so for an older As At date the amounts moved to older columns. Fix: the aging is now calculated up to the As At date. Status: Applied on Live. For A-23A-01 as at 31/10/2026 the 31-60 Days column shows JP/IV000269 (1,439.32) and the total 261,997.02 matches the balance; "<= 30 Days" is empty because there is no invoice dated in October 2026. Please re-run the SOA to confirm.

### Jira note fix #2 — bản cuối sau commit TFS (2026-12-10)

**Tech:**
Root Cause: `sp_rpt_PS_StatementOfAccount` reads the As At date from the criteria (`DocumentDate<=`, variable `@ToDate`) but only uses it to filter documents. Both aging blocks calculated `datediff(dd, DocumentDate, getdate())`, so an SOA as at a past date moved every bill into older columns and the first columns were empty. TFS standard had the same logic. Fix: I added `@AgingDate = ISNULL(@ToDate, GETDATE())` and replaced `getdate()` in both aging blocks with `@AgingDate` (marked `JESSELTON-291`); without an As At date the result is the same as before. Committed to TFS changeset 100077 (Dev `NET4.0_REL/Data Definition/Stored Procedures/sp_rpt_PS_StatementOfAccount.sql` and Rel `IFCA.NET 4.0/Source/Database Definition/Stored Procedures/sp_rpt_PS_StatementOfAccount.sql`). Status: Applied on JESSELTON Live and tested OK by Julia; A-23A-01 as at 31/10/2026 gives 0 / 1,439.32 / 1,487.30 / 1,487.30 / 2,926.62 / 0 / 254,656.48 = 261,997.02, matching the SOA balance. Train not patched yet.

**Non-tech:**
Root Cause: The SOA aging columns were always calculated up to today's date, even when an As At date was selected, so for an older As At date the amounts moved to older columns. Fix: the aging is now calculated up to the As At date; the change is also saved in the standard source (TFS changeset 100077). Status: Applied on Live and tested OK by Julia. For A-23A-01 as at 31/10/2026 the 31-60 Days column shows JP/IV000269 (1,439.32) and the total 261,997.02 matches the balance; "<= 30 Days" is empty because there is no invoice dated in October 2026.

## Đóng 2026-12-16

- Consultant test OK trên Live (fix #1 Aging3 + fix #2 aging theo As At). TFS CS 100077 (Dev + Rel). Train chưa patch (chưa xác nhận).
