-- Tax Adjustment Journal POSTED nhung khong co dong GL (LKHS-196/270/311/317/319/335/344)
-- Ky vong case loi: RecordStatus 'Accounted', GLLines = 0, PM_LedgerMain 'New'
-- Fix: UPDATE GL_VoucherMain SET RecordStatus = 'Active' /*Accounted*/ WHERE VoucherMainID = <id>
--      (Approved -> Active thi xoa them ApprovedUserID/ApprovedDate; PM_LedgerMain/PM_ProjectLedger -> New neu khac)
--      -> user bam Approve tren man GL > Journal Management > Tax Adjustment Journal + Journal Posting lai
-- Root cause (LKHS-344): duyet o man khac -> ApprovedDate <> CreateDate (Approve dung gan ApprovedDate = CreateDate)
DECLARE @VNo varchar(50) = 'S37/GL/TXADJ/27-0011';

SELECT vm.VoucherMainID, vm.AccountSettingID, vm.Year, vm.Month, vm.VoucherCategory,
       vm.VoucherNo, vm.RecordStatus, vm.BaseDebitAmt, vm.BaseCreditAmt,
       vm.ApprovedUserID, vm.ApprovedDate, vm.PostUserID, vm.PostDate,
       (SELECT COUNT(*) FROM GL_Voucher v WHERE v.VoucherMainID = vm.VoucherMainID) AS GLLines
FROM GL_VoucherMain vm
WHERE vm.VoucherNo = @VNo;

SELECT vm.CreateDate, vm.ApprovedDate FROM GL_VoucherMain vm WHERE vm.VoucherNo = @VNo;  -- khac nhau = duyet sai man

SELECT TOP 20 lm.LedgerMainID, lm.CompanyID, lm.DocumentNo, lm.RecordStatus, lm.BaseDebitAmount
FROM PM_LedgerMain lm
WHERE lm.RefTable = 'GL_VoucherMain'
  AND lm.RefRecordID IN (SELECT VoucherMainID FROM GL_VoucherMain WHERE VoucherNo = @VNo);

-- Quet toan bo case loi tuong tu
-- SELECT vm.VoucherMainID, vm.VoucherNo, vm.Year, vm.Month, vm.PostDate
-- FROM GL_VoucherMain vm
-- WHERE vm.VoucherCategory = 'TaxAdjustment' AND vm.RecordStatus = 'Accounted'
--   AND NOT EXISTS (SELECT 1 FROM GL_Voucher v WHERE v.VoucherMainID = vm.VoucherMainID);

-- Quet phieu TaxAdjustment bi duyet sai man (chua sua lai)
-- SELECT VoucherMainID, VoucherNo, RecordStatus, CreateDate, ApprovedDate, ApprovedUserID
-- FROM GL_VoucherMain
-- WHERE VoucherCategory = 'TaxAdjustment' AND ApprovedDate IS NOT NULL AND ApprovedDate <> CreateDate;
