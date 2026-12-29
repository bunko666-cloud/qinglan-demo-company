-- 03_if_input.sql 給擴充的輸入 view（欄位名完全照擴充讀取的鍵）
CREATE VIEW demo_if.v_kw_bom AS
SELECT jsonb_agg(jsonb_build_object('parent', parent_item, 'child', child_item, 'qty', qty,
         'scrap_rate', scrap_rate, 'eff_from', to_char(eff_from, 'YYYY-MM-DD'), 'seq', seq)
       ORDER BY parent_item, seq, child_item) AS bom
FROM demo_src.bom_edge;

CREATE VIEW demo_if.v_kw_costs AS
SELECT jsonb_agg(jsonb_build_object('item', item_id, 'material', std_material_cost, 'currency', 'TWD')
         || CASE WHEN list_price IS NOT NULL THEN jsonb_build_object('list_price', list_price) ELSE '{}'::jsonb END
       ORDER BY item_id) AS costs
FROM demo_src.item;

CREATE VIEW demo_if.v_kw_routing AS
SELECT jsonb_agg(jsonb_build_object('item', item_id, 'work_center', work_center, 'setup_hours', setup_hours,
         'run_hours_per_unit', run_hours_per_unit, 'labor_rate', labor_rate, 'overhead_rate', overhead_rate)
       ORDER BY item_id, work_center) AS routing
FROM demo_src.routing_op;

-- 需求：銷售訂單交期所在週的成品需求
CREATE VIEW demo_if.v_kw_demand AS
SELECT jsonb_agg(jsonb_build_object('item', item_id, 'period', due_week, 'qty', qty) ORDER BY due_week, item_id) AS demand
FROM (SELECT item_id, due_week, sum(qty) AS qty FROM demo_src.sales_order_line GROUP BY item_id, due_week) d;

CREATE VIEW demo_if.v_kw_inventory AS
SELECT jsonb_agg(jsonb_build_object('item', i.item_id, 'on_hand', coalesce(o.qty, 0), 'safety_stock', i.safety_stock,
         'scheduled_receipts', '[]'::jsonb) ORDER BY i.item_id) AS inventory
FROM demo_src.item i
LEFT JOIN (SELECT item_id, sum(qty) qty FROM demo_src.opening_stock GROUP BY item_id) o USING (item_id);

CREATE VIEW demo_if.v_kw_lead_times AS
SELECT jsonb_agg(jsonb_build_object('item', item_id, 'lead_time_periods', lead_time_periods, 'order_type', order_type)
       ORDER BY item_id) AS lead_times
FROM demo_src.item;

CREATE VIEW demo_if.v_kw_lot_rules AS
SELECT jsonb_agg(jsonb_strip_nulls(jsonb_build_object('item', item_id, 'policy', lot_policy,
         'fixed_qty', fixed_qty, 'min_qty', min_qty, 'multiple', multiple)) ORDER BY item_id) AS lot_rules
FROM demo_src.item;

CREATE VIEW demo_if.v_kw_mrp_opts AS
SELECT jsonb_build_object('periods', (SELECT jsonb_agg(week_code ORDER BY seq) FROM demo_src.period_week),
         'as_of', '2026-09-28', 'scrap_mode', 'additive') AS opts;
