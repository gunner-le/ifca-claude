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

## Bài học

- Khung aging lệch với Balance đúng bằng 1 chứng từ → so điều kiện của từng cột AgingN trong SP; cột lỗi thường viết khác các cột còn lại.
- File SP lấy từ SSMS grid (OBJECT_DEFINITION copy) mất xuống dòng → không dùng tạo SP được (comment `--` nuốt code). Dùng Script As > CREATE To > File.

## Jira note (English)

**Tech:**
Root Cause: In SP `sp_rpt_PS_StatementOfAccount` on the client server (normal SOA branch, `@WhereHasBalance = ''`), the 61-90 days column (Aging3) used `AnalysisType NOT IN ('STAKEHOLDER','CUSTOMER')`, while all other aging columns use `AnalysisType <> 'STAKEHOLDER'`. Purchaser bills have AnalysisType = 'CUSTOMER', so every purchaser bill aged 61-90 days was dropped from the SOA aging box (A-23A-01: JP/IV000269, 1,439.32). The detail lines and balance were not affected. TFS standard (`Rel\IFCA.NET 4.0\Source\Database Definition\Stored Procedures\sp_rpt_PS_StatementOfAccount.sql`) is already correct; this was a local change on the server without a Jira marker. Fix: changed only the Aging3 condition to `AnalysisType <> 'STAKEHOLDER'` (marked `JESSELTON-291`), same as TFS. No new TFS commit. Status: Tested at SP level, A-23A-01 aging box now totals 264,923.64 and matches the balance.

**Non-tech:**
Root Cause: The SOA aging box skipped purchaser invoices that are 61-90 days old, so the aging total was lower than the statement balance (A-23A-01 missed JP/IV000269, 1,439.32). Fix: I corrected the SOA calculation so the 61-90 days column includes these invoices, the same as the standard version. Status: Tested, the aging total for A-23A-01 is now 264,923.64 and matches the balance. Please re-run the SOA to confirm.
