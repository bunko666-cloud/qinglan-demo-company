-- 30_func.sql 共用函式、全期 view、共用指標與對帳函式
-- ---------- 參數與日曆 ----------
CREATE FUNCTION live.p(p_name text) RETURNS numeric LANGUAGE sql STABLE AS
$$ SELECT num_value FROM live_cfg.param WHERE param_name = p_name $$;
CREATE FUNCTION live.cutover() RETURNS date LANGUAGE sql STABLE AS
$$ SELECT text_value::date FROM live_cfg.param WHERE param_name = 'cutover_date' $$;
CREATE FUNCTION live.h(p_key text) RETURNS bigint LANGUAGE sql STABLE AS
$$ SELECT abs(hashtextextended(p_key, (SELECT num_value::bigint FROM live_cfg.param WHERE param_name = 'seed'))) $$;
CREATE FUNCTION live.holidays() RETURNS date[] LANGUAGE sql STABLE AS
$$ SELECT coalesce(array_agg(day ORDER BY day), '{}') FROM live_cfg.calendar_day WHERE is_holiday $$;
CREATE FUNCTION live.makeups() RETURNS date[] LANGUAGE sql STABLE AS
$$ SELECT coalesce(array_agg(day ORDER BY day), '{}') FROM live_cfg.makeup_workday $$;
-- 營業日加減交給 lanque，假日陣列來自修正後的日曆表
CREATE FUNCTION live.add_bd(p_d date, p_n int) RETURNS date LANGUAGE sql STABLE AS
$$ SELECT lanque_add_business_days(p_d, p_n, live.holidays(), live.makeups()) $$;
CREATE FUNCTION live.next_bd(p_d date) RETURNS date LANGUAGE sql STABLE AS
$$ SELECT min(day) FROM live_cfg.calendar_day WHERE day > p_d AND is_business $$;
CREATE FUNCTION live.prev_or_same_bd(p_d date) RETURNS date LANGUAGE sql STABLE AS
$$ SELECT max(day) FROM live_cfg.calendar_day WHERE day <= p_d AND is_business $$;
CREATE FUNCTION live.month_end_bd(p_d date) RETURNS date LANGUAGE sql STABLE AS
$$ SELECT lanque_month_end_business_day(extract(year FROM p_d)::int, extract(month FROM p_d)::int, live.holidays(), live.makeups()) $$;
CREATE FUNCTION live.mrp_periods(p_d date) RETURNS date[] LANGUAGE sql STABLE AS
$$ SELECT array_agg(x ORDER BY x)
   FROM lanque_business_days_series(p_d, live.add_bd(p_d, live.p('mrp_horizon_bd')::int - 1), live.holidays(), live.makeups()) x $$;
-- 週付款日：本週 pay_dow 當天或之前最近的營業日（不早於週一）
CREATE FUNCTION live.is_payday(p_d date) RETURNS boolean LANGUAGE sql STABLE AS
$$ SELECT p_d = live.prev_or_same_bd(date_trunc('week', p_d)::date + live.p('pay_dow')::int - 1)
          AND p_d >= date_trunc('week', p_d)::date $$;

-- ---------- 品項 ----------
CREATE FUNCTION live.std(p_item text) RETURNS numeric LANGUAGE sql STABLE AS
$$ SELECT std_unit_cost FROM demo_txn.std_cost WHERE item_id = p_item $$;
CREATE VIEW live_if.v_item AS
SELECT i.item_id, i.kind_code, i.order_type, i.supplier_id, i.warehouse_id, coalesce(pp.safety_stock, i.safety_stock) AS safety_stock, i.list_price,
       i.lead_time_periods, (i.lead_time_periods * live.p('bd_per_lead_period'))::int AS lead_time_bd,
       sc.std_unit_cost, sc.this_level_conversion, a.acct_code AS inventory_acct
FROM demo_src.item i JOIN demo_txn.std_cost sc USING (item_id) JOIN live_cfg.item_kind_account a USING (kind_code)
LEFT JOIN live_cfg.planning_policy pp USING (item_id);

-- ---------- 先進先出分配：請求與批次都換成累計區間，取交集 ----------
CREATE FUNCTION live.fifo_alloc(p_req jsonb) RETURNS TABLE (req_id text, item_id text, lot_id text, qty numeric) LANGUAGE sql STABLE AS $$
WITH r AS (
  SELECT x.req_id, x.item_id, x.qty, sum(x.qty) OVER w - x.qty AS lo, sum(x.qty) OVER w AS hi
  FROM jsonb_to_recordset(p_req) x(req_id text, item_id text, qty numeric, prio int)
  WINDOW w AS (PARTITION BY x.item_id ORDER BY x.prio, x.req_id)
), l AS (
  SELECT s.lot_id, s.item_id, sum(s.qty_in - s.qty_out) OVER w - (s.qty_in - s.qty_out) AS lo, sum(s.qty_in - s.qty_out) OVER w AS hi
  FROM live_txn.stock_lot s
  WHERE s.qty_in > s.qty_out AND s.item_id IN (SELECT r.item_id FROM r)
  WINDOW w AS (PARTITION BY s.item_id ORDER BY s.received_date, s.lot_id)
)
SELECT r.req_id, r.item_id, l.lot_id, least(r.hi, l.hi) - greatest(r.lo, l.lo)
FROM r JOIN l ON l.item_id = r.item_id
WHERE least(r.hi, l.hi) > greatest(r.lo, l.lo)
$$;

-- ---------- 與已發布版連續的全期 view ----------
CREATE VIEW live_if.v_all_journal AS
SELECT 'base'::text AS src, entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, is_reversal, source_kind, source_id
FROM demo_txn.journal_entry
UNION ALL
SELECT 'live', entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, false, source_kind, source_id
FROM live_txn.journal_entry;

CREATE VIEW live_if.v_all_payment AS
SELECT 'base'::text AS src, payment_id, supplier_id, pay_date, amount, coalesce(split_ref, invoice_no) AS invoice_ref
FROM demo_if.v_payment_invoice
UNION ALL
SELECT 'live', payment_id, supplier_id, pay_date, amount, invoice_ref FROM live_txn.payment WHERE status = 'PAID';

-- 應收預期收款日：到期日 + 客戶延遲 + 情境延遲，落在非營業日就下一營業日
CREATE VIEW live_if.v_ar_open_expected AS
SELECT a.ar_inv_id, a.customer_id, a.invoice_date, a.due_date,
       a.amount - coalesce((SELECT sum(ra.amount) FROM live_txn.receipt_allocation ra WHERE ra.ar_inv_id = a.ar_inv_id), 0) AS amount_open,
       live.next_bd(a.due_date + b.pay_delay_days + coalesce(sc.delay_days, 0) - 1) AS expected_date
FROM live_txn.ar_invoice a
JOIN live_cfg.customer_behavior b USING (customer_id)
LEFT JOIN (SELECT params->>'customer' AS customer_id, (params->>'delay_days')::int AS delay_days, on_day
           FROM live_cfg.scenario WHERE kind = 'LATE_CUSTOMER' AND enabled) sc
       ON sc.customer_id = a.customer_id AND a.invoice_date >= sc.on_day
WHERE a.status = 'OPEN';

-- 應付未沖餘額（含已排程付款的沖帳，給付款批次判斷用）
CREATE VIEW live_if.v_ap_open AS
SELECT i.ap_inv_id, i.supplier_id, i.invoice_no, i.due_date,
       i.amount - coalesce((SELECT sum(pa.amount) FROM live_txn.payment_allocation pa WHERE pa.ap_inv_id = i.ap_inv_id), 0) AS remaining
FROM live_txn.ap_invoice i WHERE i.status = 'OPEN';

-- ---------- 餘額函式（切帳日以後） ----------
CREATE FUNCTION live.gl_at(p_d date) RETURNS TABLE (acct_code text, balance numeric) LANGUAGE sql STABLE AS $$
SELECT a.acct_code,
       coalesce((SELECT o.balance FROM live_txn.opening_gl o WHERE o.acct_code = a.acct_code), 0)
       + coalesce((SELECT sum(j.amount) FROM live_txn.journal_entry j WHERE j.debit_acct = a.acct_code AND j.post_date <= p_d), 0)
       - coalesce((SELECT sum(j.amount) FROM live_txn.journal_entry j WHERE j.credit_acct = a.acct_code AND j.post_date <= p_d), 0)
FROM live_cfg.account a
$$;
CREATE FUNCTION live.ar_at(p_d date) RETURNS numeric LANGUAGE sql STABLE AS $$
SELECT coalesce((SELECT sum(amount) FROM live_txn.ar_invoice WHERE invoice_date <= p_d), 0)
     - coalesce((SELECT sum(ra.amount) FROM live_txn.receipt_allocation ra JOIN live_txn.receipt r USING (receipt_id) WHERE r.receipt_date <= p_d), 0)
$$;
CREATE FUNCTION live.ap_at(p_d date) RETURNS numeric LANGUAGE sql STABLE AS $$
SELECT coalesce((SELECT sum(amount) FROM live_txn.ap_invoice WHERE invoice_date <= p_d), 0)
     - coalesce((SELECT sum(pa.amount) FROM live_txn.payment_allocation pa JOIN live_txn.payment p USING (payment_id)
                 WHERE p.status = 'PAID' AND p.pay_date <= p_d), 0)
$$;
CREATE FUNCTION live.cash_at(p_d date) RETURNS numeric LANGUAGE sql STABLE AS $$
SELECT (SELECT balance FROM live_txn.opening_gl WHERE acct_code = '1101')
     + coalesce((SELECT sum(amount_signed) FROM live_txn.cash_move WHERE move_date <= p_d), 0)
$$;
-- 存貨標準成本金額：切帳後用本系統每筆異動自帶的金額；切帳前沿用原資料 v_stock_balance 的算法
CREATE FUNCTION live.inventory_at(p_d date, p_acct text DEFAULT NULL) RETURNS numeric LANGUAGE sql STABLE AS $$
SELECT CASE WHEN p_d >= live.cutover() THEN
  (SELECT coalesce(sum(m.value_std), 0) FROM live_txn.stock_move m JOIN live_if.v_item i USING (item_id)
   WHERE m.move_date <= p_d AND (p_acct IS NULL OR i.inventory_acct = p_acct))
ELSE
  (SELECT coalesce(sum(v), 0) FROM (
     SELECT round(sum(m.qty_signed) * i.std_unit_cost, 2) AS v
     FROM demo_txn.stock_move m JOIN live_if.v_item i USING (item_id)
     WHERE m.move_date <= p_d AND (p_acct IS NULL OR i.inventory_acct = p_acct)
     GROUP BY m.item_id, i.std_unit_cost) x)
END
$$;
-- 未完工工單的在製品：領料標準成本 + 已投入加工成本
CREATE FUNCTION live.wip_at(p_d date) RETURNS numeric LANGUAGE sql STABLE AS $$
SELECT coalesce(sum(
         coalesce((SELECT sum(e.amount) FROM live_txn.acct_event e JOIN live_txn.material_issue mi ON mi.issue_id = e.source_id
                   WHERE e.event_kind = 'ISSUE' AND mi.wo_id = w.wo_id), 0)
       + coalesce((SELECT sum(e.amount) FROM live_txn.acct_event e WHERE e.event_kind = 'CONV' AND e.source_id = w.wo_id), 0)), 0)
FROM live_txn.work_order w
WHERE w.release_date <= p_d AND (w.finish_date IS NULL OR w.finish_date > p_d)
$$;

-- ---------- 共用月指標：沿用 demo_if.v_period_metrics 的口徑 ----------
-- 存貨含原料、半成品、製成品，按標準成本；平均存貨 =（期初＋期末）÷ 2
-- 銷貨成本 = 總帳 5111 淨額；主要營收 = 總帳 4101 淨額（含人工分錄）；明細帳營收 = 發票合計，只作對照
-- 應收、應付 = 期末明細帳餘額
CREATE FUNCTION live.month_metrics(p_period text)
RETURNS TABLE (period text, period_days numeric, opening_inventory numeric, ending_inventory numeric, avg_inventory numeric,
               cogs numeric, revenue numeric, revenue_subledger numeric, ar numeric, ap numeric)
LANGUAGE sql STABLE AS $$
WITH p AS (SELECT * FROM live_txn.period WHERE period = p_period),
j AS (SELECT j.* FROM live_if.v_all_journal j, p WHERE j.post_date BETWEEN p.start_day AND p.end_day)
SELECT p.period, (p.end_day - p.start_day + 1)::numeric,
       live.inventory_at(p.start_day - 1), live.inventory_at(p.end_day),
       (live.inventory_at(p.start_day - 1) + live.inventory_at(p.end_day)) / 2,
       (SELECT coalesce(sum(amount), 0) FROM j WHERE debit_acct = '5111') - (SELECT coalesce(sum(amount), 0) FROM j WHERE credit_acct = '5111'),
       (SELECT coalesce(sum(amount), 0) FROM j WHERE credit_acct = '4101') - (SELECT coalesce(sum(amount), 0) FROM j WHERE debit_acct = '4101'),
       coalesce((SELECT sum(amount) FROM demo_txn.customer_invoice ci WHERE ci.invoice_date BETWEEN p.start_day AND p.end_day), 0)
       + coalesce((SELECT sum(amount) FROM live_txn.ar_invoice ai WHERE ai.source = 'live' AND ai.invoice_date BETWEEN p.start_day AND p.end_day), 0),
       live.ar_at(p.end_day), live.ap_at(p.end_day)
FROM p
$$;

-- ---------- 對帳（帳簿類，任一日） ----------
-- diff = 總帳 − 明細帳 − 人工分錄調節 − 已知差異；人工分錄不進明細帳，所以列為調節項目
CREATE FUNCTION live.recon(p_d date)
RETURNS TABLE (check_code text, gl_value numeric, sub_value numeric, reconciling numeric, diff numeric, passed boolean, note text)
LANGUAGE sql STABLE AS $$
WITH gl AS (SELECT * FROM live.gl_at(p_d)),
man AS (
  SELECT acct, sum(amt) AS amt FROM (
    SELECT debit_acct AS acct, amount AS amt FROM live_if.v_all_journal WHERE is_manual AND post_date <= p_d
    UNION ALL SELECT credit_acct, -amount FROM live_if.v_all_journal WHERE is_manual AND post_date <= p_d) x
  GROUP BY acct),
g AS (SELECT gl.acct_code, gl.balance, coalesce(man.amt, 0) AS man FROM gl LEFT JOIN man ON man.acct = gl.acct_code),
raw AS (
  SELECT 'C01' AS check_code, (SELECT sum(balance) FROM gl) AS gl_value, 0::numeric AS sub_value, 0::numeric AS rec, NULL::text AS note
  UNION ALL SELECT 'C02', g.balance, live.cash_at(p_d), g.man, NULL FROM g WHERE acct_code = '1101'
  UNION ALL SELECT 'C03', g.balance, live.ar_at(p_d), g.man, NULL FROM g WHERE acct_code = '1141'
  UNION ALL SELECT 'C04', -g.balance, live.ap_at(p_d), -g.man, NULL FROM g WHERE acct_code = '2111'
  UNION ALL SELECT 'C05', g.balance, live.inventory_at(p_d, '1211'), g.man, NULL FROM g WHERE acct_code = '1211'
  UNION ALL SELECT 'C06', g.balance, live.inventory_at(p_d, '1213'), g.man, NULL FROM g WHERE acct_code = '1213'
  UNION ALL SELECT 'C07', g.balance, live.wip_at(p_d), g.man, NULL FROM g WHERE acct_code = '1212'
  UNION ALL SELECT 'C08', g.balance,
         (SELECT balance FROM live_txn.opening_gl WHERE acct_code = '1191')
         + coalesce((SELECT sum(amount) FROM live_txn.payment WHERE event_kind = 'PAY_DUP' AND status = 'PAID' AND pay_date <= p_d), 0),
         g.man, NULL FROM g WHERE acct_code = '1191'
  UNION ALL SELECT 'C09', (SELECT count(*) FROM live_txn.acct_event e WHERE e.event_date <= p_d
                           AND NOT EXISTS (SELECT 1 FROM live_txn.journal_entry j WHERE j.event_id = e.event_id)), 0, 0, NULL
  UNION ALL SELECT 'C10', (SELECT count(*) FROM live_txn.journal_entry j WHERE NOT j.is_manual AND j.post_date <= p_d
                           AND NOT EXISTS (SELECT 1 FROM live_cfg.allowed_pair a WHERE a.debit_acct = j.debit_acct AND a.credit_acct = j.credit_acct)), 0, 0, NULL
  UNION ALL SELECT 'C11', (SELECT count(*) FROM live_txn.stock_lot s
                           WHERE s.qty_in - s.qty_out <> (SELECT coalesce(sum(m.qty_signed), 0) FROM live_txn.stock_move m WHERE m.lot_id = s.lot_id)), 0, 0, '目前狀態'
  UNION ALL SELECT 'C12', (SELECT coalesce(sum(x), 0) FROM (SELECT round(sum(sl.qty * sl.unit_price), 2) AS x FROM live_txn.shipment_line sl JOIN live_txn.shipment s USING (ship_id)
                                                         WHERE s.ship_date <= p_d GROUP BY sl.ship_id) y),
                          (SELECT coalesce(sum(amount), 0) FROM live_txn.ar_invoice WHERE source = 'live' AND invoice_date <= p_d), 0, NULL
  UNION ALL SELECT 'C13', (SELECT coalesce(sum(round(qty * unit_price, 2)), 0) FROM live_txn.goods_receipt WHERE receipt_date <= p_d),
                          (SELECT coalesce(sum(amount), 0) FROM live_txn.ap_invoice WHERE source = 'live' AND invoice_date <= p_d), 0, NULL
  UNION ALL SELECT 'C17', (SELECT count(*) FROM live_txn.stock_lot WHERE qty_out > qty_in OR qty_out < 0), 0, 0, '目前狀態；另由 CHECK 保證'
)
SELECT r.check_code, r.gl_value, r.sub_value, r.rec,
       r.gl_value - r.sub_value - r.rec - coalesce((SELECT sum(k.amount) FROM live_cfg.known_difference k WHERE k.check_code = r.check_code), 0),
       abs(r.gl_value - r.sub_value - r.rec - coalesce((SELECT sum(k.amount) FROM live_cfg.known_difference k WHERE k.check_code = r.check_code), 0))
         <= rr.tolerance,
       r.note
FROM raw r JOIN live_cfg.recon_rule rr USING (check_code)
$$;
