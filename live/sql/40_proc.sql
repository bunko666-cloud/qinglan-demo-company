-- 40_proc.sql 每日營運流程的預存程序
-- 每個 step 只做一件事，全部是集合式 SQL；advance_day 依序呼叫，整天在呼叫端的一個交易裡。

-- ---------- 1. 採購到貨 ----------
CREATE PROCEDURE live.step_receive_po(p_d date) LANGUAGE plpgsql AS $p$
BEGIN
  INSERT INTO live_txn.goods_receipt (gr_id, po_id, line_no, receipt_date, qty, unit_price, lot_id)
  SELECT 'GR-' || l.po_id || '-' || l.line_no, l.po_id, l.line_no, p_d, l.qty, l.unit_price, 'LOT-GR-' || l.po_id || '-' || l.line_no
  FROM live_txn.purchase_order_line l WHERE l.status = 'OPEN' AND l.due_date <= p_d;

  INSERT INTO live_txn.stock_lot (lot_id, item_id, warehouse_id, received_date, qty_in, source_kind, source_id)
  SELECT g.lot_id, l.item_id, i.warehouse_id, p_d, g.qty, 'goods_receipt', g.gr_id
  FROM live_txn.goods_receipt g JOIN live_txn.purchase_order_line l USING (po_id, line_no) JOIN live_if.v_item i ON i.item_id = l.item_id
  WHERE g.receipt_date = p_d;

  INSERT INTO live_txn.stock_move (move_id, move_date, item_id, lot_id, qty_signed, value_std, kind_code, source_kind, source_id)
  SELECT 'MV-' || g.gr_id, p_d, l.item_id, g.lot_id, g.qty, round(g.qty * i.std_unit_cost, 2), 'GR', 'goods_receipt', g.gr_id
  FROM live_txn.goods_receipt g JOIN live_txn.purchase_order_line l USING (po_id, line_no) JOIN live_if.v_item i ON i.item_id = l.item_id
  WHERE g.receipt_date = p_d;

  INSERT INTO live_txn.ap_invoice (ap_inv_id, supplier_id, gr_id, invoice_no, invoice_date, amount, due_date, status, source)
  SELECT 'AP-' || g.gr_id, po.supplier_id, g.gr_id,
         po.supplier_id || '-' || to_char(p_d, 'YYMMDD') || '-' || lpad(row_number() OVER (PARTITION BY po.supplier_id ORDER BY g.gr_id)::text, 2, '0'),
         p_d, round(g.qty * g.unit_price, 2), p_d + s.payment_terms_days, 'OPEN', 'live'
  FROM live_txn.goods_receipt g JOIN live_txn.purchase_order po USING (po_id) JOIN demo_src.supplier s ON s.supplier_id = po.supplier_id
  WHERE g.receipt_date = p_d;

  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'GR:' || g.gr_id, p_d, 'GR', m.value_std, 'goods_receipt', g.gr_id, m.item_id
  FROM live_txn.goods_receipt g JOIN live_txn.stock_move m ON m.move_id = 'MV-' || g.gr_id
  WHERE g.receipt_date = p_d;

  -- 價差：不利與有利是兩種事件
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'PPV:' || g.gr_id, p_d, 'PPV_UNFAV', a.amount - m.value_std, 'goods_receipt', g.gr_id, m.item_id
  FROM live_txn.goods_receipt g JOIN live_txn.stock_move m ON m.move_id = 'MV-' || g.gr_id JOIN live_txn.ap_invoice a ON a.gr_id = g.gr_id
  WHERE g.receipt_date = p_d AND a.amount > m.value_std
  UNION ALL
  SELECT 'PPV:' || g.gr_id, p_d, 'PPV_FAV', m.value_std - a.amount, 'goods_receipt', g.gr_id, m.item_id
  FROM live_txn.goods_receipt g JOIN live_txn.stock_move m ON m.move_id = 'MV-' || g.gr_id JOIN live_txn.ap_invoice a ON a.gr_id = g.gr_id
  WHERE g.receipt_date = p_d AND a.amount < m.value_std;

  UPDATE live_txn.purchase_order_line l SET status = 'RECEIVED'
  WHERE l.status = 'OPEN' AND EXISTS (SELECT 1 FROM live_txn.goods_receipt g WHERE g.po_id = l.po_id AND g.line_no = l.line_no);
END $p$;

-- ---------- 2. 工單完工 ----------
CREATE PROCEDURE live.step_complete_wo(p_d date) LANGUAGE plpgsql AS $p$
BEGIN
  UPDATE live_txn.work_order w
  SET scrap_qty = x.scrap, good_qty = w.planned_qty - x.scrap, finish_date = p_d, status = 'COMPLETED'
  FROM (SELECT w2.wo_id,
               coalesce(CASE WHEN live.h(w2.wo_id) % r.one_in = 0 THEN least(r.scrap_qty, w2.planned_qty) END, 0) AS scrap
        FROM live_txn.work_order w2 JOIN live_if.v_item i ON i.item_id = w2.item_id
        LEFT JOIN live_cfg.scrap_rule r ON r.kind_code = i.kind_code
        WHERE w2.status = 'RELEASED' AND w2.due_date <= p_d) x
  WHERE w.wo_id = x.wo_id;

  INSERT INTO live_txn.stock_lot (lot_id, item_id, warehouse_id, received_date, qty_in, source_kind, source_id)
  SELECT 'LOT-' || w.wo_id, w.item_id, i.warehouse_id, p_d, w.good_qty, 'production_receipt', 'PR-' || w.wo_id
  FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id)
  WHERE w.finish_date = p_d AND w.good_qty > 0;

  INSERT INTO live_txn.production_receipt (pr_id, wo_id, item_id, receipt_date, qty, lot_id)
  SELECT 'PR-' || w.wo_id, w.wo_id, w.item_id, p_d, w.good_qty, 'LOT-' || w.wo_id
  FROM live_txn.work_order w WHERE w.finish_date = p_d AND w.good_qty > 0;

  INSERT INTO live_txn.stock_move (move_id, move_date, item_id, lot_id, qty_signed, value_std, kind_code, source_kind, source_id)
  SELECT 'MV-PR-' || w.wo_id, p_d, w.item_id, 'LOT-' || w.wo_id, w.good_qty, round(w.good_qty * i.std_unit_cost, 2), 'PROD', 'production_receipt', 'PR-' || w.wo_id
  FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id)
  WHERE w.finish_date = p_d AND w.good_qty > 0;

  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'PROD:' || w.wo_id, p_d, pe.event_kind, m.value_std, 'work_order', w.wo_id, w.item_id
  FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id) JOIN live_cfg.prod_event_by_kind pe ON pe.kind_code = i.kind_code
  JOIN live_txn.stock_move m ON m.move_id = 'MV-PR-' || w.wo_id
  WHERE w.finish_date = p_d AND m.value_std > 0;

  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'SCRAP:' || w.wo_id, p_d, 'SCRAP', round(w.scrap_qty * i.std_unit_cost, 2), 'work_order', w.wo_id, w.item_id
  FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id)
  WHERE w.finish_date = p_d AND round(w.scrap_qty * i.std_unit_cost, 2) > 0;

  -- 用量差異 = 投入（領料＋加工）− 完工 − 報廢，結轉後工單在製品歸零
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  WITH v AS (
    SELECT w.wo_id, w.item_id,
      coalesce((SELECT sum(e.amount) FROM live_txn.acct_event e JOIN live_txn.material_issue mi ON mi.issue_id = e.source_id
                WHERE e.event_kind = 'ISSUE' AND mi.wo_id = w.wo_id), 0)
      + coalesce((SELECT sum(e.amount) FROM live_txn.acct_event e WHERE e.source_id = w.wo_id AND e.event_kind = 'CONV'), 0)
      - coalesce((SELECT sum(e.amount) FROM live_txn.acct_event e WHERE e.source_id = w.wo_id AND e.event_kind IN ('PROD_SA', 'PROD_FG', 'SCRAP')), 0) AS variance
    FROM live_txn.work_order w WHERE w.finish_date = p_d)
  SELECT 'USAGE:' || wo_id, p_d, 'USAGE_UNFAV', variance, 'work_order', wo_id, item_id FROM v WHERE variance > 0
  UNION ALL
  SELECT 'USAGE:' || wo_id, p_d, 'USAGE_FAV', -variance, 'work_order', wo_id, item_id FROM v WHERE variance < 0;
END $p$;

-- ---------- 3. 接單（固定種子雜湊） ----------
CREATE PROCEDURE live.step_order_intake(p_d date, p_source text) LANGUAGE plpgsql AS $p$
BEGIN
  WITH g AS (
    SELECT c.customer_id, live.h(p_d::text || c.customer_id) AS h FROM demo_src.customer c
  ), so AS (
    SELECT 'SO-' || to_char(p_d, 'YYYYMMDD') || '-' || customer_id AS so_id, customer_id, h
    FROM g WHERE h % 100 < live.p('order_prob_pct')
  ), ins AS (
    INSERT INTO live_txn.sales_order (so_id, customer_id, order_date, source)
    SELECT so_id, customer_id, p_d, p_source FROM so RETURNING so_id
  ), l1 AS (
    SELECT so.so_id, so.h, CASE WHEN (so.h / 100) % 3 = 0 THEN 'FG-HIGHBAY-150' ELSE 'FG-PANEL-40' END AS item_id,
           CASE WHEN (so.h / 100) % 3 = 0 THEN 6 + (so.h / 1000) % 10 ELSE 15 + (so.h / 1000) % 26 END AS qty
    FROM so
  ), lines AS (
    SELECT so_id, 1 AS line_no, item_id, qty FROM l1
    UNION ALL
    SELECT so_id, 2, CASE WHEN item_id = 'FG-PANEL-40' THEN 'FG-HIGHBAY-150' ELSE 'FG-PANEL-40' END,
           CASE WHEN item_id = 'FG-PANEL-40' THEN 5 + (live.h(so_id || ':2') / 10) % 6 ELSE 10 + (live.h(so_id || ':2') / 10) % 11 END
    FROM l1 WHERE live.h(so_id || ':2') % 3 = 0
  )
  INSERT INTO live_txn.sales_order_line (so_id, line_no, item_id, qty, unit_price, due_date)
  SELECT l.so_id, l.line_no, l.item_id, l.qty, i.list_price, live.add_bd(p_d, live.p('so_lead_bd')::int)
  FROM lines l JOIN live_if.v_item i USING (item_id) WHERE l.so_id IN (SELECT so_id FROM ins);
END $p$;

-- ---------- 4. 出貨 ----------
CREATE PROCEDURE live.step_ship(p_d date) LANGUAGE plpgsql AS $p$
DECLARE v_ship jsonb; v_alloc jsonb; v_short int;
BEGIN
  -- 到期未出的訂單行依（交期、訂單、行號）排序，累計需求不超過庫存的才出
  WITH cand AS (
    SELECT l.so_id, l.line_no, l.item_id, l.qty, l.unit_price, l.due_date,
           sum(l.qty) OVER (PARTITION BY l.item_id ORDER BY l.due_date, l.so_id, l.line_no) AS cum,
           row_number() OVER (ORDER BY l.due_date, l.so_id, l.line_no) AS prio
    FROM live_txn.sales_order_line l WHERE l.status = 'OPEN' AND l.due_date <= p_d
  ), avail AS (SELECT item_id, sum(qty_in - qty_out) AS a FROM live_txn.stock_lot GROUP BY item_id)
  SELECT jsonb_agg(jsonb_build_object('so_id', c.so_id, 'line_no', c.line_no, 'item_id', c.item_id, 'qty', c.qty,
                                      'unit_price', c.unit_price, 'prio', c.prio,
                                      'ship_id', 'SH-' || c.so_id || '-' || to_char(p_d, 'YYYYMMDD')))
  INTO v_ship
  FROM cand c LEFT JOIN avail a USING (item_id) WHERE c.cum <= coalesce(a.a, 0);
  IF v_ship IS NULL THEN RETURN; END IF;

  INSERT INTO live_txn.shipment (ship_id, so_id, ship_date)
  SELECT DISTINCT x.ship_id, x.so_id, p_d FROM jsonb_to_recordset(v_ship) x(ship_id text, so_id text);
  INSERT INTO live_txn.shipment_line (ship_id, line_no, item_id, qty, unit_price)
  SELECT x.ship_id, x.line_no, x.item_id, x.qty, x.unit_price
  FROM jsonb_to_recordset(v_ship) x(ship_id text, line_no int, item_id text, qty numeric, unit_price numeric);

  SELECT jsonb_agg(to_jsonb(a)) INTO v_alloc
  FROM live.fifo_alloc((SELECT jsonb_agg(jsonb_build_object('req_id', x.ship_id || '-' || x.line_no, 'item_id', x.item_id, 'qty', x.qty, 'prio', x.prio))
                        FROM jsonb_to_recordset(v_ship) x(ship_id text, line_no int, item_id text, qty numeric, prio int))) a;
  SELECT count(*) INTO v_short FROM jsonb_to_recordset(v_ship) x(ship_id text, line_no int, qty numeric)
  WHERE x.qty <> (SELECT coalesce(sum(y.qty), 0) FROM jsonb_to_recordset(v_alloc) y(req_id text, qty numeric) WHERE y.req_id = x.ship_id || '-' || x.line_no);
  IF v_short > 0 THEN RAISE EXCEPTION '出貨批次分配不足 % 行（%）', v_short, p_d; END IF;

  INSERT INTO live_txn.stock_move (move_id, move_date, item_id, lot_id, qty_signed, value_std, kind_code, source_kind, source_id)
  SELECT 'MV-' || y.req_id || '-' || y.lot_id, p_d, y.item_id, y.lot_id, -y.qty, -round(y.qty * i.std_unit_cost, 2), 'SHIP', 'shipment', y.req_id
  FROM jsonb_to_recordset(v_alloc) y(req_id text, item_id text, lot_id text, qty numeric) JOIN live_if.v_item i ON i.item_id = y.item_id;
  UPDATE live_txn.stock_lot s SET qty_out = s.qty_out + y.q
  FROM (SELECT lot_id, sum(qty) AS q FROM jsonb_to_recordset(v_alloc) y(lot_id text, qty numeric) GROUP BY lot_id) y
  WHERE s.lot_id = y.lot_id;

  INSERT INTO live_txn.ar_invoice (ar_inv_id, customer_id, ship_id, invoice_date, amount, due_date, status, source)
  SELECT 'AR-' || s.ship_id, o.customer_id, s.ship_id, p_d, x.amount, p_d + c.payment_terms_days, 'OPEN', 'live'
  FROM live_txn.shipment s JOIN live_txn.sales_order o USING (so_id) JOIN demo_src.customer c USING (customer_id)
  JOIN (SELECT ship_id, round(sum(qty * unit_price), 2) AS amount FROM live_txn.shipment_line GROUP BY ship_id) x USING (ship_id)
  WHERE s.ship_date = p_d;

  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'SALE:' || ar_inv_id, p_d, 'SALE', amount, 'ar_invoice', ar_inv_id, customer_id FROM live_txn.ar_invoice WHERE invoice_date = p_d AND source = 'live';
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'COGS:' || m.source_id, p_d, 'COGS', -sum(m.value_std), 'shipment', m.source_id, min(m.item_id)
  FROM live_txn.stock_move m WHERE m.move_date = p_d AND m.kind_code = 'SHIP' GROUP BY m.source_id HAVING sum(m.value_std) < 0;

  UPDATE live_txn.sales_order_line l SET status = 'SHIPPED'
  FROM jsonb_to_recordset(v_ship) x(so_id text, line_no int)
  WHERE l.so_id = x.so_id AND l.line_no = x.line_no;
END $p$;

-- ---------- 5. 計畫與 6. 下單、開工 ----------
CREATE PROCEDURE live.step_plan(p_d date) LANGUAGE plpgsql AS $p$
DECLARE
  v_periods date[]; v_end date;
  v_demand jsonb; v_inv jsonb; v_lt jsonb; v_bom jsonb; v_lot jsonb; v_opts jsonb; v_res jsonb; v_cap jsonb;
  v_req jsonb; v_alloc jsonb; v_short int; v_wo record;
BEGIN
  v_periods := live.mrp_periods(p_d);
  v_end := v_periods[array_length(v_periods, 1)];

  SELECT coalesce(jsonb_agg(jsonb_build_object('item', item_id, 'period', per::text, 'qty', q) ORDER BY per, item_id), '[]')
  INTO v_demand
  FROM (SELECT item_id, greatest(due_date, p_d) AS per, sum(qty) AS q FROM live_txn.sales_order_line
        WHERE status = 'OPEN' AND greatest(due_date, p_d) <= v_end GROUP BY 1, 2) x;

  -- 前置期內的在途量視同今天可用：今天再下單也不會比它早到，不能讓逾期需求每天重複下單
  WITH fence AS (SELECT item_id, live.add_bd(p_d, lead_time_bd) AS fence_day FROM live_if.v_item),
  sr AS (
    SELECT l.item_id, CASE WHEN l.due_date <= f.fence_day THEN p_d ELSE l.due_date END AS per, sum(l.qty) AS q
    FROM live_txn.purchase_order_line l JOIN fence f USING (item_id) WHERE l.status = 'OPEN' GROUP BY 1, 2
    UNION ALL
    SELECT w.item_id, CASE WHEN w.due_date <= f.fence_day THEN p_d ELSE w.due_date END, sum(w.planned_qty)
    FROM live_txn.work_order w JOIN fence f USING (item_id) WHERE w.status = 'RELEASED' GROUP BY 1, 2
  ), oh AS (SELECT item_id, sum(qty_in - qty_out) AS q FROM live_txn.stock_lot GROUP BY item_id)
  SELECT jsonb_agg(jsonb_build_object('item', i.item_id, 'on_hand', coalesce(oh.q, 0), 'safety_stock', i.safety_stock,
           'scheduled_receipts', coalesce((SELECT jsonb_agg(jsonb_build_object('period', sr.per::text, 'qty', sr.q) ORDER BY sr.per)
                                           FROM sr WHERE sr.item_id = i.item_id AND sr.per <= v_end), '[]'::jsonb)) ORDER BY i.item_id)
  INTO v_inv
  FROM live_if.v_item i LEFT JOIN oh USING (item_id);

  -- 鍵名必須是 lead_time_periods；寫錯 kuanwei 不會報錯，只會當成 0
  SELECT jsonb_agg(jsonb_build_object('item', item_id, 'lead_time_periods', lead_time_bd, 'order_type', order_type) ORDER BY item_id)
  INTO v_lt FROM live_if.v_item;
  SELECT bom INTO v_bom FROM demo_if.v_kw_bom;
  SELECT lot_rules INTO v_lot FROM demo_if.v_kw_lot_rules;
  v_opts := jsonb_build_object('periods', to_jsonb(v_periods::text[]), 'as_of', p_d::text, 'scrap_mode', 'additive');

  v_res := kw_mrp_net(v_bom, v_demand, v_inv, v_lt, v_lot, v_opts);
  v_cap := kw_capacity_load(v_res->'planned_orders', (SELECT routing FROM demo_if.v_kw_routing),
             (SELECT jsonb_agg(jsonb_build_object('work_center', h.work_center, 'period', per::text, 'available_hours', h.hours_per_bd))
              FROM live_cfg.work_center_hours h CROSS JOIN unnest(v_periods) per));

  INSERT INTO live_txn.mrp_run (run_day, input_md5, planned_order_count, result, capacity)
  VALUES (p_d, md5(v_bom::text || v_demand::text || v_inv::text || v_lt::text || v_lot::text || v_opts::text),
          (v_res->>'planned_order_count')::int, v_res, v_cap);

  -- 計畫採購：今天要下單的（含逾期計畫），同供應商一張採購單，同料合併成一行；每行到期日 = 今天 + 該料前置營業日
  WITH pl AS (
    SELECT x.item AS item_id, sum(x.qty) AS qty, bool_or(x.past_due) AS past_due
    FROM jsonb_to_recordset(v_res->'planned_orders') x(item text, order_type text, release_period text, qty numeric, past_due boolean)
    WHERE x.order_type = 'PO' AND x.release_period = p_d::text GROUP BY x.item
  ), src AS (
    SELECT pl.*, i.supplier_id, i.lead_time_bd, 'PO-' || to_char(p_d, 'YYYYMMDD') || '-' || i.supplier_id AS po_id
    FROM pl JOIN live_if.v_item i USING (item_id)
  ), hdr AS (
    INSERT INTO live_txn.purchase_order (po_id, supplier_id, order_date, mrp_run_day)
    SELECT DISTINCT po_id, supplier_id, p_d, p_d FROM src RETURNING po_id
  )
  INSERT INTO live_txn.purchase_order_line (po_id, line_no, item_id, qty, unit_price, lead_time_bd, due_date, past_due_plan)
  SELECT s.po_id, row_number() OVER (PARTITION BY s.po_id ORDER BY s.item_id), s.item_id, s.qty,
         round(pr.unit_price * (1 + ((live.h(s.po_id || s.item_id) % (2 * live.p('price_jitter_bp')::bigint + 1)) - live.p('price_jitter_bp')) / 10000.0), 4),
         s.lead_time_bd, live.add_bd(p_d, s.lead_time_bd), s.past_due
  FROM src s JOIN live_cfg.price_list pr USING (item_id)
  WHERE s.po_id IN (SELECT po_id FROM hdr);

  -- 計畫工單：今天要開工的，同料合併。按優先序扣掉前面工單實際開工的用量，剩下的元件夠做幾台就開幾台（至少 1 台才開工）
  CREATE TEMP TABLE IF NOT EXISTS tmp_wo_cand (wo_id text, item_id text, qty numeric, past_due boolean, prio int) ON COMMIT DROP;
  DELETE FROM tmp_wo_cand;
  INSERT INTO tmp_wo_cand
  SELECT 'WO-' || to_char(p_d, 'YYYYMMDD') || '-' || x.item, x.item, sum(x.qty), bool_or(x.past_due),
         row_number() OVER (ORDER BY min(x.due_period), x.item)
  FROM jsonb_to_recordset(v_res->'planned_orders') x(item text, order_type text, release_period text, due_period text, qty numeric, past_due boolean)
  WHERE x.order_type = 'WO' AND x.release_period = p_d::text GROUP BY x.item;

  CREATE TEMP TABLE IF NOT EXISTS tmp_wo_unit (wo_id text, item_id text, per_unit numeric, prio int) ON COMMIT DROP;
  DELETE FROM tmp_wo_unit;
  INSERT INTO tmp_wo_unit
  SELECT c.wo_id, b.child_item, b.qty * (1 + b.scrap_rate) * coalesce(f.factor, 1), c.prio
  FROM tmp_wo_cand c JOIN demo_src.bom_edge b ON b.parent_item = c.item_id
  LEFT JOIN (SELECT params->>'parent' AS parent, params->>'child' AS child, (params->>'factor')::numeric AS factor
             FROM live_cfg.scenario WHERE kind = 'ISSUE_FACTOR' AND enabled AND on_day <= p_d) f
         ON f.parent = b.parent_item AND f.child = b.child_item;

  -- 依優先序逐張決定（成品之間共用半成品與包材，前面那張實際開幾台會影響後面），每張內部仍是集合式計算
  FOR v_wo IN SELECT wo_id, prio FROM tmp_wo_cand ORDER BY prio LOOP
    UPDATE tmp_wo_cand c SET qty = least(c.qty, coalesce((
      SELECT min(floor(greatest(coalesce(av.a, 0) - coalesce(rs.r, 0), 0) / u.per_unit))
      FROM tmp_wo_unit u
      LEFT JOIN (SELECT item_id, sum(qty_in - qty_out) AS a FROM live_txn.stock_lot GROUP BY item_id) av USING (item_id)
      LEFT JOIN (SELECT u2.item_id, sum(c2.qty * u2.per_unit) AS r FROM tmp_wo_cand c2 JOIN tmp_wo_unit u2 USING (wo_id)
                 WHERE c2.prio < v_wo.prio AND c2.qty >= 1 GROUP BY u2.item_id) rs USING (item_id)
      WHERE u.wo_id = v_wo.wo_id), 0))
    WHERE c.wo_id = v_wo.wo_id;
  END LOOP;
  DELETE FROM tmp_wo_cand WHERE qty < 1;

  CREATE TEMP TABLE IF NOT EXISTS tmp_wo_req (wo_id text, item_id text, qty numeric, prio int) ON COMMIT DROP;
  DELETE FROM tmp_wo_req;
  INSERT INTO tmp_wo_req
  SELECT u.wo_id, u.item_id, round(c.qty * u.per_unit, 4), u.prio FROM tmp_wo_unit u JOIN tmp_wo_cand c USING (wo_id);

  INSERT INTO live_txn.work_order (wo_id, item_id, release_date, due_date, planned_qty, past_due_plan, mrp_run_day)
  SELECT c.wo_id, c.item_id, p_d, live.add_bd(p_d, i.lead_time_bd), c.qty, c.past_due, p_d
  FROM tmp_wo_cand c JOIN live_if.v_item i USING (item_id);

  INSERT INTO live_txn.material_issue (issue_id, wo_id, item_id, issue_date, qty)
  SELECT 'MI-' || q.wo_id || '-' || q.item_id, q.wo_id, q.item_id, p_d, q.qty FROM tmp_wo_req q;

  SELECT jsonb_agg(jsonb_build_object('req_id', 'MI-' || q.wo_id || '-' || q.item_id, 'item_id', q.item_id, 'qty', q.qty, 'prio', q.prio))
  INTO v_req FROM tmp_wo_req q;
  IF v_req IS NOT NULL THEN
    SELECT jsonb_agg(to_jsonb(a)) INTO v_alloc FROM live.fifo_alloc(v_req) a;
    SELECT count(*) INTO v_short FROM tmp_wo_req q
    WHERE q.qty <> (SELECT coalesce(sum(y.qty), 0) FROM jsonb_to_recordset(v_alloc) y(req_id text, qty numeric)
                    WHERE y.req_id = 'MI-' || q.wo_id || '-' || q.item_id);
    IF v_short > 0 THEN RAISE EXCEPTION '領料批次分配不足 % 筆（%）', v_short, p_d; END IF;

    INSERT INTO live_txn.stock_move (move_id, move_date, item_id, lot_id, qty_signed, value_std, kind_code, source_kind, source_id)
    SELECT 'MV-' || y.req_id || '-' || y.lot_id, p_d, y.item_id, y.lot_id, -y.qty, -round(y.qty * i.std_unit_cost, 2), 'ISSUE', 'material_issue', y.req_id
    FROM jsonb_to_recordset(v_alloc) y(req_id text, item_id text, lot_id text, qty numeric) JOIN live_if.v_item i ON i.item_id = y.item_id;
    UPDATE live_txn.stock_lot s SET qty_out = s.qty_out + y.q
    FROM (SELECT lot_id, sum(qty) AS q FROM jsonb_to_recordset(v_alloc) y(lot_id text, qty numeric) GROUP BY lot_id) y
    WHERE s.lot_id = y.lot_id;

    INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
    SELECT 'ISS:' || m.source_id, p_d, 'ISSUE', -sum(m.value_std), 'material_issue', m.source_id, min(m.item_id)
    FROM live_txn.stock_move m WHERE m.move_date = p_d AND m.kind_code = 'ISSUE' GROUP BY m.source_id HAVING sum(m.value_std) < 0;
  END IF;

  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'CONV:' || w.wo_id, p_d, 'CONV', round(w.planned_qty * i.this_level_conversion, 2), 'work_order', w.wo_id, w.item_id
  FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id)
  WHERE w.release_date = p_d AND round(w.planned_qty * i.this_level_conversion, 2) > 0;
END $p$;

-- ---------- 7. 收付款與情境 ----------
CREATE PROCEDURE live.step_settle(p_d date) LANGUAGE plpgsql AS $p$
DECLARE v_sc record; v_n int; v_total numeric; v_thr numeric := live.p('approval_threshold');
BEGIN
  -- 客戶收款：預期收款日已到的應收
  INSERT INTO live_txn.receipt (receipt_id, customer_id, receipt_date, amount)
  SELECT 'RC-' || ar_inv_id, customer_id, p_d, amount_open FROM live_if.v_ar_open_expected WHERE expected_date <= p_d AND amount_open > 0;
  INSERT INTO live_txn.receipt_allocation (receipt_id, ar_inv_id, amount)
  SELECT receipt_id, substr(receipt_id, 4), amount FROM live_txn.receipt WHERE receipt_date = p_d;
  INSERT INTO live_txn.cash_move SELECT receipt_id, p_d, amount, 'receipt', receipt_id FROM live_txn.receipt WHERE receipt_date = p_d;
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'RC:' || receipt_id, p_d, 'RECEIPT', amount, 'receipt', receipt_id, customer_id FROM live_txn.receipt WHERE receipt_date = p_d;
  UPDATE live_txn.ar_invoice a SET status = 'PAID'
  WHERE a.status = 'OPEN' AND a.amount <= (SELECT coalesce(sum(ra.amount), 0) FROM live_txn.receipt_allocation ra WHERE ra.ar_inv_id = a.ar_inv_id);

  -- 人工分錄情境
  INSERT INTO live_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, source_kind, source_id)
  SELECT s.params->>'entry_id', (s.params->>'posted_at')::timestamp::date, (s.params->>'posted_at')::timestamp,
         s.params->>'debit', s.params->>'credit', (s.params->>'amount')::numeric, true, s.params->>'description', 'manual', s.code
  FROM live_cfg.scenario s
  WHERE s.kind = 'MANUAL_JE' AND s.enabled AND s.on_day <= p_d AND NOT EXISTS (SELECT 1 FROM live_txn.scenario_run r WHERE r.code = s.code);
  INSERT INTO live_txn.scenario_run (code, run_day, detail)
  SELECT s.code, p_d, jsonb_build_object('entry_id', s.params->>'entry_id') FROM live_cfg.scenario s
  WHERE s.kind = 'MANUAL_JE' AND s.enabled AND s.on_day <= p_d AND NOT EXISTS (SELECT 1 FROM live_txn.scenario_run r WHERE r.code = s.code);

  -- 拆單付款情境：非例行付款日，挑該供應商依到期日排序、累計不超過 0.95 × 筆數 × 門檻的應付，分成幾筆金額略有遞減、連續營業日付出
  FOR v_sc IN SELECT * FROM live_cfg.scenario s WHERE s.kind = 'SPLIT_PAY' AND s.enabled AND s.on_day = p_d
                AND NOT EXISTS (SELECT 1 FROM live_txn.scenario_run r WHERE r.code = s.code) LOOP
    v_n := (v_sc.params->>'parts')::int;
    CREATE TEMP TABLE IF NOT EXISTS tmp_split_inv (ap_inv_id text, remaining numeric, lo numeric, hi numeric) ON COMMIT DROP;
    DELETE FROM tmp_split_inv;
    INSERT INTO tmp_split_inv
    SELECT ap_inv_id, remaining, cum - remaining, cum FROM (
      SELECT o.ap_inv_id, o.remaining, sum(o.remaining) OVER (ORDER BY o.due_date, o.ap_inv_id) AS cum
      FROM live_if.v_ap_open o
      WHERE o.supplier_id = v_sc.params->>'supplier' AND o.remaining > 0 AND o.due_date <= p_d + (v_sc.params->>'ahead_days')::int) x
    WHERE cum <= 0.95 * v_n * v_thr;
    SELECT coalesce(sum(remaining), 0) INTO v_total FROM tmp_split_inv;
    IF v_total <= v_thr THEN
      RAISE EXCEPTION '情境 % 設定不當：可拆付金額 % 未超過簽核門檻 %', v_sc.code, v_total, v_thr;
    END IF;
    CREATE TEMP TABLE IF NOT EXISTS tmp_split_pay (payment_id text, pay_date date, amount numeric, lo numeric, hi numeric) ON COMMIT DROP;
    DELETE FROM tmp_split_pay;
    WITH RECURSIVE dd(k, d) AS (SELECT 1, p_d UNION ALL SELECT k + 1, live.next_bd(d) FROM dd WHERE k < v_n),
    w AS (SELECT k, d, 1 + 0.06 * (v_n - k) AS wt FROM dd),
    a0 AS (SELECT k, d, round(v_total * wt / (SELECT sum(wt) FROM w), 0) AS a FROM w),
    amt AS (SELECT k, d, CASE WHEN k < v_n THEN a ELSE v_total - (SELECT sum(a) FROM a0 WHERE k < v_n) END AS a FROM a0)
    INSERT INTO tmp_split_pay
    SELECT 'PAY-' || (v_sc.params->>'supplier') || '-' || to_char(d, 'YYYYMMDD') || '-P' || k, d, a,
           sum(a) OVER (ORDER BY k) - a, sum(a) OVER (ORDER BY k) FROM amt;
    INSERT INTO live_txn.payment (payment_id, supplier_id, pay_date, amount, event_kind, invoice_ref, scenario_code)
    SELECT payment_id, v_sc.params->>'supplier', pay_date, amount, 'PAY', 'PART-' || payment_id, v_sc.code FROM tmp_split_pay;
    INSERT INTO live_txn.payment_allocation (payment_id, ap_inv_id, amount)
    SELECT p.payment_id, i.ap_inv_id, least(p.hi, i.hi) - greatest(p.lo, i.lo)
    FROM tmp_split_pay p JOIN tmp_split_inv i ON least(p.hi, i.hi) > greatest(p.lo, i.lo);
    INSERT INTO live_txn.scenario_run VALUES (v_sc.code, p_d, jsonb_build_object('total', v_total, 'parts', v_n));
  END LOOP;

  -- 例行付款批次：週付款日付清 pay_ahead_days 天內到期、尚未排付的應付，同供應商一筆
  IF live.is_payday(p_d) THEN
    INSERT INTO live_txn.payment (payment_id, supplier_id, pay_date, amount, event_kind, invoice_ref)
    SELECT 'PAY-' || supplier_id || '-' || to_char(p_d, 'YYYYMMDD'), supplier_id, p_d, sum(remaining), 'PAY', min(invoice_no)
    FROM live_if.v_ap_open WHERE remaining > 0 AND due_date <= p_d + live.p('pay_ahead_days')::int
    GROUP BY supplier_id;
    INSERT INTO live_txn.payment_allocation (payment_id, ap_inv_id, amount)
    SELECT 'PAY-' || supplier_id || '-' || to_char(p_d, 'YYYYMMDD'), ap_inv_id, remaining
    FROM live_if.v_ap_open WHERE remaining > 0 AND due_date <= p_d + live.p('pay_ahead_days')::int;
  END IF;

  -- 付款檔重送情境：找原付款日那一筆，同額再付一次，沒有可沖的發票
  INSERT INTO live_txn.payment (payment_id, supplier_id, pay_date, amount, event_kind, invoice_ref, scenario_code)
  SELECT 'PAY-' || p.supplier_id || '-' || to_char(p_d, 'YYYYMMDD') || '-DUP', p.supplier_id, p_d, p.amount, 'PAY_DUP', p.invoice_ref, s.code
  FROM live_cfg.scenario s JOIN live_txn.payment p
    ON p.supplier_id = s.params->>'supplier' AND p.pay_date = (s.params->>'orig_day')::date AND p.scenario_code IS NULL
  WHERE s.kind = 'DUP_PAY' AND s.enabled AND s.on_day = p_d AND NOT EXISTS (SELECT 1 FROM live_txn.scenario_run r WHERE r.code = s.code);
  INSERT INTO live_txn.scenario_run (code, run_day, detail)
  SELECT s.code, p_d, jsonb_build_object('payment_id', p.payment_id)
  FROM live_cfg.scenario s JOIN live_txn.payment p ON p.scenario_code = s.code AND p.pay_date = p_d
  WHERE s.kind = 'DUP_PAY' AND s.on_day = p_d AND NOT EXISTS (SELECT 1 FROM live_txn.scenario_run r WHERE r.code = s.code);
  IF EXISTS (SELECT 1 FROM live_cfg.scenario s WHERE s.kind = 'DUP_PAY' AND s.enabled AND s.on_day = p_d
             AND NOT EXISTS (SELECT 1 FROM live_txn.scenario_run r WHERE r.code = s.code)) THEN
    RAISE EXCEPTION '情境 DUP_PAY 設定不當：% 找不到原付款', p_d;
  END IF;

  -- 執行到期的付款
  UPDATE live_txn.payment SET status = 'PAID' WHERE status = 'SCHEDULED' AND pay_date <= p_d;
  INSERT INTO live_txn.cash_move SELECT payment_id, p_d, -amount, 'payment', payment_id FROM live_txn.payment WHERE status = 'PAID' AND pay_date = p_d;
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'PAY:' || payment_id, p_d, event_kind, amount, 'payment', payment_id, supplier_id FROM live_txn.payment WHERE status = 'PAID' AND pay_date = p_d;
  UPDATE live_txn.ap_invoice i SET status = 'PAID'
  WHERE i.status = 'OPEN' AND i.amount <= (SELECT coalesce(sum(pa.amount), 0) FROM live_txn.payment_allocation pa
                                           JOIN live_txn.payment p USING (payment_id) WHERE p.status = 'PAID' AND pa.ap_inv_id = i.ap_inv_id);

  -- 循環付款：當月表定日遇非營業日提前
  INSERT INTO live_txn.cash_move
  SELECT r.code || '-' || to_char(p_d, 'YYYYMM'), p_d, -r.amount, lower(r.event_kind), r.code || '-' || to_char(p_d, 'YYYYMM')
  FROM live_cfg.recurring_payment r
  WHERE live.prev_or_same_bd(make_date(extract(year FROM p_d)::int, extract(month FROM p_d)::int, r.day_of_month)) = p_d;
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT r.event_kind || ':' || to_char(p_d, 'YYYYMM'), p_d, r.event_kind, r.amount, lower(r.event_kind), r.code || '-' || to_char(p_d, 'YYYYMM'), r.description
  FROM live_cfg.recurring_payment r
  WHERE live.prev_or_same_bd(make_date(extract(year FROM p_d)::int, extract(month FROM p_d)::int, r.day_of_month)) = p_d;
END $p$;

-- ---------- 8. 過帳：事件 join 過帳規則 ----------
CREATE PROCEDURE live.step_post(p_d date) LANGUAGE sql AS $p$
  INSERT INTO live_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, source_kind, source_id, event_id)
  SELECT 'JE-' || e.event_id, e.event_date, e.event_date + r.post_time, r.debit_acct, r.credit_acct, e.amount, false,
         r.description || coalesce(' ' || e.note, ''), e.source_kind, e.source_id, e.event_id
  FROM live_txn.acct_event e JOIN live_cfg.posting_rule r USING (event_kind)
  WHERE e.event_date <= p_d AND NOT EXISTS (SELECT 1 FROM live_txn.journal_entry j WHERE j.event_id = e.event_id);
$p$;
