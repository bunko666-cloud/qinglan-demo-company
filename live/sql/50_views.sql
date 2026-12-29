-- 50_views.sql 稽核候選、預期比對、對帳，以及給第 5 件 Rust 程式的唯讀 view（live_app）

-- ---------- 稽核候選：把各擴充結果攤成（期間、偵測器、鍵）----------
CREATE VIEW live_check.v_audit_candidates AS
WITH per AS (SELECT period, start_day, end_day FROM live_txn.period),
c AS (
  SELECT r.period, 'DUP_PAY' AS detector, x->>'payment_b' AS target_key, x AS detail
  FROM live_txn.ext_result r JOIN per USING (period) CROSS JOIN LATERAL jsonb_array_elements(r.result->'pairs') x
  JOIN live_if.v_all_payment p ON p.payment_id = x->>'payment_b'
  WHERE r.result_name = 'sxm_duplicate_payment' AND p.pay_date BETWEEN per.start_day AND per.end_day
  UNION ALL
  SELECT r.period, 'STRUCTURING', x->>'counterparty_id', x
  FROM live_txn.ext_result r JOIN per USING (period) CROSS JOIN LATERAL jsonb_array_elements(r.result->'clusters') x
  WHERE r.result_name = 'sxm_structuring_detect'
    AND EXISTS (SELECT 1 FROM jsonb_array_elements_text(x->'payment_ids') pid JOIN live_if.v_all_payment p ON p.payment_id = pid
                WHERE p.pay_date BETWEEN per.start_day AND per.end_day)
  UNION ALL
  SELECT r.period, 'VENDOR_EMPLOYEE', (x->>'vendor_id') || ':' || (x->>'employee_id'), x
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result->'matches') x
  WHERE r.result_name = 'sxm_vendor_employee_collision'
  UNION ALL
  SELECT r.period, 'OFFHOURS', x, jsonb_build_object('entry_id', x)
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements_text(r.result->'flagged_ids') x
  WHERE r.result_name = 'sxm_offhours_posting'
  UNION ALL
  SELECT r.period, 'JOURNAL_ANOMALY', x->>'entry_id', x
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result->'flagged_entries') x
  WHERE r.result_name = 'sxm_journal_anomaly'
  UNION ALL
  SELECT r.period, 'USAGE_VARIANCE', (r.result->>'root') || ':' || (x->>'item'), x
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result->'components') x
  JOIN live_cfg.audit_rule a ON a.detector = 'USAGE_VARIANCE'
  WHERE r.result_name LIKE 'kw_manufacturing_variance:%'
    AND abs((x->>'usage_variance')::numeric) > a.threshold / 100 * (x->>'std_qty_good')::numeric * (x->>'std_unit_cost')::numeric
  UNION ALL
  SELECT r.period, 'SLOW_MOVING', x->>'lot_id', x
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result->'lots') x
  WHERE r.result_name = 'lxg_inventory_aging' AND x->>'bucket' = '180+'
  UNION ALL
  SELECT r.period, 'CASH_BUFFER', 'W' || (x->>'week'), x
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result->'schedule') x
  WHERE r.result_name = 'fs_cashflow_13w' AND (x->>'below_buffer')::boolean
  UNION ALL
  SELECT r.period, 'AR_OVERDUE', x->>'customer_id', x
  FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result) x
  WHERE r.result_name = 'sql_ar_overdue'
)
SELECT c.period, c.detector, c.target_key, a.severity, jsonb_agg(c.detail) AS detail
FROM c JOIN live_cfg.audit_rule a USING (detector)
WHERE a.enabled
GROUP BY c.period, c.detector, c.target_key, a.severity;

-- 預期發現與實際發現的比對（只看已關帳期間；情境關掉時不列）
CREATE VIEW live_check.v_expected_vs_found AS
SELECT e.case_id, e.scenario_code, e.detector, e.target_key, p.period, (f.target_key IS NOT NULL) AS found, e.note
FROM live_cfg.expected_finding e
LEFT JOIN live_cfg.scenario s ON s.code = e.scenario_code
JOIN live_txn.period p ON p.status = 'CLOSED' AND (e.period IS NULL OR e.period = p.period)
LEFT JOIN live_txn.audit_finding f ON f.period = p.period AND f.detector = e.detector AND f.target_key = e.target_key
WHERE e.scenario_code IS NULL OR s.enabled;

CREATE VIEW live_check.v_unexpected_findings AS
SELECT f.* FROM live_txn.audit_finding f
WHERE NOT EXISTS (
  SELECT 1 FROM live_cfg.expected_finding e LEFT JOIN live_cfg.scenario s ON s.code = e.scenario_code
  WHERE e.detector = f.detector AND e.target_key = f.target_key AND (e.period IS NULL OR e.period = f.period)
    AND (e.scenario_code IS NULL OR s.enabled));

CREATE VIEW live_check.v_recon_latest AS
SELECT (SELECT max(day) FROM live_txn.day_log) AS as_of, r.*
FROM live.recon(coalesce((SELECT max(day) FROM live_txn.day_log), live.cutover())) r;

-- ---------- live_app：給 Rust 經營分析程式的唯讀 view ----------
-- 每日指標
CREATE VIEW live_app.v_daily_metrics AS
SELECT s.day, d.is_month_close, s.orders, s.order_value, s.ship_lines, s.revenue, s.cogs, s.revenue - s.cogs AS gross_margin,
       s.receipts, s.payments, s.other_cash_out, s.cash, s.ar, s.ap, s.inv_rm_sa, s.inv_fg, s.wip,
       s.inv_rm_sa + s.inv_fg + s.wip AS inventory_total, s.open_so_lines, s.late_so_lines,
       s.po_lines_released, s.wo_released, s.wo_completed, s.wo_blocked, s.mrp_planned_orders, s.max_wc_util_pct, s.bottlenecks
FROM live_txn.daily_snapshot s JOIN live_txn.day_log d USING (day);

-- 物料：現況、在途、需求、最新補貨點建議
CREATE VIEW live_app.v_material_status AS
WITH oh AS (SELECT item_id, sum(qty_in - qty_out) AS q FROM live_txn.stock_lot GROUP BY item_id),
po AS (SELECT item_id, sum(qty) AS q, min(due_date) AS next_due FROM live_txn.purchase_order_line WHERE status = 'OPEN' GROUP BY item_id),
wo AS (SELECT item_id, sum(planned_qty) AS q, min(due_date) AS next_due FROM live_txn.work_order WHERE status = 'RELEASED' GROUP BY item_id),
dem AS (SELECT item_id, sum(qty) AS q FROM live_txn.sales_order_line WHERE status = 'OPEN' GROUP BY item_id),
rop AS (SELECT result FROM live_txn.ext_result WHERE result_name = 'lxg_rop_policy' ORDER BY period DESC LIMIT 1)
SELECT i.item_id, di.item_name, i.kind_code, i.order_type, i.supplier_id, i.lead_time_bd, i.safety_stock, i.std_unit_cost,
       coalesce(oh.q, 0) AS on_hand, round(coalesce(oh.q, 0) * i.std_unit_cost, 2) AS on_hand_value,
       coalesce(po.q, 0) AS on_order_po, po.next_due AS next_po_due, coalesce(wo.q, 0) AS in_production, wo.next_due AS next_wo_due,
       coalesce(dem.q, 0) AS open_sales_demand,
       (rop.result->i.item_id->>'reorder_point')::numeric AS lxg_reorder_point,
       (rop.result->i.item_id->>'order_triggered')::boolean AS lxg_order_triggered
FROM live_if.v_item i JOIN demo_src.item di USING (item_id)
LEFT JOIN oh USING (item_id) LEFT JOIN po USING (item_id) LEFT JOIN wo USING (item_id) LEFT JOIN dem USING (item_id)
LEFT JOIN rop ON true;

-- 庫存批次與庫齡
CREATE VIEW live_app.v_inventory_lots AS
SELECT s.lot_id, s.item_id, i.kind_code, s.received_date, s.qty_in, s.qty_out, s.qty_in - s.qty_out AS qty_on_hand,
       round((s.qty_in - s.qty_out) * i.std_unit_cost, 2) AS value_std,
       (SELECT max(day) FROM live_txn.day_log) - s.received_date AS age_days, s.source_kind, s.source_id
FROM live_txn.stock_lot s JOIN live_if.v_item i USING (item_id)
WHERE s.qty_in > s.qty_out;

-- 資金：每日現金流
CREATE VIEW live_app.v_cash_daily AS
SELECT day, receipts AS inflow, payments + other_cash_out AS outflow, cash AS closing_cash, ar, ap
FROM live_txn.daily_snapshot;

-- 資金：最近一次月結的 13 週預測
CREATE VIEW live_app.v_cash_forecast AS
SELECT r.period AS forecast_period, (x->>'week')::int AS week, (x->>'opening_cash')::numeric AS opening_cash,
       (x->>'inflow')::numeric AS inflow, (x->>'outflow')::numeric AS outflow, (x->>'closing_cash')::numeric AS closing_cash,
       (x->>'below_buffer')::boolean AS below_buffer
FROM live_txn.ext_result r CROSS JOIN LATERAL jsonb_array_elements(r.result->'schedule') x
WHERE r.result_name = 'fs_cashflow_13w' AND r.period = (SELECT max(period) FROM live_txn.ext_result WHERE result_name = 'fs_cashflow_13w');

-- 稽核異常
CREATE VIEW live_app.v_audit_findings AS
SELECT f.period, f.detector, a.description AS detector_name, a.source, f.target_key, f.severity,
       (SELECT string_agg(e.case_id, ',') FROM live_cfg.expected_finding e
        WHERE e.detector = f.detector AND e.target_key = f.target_key AND (e.period IS NULL OR e.period = f.period)) AS matched_case,
       f.detail
FROM live_txn.audit_finding f JOIN live_cfg.audit_rule a USING (detector);

-- 月結總覽
CREATE VIEW live_app.v_month_close AS
SELECT p.period, p.status, p.closed_on,
       (SELECT count(*) FROM live_txn.close_check_result c WHERE c.period = p.period AND c.passed) AS checks_passed,
       (SELECT count(*) FROM live_txn.close_check_result c WHERE c.period = p.period) AS checks_total,
       (SELECT count(*) FROM live_txn.audit_finding f WHERE f.period = p.period) AS findings,
       (m.result->>'revenue')::numeric AS revenue, (m.result->>'revenue_subledger')::numeric AS revenue_subledger,
       (m.result->>'cogs')::numeric AS cogs, (m.result->>'avg_inventory')::numeric AS avg_inventory,
       (m.result->>'ar')::numeric AS ar, (m.result->>'ap')::numeric AS ap,
       (t.result->>'dio_days')::numeric AS dio_days, (t.result->>'turnover_ratio')::numeric AS turnover_ratio,
       (w.result->>'dso_days')::numeric AS dso_days, (w.result->>'dpo_days')::numeric AS dpo_days, (w.result->>'ccc_days')::numeric AS ccc_days
FROM live_txn.period p
LEFT JOIN live_txn.ext_result m ON m.period = p.period AND m.result_name = 'month_metrics'
LEFT JOIN live_txn.ext_result t ON t.period = p.period AND t.result_name = 'lxg_turnover_metrics'
LEFT JOIN live_txn.ext_result w ON w.period = p.period AND w.result_name = 'fs_working_capital_ccc'
WHERE p.status = 'CLOSED';

CREATE VIEW live_app.v_recon_latest AS SELECT * FROM live_check.v_recon_latest;
