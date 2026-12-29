-- 60_opening.sql 切帳：把已發布版 2026-12-27 的結果帶進本系統
-- 總帳：切帳日的各科目餘額（借正貸負）
INSERT INTO live_txn.opening_gl SELECT acct_code, balance FROM demo_check.v_gl_balance;

-- 庫存：已發布版先進先出後的批次餘額
INSERT INTO live_txn.stock_lot (lot_id, item_id, warehouse_id, received_date, qty_in, source_kind, source_id)
SELECT lot_id, item_id, warehouse_id, lot_date, remaining_qty, 'opening', lot_id FROM demo_if.v_lot_balance WHERE remaining_qty > 0;
INSERT INTO live_txn.stock_move (move_id, move_date, item_id, lot_id, qty_signed, value_std, kind_code, source_kind, source_id)
SELECT 'MV-OPEN-' || s.lot_id, live.cutover(), s.item_id, s.lot_id, s.qty_in, round(s.qty_in * i.std_unit_cost, 2), 'OPEN', 'opening', s.lot_id
FROM live_txn.stock_lot s JOIN live_if.v_item i USING (item_id);

-- 未收應收、未付應付
INSERT INTO live_txn.ar_invoice (ar_inv_id, customer_id, ship_id, invoice_date, amount, due_date, status, source)
SELECT i.ar_inv_id, i.customer_id, NULL, i.invoice_date, i.amount - coalesce(r.amt, 0), i.due_date, 'OPEN', 'opening'
FROM demo_txn.customer_invoice i
LEFT JOIN (SELECT ar_inv_id, sum(amount) AS amt FROM demo_txn.receipt_allocation GROUP BY ar_inv_id) r USING (ar_inv_id)
WHERE i.amount > coalesce(r.amt, 0);
INSERT INTO live_txn.ap_invoice (ap_inv_id, supplier_id, gr_id, invoice_no, invoice_date, amount, due_date, status, source)
SELECT i.ap_inv_id, i.supplier_id, NULL, i.invoice_no, i.invoice_date, i.amount - coalesce(p.amt, 0), i.due_date, 'OPEN', 'opening'
FROM demo_txn.supplier_invoice i
LEFT JOIN (SELECT ap_inv_id, sum(amount) AS amt FROM demo_txn.payment_allocation GROUP BY ap_inv_id) p USING (ap_inv_id)
WHERE i.amount > coalesce(p.amt, 0);

-- 期初未交訂單：切帳前 backlog_bd 個營業日用同一條接單規則產生
DO $d$
DECLARE v_d date;
BEGIN
  FOR v_d IN SELECT day FROM (SELECT day FROM live_cfg.calendar_day WHERE is_business AND day <= live.cutover()
                              ORDER BY day DESC LIMIT live.p('backlog_bd')::int) x ORDER BY day LOOP
    CALL live.step_order_intake(v_d, 'backlog');
  END LOOP;
END $d$;

-- 切帳檢查：帳簿類對帳在切帳日就要全過
DO $d$
DECLARE v_fail text;
BEGIN
  SELECT string_agg(check_code || ' diff=' || diff, '; ') INTO v_fail FROM live.recon(live.cutover()) WHERE NOT passed;
  IF v_fail IS NOT NULL THEN RAISE EXCEPTION '切帳對帳不過：%', v_fail; END IF;
END $d$;
