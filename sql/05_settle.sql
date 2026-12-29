-- 05_settle.sql 庫存異動、收付款、現金異動、分錄、期初餘額與埋設案件

-- ---------- 庫存異動 ----------
INSERT INTO demo_txn.stock_move
SELECT lot_id, received_date, item_id, warehouse_id, lot_id, qty, 'OPEN', 'opening_stock', lot_id FROM demo_src.opening_stock;

INSERT INTO demo_txn.stock_move
SELECT g.gr_id, g.receipt_date, l.item_id, i.warehouse_id, g.lot_id, g.qty, 'GR', 'goods_receipt', g.gr_id
FROM demo_txn.goods_receipt g JOIN demo_txn.purchase_order_line l USING (po_id, line_no) JOIN demo_src.item i ON i.item_id = l.item_id;

INSERT INTO demo_txn.stock_move
SELECT p.pr_id, p.receipt_date, p.item_id, i.warehouse_id, p.lot_id, p.qty, 'PROD', 'production_receipt', p.pr_id
FROM demo_txn.production_receipt p JOIN demo_src.item i USING (item_id);

-- 領料依批次先進先出：在 stock_lot_balance view 之後才能逐批扣，這裡先記總量到「FIFO」批次，逐批分配由 view 計算
INSERT INTO demo_txn.stock_move
SELECT m.issue_id, m.issue_date, m.item_id, i.warehouse_id, 'FIFO', -m.qty, 'ISSUE', 'material_issue', m.issue_id
FROM demo_txn.material_issue m JOIN demo_src.item i USING (item_id);

INSERT INTO demo_txn.stock_move
SELECT l.ship_id || '-' || l.line_no, s.ship_date, l.item_id, i.warehouse_id, 'FIFO', -l.qty, 'SHIP', 'shipment', l.ship_id
FROM demo_txn.shipment_line l JOIN demo_txn.shipment s USING (ship_id) JOIN demo_src.item i USING (item_id);

-- ---------- 付款：同一供應商同一到期日的發票合併為一次付款 ----------
CREATE TEMP TABLE pay_batch AS
SELECT supplier_id, due_date, sum(amount) amount
FROM demo_txn.supplier_invoice
WHERE due_date <= DATE '2026-12-27'
GROUP BY supplier_id, due_date;

-- 正常付款：到期日付款；若到期日在週末或假日，提前到前一個工作日
INSERT INTO demo_txn.payment (payment_id, supplier_id, pay_date, amount)
SELECT 'PAY-' || b.supplier_id || '-' || to_char(b.due_date, 'MMDD'), b.supplier_id,
       (SELECT max(day) FROM demo_src.calendar_day c WHERE c.day <= b.due_date AND NOT c.is_weekend AND NOT c.is_holiday),
       b.amount
FROM pay_batch b
WHERE NOT (b.supplier_id = 'S01' AND b.due_date = DATE '2026-11-25');

INSERT INTO demo_txn.payment_allocation
SELECT 'PAY-' || i.supplier_id || '-' || to_char(i.due_date, 'MMDD'), i.ap_inv_id, i.amount
FROM demo_txn.supplier_invoice i
WHERE i.due_date <= DATE '2026-12-27'
  AND NOT (i.supplier_id = 'S01' AND i.due_date = DATE '2026-11-25');

-- A2 拆單：S01 在 2026-11-25 到期的兩張發票合計 36,624，拆成三筆低於簽核門檻 20,000 的付款，連三日付出
INSERT INTO demo_txn.payment (payment_id, supplier_id, pay_date, amount) VALUES
 ('PAY-S01-1124-A', 'S01', DATE '2026-11-24', 12624),
 ('PAY-S01-1125-B', 'S01', DATE '2026-11-25', 12100),
 ('PAY-S01-1126-C', 'S01', DATE '2026-11-26', 11900);
INSERT INTO demo_txn.payment_allocation
SELECT p.payment_id, i.ap_inv_id,
       round(i.amount * p.amount / 36624, 2)
FROM demo_txn.payment p
JOIN demo_txn.supplier_invoice i ON i.supplier_id = 'S01' AND i.due_date = DATE '2026-11-25'
WHERE p.payment_id IN ('PAY-S01-1124-A', 'PAY-S01-1125-B', 'PAY-S01-1126-C');
-- 修正分攤尾差，讓每張發票沖帳合計等於發票金額
UPDATE demo_txn.payment_allocation a
SET amount = a.amount + d.diff
FROM (SELECT i.ap_inv_id, i.amount - sum(a.amount) AS diff
      FROM demo_txn.supplier_invoice i JOIN demo_txn.payment_allocation a USING (ap_inv_id)
      WHERE i.supplier_id = 'S01' AND i.due_date = DATE '2026-11-25'
      GROUP BY i.ap_inv_id, i.amount) d
WHERE a.ap_inv_id = d.ap_inv_id AND a.payment_id = 'PAY-S01-1126-C';

-- A1 重複付款：S03 在 2026-12-10 的付款，因付款檔重複上傳，2026-12-14 又付了一次。
-- 第二次付款沒有可沖的發票，列為對供應商的其他應收款（供應商溢付款），應付帳款不受影響。
INSERT INTO demo_txn.payment (payment_id, supplier_id, pay_date, amount)
SELECT 'PAY-S03-1214-DUP', 'S03', DATE '2026-12-14', amount
FROM demo_txn.payment WHERE payment_id = 'PAY-S03-1210';

-- ---------- 收款：客戶在到期日付款；到期日在期間後的不收 ----------
INSERT INTO demo_txn.receipt (receipt_id, customer_id, receipt_date, amount)
SELECT 'RC-' || ar_inv_id, customer_id,
       (SELECT min(d::date) FROM generate_series(due_date, due_date + 7, INTERVAL '1 day') d
          WHERE extract(isodow FROM d) < 6 AND d::date NOT IN (DATE '2026-10-09', DATE '2026-10-26')),
       amount
FROM demo_txn.customer_invoice
WHERE due_date <= DATE '2026-12-27';
-- 順延後落在期間之後的收款不算入本期
DELETE FROM demo_txn.receipt WHERE receipt_date > DATE '2026-12-27';
INSERT INTO demo_txn.receipt_allocation
SELECT r.receipt_id, substr(r.receipt_id, 4), r.amount FROM demo_txn.receipt r;

-- ---------- 現金異動 ----------
INSERT INTO demo_txn.cash_move SELECT payment_id, pay_date, -amount, 'payment', payment_id FROM demo_txn.payment;
INSERT INTO demo_txn.cash_move SELECT receipt_id, receipt_date, amount, 'receipt', receipt_id FROM demo_txn.receipt;
-- 每月 5 日發薪（遇假日提前）
INSERT INTO demo_txn.cash_move
SELECT 'SAL-' || to_char(m, 'MM'),
       (SELECT max(day) FROM demo_src.calendar_day c WHERE c.day <= m AND NOT c.is_weekend AND NOT c.is_holiday),
       -(SELECT num_value FROM demo_src.param WHERE param_name = 'monthly_payroll'), 'payroll', 'SAL-' || to_char(m, 'MM')
FROM (VALUES (DATE '2026-10-05'), (DATE '2026-11-05'), (DATE '2026-12-05')) v(m);
