-- 08_results_checks.sql 擴充結果落地、對帳 view、稽核比對 view

CREATE TABLE demo_txn.ext_result (
  result_name text PRIMARY KEY, extension text NOT NULL, function_name text NOT NULL,
  ext_version text NOT NULL, result jsonb NOT NULL);

INSERT INTO demo_txn.ext_result
SELECT 'kw_validate_bom', 'kuanwei', 'kw_validate_bom', kw_version(), kw_validate_bom(bom) FROM demo_if.v_kw_bom;
INSERT INTO demo_txn.ext_result SELECT 'kw_cost_rollup', 'kuanwei', 'kw_cost_rollup', kw_version(), cost_rollup FROM demo_txn.plan_run WHERE run_id = 1;
INSERT INTO demo_txn.ext_result SELECT 'kw_mrp_net', 'kuanwei', 'kw_mrp_net', kw_version(), mrp_result FROM demo_txn.plan_run WHERE run_id = 1;

INSERT INTO demo_txn.ext_result
SELECT 'kw_manufacturing_variance:' || v.root, 'kuanwei', 'kw_manufacturing_variance', kw_version(),
       kw_manufacturing_variance(b.bom, c.costs, v.actual_consumption, v.actual_output)
FROM demo_if.v_kw_variance_input v, demo_if.v_kw_bom b, demo_if.v_kw_costs c;

INSERT INTO demo_txn.ext_result SELECT 'lxg_inventory_aging', 'luxigui', 'lxg_inventory_aging', lxg_version(),
  lxg_inventory_aging(lots, '2026-12-27', '[30,60,90,180]') FROM demo_if.v_lxg_lots;
INSERT INTO demo_txn.ext_result SELECT 'lxg_turnover_metrics', 'luxigui', 'lxg_turnover_metrics', lxg_version(),
  lxg_turnover_metrics(cogs, avg_inventory, period_days) FROM demo_if.v_period_metrics;

INSERT INTO demo_txn.ext_result SELECT 'lxg_rop_policy', 'luxigui', 'lxg_rop_policy', lxg_version(),
  jsonb_object_agg(item_id, lxg_rop_policy(payload)) FROM demo_if.v_lxg_rop_input;

INSERT INTO demo_txn.ext_result SELECT 'fs_cashflow_13w', 'feishu', 'fs_cashflow_13w', fs_version(),
  fs_cashflow_13w(opening_cash, inflows, outflows, min_cash_buffer) FROM demo_if.v_fs_cashflow_input;
INSERT INTO demo_txn.ext_result SELECT 'fs_working_capital_ccc', 'feishu', 'fs_working_capital_ccc', fs_version(),
  fs_working_capital_ccc(avg_inventory, ar, ap, cogs, revenue, period_days) FROM demo_if.v_period_metrics;

INSERT INTO demo_txn.ext_result SELECT 'sxm_duplicate_payment', 'shixiemeng', 'sxm_duplicate_payment', '0.1.0',
  sxm_duplicate_payment(payments, (SELECT num_value::int FROM demo_src.param WHERE param_name = 'dup_window_days'), 0) FROM demo_if.v_sxm_payments;
INSERT INTO demo_txn.ext_result SELECT 'sxm_structuring_detect', 'shixiemeng', 'sxm_structuring_detect', '0.1.0',
  sxm_structuring_detect(payments, (SELECT (num_value * 100)::bigint FROM demo_src.param WHERE param_name = 'approval_threshold'),
    (SELECT num_value::int FROM demo_src.param WHERE param_name = 'struct_window_days'),
    (SELECT num_value::int FROM demo_src.param WHERE param_name = 'struct_min_split')) FROM demo_if.v_sxm_structuring;
INSERT INTO demo_txn.ext_result SELECT 'sxm_vendor_employee_collision', 'shixiemeng', 'sxm_vendor_employee_collision', '0.1.0',
  sxm_vendor_employee_collision(vendors, employees) FROM demo_if.v_sxm_vendors, demo_if.v_sxm_employees;
INSERT INTO demo_txn.ext_result SELECT 'sxm_offhours_posting', 'shixiemeng', 'sxm_offhours_posting', '0.1.0',
  sxm_offhours_posting(postings) FROM demo_if.v_sxm_postings;
INSERT INTO demo_txn.ext_result SELECT 'sxm_journal_anomaly', 'shixiemeng', 'sxm_journal_anomaly', '0.1.0',
  sxm_journal_anomaly(entries, pairs, (SELECT num_value::int FROM demo_src.param WHERE param_name = 'late_reversal_days'))
FROM demo_if.v_sxm_journal, demo_if.v_sxm_allowed_pairs;

-- ---------- 對帳 ----------
CREATE VIEW demo_check.v_reconcile AS
WITH stock AS (
  SELECT item_id,
    coalesce(sum(qty_signed) FILTER (WHERE kind_code = 'OPEN'), 0) AS opening,
    coalesce(sum(qty_signed) FILTER (WHERE kind_code = 'GR'), 0) AS gr,
    coalesce(sum(qty_signed) FILTER (WHERE kind_code = 'PROD'), 0) AS prod,
    coalesce(-sum(qty_signed) FILTER (WHERE kind_code = 'ISSUE'), 0) AS issue,
    coalesce(-sum(qty_signed) FILTER (WHERE kind_code = 'SHIP'), 0) AS ship,
    sum(qty_signed) AS ending
  FROM demo_txn.stock_move GROUP BY item_id
), gl AS (SELECT acct_code, balance FROM demo_check.v_gl_balance)
SELECT 'R1' AS check_id, '庫存數量：期初＋入庫－出庫＝期末（逐料，列出不平的料數）' AS check_name,
       count(*)::numeric AS left_value, count(*) FILTER (WHERE opening + gr + prod - issue - ship = ending)::numeric AS right_value,
       count(*) FILTER (WHERE opening + gr + prod - issue - ship <> ending)::numeric AS difference FROM stock
UNION ALL
SELECT 'R2', '採購：收料數量＝庫存異動的採購入庫數量',
       (SELECT sum(qty) FROM demo_txn.goods_receipt), (SELECT sum(qty_signed) FROM demo_txn.stock_move WHERE kind_code = 'GR'),
       (SELECT sum(qty) FROM demo_txn.goods_receipt) - (SELECT sum(qty_signed) FROM demo_txn.stock_move WHERE kind_code = 'GR')
UNION ALL
SELECT 'R3', '應付帳款：發票－沖帳＝總帳應付帳款（貸方）',
       (SELECT sum(invoiced - paid) FROM demo_check.v_ap_balance), (SELECT -balance FROM gl WHERE acct_code = '2111'),
       (SELECT sum(invoiced - paid) FROM demo_check.v_ap_balance) - (SELECT -balance FROM gl WHERE acct_code = '2111')
UNION ALL
SELECT 'R4', '應收帳款：發票－沖帳＝總帳應收帳款',
       (SELECT sum(invoiced - received) FROM demo_check.v_ar_balance), (SELECT balance FROM gl WHERE acct_code = '1141'),
       (SELECT sum(invoiced - received) FROM demo_check.v_ar_balance) - (SELECT balance FROM gl WHERE acct_code = '1141')
UNION ALL
SELECT 'R5', '現金：期初＋現金異動＝總帳銀行存款＝飛鼠期末現金',
       (SELECT balance FROM demo_src.opening_gl WHERE acct_code = '1101') + (SELECT sum(amount_signed) FROM demo_txn.cash_move),
       (SELECT (result->>'ending_cash')::numeric FROM demo_txn.ext_result WHERE result_name = 'fs_cashflow_13w'),
       (SELECT balance FROM demo_src.opening_gl WHERE acct_code = '1101') + (SELECT sum(amount_signed) FROM demo_txn.cash_move)
         - (SELECT (result->>'ending_cash')::numeric FROM demo_txn.ext_result WHERE result_name = 'fs_cashflow_13w')
       + abs((SELECT balance FROM gl WHERE acct_code = '1101') - (SELECT (result->>'ending_cash')::numeric FROM demo_txn.ext_result WHERE result_name = 'fs_cashflow_13w'))
UNION ALL
SELECT 'R6', '每週現金：現金異動彙總＝飛鼠 schedule（流入與流出差額合計）',
       (SELECT sum(inflow + outflow) FROM demo_if.v_fs_week_cash),
       (SELECT sum((x->>'inflow')::numeric + (x->>'outflow')::numeric) FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'schedule') x WHERE r.result_name = 'fs_cashflow_13w'),
       (SELECT sum(inflow + outflow) FROM demo_if.v_fs_week_cash)
         - (SELECT sum((x->>'inflow')::numeric + (x->>'outflow')::numeric) FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'schedule') x WHERE r.result_name = 'fs_cashflow_13w')
UNION ALL
SELECT 'R7', '生產：kw_manufacturing_variance 兩個成品都 reconciled',
       2, (SELECT count(*) FROM demo_txn.ext_result WHERE result_name LIKE 'kw_manufacturing_variance:%' AND (result->>'reconciled')::boolean),
       2 - (SELECT count(*) FROM demo_txn.ext_result WHERE result_name LIKE 'kw_manufacturing_variance:%' AND (result->>'reconciled')::boolean)
UNION ALL
SELECT 'R8', '計畫與執行：計畫 PO 數量＝採購單數量；計畫 WO 數量＝工單數量',
       (SELECT sum(qty) FROM demo_txn.planned_order),
       (SELECT sum(qty) FROM demo_txn.purchase_order_line) + (SELECT sum(planned_qty) FROM demo_txn.work_order),
       (SELECT sum(qty) FROM demo_txn.planned_order) - (SELECT sum(qty) FROM demo_txn.purchase_order_line) - (SELECT sum(planned_qty) FROM demo_txn.work_order)
UNION ALL
SELECT 'R8b', '計畫與執行：每張採購單明細與工單都連到一筆計畫訂單，且數量相同（不符筆數）',
       (SELECT count(*) FROM demo_txn.planned_order),
       (SELECT count(*) FROM demo_txn.planned_order p WHERE p.qty = coalesce(
          (SELECT sum(qty) FROM demo_txn.purchase_order_line l WHERE l.planned_run_id = p.run_id AND l.planned_seq = p.seq),
          (SELECT sum(planned_qty) FROM demo_txn.work_order w WHERE w.planned_run_id = p.run_id AND w.planned_seq = p.seq))),
       (SELECT count(*) FROM demo_txn.planned_order p WHERE p.qty <> coalesce(
          (SELECT sum(qty) FROM demo_txn.purchase_order_line l WHERE l.planned_run_id = p.run_id AND l.planned_seq = p.seq),
          (SELECT sum(planned_qty) FROM demo_txn.work_order w WHERE w.planned_run_id = p.run_id AND w.planned_seq = p.seq), -1))
UNION ALL
SELECT 'R9', '分錄：總帳借貸平衡（全部科目合計）',
       (SELECT sum(amount) FROM demo_txn.journal_entry), (SELECT sum(amount) FROM demo_txn.journal_entry), (SELECT sum(balance) FROM gl)
UNION ALL
SELECT 'R9b', '分錄：來源單據金額＝對應分錄金額（不符的來源種類數）',
       6,
       (SELECT count(*) FROM (VALUES
          ('goods_receipt', (SELECT sum(round(qty * unit_price, 2)) FROM demo_txn.goods_receipt)),
          ('customer_invoice', (SELECT sum(amount) FROM demo_txn.customer_invoice)),
          ('payment', (SELECT sum(amount) FROM demo_txn.payment)),
          ('receipt', (SELECT sum(amount) FROM demo_txn.receipt)),
          ('material_issue', (SELECT sum(round(m.qty * sc.std_unit_cost, 2)) FROM demo_txn.material_issue m JOIN demo_txn.std_cost sc USING (item_id))),
          ('shipment', (SELECT sum(round(l.qty * sc.std_unit_cost, 2)) FROM demo_txn.shipment_line l JOIN demo_txn.std_cost sc USING (item_id)))
        ) s(k, amt)
        WHERE amt = (SELECT sum(amount) FROM demo_txn.journal_entry j WHERE j.source_kind = s.k)),
       6 - (SELECT count(*) FROM (VALUES
          ('goods_receipt', (SELECT sum(round(qty * unit_price, 2)) FROM demo_txn.goods_receipt)),
          ('customer_invoice', (SELECT sum(amount) FROM demo_txn.customer_invoice)),
          ('payment', (SELECT sum(amount) FROM demo_txn.payment)),
          ('receipt', (SELECT sum(amount) FROM demo_txn.receipt)),
          ('material_issue', (SELECT sum(round(m.qty * sc.std_unit_cost, 2)) FROM demo_txn.material_issue m JOIN demo_txn.std_cost sc USING (item_id))),
          ('shipment', (SELECT sum(round(l.qty * sc.std_unit_cost, 2)) FROM demo_txn.shipment_line l JOIN demo_txn.std_cost sc USING (item_id)))
        ) s(k, amt)
        WHERE amt = (SELECT sum(amount) FROM demo_txn.journal_entry j WHERE j.source_kind = s.k))
UNION ALL
SELECT 'R10', '標準成本：成品單位成本＝四桶合計（差額）',
       (SELECT sum((e.value->>'total_unit_cost')::numeric) FROM demo_txn.plan_run p, jsonb_each(p.cost_rollup->'items') e JOIN demo_src.item i ON i.item_id = e.key WHERE i.kind_code = 'FG'),
       (SELECT sum((e.value->'total_buckets'->>'material')::numeric + (e.value->'total_buckets'->>'labor')::numeric + (e.value->'total_buckets'->>'overhead')::numeric + (e.value->'total_buckets'->>'subcontract')::numeric)
        FROM demo_txn.plan_run p, jsonb_each(p.cost_rollup->'items') e JOIN demo_src.item i ON i.item_id = e.key WHERE i.kind_code = 'FG'),
       (SELECT sum((e.value->>'total_unit_cost')::numeric - ((e.value->'total_buckets'->>'material')::numeric + (e.value->'total_buckets'->>'labor')::numeric + (e.value->'total_buckets'->>'overhead')::numeric + (e.value->'total_buckets'->>'subcontract')::numeric))
        FROM demo_txn.plan_run p, jsonb_each(p.cost_rollup->'items') e JOIN demo_src.item i ON i.item_id = e.key WHERE i.kind_code = 'FG')
UNION ALL
SELECT 'R11', '存貨：原物料＋半成品庫存標準成本＝總帳原物料（差額為逐筆分錄四捨五入到分的累積，容許 0.05）',
       (SELECT round(sum(b.qty * sc.std_unit_cost), 2) FROM demo_check.v_stock_balance b JOIN demo_txn.std_cost sc USING (item_id) WHERE b.kind_code IN ('RM', 'SA')), (SELECT balance FROM gl WHERE acct_code = '1211'),
       (SELECT round(sum(b.qty * sc.std_unit_cost), 2) FROM demo_check.v_stock_balance b JOIN demo_txn.std_cost sc USING (item_id) WHERE b.kind_code IN ('RM', 'SA')) - (SELECT balance FROM gl WHERE acct_code = '1211')
UNION ALL
SELECT 'R12', '存貨：製成品庫存標準成本＝總帳製成品（不含人工調整分錄 JE-M-A5A）',
       (SELECT sum(value_std) FROM demo_check.v_stock_balance WHERE kind_code = 'FG'),
       (SELECT balance FROM gl WHERE acct_code = '1213') - (SELECT coalesce(sum(amount), 0) FROM demo_txn.journal_entry WHERE entry_id = 'JE-M-A5A'),
       (SELECT sum(value_std) FROM demo_check.v_stock_balance WHERE kind_code = 'FG')
         - ((SELECT balance FROM gl WHERE acct_code = '1213') - (SELECT coalesce(sum(amount), 0) FROM demo_txn.journal_entry WHERE entry_id = 'JE-M-A5A'))
UNION ALL
SELECT 'R13', '在製品：期末總帳在製品＝0', 0, (SELECT balance FROM gl WHERE acct_code = '1212'), (SELECT balance FROM gl WHERE acct_code = '1212')
UNION ALL
SELECT 'R14', '期別：需求期別都在 period_week 內（不在的筆數）', 0,
       (SELECT count(*) FROM demo_src.sales_order_line l WHERE NOT EXISTS (SELECT 1 FROM demo_src.period_week w WHERE w.week_code = l.due_week)),
       (SELECT count(*) FROM demo_src.sales_order_line l WHERE NOT EXISTS (SELECT 1 FROM demo_src.period_week w WHERE w.week_code = l.due_week))
UNION ALL
SELECT 'R15', '庫存：任何一天沒有負庫存，且沒有負批次餘額（筆數）', 0,
       (SELECT count(*) FROM demo_if.v_lot_balance WHERE remaining_qty < 0),
       (SELECT count(*) FROM demo_if.v_lot_balance WHERE remaining_qty < 0)
UNION ALL
SELECT 'R16', '存貨天數：綠蠵龜 dio_days＝飛鼠 dio_days，兩者都用共用接口的平均存貨（綠蠵龜四捨五入到小數 2 位，故比較到 2 位）',
       (SELECT round((result->>'dio_days')::numeric, 2) FROM demo_txn.ext_result WHERE result_name = 'lxg_turnover_metrics'),
       (SELECT round((result->>'dio_days')::numeric, 2) FROM demo_txn.ext_result WHERE result_name = 'fs_working_capital_ccc'),
       (SELECT round((result->>'dio_days')::numeric, 2) FROM demo_txn.ext_result WHERE result_name = 'lxg_turnover_metrics')
         - (SELECT round((result->>'dio_days')::numeric, 2) FROM demo_txn.ext_result WHERE result_name = 'fs_working_capital_ccc')
UNION ALL
SELECT 'R17', '營收：總帳銷貨收入－客戶發票合計＝人工調整分錄 JE-M-A5A 貸記銷貨收入的金額',
       (SELECT revenue - revenue_subledger FROM demo_if.v_period_metrics),
       (SELECT coalesce(sum(amount), 0) FROM demo_txn.journal_entry WHERE entry_id = 'JE-M-A5A' AND credit_acct = '4101'),
       (SELECT revenue - revenue_subledger FROM demo_if.v_period_metrics)
         - (SELECT coalesce(sum(amount), 0) FROM demo_txn.journal_entry WHERE entry_id = 'JE-M-A5A' AND credit_acct = '4101')
UNION ALL
SELECT 'R18', '共用接口：綠蠵龜與飛鼠結果中的銷貨成本、平均存貨、期間天數、營收都等於 demo_if.v_period_metrics（不符項數）',
       0,
       (SELECT count(*) FROM (
          SELECT (l.result->>'cogs')::numeric AS v, m.cogs AS e FROM demo_txn.ext_result l, demo_if.v_period_metrics m WHERE l.result_name = 'lxg_turnover_metrics'
          UNION ALL SELECT (l.result->>'avg_inventory')::numeric, m.avg_inventory FROM demo_txn.ext_result l, demo_if.v_period_metrics m WHERE l.result_name = 'lxg_turnover_metrics'
          UNION ALL SELECT (l.result->>'period_days')::numeric, m.period_days FROM demo_txn.ext_result l, demo_if.v_period_metrics m WHERE l.result_name = 'lxg_turnover_metrics'
          UNION ALL SELECT (f.result->>'period_days')::numeric, m.period_days FROM demo_txn.ext_result f, demo_if.v_period_metrics m WHERE f.result_name = 'fs_working_capital_ccc'
          UNION ALL SELECT round((f.result->>'dio_days')::numeric * m.cogs / m.period_days, 2), round(m.avg_inventory, 2) FROM demo_txn.ext_result f, demo_if.v_period_metrics m WHERE f.result_name = 'fs_working_capital_ccc'
          UNION ALL SELECT round((f.result->>'dso_days')::numeric * m.revenue / m.period_days, 2), round(m.ar, 2) FROM demo_txn.ext_result f, demo_if.v_period_metrics m WHERE f.result_name = 'fs_working_capital_ccc'
        ) x WHERE abs(v - e) > 0.05),
       (SELECT count(*) FROM (
          SELECT (l.result->>'cogs')::numeric AS v, m.cogs AS e FROM demo_txn.ext_result l, demo_if.v_period_metrics m WHERE l.result_name = 'lxg_turnover_metrics'
          UNION ALL SELECT (l.result->>'avg_inventory')::numeric, m.avg_inventory FROM demo_txn.ext_result l, demo_if.v_period_metrics m WHERE l.result_name = 'lxg_turnover_metrics'
          UNION ALL SELECT (l.result->>'period_days')::numeric, m.period_days FROM demo_txn.ext_result l, demo_if.v_period_metrics m WHERE l.result_name = 'lxg_turnover_metrics'
          UNION ALL SELECT (f.result->>'period_days')::numeric, m.period_days FROM demo_txn.ext_result f, demo_if.v_period_metrics m WHERE f.result_name = 'fs_working_capital_ccc'
          UNION ALL SELECT round((f.result->>'dio_days')::numeric * m.cogs / m.period_days, 2), round(m.avg_inventory, 2) FROM demo_txn.ext_result f, demo_if.v_period_metrics m WHERE f.result_name = 'fs_working_capital_ccc'
          UNION ALL SELECT round((f.result->>'dso_days')::numeric * m.revenue / m.period_days, 2), round(m.ar, 2) FROM demo_txn.ext_result f, demo_if.v_period_metrics m WHERE f.result_name = 'fs_working_capital_ccc'
        ) x WHERE abs(v - e) > 0.05);

-- ---------- 稽核結果整理 ----------
CREATE VIEW demo_check.v_audit_finding AS
SELECT 'sxm_duplicate_payment' AS detector, x->>'payment_b' AS target_id, x->>'match_type' AS detail
FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'pairs') x WHERE r.result_name = 'sxm_duplicate_payment'
UNION ALL
SELECT 'sxm_structuring_detect', x->>'counterparty_id', x->>'payment_ids'
FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'clusters') x WHERE r.result_name = 'sxm_structuring_detect'
UNION ALL
SELECT 'sxm_vendor_employee_collision', x->>'vendor_id', x->>'matched_fields'
FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'matches') x WHERE r.result_name = 'sxm_vendor_employee_collision'
UNION ALL
SELECT 'sxm_offhours_posting', x, 'offhours_manual_or_holiday'
FROM demo_txn.ext_result r, jsonb_array_elements_text(r.result->'flagged_ids') x WHERE r.result_name = 'sxm_offhours_posting'
UNION ALL
SELECT 'sxm_journal_anomaly', x->>'entry_id', x->>'flags'
FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'flagged_entries') x WHERE r.result_name = 'sxm_journal_anomaly'
UNION ALL
SELECT 'lxg_inventory_aging', x->>'lot_id', x->>'bucket'
FROM demo_txn.ext_result r, jsonb_array_elements(r.result->'lots') x WHERE r.result_name = 'lxg_inventory_aging' AND x->>'bucket' = '180+';

CREATE VIEW demo_check.v_company_overview AS
SELECT (SELECT name FROM demo_src.company) AS company,
       (SELECT min(week_start) FROM demo_src.period_week) AS period_start,
       (SELECT max(week_end) FROM demo_src.period_week) AS period_end,
       (SELECT revenue FROM demo_if.v_period_metrics) AS revenue,
       (SELECT revenue_subledger FROM demo_if.v_period_metrics) AS revenue_subledger_invoices,
       (SELECT revenue - revenue_subledger FROM demo_if.v_period_metrics) AS revenue_gap_manual_entry,
       (SELECT sum(round(qty * unit_price, 2)) FROM demo_txn.goods_receipt) AS purchases,
       (SELECT sum(value_std) FROM demo_check.v_stock_balance) AS ending_inventory_std,
       (SELECT sum(invoiced - received) FROM demo_check.v_ar_balance) AS ar_balance,
       (SELECT sum(invoiced - paid) FROM demo_check.v_ap_balance) AS ap_balance,
       (SELECT balance FROM demo_check.v_gl_balance WHERE acct_code = '1191') AS vendor_overpayment,
       (SELECT (result->>'ending_cash')::numeric FROM demo_txn.ext_result WHERE result_name = 'fs_cashflow_13w') AS ending_cash,
       (SELECT count(*) FROM demo_check.v_reconcile WHERE CASE WHEN check_id = 'R11' THEN abs(difference) <= 0.05 ELSE difference = 0 END) AS checks_passed,
       (SELECT count(*) FROM demo_check.v_reconcile) AS checks_total
;
