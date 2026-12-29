-- 埋設案件答案（answer key）。想先自己探索的話，可以先不要載入。
-- 埋設案件答案
INSERT INTO demo_txn.anomaly_truth VALUES
 ('A1', '重複付款（供應商溢付）', 'sxm_duplicate_payment', 'payment', 'PAY-S03-1214-DUP', '與 PAY-S03-1210 同供應商、同金額，相隔 4 天'),
 ('A2', '拆單避開簽核門檻', 'sxm_structuring_detect', 'supplier', 'S01', 'PAY-S01-1124-A、PAY-S01-1125-B、PAY-S01-1126-C 連續三日，金額 12,624、12,100、11,900'),
 ('A3', '供應商與員工銀行帳號及地址相同', 'sxm_vendor_employee_collision', 'supplier', 'S06', 'S06 與 E04 相同'),
 ('A4', '週日深夜人工分錄', 'sxm_offhours_posting', 'journal_entry', 'JE-M-A4', NULL),
 ('A5A', '不允許的借貸組合', 'sxm_journal_anomaly', 'journal_entry', 'JE-M-A5A', NULL),
 ('A5B', '人工分錄摘要空白', 'sxm_journal_anomaly', 'journal_entry', 'JE-M-A5B', NULL),
 ('A6', '呆滯庫存', 'lxg_inventory_aging', 'opening_stock', 'LOT-OP-DRVOLD', '庫齡超過 180 天');

-- 假日不作業：落在補假日的單據順延到下一個工作日（同一天的先後順序不變）
UPDATE demo_txn.goods_receipt SET receipt_date = DATE '2026-10-27' WHERE receipt_date = DATE '2026-10-26';
UPDATE demo_txn.supplier_invoice SET invoice_date = DATE '2026-10-27', due_date = due_date + 1 WHERE invoice_date = DATE '2026-10-26';
UPDATE demo_txn.work_order SET release_date = DATE '2026-10-27' WHERE release_date = DATE '2026-10-26';
UPDATE demo_txn.work_order SET finish_date = DATE '2026-10-27' WHERE finish_date = DATE '2026-10-26';
UPDATE demo_txn.material_issue SET issue_date = DATE '2026-10-27' WHERE issue_date = DATE '2026-10-26';
UPDATE demo_txn.production_receipt SET receipt_date = DATE '2026-10-27' WHERE receipt_date = DATE '2026-10-26';
UPDATE demo_txn.shipment SET ship_date = DATE '2026-10-08' WHERE ship_date = DATE '2026-10-09';
UPDATE demo_txn.customer_invoice SET invoice_date = DATE '2026-10-08', due_date = due_date - 1 WHERE invoice_date = DATE '2026-10-09';
UPDATE demo_txn.stock_move SET move_date = DATE '2026-10-27' WHERE move_date = DATE '2026-10-26';
UPDATE demo_txn.stock_move SET move_date = DATE '2026-10-08' WHERE move_date = DATE '2026-10-09';
UPDATE demo_txn.journal_entry SET post_date = DATE '2026-10-27', posted_at = posted_at + INTERVAL '1 day' WHERE post_date = DATE '2026-10-26';
UPDATE demo_txn.journal_entry SET post_date = DATE '2026-10-08', posted_at = posted_at - INTERVAL '1 day' WHERE post_date = DATE '2026-10-09';
