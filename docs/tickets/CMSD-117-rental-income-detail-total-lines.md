# CMSD-117 — Rental > Rental Income Detail Report: line và chữ ở phần Total

- Client: CMSD
- Report: `Sys_Report` **407** (Rental, EN), RDL `MC_Report_Calc_RentalFee`, view `view_RT_Calc_RentalFee`.
- Trạng thái (2026-12-25): Gunner báo cơ bản xong. RDL đã sửa, đã commit Dev. **Chưa test trên Train, chưa lên Rel / Live.**

## 1. Yêu cầu (consultant, theo ảnh)
- a. Thêm 1 line phía trên dòng Project Total.
- b. "Project Total:" / "Grand Total:" nằm trên 1 dòng.
- c. Line dưới Grand Total đổi thành double line.

## 2. Nguyên nhân (xem trên RDL)
- Dòng Project Total chỉ có `BottomBorder`.
- `textbox39` / `textbox5` chỉ chiếm 1 cột (1.5 cm), `CanGrow = true` nên chữ xuống dòng.
- Line dưới Grand Total là `Solid`; dòng "No. of Record Selected" ngay dưới cũng có `TopBorder` Solid trùng chỗ.

## 3. Fix (chỉ RDL chuẩn, tablix `table1`; không đụng view / config / công thức)
- Dòng Project Total: thêm `<TopBorder><Style>Solid</Style></TopBorder>` trước `<BottomBorder>` ở mọi ô.
- `textbox39` và `textbox5`: `TextAlign` Right → Left; thêm `<ColSpan>3</ColSpan>` sau `</Textbox>` (rộng 5.5 cm); 2 ô trống bên phải (`textbox59`, `textbox94` / `textbox66`, `textbox95`) thay bằng `<TablixCell />`.
- Dòng Grand Total: `BottomBorder` Solid → `Double`, `Width` 2.25pt.
- `NoofRecordSelectedString`: bỏ `TopBorder` Solid.

## 4. Test
- Đã kiểm: XML hợp lệ, diff với `_ORIG` chỉ gồm 3 dòng trên.
- Chưa render / chưa chạy trên Train. Cần xem 3 điểm a, b, c trên màn hình và bản export PDF; số tổng phải giữ nguyên.

## 5. Ghi chú
- Trong ảnh, Balance không bằng Bill - Receivable - Adjustment ở vài dòng (vd RCM/RT000004: 6,440 - 100 - 0, Balance vẫn 6,440). Chưa kiểm view, ngoài phạm vi ticket.
- Khi lên Rel: file có sẵn (CS 46709), làm **edit**, áp đúng các chỗ ở mục 3.

## TFS Live
TFS Live: so `MC_Report_Calc_RentalFee.rdl` ngày 2026-12-24, mức A → bản CMSD trước khi sửa giống hệt bản chuẩn `Rel\IFCA.NET 4.0\Source\Reports`.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_REL/Reports` | 100390 | 2026-12-24 | `MC_Report_Calc_RentalFee.rdl` | add: Dev trước đó không có file này |
| `$/Property/Rel/IFCA.NET 4.0/Source/Reports` | chưa | | `MC_Report_Calc_RentalFee.rdl` | sẽ là edit |

## Note Jira (nháp, gửi sau khi đã update Train)
**Tech:** Root Cause: In `MC_Report_Calc_RentalFee.rdl` (Sys_Report 407), the Project Total row had no top border, the total labels used only one narrow column (1.5 cm) so the text wrapped, and the line below Grand Total was a single line. Fix: I added a top border to the Project Total row, merged the label cells across three columns, and changed the line below Grand Total to a double line. No change to the view, the amounts or the report setup. TFS changeset 100390 (Dev): `Dev/BRANCHES/NET4.0_REL/Reports/MC_Report_Calc_RentalFee.rdl`. Status: Committed to Dev. Not in Rel or Live yet.

**Non-tech:** Root Cause: The total section of the Rental Income Detail Report was missing a line, and the space for the total labels was too narrow. Fix: I added a line above Project Total, put "Project Total:" and "Grand Total:" in one line, and changed the line below Grand Total to a double line. The amounts are not changed (TFS changeset 100390). Status: Ready for testing on Train after the report is updated there. I will update Live after you confirm.
