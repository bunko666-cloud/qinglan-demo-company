-- 10_examples.sql 各擴充的實際輸出（節錄）
SELECT '== 擴充版本', string_agg(extname || ' ' || extversion, ', ' ORDER BY extname) FROM pg_extension WHERE extname IN ('kuanwei','luxigui','feishu','shixiemeng');
SELECT '== kw_validate_bom', result FROM demo_txn.ext_result WHERE result_name = 'kw_validate_bom';
SELECT '== kw_cost_rollup 成品', jsonb_pretty(jsonb_build_object(
  'FG-PANEL-40', p.cost_rollup->'items'->'FG-PANEL-40', 'FG-HIGHBAY-150', p.cost_rollup->'items'->'FG-HIGHBAY-150')) FROM demo_txn.plan_run p;
SELECT '== kw_mrp_net 計畫訂單（依料號彙總）', item_id, order_type, count(*) AS orders, sum(qty) AS qty, count(*) FILTER (WHERE past_due) AS past_due
FROM demo_txn.planned_order GROUP BY item_id, order_type ORDER BY item_id;
SELECT '== kw_mrp_net 前 8 筆計畫訂單', seq, item_id, order_type, release_period, due_period, qty, past_due FROM demo_txn.planned_order ORDER BY seq LIMIT 8;
SELECT '== 計畫訂單對應的採購單明細', l.po_id, l.line_no, l.item_id, l.qty, p.release_period, p.due_period
FROM demo_txn.purchase_order_line l JOIN demo_txn.planned_order p ON p.run_id = l.planned_run_id AND p.seq = l.planned_seq ORDER BY l.po_id, l.line_no LIMIT 8;
SELECT '== kw_manufacturing_variance', result_name, result - 'components' FROM demo_txn.ext_result WHERE result_name LIKE 'kw_manufacturing_variance:%' ORDER BY 2;
SELECT '== lxg_inventory_aging', (result - 'lots') FROM demo_txn.ext_result WHERE result_name = 'lxg_inventory_aging';
SELECT '== lxg_turnover_metrics', result FROM demo_txn.ext_result WHERE result_name = 'lxg_turnover_metrics';
SELECT '== lxg_rop_policy', key, value->>'reorder_point' AS reorder_point, value->>'order_triggered' AS triggered, value->>'recommended_order_qty' AS recommended
FROM demo_txn.ext_result, jsonb_each(result) WHERE result_name = 'lxg_rop_policy' ORDER BY key;
SELECT '== fs_cashflow_13w', result - 'schedule' FROM demo_txn.ext_result WHERE result_name = 'fs_cashflow_13w';
SELECT '== fs_cashflow_13w schedule', jsonb_pretty(result->'schedule') FROM demo_txn.ext_result WHERE result_name = 'fs_cashflow_13w';
SELECT '== fs_working_capital_ccc', result FROM demo_txn.ext_result WHERE result_name = 'fs_working_capital_ccc';
SELECT '== sxm_duplicate_payment', result FROM demo_txn.ext_result WHERE result_name = 'sxm_duplicate_payment';
SELECT '== sxm_structuring_detect', result FROM demo_txn.ext_result WHERE result_name = 'sxm_structuring_detect';
SELECT '== sxm_vendor_employee_collision', result FROM demo_txn.ext_result WHERE result_name = 'sxm_vendor_employee_collision';
SELECT '== sxm_offhours_posting', result FROM demo_txn.ext_result WHERE result_name = 'sxm_offhours_posting';
SELECT '== sxm_journal_anomaly', result FROM demo_txn.ext_result WHERE result_name = 'sxm_journal_anomaly';
SELECT '== 總帳餘額', acct_code, acct_name, balance FROM demo_check.v_gl_balance ORDER BY acct_code;
