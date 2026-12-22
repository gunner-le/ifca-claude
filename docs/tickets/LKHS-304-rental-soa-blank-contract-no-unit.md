# LKHS-304 — Rental SOA (Opening Balance) trắng: hợp đồng không có dòng unit

- **Client:** LKHS, CompanyID 195 (S36 Paya Lebar Square). Debtor `AL01063Z04C030910315O` (DebtorID 1960, RentalID 246, Contract Closed), Prestige Optics
- **Màn hình:** Rental Mgt > Reporting > Customization > Statement Of Account (Opening Balance) (`Sys_Report` 559; Jira ghi nhầm "Opening Invoice") → SP `SP_RPT_MC_SOAOpeningBalance` → view `View_AR_DebtorRnR`
- **Trạng thái:** Train test OK 2026-12-22 (Gunner báo), đã áp Live 2026-12-22 (Gunner báo). ĐÓNG TẠM 2026-12-22 — chờ consultant test trên Live. Dev SG: 100302. Rel SG: 100340.

## Root cause (xác nhận bằng code + data, clone `LKHS_Live` restore 2026-12-15)
- SP lấy danh sách debtor từ `View_AR_DebtorRnR` (`DebtorName is not null and CompanyID=... and <criteria>`) rồi mới lấy giao dịch. View INNER JOIN `RT_RentalUnit`; hợp đồng 246 không có dòng unit → debtor bị loại → report trắng dù có bill/receipt.
- Không phải do Contract Closed: 115 hợp đồng Closed khác vẫn có unit. 8 hợp đồng Closed thiếu unit (RentalID 28, 171, 181, 243, 246, 271, 295, 314), đều tạo lúc migrate 2025-11-29 và không có trong `DM_RT_RentalUnit`; 6 debtor có bill, dư nợ = 0.
- Debtor 2176 `AL01063Z04C030910315` (không có `O`) là hợp đồng mới 492 của cùng tenant, có unit nên hiện bình thường.

## Fix (Gunner chọn sửa view thay vì patch data unit)
`View_AR_DebtorRnR`, nửa trên (trước `UNION`), marker `-- LKHS-304 start/end`, dòng cũ giữ comment:
- `RT_RentalUnit`, `MC_Unit`, `MC_PropertyArea`: INNER JOIN → LEFT JOIN.
- `MC_Property`: `ON u.PropertyID=pr.PropertyID` → `ON ISNULL(u.PropertyID, rc.PropertyID)=pr.PropertyID`.

Script: `work/LKHS-304/View_AR_DebtorRnR.sql` (ALTER), gốc `View_AR_DebtorRnR_ORIG.sql`. File TFS kiểu DROP/CREATE → chỉ thay khối marker, không copy đè.

View chỉ dùng trong `SP_RPT_MC_SOAOpeningBalance`, `SP_RPT_MC_SOADetails`, `SP_RPT_MC_SOAOpenInvoice` (đã dò source + DLL LKHS_Live, config `Sys_`).

## Test
- Clone Live (SELECT thân view): 466 → 475 dòng, không mất dòng cũ; thêm 8 debtor trên + debtor 2214 (hợp đồng `New`, chưa có tên nên SP vẫn bỏ qua).
- Clone Live, thân SP cho debtor 1960, 1900-01-01 → 2026-08-31: SP cũ Closing 381.50 (sai), SP có fix LKHS-240 Closing 0.00.
- Train 2026-12-20, Gunner `EXEC SP_RPT_MC_SOAOpeningBalance` sau khi ALTER: 5 dòng (MB101265, OR117373, SD101093), Closing 0.00. Train chưa có chứng từ tháng 8/2026.
- Clone Live 2026-12-22: thân SP mới + view mới cho 5 debtor (1960, 2176, 1837, 1992, 2045), kết quả đúng như LKHS-240/328.
- Chưa test: `SP_RPT_MC_SOADetails` / `SP_RPT_MC_SOAOpenInvoice` với view mới.
- Hạn chế: Unit No trống với các debtor này; lọc theo Block/Unit không ra.

## So TFS
TFS Live: so `View_AR_DebtorRnR.sql` (Rel SG + Dev SG) ngày 2026-12-19, mức B → giống clone Live. Malaysia khác (LEFT JOIN Area, owner qua `MC_OwnerShip`) nhưng vẫn INNER JOIN unit, chưa sửa.

## Việc còn lại
- Áp Live theo `work/LKHS-304/update/2026-12-22/README.md` (SP LKHS-240 + view; SP trùng với gói `work/LKHS-240/update/2026-12-22`, chỉ chạy 1 trong 2).
- Rel SG: view đã check in ở changeset 100340 (2026-12-22), cùng SP LKHS-240 và LKHS-238.
- **Live: chạy cùng lúc với SP fix LKHS-240/328** (chỉ chạy view thì Closing debtor này ra 381.50).

- 2026-12-22: Gunner đã update Live. Còn lại: in report trên Live, consultant xác nhận.

## Changeset TFS
| Nhánh | Changeset | Ngày | File/object | Ghi chú |
|---|---|---|---|---|
| `$/Property/Dev/BRANCHES/NET4.0_SG` | 100302 | 2026-12-20 | `Data Definition/Views/View_AR_DebtorRnR.sql` | |
| `$/Property/Rel/IFCA.NET 4.0_SG` | 100340 | 2026-12-22 | `Data Definition/View/View_AR_DebtorRnR.sql` | Chung changeset với LKHS-240, LKHS-238 |

## Note Jira
**Tech:** Root Cause: SP SP_RPT_MC_SOAOpeningBalance gets the debtor list from View_AR_DebtorRnR, which uses an inner join to RT_RentalUnit. The contract of debtor AL01063Z04C030910315O (RentalID 246) is a migrated contract with no rental unit record, so the debtor was excluded and the report was blank. 8 closed contracts have the same issue. Fix: I changed the view to left join the unit, and to take the property from the contract when there is no unit. No data change. TFS changeset 100302 (Dev SG), 100340 (Rel SG), View_AR_DebtorRnR.sql. Status: Tested on Train and updated on Live on 22/12/2026 together with the LKHS-240 fix. Please help to verify on Live.

**Non-tech:** Root Cause: The old contract of this debtor was migrated without a unit, and the Statement of Account only listed debtors with a unit, so the report was blank. 8 closed contracts have the same issue. Fix: The report now also includes debtors whose contract has no unit. Unit No. will be blank for them, and they will not be found when filtering by Block or Unit No. TFS changeset 100302 (Dev SG), 100340 (Rel SG), View_AR_DebtorRnR.sql. Status: Tested on Train and updated on Live on 22/12/2026. Please help to verify on Live.
