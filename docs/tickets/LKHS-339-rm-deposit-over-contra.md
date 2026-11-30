# LKHS-339 — Deposit bị contra 2 lần (contra trên dòng contra âm) — patch data

- **Client / môi trường:** LKHS (Singapore), company **S36 Paya Lebar Square** (CompanyID 195). Patch đã chạy **Live Testing** (consultant test OK) rồi **Live** (2026-11-30, 10 rows affected).
- **Màn hình / menu:** Rental Management > A/c Receivable > AR Transaction > Collection > **Deposit** (list Deposit Collection) → nút **Contra** (popup `McAccount/ArDepositCountervail.aspx?CurID=<CBReceiptID>`). AR Collection liên quan: Collection > Receivable → Manual Allocation (`McAccount/ArManualAllocation.aspx`), field "Original OR".
- **Consultant:** Valerie (user tạo contra = UserID 283).
- **Trạng thái:** PATCHED Live 2026-11-30 — chờ consultant confirm. Root cause chưa sửa code (đề xuất `docs/de-xuat-sua-tan-goc.md` mục 8).
- **TFS:** không commit (patch data only, không đụng code/SP).

## Yêu cầu consultant
2 case cùng mô hình (consultant báo case thứ 2 "Youth" sau):

| Debtor | OR deposit đã contra hết 01/11 | OR đúng phải contra 01/12 | AR Collection (MC_Fee) | Amount |
|---|---|---|---|---|
| Hanbaobao Pte. Ltd. (DebtorID 1972) | S36/CT/OR/26-1494 (01/10/2026) | S36/CT/OR/26-1520 (01/11/2026) | S36/CT/OR/26-1534 | 149.59 |
| Youth Station Pte Ltd (DebtorID 1877) | S36/CT/OR/26-1502 (01/10/2026) | S36/CT/OR/26-1521 (01/11/2026) | S36/CT/OR/26-1533 | 247.66 |

Patch yêu cầu: (a) dòng contra 01/12 của OR cũ → chuyển sang OR đúng; (b) OR đúng Contra = full, Balance 0; (3) AR Collection "Original OR" → OR đúng; "check internal table reference".

## Nghiệp vụ / cấu trúc contra deposit (ĐÃ XÁC NHẬN bằng data contra chuẩn 1497, 1523)
Contra = chuyển tiền deposit (`CB_Receipt.ReceiptType='MC_Deposit'`) sang collection công nợ (`MC_Fee`) để allocate vào invoice. 1 lần contra ghi:
1. **OR deposit gốc** (dương): `AllocBalance` → 0 (list hiện Contra Amount = amount — cột tính, `CB_Receipt.ContraAmt` luôn NULL).
2. **Dòng contra âm** (`CB_Receipt`, cùng `DocNo` + `ReceiptType` MC_Deposit, `DocumentAmt` âm, `DocumentDate` = ngày contra, `TransactionDate` = **copy từ OR gốc**, `RefTable='CB_Receipt'`, `RefRecordID` = OR gốc, `AllocBalance` = |amount| giữ nguyên). Không `CB_Trx`/GL.
3. **AR Collection** `MC_Fee` (DocNo mới, Is Contra): `RefRecordID` = **OR gốc** (= "Original OR"), `ContraID` = dòng contra âm. GL chỉ sinh khi allocate vào invoice.
4. **`AR_AllocDeposit`** (1 dòng/contra): `CBReceiptID` = OR gốc, `AllocID` = `AR_Allocation` của OR gốc vào **bill deposit ARDI** (OR deposit luôn có 1 allocation Active vào bill ARDI cùng ngày, `S36/CT/ARDI/...`), `ContraAmt`, `AllocContraID` = dòng contra âm. Lưới "Deposit" trong popup Contra (Deposit Balance / Deposit Contra theo bill) đọc từ bảng này theo `AllocID`.

## Root cause (ĐÃ XÁC NHẬN)
- Dòng contra âm vẫn có `AllocBalance` = |amount| → hiện "Balance Amount" > 0 trên list Deposit Collection → màn Contra cho contra **trên chính dòng contra âm**, không chặn.
- 29/11/2026 (12:50:44 Youth, 12:54:49 Hanbaobao) user chọn dòng âm 01/11 của 1502/1494 (cùng debtor, cùng số tiền với OR đúng 1521/1520) thay vì OR đúng. Hệ thống: set `AllocBalance` dòng âm (90946/90944) → 0; sinh dòng contra âm mới (90998/91000) `RefRecordID` = dòng âm; MC_Fee (90999/91001) `RefRecordID` = dòng âm; `AR_AllocDeposit` (137/138) `CBReceiptID` = dòng âm, **`AllocID = 0`** (dòng âm không có allocation bill ARDI) → ARDI của OR đúng vẫn hiện Deposit Contra 0.
- Consultant không simulate được vì thử contra lại OR gốc dương (Balance 0 → bị chặn); lỗi chỉ xảy ra khi chọn dòng âm.
- Quét toàn DB (contra có nguồn là dòng âm): chỉ đúng 2 case này.

## IDs
| | Hanbaobao | Youth |
|---|---|---|
| OR cũ gốc (01/10) | 90933 (AllocID ARDI 2040105) | 90941 (2040113) |
| Dòng contra âm 01/11 (nguồn sai) | 90944 | 90946 |
| OR đúng (01/11) | 90969 (AllocID ARDI 2040178, bill 498135 ARDI-0058) | 90970 (2040179, bill 498136 ARDI-0059) |
| Dòng contra âm 01/12 (sai) | 91000 | 90998 |
| MC_Fee | 91001 (OR-1534) | 90999 (OR-1533) — có 1 `AR_Allocation` 2040239 Inactive, không ảnh hưởng |
| `AR_AllocDeposit` sai | 138 (AllocContraID 91000) | 137 (AllocContraID 90998) |

## Đã sửa gì (patch data, 10 UPDATE)
Vòng 1 (`CB_Receipt`, 8 dòng) chạy Live Testing → consultant T1a/T1b: lưới Deposit popup Contra vẫn sai (ARDI-0058/0059 Deposit Balance còn full, Contra 0) → sót `AR_AllocDeposit` → vòng 2 (2 dòng). Live chạy script gộp 10 UPDATE (2026-11-30).

```sql
-- Hanbaobao
UPDATE CB_Receipt SET DocNo = N'S36/CT/OR/26-1520' /*was 1494*/, RefRecordID = 90969 /*was 90944*/, TransactionDate = '2026-11-01' /*was 2026-10-01*/
WHERE CBReceiptID = 91000 AND CompanyID = 195 AND RefRecordID = 90944;
UPDATE CB_Receipt SET AllocBalance = 0 /*was 149.59*/ WHERE CBReceiptID = 90969 AND CompanyID = 195 AND AllocBalance = 149.59;
UPDATE CB_Receipt SET AllocBalance = 149.59 /*was 0*/ WHERE CBReceiptID = 90944 AND CompanyID = 195 AND AllocBalance = 0;
UPDATE CB_Receipt SET RefRecordID = 90969 /*was 90944*/ WHERE CBReceiptID = 91001 AND CompanyID = 195 AND RefRecordID = 90944;
UPDATE AR_AllocDeposit SET CBReceiptID = 90969 /*was 90944*/, AllocID = 2040178 /*was 0*/
WHERE AllocContraID = 91000 AND CBReceiptID = 90944 AND AllocID = 0;
-- Youth
UPDATE CB_Receipt SET DocNo = N'S36/CT/OR/26-1521' /*was 1502*/, RefRecordID = 90970 /*was 90946*/, TransactionDate = '2026-11-01' /*was 2026-10-01*/
WHERE CBReceiptID = 90998 AND CompanyID = 195 AND RefRecordID = 90946;
UPDATE CB_Receipt SET AllocBalance = 0 /*was 247.66*/ WHERE CBReceiptID = 90970 AND CompanyID = 195 AND AllocBalance = 247.66;
UPDATE CB_Receipt SET AllocBalance = 247.66 /*was 0*/ WHERE CBReceiptID = 90946 AND CompanyID = 195 AND AllocBalance = 0;
UPDATE CB_Receipt SET RefRecordID = 90970 /*was 90946*/ WHERE CBReceiptID = 90999 AND CompanyID = 195 AND RefRecordID = 90946;
UPDATE AR_AllocDeposit SET CBReceiptID = 90970 /*was 90946*/, AllocID = 2040179 /*was 0*/
WHERE AllocContraID = 90998 AND CBReceiptID = 90946 AND AllocID = 0;
```
- Thêm (consultant không nêu): trả `AllocBalance` dòng âm 01/11 (90944/90946) về |amount| như mọi dòng contra khác.
- Không cần patch: `AR_Allocation` (deposit → ARDI chuẩn; 2040239 Inactive), GL/`CB_Trx` (contra không sinh; MC_Fee chưa allocate), refund. Không cần `CBUpdateAccountBalance`.
- Mỗi UPDATE trên `CB_Receipt` in thêm `(0 rows affected)` — trigger trên `CB_Receipt` (chưa xem trigger).
- Post-check: `tools/queries/11_deposit_contra_of_contra_scan.sql` → 0 dòng.

## Test
- Live Testing: consultant T1a/T1b (sau vòng 2 OK). Live: 10 × `(1 row affected)` 2026-11-30.
- Kết quả mong đợi: Deposit Collection — OR cũ 01/10 Bal 0/Contra full; dòng âm 01/11 Bal = amount/Contra 0; OR đúng 01/11 Bal 0/Contra full; dòng âm 01/12 mang DocNo OR đúng. Popup Contra OR đúng: ARDI Deposit Balance 0, Deposit Contra full. AR Collection 1533/1534 Original OR = 1521/1520.

## Bài học
- Vòng 1 kết luận "chỉ `CB_Receipt`" quá sớm → sót `AR_AllocDeposit`. Patch data có bảng phụ: tìm bảng theo cột (`INFORMATION_SCHEMA` `%Contra%`…) **và/hoặc** audit các bảng bị ghi trong đúng thời điểm thao tác lỗi, trước khi khẳng định "không bảng nào khác".
- Màn hình popup có lưới chi tiết (theo bill) thường đọc bảng khác header — kiểm cả lưới chi tiết sau patch.
- Đừng hứa "ID trên Live có thể khác" khi đã điều tra trên DB clone Live — ID giống; chỉ data phát sinh sau clone mới khác (giữ pre-check + điều kiện chặn giá trị cũ).

## Note Jira (EN)

**Tech:**
Root Cause: The Contra screen (Deposit Collection > Contra, ArDepositCountervail.aspx) allows contra on a contra line. The negative contra line in CB_Receipt keeps AllocBalance = amount, so it shows a Balance Amount and can be selected. On 29/11/2026 the 2nd contra was done on the 01/11/2026 negative line of S36/CT/OR/26-1494 (CBReceiptID 90944) and S36/CT/OR/26-1502 (90946) instead of S36/CT/OR/26-1520 / 1521. The new contra line, collection S36/CT/OR/26-1534 / 1533 and AR_AllocDeposit (AllocID = 0) were linked to the negative line. Only these 2 cases exist in the database. Fix: Data patch only, no TFS commit, no code change. 10 UPDATEs on Live (30/11/2026): CB_Receipt 91000/90998 (DocNo, RefRecordID, TransactionDate → OR-1520/1521), 90969/90970 (AllocBalance 0), 90944/90946 (AllocBalance restored), 91001/90999 (RefRecordID → OR-1520/1521); AR_AllocDeposit rows with AllocContraID 91000/90998 (CBReceiptID → 90969/90970, AllocID → 2040178/2040179). No GL, CB_Trx, allocation or refund affected. Status: Patched on Live Testing (verified by consultant) and Live. Screen fix to block contra on negative lines is not done yet.

**Non-tech:**
Root Cause: The negative contra line created by the 1st contra still shows a Balance Amount, and the system allowed it to be contra again. On 29/11/2026 the 01/12/2026 contra was done on the old contra line of S36/CT/OR/26-1494 and S36/CT/OR/26-1502 instead of S36/CT/OR/26-1520 and S36/CT/OR/26-1521, which is why it could not be simulated from the original OR. Fix: Data patch only (no program change): the 01/12/2026 contra now belongs to S36/CT/OR/26-1520 / 1521 (Contra 149.59 / 247.66, Balance 0.00, deposit bills ARDI-0058 / 0059 updated), collections S36/CT/OR/26-1534 / 1533 now show Original OR 1520 / 1521, and the 01/11/2026 contra lines of 1494 / 1502 are back to normal. Status: Done on Live Testing and Live. Until the screen is fixed, please only contra on lines with a positive Receipt Amount.
