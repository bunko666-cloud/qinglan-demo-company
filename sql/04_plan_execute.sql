-- 04_plan_execute.sql 呼叫 kuanwei 產生計畫，並依計畫執行採購、生產、銷售、收付款與分錄
-- 日期規則：
--   採購單：下單日 = 計畫下單週的週一（逾期者為期間首日 9/28）；到貨日 = 計畫到貨週的週一（當週可用）
--   工單：開工領料日 = 計畫下單週的週一；完工入庫日 = 計畫完成週的週一（當週可用）
--   出貨：交期週的週五；逾期計畫（past_due）照常執行，但時間落在期間開始

-- ---------- 1. 計畫 ----------
INSERT INTO demo_txn.plan_run (run_id, planned_at_label, kw_version, input_md5, mrp_result, cost_rollup)
SELECT 1, '2026-09-28 08:30 計畫會議', kw_version(),
       md5(b.bom::text || d.demand::text || i.inventory::text || l.lead_times::text || r.lot_rules::text || o.opts::text),
       kw_mrp_net(b.bom, d.demand, i.inventory, l.lead_times, r.lot_rules, o.opts),
       kw_cost_rollup(b.bom, c.costs, rt.routing, DATE '2026-09-28', '{}')
FROM demo_if.v_kw_bom b, demo_if.v_kw_demand d, demo_if.v_kw_inventory i, demo_if.v_kw_lead_times l,
     demo_if.v_kw_lot_rules r, demo_if.v_kw_mrp_opts o, demo_if.v_kw_costs c, demo_if.v_kw_routing rt;

INSERT INTO demo_txn.planned_order (run_id, seq, item_id, order_type, release_period, due_period, qty, past_due)
SELECT 1, row_number() OVER (ORDER BY x.release_period, x.due_period, x.item),
       x.item, x.order_type, x.release_period, x.due_period, x.qty, x.past_due
FROM demo_txn.plan_run p, jsonb_to_recordset(p.mrp_result->'planned_orders')
     x(item text, order_type text, release_period text, due_period text, qty numeric, past_due boolean)
WHERE p.run_id = 1;

-- 標準成本（取自 kw_cost_rollup 結果）
CREATE TABLE demo_txn.std_cost AS
SELECT e.key AS item_id, (e.value->>'total_unit_cost')::numeric AS std_unit_cost,
       (e.value->'this_level'->>'labor')::numeric + (e.value->'this_level'->>'overhead')::numeric
         + (e.value->'this_level'->>'subcontract')::numeric AS this_level_conversion
FROM demo_txn.plan_run p, jsonb_each(p.cost_rollup->'items') e
WHERE p.run_id = 1;
ALTER TABLE demo_txn.std_cost ADD PRIMARY KEY (item_id);

-- ---------- 2. 採購 ----------
-- 同一供應商、同一下單週的計畫訂單合成一張採購單
CREATE TEMP TABLE po_src AS
SELECT po.run_id, po.seq, po.item_id, po.qty, po.release_period, po.due_period, po.past_due,
       i.supplier_id, i.purchase_price,
       'PO-' || po.release_period || '-' || i.supplier_id AS po_id
FROM demo_txn.planned_order po JOIN demo_src.item i USING (item_id)
WHERE po.order_type = 'PO';

INSERT INTO demo_txn.purchase_order (po_id, supplier_id, order_date, due_date)
SELECT s.po_id, s.supplier_id, min(wr.week_start), min(wd.week_start)
FROM po_src s
JOIN demo_src.period_week wr ON wr.week_code = s.release_period
JOIN demo_src.period_week wd ON wd.week_code = s.due_period
GROUP BY s.po_id, s.supplier_id;

INSERT INTO demo_txn.purchase_order_line (po_id, line_no, item_id, qty, unit_price, planned_run_id, planned_seq)
SELECT po_id, row_number() OVER (PARTITION BY po_id ORDER BY due_period, item_id, seq), item_id, qty,
       CASE WHEN item_id = 'RM-LED' THEN 6.8 ELSE purchase_price END, run_id, seq
FROM po_src;

INSERT INTO demo_txn.goods_receipt (gr_id, po_id, line_no, receipt_date, qty, unit_price, lot_id)
SELECT 'GR-' || l.po_id || '-' || l.line_no, l.po_id, l.line_no, wd.week_start, l.qty, l.unit_price,
       'LOT-' || l.po_id || '-' || l.line_no
FROM demo_txn.purchase_order_line l
JOIN po_src s ON s.run_id = l.planned_run_id AND s.seq = l.planned_seq
JOIN demo_src.period_week wd ON wd.week_code = s.due_period;

INSERT INTO demo_txn.supplier_invoice (ap_inv_id, supplier_id, gr_id, invoice_no, invoice_date, amount, due_date)
SELECT 'AP-' || substr(g.gr_id, 4), p.supplier_id, g.gr_id,
       p.supplier_id || '-' || to_char(g.receipt_date, 'MMDD') || '-' || lpad(row_number() OVER (PARTITION BY p.supplier_id ORDER BY g.receipt_date, g.gr_id)::text, 2, '0'),
       g.receipt_date, round(g.qty * g.unit_price, 2), g.receipt_date + s.payment_terms_days
FROM demo_txn.goods_receipt g
JOIN demo_txn.purchase_order p USING (po_id)
JOIN demo_src.supplier s ON s.supplier_id = p.supplier_id;

-- ---------- 3. 生產 ----------
INSERT INTO demo_txn.work_order (wo_id, item_id, release_date, finish_date, planned_qty, good_qty, scrap_qty, planned_run_id, planned_seq)
SELECT 'WO-' || po.due_period || '-' || po.item_id, po.item_id, wr.week_start, wd.week_start, po.qty,
       po.qty,
       CASE WHEN po.item_id = (SELECT text_value FROM demo_src.param WHERE param_name = 'scrap_wo_item')
                 AND po.due_period = '2026-W47' AND NOT po.past_due
            THEN (SELECT num_value FROM demo_src.param WHERE param_name = 'panel_scrap_qty') ELSE 0 END,
       po.run_id, po.seq
FROM demo_txn.planned_order po
JOIN demo_src.period_week wr ON wr.week_code = po.release_period
JOIN demo_src.period_week wd ON wd.week_code = po.due_period
WHERE po.order_type = 'WO';

-- 領料：直接下階用量 ×（良品＋報廢）×（1＋損耗率）；天井燈透鏡另有超領
INSERT INTO demo_txn.material_issue (issue_id, wo_id, item_id, issue_date, qty)
SELECT 'MI-' || w.wo_id || '-' || b.child_item, w.wo_id, b.child_item, w.release_date,
       round((w.good_qty + w.scrap_qty) * b.qty * (1 + b.scrap_rate)
         * CASE WHEN w.item_id = 'FG-HIGHBAY-150' AND b.child_item = 'RM-LENS'
                THEN 1 + (SELECT num_value FROM demo_src.param WHERE param_name = 'lens_overissue') ELSE 1 END, 4)
FROM demo_txn.work_order w
JOIN demo_src.bom_edge b ON b.parent_item = w.item_id;

INSERT INTO demo_txn.production_receipt (pr_id, wo_id, item_id, receipt_date, qty, lot_id)
SELECT 'PR-' || wo_id, wo_id, item_id, finish_date, good_qty, 'LOT-' || wo_id FROM demo_txn.work_order;

-- ---------- 4. 銷售出貨 ----------
INSERT INTO demo_txn.shipment (ship_id, so_id, ship_date)
SELECT 'SH-' || o.so_id, o.so_id, w.week_start + 4
FROM demo_src.sales_order o
JOIN (SELECT so_id, min(due_week) due_week FROM demo_src.sales_order_line GROUP BY so_id) l USING (so_id)
JOIN demo_src.period_week w ON w.week_code = l.due_week;

INSERT INTO demo_txn.shipment_line (ship_id, line_no, item_id, qty, unit_price)
SELECT 'SH-' || so_id, line_no, item_id, qty, unit_price FROM demo_src.sales_order_line;

INSERT INTO demo_txn.customer_invoice (ar_inv_id, customer_id, ship_id, invoice_date, amount, due_date)
SELECT 'AR-' || substr(s.ship_id, 4), o.customer_id, s.ship_id, s.ship_date, x.amount, s.ship_date + c.payment_terms_days
FROM demo_txn.shipment s
JOIN demo_src.sales_order o USING (so_id)
JOIN demo_src.customer c USING (customer_id)
JOIN (SELECT ship_id, sum(round(qty * unit_price, 2)) amount FROM demo_txn.shipment_line GROUP BY ship_id) x USING (ship_id);
