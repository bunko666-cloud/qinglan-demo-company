-- 06_journal.sql 分錄、期初餘額與埋設的分錄異常
INSERT INTO demo_src.account VALUES ('3101', '權益－期初餘額');

-- 收料：原物料按標準成本入帳，與實際進價的差額列進料價格差異
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || g.gr_id || '-S', g.receipt_date, g.receipt_date + TIME '10:00', '1211', '2111',
       round(g.qty * sc.std_unit_cost, 2), '採購入庫 ' || l.item_id, 'goods_receipt', g.gr_id
FROM demo_txn.goods_receipt g JOIN demo_txn.purchase_order_line l USING (po_id, line_no)
JOIN demo_txn.std_cost sc ON sc.item_id = l.item_id;

INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || g.gr_id || '-P', g.receipt_date, g.receipt_date + TIME '10:00',
       CASE WHEN g.unit_price > sc.std_unit_cost THEN '5121' ELSE '1211' END,
       CASE WHEN g.unit_price > sc.std_unit_cost THEN '2111' ELSE '5121' END,
       abs(round(g.qty * (g.unit_price - sc.std_unit_cost), 2)), '進料價格差異 ' || l.item_id, 'goods_receipt', g.gr_id
FROM demo_txn.goods_receipt g JOIN demo_txn.purchase_order_line l USING (po_id, line_no)
JOIN demo_txn.std_cost sc ON sc.item_id = l.item_id
WHERE g.unit_price <> sc.std_unit_cost;

-- 領料：在製品／原物料，按標準成本
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || m.issue_id, m.issue_date, m.issue_date + TIME '09:00', '1212', '1211',
       round(m.qty * sc.std_unit_cost, 2), '生產領料 ' || m.item_id, 'material_issue', m.issue_id
FROM demo_txn.material_issue m JOIN demo_txn.std_cost sc USING (item_id);

-- 加工成本投入：在製品／應付費用（人工與製造費用按標準吸收）
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || w.wo_id || '-C', w.release_date, w.release_date + TIME '09:30', '1212', '2141',
       round((w.good_qty + w.scrap_qty) * sc.this_level_conversion, 2), '工單加工成本 ' || w.item_id, 'work_order', w.wo_id
FROM demo_txn.work_order w JOIN demo_txn.std_cost sc USING (item_id)
WHERE round((w.good_qty + w.scrap_qty) * sc.this_level_conversion, 2) > 0;

-- 完工入庫：半成品入原物料，成品入製成品
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || p.pr_id, p.receipt_date, p.receipt_date + TIME '17:00',
       CASE WHEN i.kind_code = 'FG' THEN '1213' ELSE '1211' END, '1212',
       round(p.qty * sc.std_unit_cost, 2), '完工入庫 ' || p.item_id, 'production_receipt', p.pr_id
FROM demo_txn.production_receipt p JOIN demo_src.item i USING (item_id) JOIN demo_txn.std_cost sc USING (item_id);

-- 報廢：報廢損失／在製品
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || w.wo_id || '-X', w.finish_date, w.finish_date + TIME '17:10', '5141', '1212',
       round(w.scrap_qty * sc.std_unit_cost, 2), '工單報廢 ' || w.item_id, 'work_order', w.wo_id
FROM demo_txn.work_order w JOIN demo_txn.std_cost sc USING (item_id)
WHERE w.scrap_qty > 0;

-- 結轉工單用量差異：投入（領料＋加工）− 完工 − 報廢
CREATE TEMP TABLE wo_var AS
SELECT w.wo_id, w.finish_date,
       coalesce((SELECT sum(round(m.qty * sc.std_unit_cost, 2)) FROM demo_txn.material_issue m JOIN demo_txn.std_cost sc USING (item_id) WHERE m.wo_id = w.wo_id), 0)
       + round((w.good_qty + w.scrap_qty) * s.this_level_conversion, 2)
       - round(w.good_qty * s.std_unit_cost, 2)
       - round(w.scrap_qty * s.std_unit_cost, 2) AS variance
FROM demo_txn.work_order w JOIN demo_txn.std_cost s USING (item_id);

INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || wo_id || '-V', finish_date, finish_date + TIME '17:20',
       CASE WHEN variance > 0 THEN '5131' ELSE '1212' END,
       CASE WHEN variance > 0 THEN '1212' ELSE '5131' END,
       abs(variance), '結轉用量差異', 'work_order', wo_id
FROM wo_var WHERE variance <> 0;

-- 出貨：應收／收入，並結轉成本
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || i.ar_inv_id, i.invoice_date, i.invoice_date + TIME '16:00', '1141', '4101', i.amount, '銷貨', 'customer_invoice', i.ar_inv_id
FROM demo_txn.customer_invoice i;

INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || l.ship_id || '-' || l.line_no || '-C', s.ship_date, s.ship_date + TIME '16:10', '5111', '1213',
       round(l.qty * sc.std_unit_cost, 2), '結轉銷貨成本 ' || l.item_id, 'shipment', l.ship_id
FROM demo_txn.shipment_line l JOIN demo_txn.shipment s USING (ship_id) JOIN demo_txn.std_cost sc USING (item_id);

-- 付款與收款
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || p.payment_id, p.pay_date, p.pay_date + TIME '14:00',
       CASE WHEN p.payment_id LIKE '%-DUP' THEN '1191' ELSE '2111' END, '1101', p.amount,
       CASE WHEN p.payment_id LIKE '%-DUP' THEN '重複付款，列供應商溢付款' ELSE '支付貨款' END, 'payment', p.payment_id
FROM demo_txn.payment p;

INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || r.receipt_id, r.receipt_date, r.receipt_date + TIME '11:00', '1101', '1141', r.amount, '收到貨款', 'receipt', r.receipt_id
FROM demo_txn.receipt r;

-- 薪資
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, description, source_kind, source_id)
SELECT 'JE-' || cash_id, move_date, move_date + TIME '15:00', '6111', '1101', -amount_signed, '支付薪資', 'payroll', cash_id
FROM demo_txn.cash_move WHERE source_kind = 'payroll';

-- A4 非營業時間人工分錄：2026-11-22（週日）23:40 人工補登一筆薪資調整，金額小且有摘要
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, source_kind, source_id)
VALUES ('JE-M-A4', DATE '2026-11-22', TIMESTAMP '2026-11-22 23:40', '6111', '2141', 3600, true, '補登加班費', 'manual', 'JE-M-A4');

-- A5 異常分錄：不在允許組合內的借貸（製成品／銷貨收入），以及一筆摘要空白的人工分錄
INSERT INTO demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, source_kind, source_id)
VALUES ('JE-M-A5A', DATE '2026-12-03', TIMESTAMP '2026-12-03 15:20', '1213', '4101', 18500, true, '調整', 'manual', 'JE-M-A5A'),
       ('JE-M-A5B', DATE '2026-12-15', TIMESTAMP '2026-12-15 16:05', '6111', '2141', 2200, true, NULL, 'manual', 'JE-M-A5B');

-- 期初餘額：現金 3,000,000；存貨按標準成本；權益為兩者合計
INSERT INTO demo_src.opening_gl
SELECT '1101', 3000000
UNION ALL
SELECT CASE WHEN i.kind_code = 'FG' THEN '1213' ELSE '1211' END, sum(round(o.qty * sc.std_unit_cost, 2))
FROM demo_src.opening_stock o JOIN demo_src.item i USING (item_id) JOIN demo_txn.std_cost sc USING (item_id)
GROUP BY 1;
INSERT INTO demo_src.opening_gl SELECT '3101', sum(balance) FROM demo_src.opening_gl;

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
