# SWIBRACO-744 — In séc UOB: số đầu của Date nằm ngoài ô

- **Client:** SWIBRACO (DB local `Ibraco_Live`)
- **Màn hình:** CM > Payment > Print Cheque — RDL `CB_PaymentVoucherSummaryCheque_SWIBRACO` (dataset `pro_AC_GetPaymentVoucherSummaryCheque @PaymentID, 8, @Language`, SP standard)
- **Liên quan:** SWIBRACO-716 (canh séc Public Bank, cùng RDL)
- **Trạng thái:** ĐÓNG 2026-12-08 — user OK, đã áp Train + Live. CS Dev: 100008 · Rel: 100008.

## Root cause
Mọi ngân hàng dùng chung 1 RDL, Date in từng số cách nhau `Space(6)` theo phôi Public Bank (716). Ô Date phôi UOB nằm lệch phải hơn và hẹp hơn → cả dãy số lệch trái, số đầu rơi ra ngoài ô. Payee / Ringgit / Amount không lệch (không phải do đặt giấy). Khoảng cách ô chỉ ước lượng từ ảnh, không có số đo thước.

## Fix (chỉ RDL, không sửa SP / code web)
1. Sau `</DataSet>` của `PaymentDataSet`: thêm dataset `BankDataSet` — `SELECT p.CBPaymentID, p.ChequeNo, p.BankCode FROM View_AC_Payment p WHERE p.CBPaymentID IN (SELECT col FROM dbo.f_splitstr(@PaymentID, ',')) ORDER BY p.ChequeNo, p.CBPaymentID`.
2. `<Code>`, sau hàm `FormatDate`: thêm `IsUOB(BankCode)` (bắt đầu bằng `UOB`) và `ChequeDate(date, BankCode)`.
   - UOB: `iLead = 4` khoảng trắng đầu, `iGap = 5`, font 10.5pt (dời phải ~0.4cm, bước số ~0.72cm).
   - Ngân hàng khác: `iLead = 0`, `iGap = 6`, 10pt = như 716.
3. `Textbox36` (Date): Value → `=Code.ChequeDate(First(Fields!DocumentDate.Value), First(Fields!BankCode.Value, "BankDataSet"))`; FontSize → `=IIf(Code.IsUOB(First(Fields!BankCode.Value, "BankDataSet")), "10.5pt", "10pt")`.

Gói dùng: `work/SWIBRACO-744/update/2026-12-03/`. Bản nâng Date lên ~1.4mm (`_versions/..._v2.rdl`, gói 2026-12-08) KHÔNG dùng — user chốt giữ nguyên.

## Test
- In séc UOB thật: Date nằm trong ô ✔ (consultant "inside the box OK", sau đó user OK giữ nguyên vị trí dọc).
- Public Bank: chưa có xác nhận in lại sau fix (theo code thì chuỗi Date không đổi).

## Rủi ro còn lại
- Nhận biết UOB qua `BankCode LIKE 'UOB%'`; tài khoản UOB mới đặt mã khác sẽ in theo layout cũ.
- Ngân hàng khác (RHB, Affin, Maybank...) chưa kiểm; lệch thì thêm nhánh trong `ChequeDate`.
- Số tiền bằng chữ quá dài: "ONLY **" xuống dòng dưới dòng kẻ (thấy trên ảnh test), ngoài phạm vi ticket.

## So TFS
TFS Live: gốc = `Rel\IFCA.NET 4.0\Customization\SWIBRACO\4.0 Reports\CB_PaymentVoucherSummaryCheque_SWIBRACO.rdl`; Gunner xác nhận TFS Rel = Train = Live (2026-12-03), không so file server.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_REL` | 100008 | 2026-12-08 | `CB_PaymentVoucherSummaryCheque_SWIBRACO.rdl` | |
| `$/Property/Rel/IFCA.NET 4.0` | 100008 | 2026-12-08 | `Customization/SWIBRACO/4.0 Reports/CB_PaymentVoucherSummaryCheque_SWIBRACO.rdl` | |

## Note Jira
**Tech:** Root Cause: All banks share one cheque report (CB_PaymentVoucherSummaryCheque_SWIBRACO.rdl) and the date spacing was set for the Public Bank cheque form (SWIBRACO-716); the date boxes on the UOB form are further right and narrower, so the first digit was printed outside the box. Fix: changed the RDL only (Textbox36, new dataset BankDataSet, new functions IsUOB / ChequeDate) so that payments with BankCode starting with "UOB" use their own date position and spacing; other banks keep the existing layout; no stored procedure or web file changed. TFS path: Rel/IFCA.NET 4.0/Customization/SWIBRACO/4.0 Reports (changeset 100008). Status: Updated on Train and Live, UOB cheque printed and confirmed OK by user.

**Non-tech:** Root Cause: All banks use the same cheque layout in the system, but the date boxes on the UOB cheque are in a different position from Public Bank, so the first digit was printed outside the box. Fix: I updated the cheque report (CB_PaymentVoucherSummaryCheque_SWIBRACO, changeset 100008) so that UOB cheques use their own date position; other banks are not changed. Status: Updated on Train and Live, UOB cheque printed and confirmed OK by user.
