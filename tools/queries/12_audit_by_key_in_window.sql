-- Lịch sử 1 bản ghi trong khung giờ hẹp: nhẹ hơn 01 nhiều khi bảng audit lớn (01 LIKE '%...' quét cả AUDIT_LOG_DATA).
-- Thay: <Table>, <KeyCol>, <KeyValue>, <start>, <end> (lấy từ CreateDate / ModifyDate của bản ghi).
-- Bài học HUNZAPG-198: audit AR_Trx ghi TÊN debtor ở cột 'Debtor', không có 'DebtorID' -> đừng lọc COL_NAME khi chưa xem đủ cột.
IF OBJECT_ID('tempdb..#alt') IS NOT NULL DROP TABLE #alt;

SELECT AUDIT_LOG_TRANSACTION_ID, AUDIT_ACTION_ID, APP_NAME, MODIFIED_BY, MODIFIED_DATE
INTO #alt
FROM [IFCANetAudit_R2_8].dbo.AUDIT_LOG_TRANSACTIONS
WHERE TABLE_NAME = '<Table>'
  AND MODIFIED_DATE >= '<start>' AND MODIFIED_DATE < '<end>';

SELECT TOP 500 a.AUDIT_LOG_TRANSACTION_ID, a.AUDIT_ACTION_ID /*1=U 2=I 3=D*/, a.APP_NAME, a.MODIFIED_BY, a.MODIFIED_DATE,
       ald.PRIMARY_KEY_DATA, ald.COL_NAME, ald.OLD_VALUE_LONG, ald.NEW_VALUE_LONG
FROM #alt a
JOIN [IFCANetAudit_R2_8].dbo.AUDIT_LOG_DATA ald ON ald.AUDIT_LOG_TRANSACTION_ID = a.AUDIT_LOG_TRANSACTION_ID
WHERE ald.PRIMARY_KEY_DATA LIKE '%[[]<KeyCol>]=<KeyValue>'
ORDER BY a.MODIFIED_DATE, a.AUDIT_LOG_TRANSACTION_ID, ald.COL_NAME;
