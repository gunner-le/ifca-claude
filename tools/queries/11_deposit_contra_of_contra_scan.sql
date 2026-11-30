-- RM Deposit over-contra: contra done on a negative contra line instead of the original deposit OR (LKHS-339).
-- Expect 0 rows. Any row = contra sourced from a contra line -> needs patch (consultant must name the correct OR).
-- Pattern: contra line CB_Receipt (DocumentAmt < 0, RefTable='CB_Receipt', RefRecordID = original OR);
--          MC_Fee collection RefRecordID = original OR, ContraID = contra line;
--          AR_AllocDeposit CBReceiptID = original OR, AllocID = AR_Allocation of OR -> deposit bill (ARDI), AllocContraID = contra line.

-- 1. CB_Receipt: contra line whose source is another negative line
SELECT TOP 100
       c.CompanyID, c.CBReceiptID AS BadContraID, c.DocNo, c.DocumentDate, c.DocumentAmt, c.CreateDate,
       s.CBReceiptID AS SrcID, s.DocumentDate AS SrcDate, s.DocumentAmt AS SrcAmt, s.AllocBalance AS SrcBal,
       s.RefRecordID AS SrcOrigOR_ID,
       f.CBReceiptID AS FeeID, f.DocNo AS FeeDocNo, f.AllocBalance AS FeeBal, f.GLRefRecordID1 AS FeeGL
FROM CB_Receipt c
JOIN CB_Receipt s ON s.CBReceiptID = c.RefRecordID
LEFT JOIN CB_Receipt f ON f.ContraID = c.CBReceiptID
WHERE c.RefTable = 'CB_Receipt' AND c.DocumentAmt < 0 AND s.DocumentAmt < 0
ORDER BY c.CompanyID, c.CreateDate;

-- 2. AR_AllocDeposit: per-bill contra record without deposit-bill allocation / sourced from negative line
SELECT TOP 100 d.AllocDepositID, d.CBReceiptID, d.AllocID, d.ContraAmt, d.AllocContraID, d.CreateDate
FROM AR_AllocDeposit d
JOIN CB_Receipt r ON r.CBReceiptID = d.CBReceiptID
WHERE d.RecordStatus = 'Active'
  AND (d.AllocID = 0 OR r.DocumentAmt < 0);
