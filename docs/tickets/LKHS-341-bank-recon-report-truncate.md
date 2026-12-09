# LKHS-341 — Bank Reconciliation Report báo system error ở 1 kỳ

- **Client:** LKHS (Live), company 182, bank UOB `920-342...` (BankAccountID 16)
- **Màn hình:** CM > Cashiering Report > Bank Reconciliation — `Sys_Report` EN247, RDL SSRS `CB_BankReconciliationStatement`
- **Trạng thái:** ĐÓNG 2026-12-09 — consultant OK, đã áp Live (Gunner upload Live, in 30/11/2026 OK ngày 2026-12-09). CS Dev SG: 100019 · Rel SG: 100019.

## Triệu chứng
In 30/11/2026: `Query execution failed for dataset 'ReportMainDataSet' (rsErrorExecutingCommand)`. Cùng bank, 31/12/2026 in được.

## Root cause (xác nhận bằng data Live + in lại sau fix)
`ReportMainDataSet` tạo `#TempCashieringReport` rồi `INSERT ... EXEC ACCashieringReportLedgerByPeriod @CompanyID, @Year, @Month, @BankAccountID, @Language, 'Y'`. Cột chữ của bảng tạm ngắn hơn cột SP trả ra (255/100/50 so với 500/500/100). Kỳ 11/2026 SP trả 44 dòng, trong đó `LKHS/CB/COR/26-0021` có `Description` 263 ký tự > `NVARCHAR(255)` → INSERT lỗi truncate, cả dataset hỏng. SSRS tắt remote errors nên không thấy câu lỗi gốc.

## Fix (chỉ RDL, không sửa SP / data / layout)
Trong `ReportMainDataSet`, khối `CREATE TABLE #TempCashieringReport`, 11 cột, mỗi dòng có comment `-- LKHS-341 was <cũ>`:
- → `NVARCHAR(500)`: `CompanyName`, `BankName`, `Description`, `Trx_Type_Descs` (was 255), `BusinessBy` (was 100)
- → `NVARCHAR(100)`: `BankCode`, `DocNo`, `ChequeNo`, `BusinessRefNo`, `RefNo`, `BankNO` (was 50)

File: `work/LKHS-341/CB_BankReconciliationStatement.rdl`; bản Live trước fix: `..._ORIG.rdl`.

## Test
- Live, 30/11/2026: in được ✔ (2026-12-09).
- In lại 31/12/2026 và so số với màn hình Bank Reconciliation: chưa có xác nhận.

## Nghi vấn chưa xác nhận (ngoài phạm vi ticket)
RDL truyền năm/tháng dương lịch của `@Date`, nhưng SP với `@IsByPeriod='Y'` tra `GL_AccountPeriod` theo Year/Month. Gọi kỳ 11/2026 ra phiếu có TrxDate 10/12/2025 → có thể năm tài chính lệch dương lịch, `DebitAmt`/`CreditAmt` trong report có thể trống hoặc sai kỳ. Consultant báo số sai → kiểm chỗ này trước.

## So TFS
TFS Live: so `CB_BankReconciliationStatement.rdl` ngày 2026-12-09, mức C → Live = Rel SG = Dev SG `Reports` (trước fix), không lệch deploy. Bản Malaysia là RDL khác (không có bảng tạm, data source khác), không dính lỗi này.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100019 | 2026-12-09 | `Reports/CB_BankReconciliationStatement.rdl` | |
| `$/Property/Rel/IFCA.NET 4.0_SG` | 100019 | 2026-12-09 | `Reports/CB_BankReconciliationStatement.rdl` | |
| `$/Property/Dev/BRANCHES/NET4.0_REL`, `$/Property/Rel/IFCA.NET 4.0` | 100016 | 2026-12-09 | `CB_BankReconciliationStatement.rdl` | Check in NHẦM bản LKHS sang nhánh Malaysia — đã rollback ở 100020 |
| `$/Property/Dev/BRANCHES/NET4.0_REL`, `$/Property/Rel/IFCA.NET 4.0` | 100020 | 2026-12-09 | `CB_BankReconciliationStatement.rdl` | Rollback 100016, file về bản Malaysia cũ |

## Note Jira
**Tech:** Root Cause: In report EN247 (CB_BankReconciliationStatement.rdl), ReportMainDataSet loads the result of ACCashieringReportLedgerByPeriod into a temp table whose text columns are shorter than the columns returned by the SP. For 30/11/2026 (company 182, UOB), transaction LKHS/CB/COR/26-0021 has a Description of 263 characters, but the temp table column is NVARCHAR(255), so the insert fails and the report shows the system error. Fix: I widened the 11 text columns of the temp table in the RDL to match the SP (marked LKHS-341). No change to the SP, data or report layout. TFS changeset 100019 (Dev SG and Rel SG), Reports/CB_BankReconciliationStatement.rdl. Status: Uploaded to the Live Report Server, the 30/11/2026 report now prints. Please verify.

**Non-tech:** Root Cause: One transaction included in the 30/11/2026 report (LKHS/CB/COR/26-0021) has a very long description (263 characters), and the report could only hold 255 characters, so it showed a system error. Fix: I updated the Bank Reconciliation report to accept longer descriptions. No transaction data was changed. TFS changeset 100019 (Dev SG and Rel SG), file CB_BankReconciliationStatement.rdl. Status: Updated on Live and the 30/11/2026 report now prints. Please verify.
