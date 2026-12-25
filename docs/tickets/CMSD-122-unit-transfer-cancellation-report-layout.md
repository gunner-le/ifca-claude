# CMSD-122 — Unit Transfer/Sales Cancellation Report: chỉnh layout

- Client: CMSD · Jira type: Task (không phải bug)
- Màn hình: Property Sales > AR Reporting > Unit Transfer/Sales Cancellation Report
- RDL `PS_TransferSalesCancellationRPT`, view `View_PS_UnitChange`
- Trạng thái (2026-12-25): FIXED Train — chờ consultant. Gunner in thử trên localhost OK, đã check in Dev + Rel, đã upload Train. **Chưa lên Live; chưa kiểm bản export PDF.**

## 1. Yêu cầu
1. Dời Status / Type / Transfer/Cancel Date sang phải, căn trái.
2. Thêm khoảng trống giữa Special Discount Amount và Reason.
3. Thêm khoảng cách và line giữa Detail và Summary.

## 2. Bản dùng làm gốc
- RDL đang chạy ở CMSD (Gunner lấy từ server, in ra khớp file) là bản cũ: 16 cột, "SPA Date", schema 2008.
- TFS Rel chuẩn: 17 cột, "Signing Date", thêm "Sales Person", thêm lọc `SaleStatus = 'Return'`. Ảnh consultant (SERAI SDN BHD) khớp bản này; chưa rõ chụp ở môi trường nào.
- Chốt: sửa trên RDL của CMSD, không đưa bản Rel lên (lọc `Return` có thể đổi số dòng / số tổng, ngoài phạm vi ticket).

## 3. Fix (chỉ RDL, tablix `table1`; không đụng query / công thức)
- Cột 5 (SPA Date) 1.49459 → 1.79459 cm; cột 12 (Reason) 2.36187 → 2.66187 cm; cột 13 (Remarks) 3.19999 → 2.59999 cm. Tổng vẫn 29.02021 cm (khổ in 29.1 cm).
- `textbox82`, `textbox5` (Transfer/Cancel Date): `TextAlign` Center → Left.
- `textbox86`, `textbox15` (Reason): `PaddingLeft` 10pt (data cũ 2pt).
- Thêm 1 row 0.4 cm trước row `textbox117` (Total Unit By Block): `textboxDetailLine`, `ColSpan` 16, `BottomBorder` Solid; thêm 1 `TablixMember` (`KeepWithGroup` Before) ngay sau member Detail. Line hiện ở mỗi block.
- Chiều cao tablix / body +0.4 cm.

## 4. Test
- XML hợp lệ, số row = số member (25), diff với `_ORIG` chỉ gồm các chỗ trên.
- In thử trên localhost (TAIBAH PROPERTIES): đủ 3 yêu cầu, vẫn 5 unit, 1,830,000.00.

## 5. Còn mở
- Hỏi consultant: ảnh chụp ở môi trường nào, CMSD có cần cột Sales Person không.
- Bản chuẩn `Dev\BRANCHES\NET4.0_REL\Reports` lặp `P.PhaseDesc` trong subquery (Rel không lặp) → nhiều khả năng lỗi trùng tên cột khi chạy; chưa chạy thử, chưa sửa.
- Label "Total Seling Price" sai chính tả sẵn có, chưa ai yêu cầu sửa.

## TFS Live
TFS Live: so `PS_TransferSalesCancellationRPT.rdl` ngày 2026-12-25, mức A (+ xem cấu trúc) → khác, bản CMSD cũ hơn bản chuẩn Rel. Gói e-invoice CMSD trước đó chưa có file này.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_REL/E-Invoice Client Deployment/CMSD/Deployment Package/Reports` | 100397 | 2026-12-25 | `PS_TransferSalesCancellationRPT.rdl` | add |
| `$/Property/Rel/IFCA.NET 4.0/E-Invoice Client Deployment/CMSD/Deployment Package/Reports` | 100397 | 2026-12-25 | `PS_TransferSalesCancellationRPT.rdl` | add, cùng file |

## Note Jira
**Tech:** Root Cause: This is a layout request, not a system error. In `PS_TransferSalesCancellationRPT.rdl`, the columns were too close together and there was no line between the detail and the summary. Fix: I moved Status, Type and Transfer/Cancel Date to the right and aligned them to the left, added space between Special Discount Amount and Reason, and added a spacing row with a full-width line above Total Unit By Block. The Remarks column is slightly narrower so the total report width stays the same. No change to the query or the amounts. TFS changeset 100397 (Dev and Rel): `E-Invoice Client Deployment/CMSD/Deployment Package/Reports/PS_TransferSalesCancellationRPT.rdl`. Status: Committed to Dev and Rel. Ready for testing on Train. I will update Live after you confirm.

**Non-tech:** Root Cause: This is a layout request, not a system error. Some columns were too close together and there was no line between the detail and the summary. Fix: I moved the Status, Type and Transfer/Cancel Date columns to the right, added space before the Reason column, and added a line between the detail and the summary. The amounts are not changed (TFS changeset 100397). Status: Ready for testing on Train. I will update Live after you confirm.
