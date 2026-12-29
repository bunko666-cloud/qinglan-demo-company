-- 45_close.sql 月結、每日快照、advance_day

-- ---------- 月結 ----------
CREATE PROCEDURE live.month_close(p_d date) LANGUAGE plpgsql AS $p$
DECLARE
  v_p text := to_char(p_d, 'YYYY-MM'); v_start date; v_end date; v_origin date; v_fail text;
  v_win int := live.p('dup_window_days')::int;
BEGIN
  SELECT start_day, end_day INTO v_start, v_end FROM live_txn.period WHERE period = v_p;
  SELECT day_origin INTO v_origin FROM demo_src.company;

  -- 1. 沖轉尚未沖轉的已吸收加工成本（自動分錄貸 2141 合計 − 已沖轉合計）
  INSERT INTO live_txn.acct_event (event_id, event_date, event_kind, amount, source_kind, source_id, note)
  SELECT 'ABS:' || v_p, p_d, 'ABSORB_CLEAR', x.amt, 'month_close', v_p, v_p
  FROM (SELECT (SELECT coalesce(sum(amount), 0) FROM live_if.v_all_journal WHERE credit_acct = '2141' AND NOT is_manual)
             - (SELECT coalesce(sum(amount), 0) FROM live_if.v_all_journal WHERE debit_acct = '2141' AND source_kind = 'month_close') AS amt) x
  WHERE x.amt > 0;
  CALL live.step_post(p_d);

  -- 2. 共用月指標 → 綠蠵龜週轉、飛鼠現金循環
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'month_metrics', 'sql', 'live.month_metrics', '-', to_jsonb(m) FROM live.month_metrics(v_p) m;
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'lxg_turnover_metrics', 'luxigui', 'lxg_turnover_metrics', lxg_version(),
         lxg_turnover_metrics(m.cogs, m.avg_inventory, m.period_days) FROM live.month_metrics(v_p) m;
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'fs_working_capital_ccc', 'feishu', 'fs_working_capital_ccc', fs_version(),
         fs_working_capital_ccc(m.avg_inventory, m.ar, m.ap, m.cogs, m.revenue, m.period_days) FROM live.month_metrics(v_p) m;

  -- 3. 綠蠵龜：庫齡、補貨點
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'lxg_inventory_aging', 'luxigui', 'lxg_inventory_aging', lxg_version(),
         lxg_inventory_aging(coalesce((
           SELECT jsonb_agg(jsonb_build_object('lot_id', s.lot_id, 'sku', s.item_id, 'received_date', s.received_date::text,
                    'qty', s.qty_in - s.qty_out, 'unit_cost', i.std_unit_cost) ORDER BY s.item_id, s.received_date, s.lot_id)
           FROM live_txn.stock_lot s JOIN live_if.v_item i USING (item_id) WHERE s.qty_in > s.qty_out), '[]'::jsonb),
           p_d::text, '[30,60,90,180]'::jsonb);

  -- 需求以營業日為單位，前置期也用營業日，單位一致
  INSERT INTO live_txn.ext_result
  WITH bd AS (SELECT day FROM live_cfg.calendar_day WHERE is_business AND day BETWEEN greatest(v_start, live.cutover() + 1) AND p_d),
  u AS (SELECT item_id, move_date, -sum(qty_signed) AS q FROM live_txn.stock_move
        WHERE kind_code IN ('ISSUE', 'SHIP') AND move_date BETWEEN v_start AND p_d GROUP BY 1, 2),
  st AS (SELECT i.item_id, avg(coalesce(u.q, 0)) AS mean_d, coalesce(stddev_samp(coalesce(u.q, 0)), 0) AS std_d
         FROM live_if.v_item i CROSS JOIN bd LEFT JOIN u ON u.item_id = i.item_id AND u.move_date = bd.day GROUP BY i.item_id),
  oh AS (SELECT item_id, sum(qty_in - qty_out) AS q FROM live_txn.stock_lot GROUP BY item_id),
  oo AS (SELECT item_id, sum(q) AS q FROM (
           SELECT item_id, qty AS q FROM live_txn.purchase_order_line WHERE status = 'OPEN'
           UNION ALL SELECT item_id, planned_qty FROM live_txn.work_order WHERE status = 'RELEASED') x GROUP BY item_id)
  SELECT v_p, 'lxg_rop_policy', 'luxigui', 'lxg_rop_policy', lxg_version(),
         jsonb_object_agg(i.item_id, lxg_rop_policy(jsonb_strip_nulls(jsonb_build_object(
           'sku', i.item_id, 'policy_type', 'sQ', 'on_hand', round(coalesce(oh.q, 0), 4), 'on_order', coalesce(oo.q, 0), 'allocated', 0,
           'demand_mean', round(st.mean_d, 4), 'demand_std', round(st.std_d, 4), 'lead_time_days', i.lead_time_bd, 'lead_time_std', 0,
           'service_level', live.p('service_level'), 'min_order_qty', di.min_qty, 'lot_multiple', di.multiple))))
  FROM live_if.v_item i JOIN demo_src.item di USING (item_id) JOIN st USING (item_id) LEFT JOIN oh USING (item_id) LEFT JOIN oo USING (item_id);

  -- 4. 飛鼠：13 週現金預測（應收依預期收款日、應付依到期日、已排程付款、循環付款）
  INSERT INTO live_txn.ext_result
  WITH wk AS (SELECT k, p_d + 7 * (k - 1) + 1 AS ws, p_d + 7 * k AS we FROM generate_series(1, 13) k),
  infl AS (SELECT greatest(expected_date, p_d + 1) AS d, amount_open AS a FROM live_if.v_ar_open_expected),
  outf AS (
    SELECT greatest(due_date, p_d + 1) AS d, remaining AS a FROM live_if.v_ap_open WHERE remaining > 0
    UNION ALL SELECT greatest(pay_date, p_d + 1), amount FROM live_txn.payment WHERE status = 'SCHEDULED'
    UNION ALL SELECT live.prev_or_same_bd(make_date(extract(year FROM m)::int, extract(month FROM m)::int, r.day_of_month)), r.amount
      FROM live_cfg.recurring_payment r CROSS JOIN generate_series(date_trunc('month', p_d), date_trunc('month', p_d) + INTERVAL '4 month', INTERVAL '1 month') m),
  agg AS (SELECT wk.k, coalesce((SELECT sum(a) FROM infl WHERE d BETWEEN wk.ws AND wk.we), 0) AS i,
                       coalesce((SELECT sum(a) FROM outf WHERE d BETWEEN wk.ws AND wk.we), 0) AS o FROM wk)
  SELECT v_p, 'fs_cashflow_13w', 'feishu', 'fs_cashflow_13w', fs_version(),
         fs_cashflow_13w(live.cash_at(p_d), (SELECT jsonb_agg(i ORDER BY k) FROM agg), (SELECT jsonb_agg(o ORDER BY k) FROM agg), live.p('min_cash_buffer'));

  -- 5. 寬尾鳳蝶：本月完工成品的製造差異（半成品換算成最底層原料）
  INSERT INTO live_txn.ext_result
  WITH fgw AS (SELECT w.* FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id)
               WHERE i.kind_code = 'FG' AND w.finish_date BETWEEN v_start AND v_end),
  fg_issue AS (SELECT w.item_id AS root, mi.item_id AS comp, sum(mi.qty) AS qty FROM live_txn.material_issue mi JOIN fgw w USING (wo_id) GROUP BY 1, 2),
  sa_out AS (SELECT w.item_id AS sa, sum(w.good_qty + w.scrap_qty) AS q FROM live_txn.work_order w JOIN live_if.v_item i USING (item_id)
             WHERE i.kind_code = 'SA' AND w.status = 'COMPLETED' AND w.finish_date <= v_end GROUP BY 1),
  sa_unit AS (SELECT w.item_id AS sa, mi.item_id AS comp, sum(mi.qty) / so.q AS per_unit
              FROM live_txn.material_issue mi JOIN live_txn.work_order w USING (wo_id) JOIN sa_out so ON so.sa = w.item_id
              WHERE w.status = 'COMPLETED' AND w.finish_date <= v_end GROUP BY w.item_id, mi.item_id, so.q),
  leaf AS (
    SELECT f.root, f.comp AS item_id, f.qty FROM fg_issue f JOIN live_if.v_item i ON i.item_id = f.comp AND i.kind_code = 'RM'
    UNION ALL
    SELECT f.root, u.comp, f.qty * u.per_unit FROM fg_issue f JOIN sa_unit u ON u.sa = f.comp),
  agg AS (SELECT root, item_id, sum(qty) AS qty FROM leaf GROUP BY 1, 2),
  price AS (SELECT l.item_id, round(sum(g.qty * g.unit_price) / sum(g.qty), 6) AS avg_price
            FROM live_txn.goods_receipt g JOIN live_txn.purchase_order_line l USING (po_id, line_no)
            WHERE g.receipt_date BETWEEN v_start AND v_end GROUP BY l.item_id),
  inp AS (
    SELECT r.root,
      (SELECT jsonb_agg(jsonb_build_object('item', a.item_id, 'actual_qty', round(a.qty, 4),
                'actual_unit_cost', coalesce(pr.avg_price, i.std_unit_cost)) ORDER BY a.item_id)
       FROM agg a JOIN live_if.v_item i USING (item_id) LEFT JOIN price pr USING (item_id) WHERE a.root = r.root) AS cons,
      jsonb_build_object('root', r.root, 'good_qty', sum(w.good_qty), 'scrap_qty', sum(w.scrap_qty), 'as_of', p_d::text) AS outp
    FROM (SELECT DISTINCT item_id AS root FROM fgw) r JOIN fgw w ON w.item_id = r.root GROUP BY r.root)
  SELECT v_p, 'kw_manufacturing_variance:' || inp.root, 'kuanwei', 'kw_manufacturing_variance', kw_version(),
         kw_manufacturing_variance(b.bom, c.costs, inp.cons, inp.outp)
  FROM inp, demo_if.v_kw_bom b, demo_if.v_kw_costs c;

  -- 6. 食蟹獴：付款（含前一段視窗）、分錄、主檔
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'sxm_duplicate_payment', 'shixiemeng', 'sxm_duplicate_payment', '0.2.0',
         sxm_duplicate_payment(coalesce((SELECT jsonb_agg(jsonb_build_object('payment_id', payment_id, 'vendor_id', supplier_id, 'invoice_no', invoice_ref,
                  'amount_cents', round(amount * 100)::bigint, 'pay_day', pay_date - v_origin) ORDER BY pay_date, payment_id)
                FROM live_if.v_all_payment WHERE pay_date BETWEEN v_start - v_win AND v_end), '[]'::jsonb)::text, v_win, 0);
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'sxm_structuring_detect', 'shixiemeng', 'sxm_structuring_detect', '0.2.0',
         sxm_structuring_detect(coalesce((SELECT jsonb_agg(jsonb_build_object('payment_id', payment_id, 'counterparty_id', supplier_id,
                  'amount_cents', round(amount * 100)::bigint, 'pay_day', pay_date - v_origin) ORDER BY pay_date, payment_id)
                FROM live_if.v_all_payment WHERE pay_date BETWEEN v_start - live.p('struct_window_days')::int AND v_end), '[]'::jsonb)::text,
           (live.p('approval_threshold') * 100)::bigint, live.p('struct_window_days')::int, live.p('struct_min_split')::int);
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'sxm_vendor_employee_collision', 'shixiemeng', 'sxm_vendor_employee_collision', '0.2.0',
         sxm_vendor_employee_collision(v.vendors, e.employees) FROM demo_if.v_sxm_vendors v, demo_if.v_sxm_employees e;
  -- 假日判斷：已發布版的分錄用它自己的行事曆，本系統的分錄用修正後的營業日曆
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'sxm_offhours_posting', 'shixiemeng', 'sxm_offhours_posting', '0.2.0',
         sxm_offhours_posting(coalesce((SELECT jsonb_agg(jsonb_build_object('entry_id', j.entry_id, 'amount_cents', round(j.amount * 100)::bigint,
                  'is_weekend', extract(isodow FROM j.post_date) >= 6,
                  'is_holiday', CASE WHEN j.src = 'base' THEN coalesce(bc.is_holiday, false) ELSE coalesce(lc.is_holiday, false) END,
                  'is_after_hours', extract(hour FROM j.posted_at) < 8 OR extract(hour FROM j.posted_at) >= 19,
                  'is_manual', j.is_manual) ORDER BY j.entry_id)
                FROM live_if.v_all_journal j
                LEFT JOIN demo_src.calendar_day bc ON bc.day = j.post_date
                LEFT JOIN live_cfg.calendar_day lc ON lc.day = j.post_date
                WHERE j.post_date BETWEEN v_start AND v_end), '[]'::jsonb)::text);
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'sxm_journal_anomaly', 'shixiemeng', 'sxm_journal_anomaly', '0.2.0',
         sxm_journal_anomaly(coalesce((SELECT jsonb_agg(jsonb_build_object('entry_id', entry_id, 'debit_acct', debit_acct, 'credit_acct', credit_acct,
                  'amount_cents', round(amount * 100)::bigint, 'post_day', post_date - v_origin, 'is_reversal', is_reversal,
                  'orig_post_day', NULL, 'is_manual', is_manual, 'description_empty', coalesce(description, '') = '') ORDER BY entry_id)
                FROM live_if.v_all_journal WHERE post_date BETWEEN v_start AND v_end), '[]'::jsonb)::text,
           (SELECT jsonb_agg(jsonb_build_object('debit_acct', debit_acct, 'credit_acct', credit_acct) ORDER BY debit_acct, credit_acct) FROM live_cfg.allowed_pair)::text,
           live.p('late_reversal_days')::int);

  -- 7. SQL 規則：月底仍未收且逾期超過門檻天數的應收
  INSERT INTO live_txn.ext_result
  SELECT v_p, 'sql_ar_overdue', 'sql', 'live.month_close', '-',
         coalesce(jsonb_agg(jsonb_build_object('customer_id', a.customer_id, 'ar_inv_id', a.ar_inv_id, 'due_date', a.due_date,
                  'days_overdue', p_d - a.due_date, 'amount_open', a.amount_open) ORDER BY a.customer_id, a.ar_inv_id), '[]'::jsonb)
  FROM live_if.v_ar_open_expected a
  WHERE a.due_date < p_d - (SELECT threshold FROM live_cfg.audit_rule WHERE detector = 'AR_OVERDUE')::int;

  -- 8. 稽核發現
  INSERT INTO live_txn.audit_finding SELECT period, detector, target_key, severity, detail FROM live_check.v_audit_candidates WHERE period = v_p;

  -- 9. 對帳：帳簿類 + 擴充類
  INSERT INTO live_txn.close_check_result SELECT v_p, check_code, gl_value, sub_value, reconciling, diff, passed, note FROM live.recon(p_d);
  INSERT INTO live_txn.close_check_result
  SELECT v_p, 'C14', round((l.result->>'dio_days')::numeric, 2), round((f.result->>'dio_days')::numeric, 2), 0,
         round((l.result->>'dio_days')::numeric, 2) - round((f.result->>'dio_days')::numeric, 2),
         round((l.result->>'dio_days')::numeric, 2) = round((f.result->>'dio_days')::numeric, 2), '綠蠵龜 vs 飛鼠 dio_days'
  FROM live_txn.ext_result l JOIN live_txn.ext_result f ON f.period = l.period AND f.result_name = 'fs_working_capital_ccc'
  WHERE l.period = v_p AND l.result_name = 'lxg_turnover_metrics';
  INSERT INTO live_txn.close_check_result
  SELECT v_p, 'C15', count(*) FILTER (WHERE NOT coalesce((result->>'reconciled')::boolean, false)), 0, 0,
         count(*) FILTER (WHERE NOT coalesce((result->>'reconciled')::boolean, false)),
         count(*) FILTER (WHERE NOT coalesce((result->>'reconciled')::boolean, false)) = 0,
         CASE WHEN count(*) = 0 THEN '本月沒有成品完工' ELSE count(*) || ' 個成品' END
  FROM live_txn.ext_result WHERE period = v_p AND result_name LIKE 'kw_manufacturing_variance:%';
  INSERT INTO live_txn.close_check_result
  SELECT v_p, 'C16', NULL, NULL, 0, NULL, coalesce((result->>'cash_conserved')::boolean, false), 'cash_conserved'
  FROM live_txn.ext_result WHERE period = v_p AND result_name = 'fs_cashflow_13w';

  SELECT string_agg(check_code || ' diff=' || coalesce(diff::text, '-'), '; ' ORDER BY check_code) INTO v_fail
  FROM live_txn.close_check_result WHERE period = v_p AND NOT passed;
  IF v_fail IS NOT NULL THEN
    RAISE EXCEPTION '月結 % 對帳不過：%', v_p, v_fail;
  END IF;

  UPDATE live_txn.period SET status = 'CLOSED', closed_on = p_d WHERE period = v_p;
END $p$;

-- ---------- 每日快照 ----------
CREATE PROCEDURE live.snapshot(p_d date) LANGUAGE sql AS $p$
INSERT INTO live_txn.daily_snapshot
SELECT p_d,
  (SELECT count(*) FROM live_txn.sales_order WHERE order_date = p_d AND source = 'live'),
  (SELECT coalesce(sum(l.qty * l.unit_price), 0) FROM live_txn.sales_order_line l JOIN live_txn.sales_order o USING (so_id) WHERE o.order_date = p_d AND o.source = 'live'),
  (SELECT count(*) FROM live_txn.shipment_line sl JOIN live_txn.shipment s USING (ship_id) WHERE s.ship_date = p_d),
  (SELECT coalesce(sum(amount), 0) FROM live_txn.ar_invoice WHERE invoice_date = p_d AND source = 'live'),
  (SELECT coalesce(sum(amount), 0) FROM live_txn.acct_event WHERE event_date = p_d AND event_kind = 'COGS'),
  (SELECT coalesce(sum(amount), 0) FROM live_txn.receipt WHERE receipt_date = p_d),
  (SELECT coalesce(sum(amount), 0) FROM live_txn.payment WHERE status = 'PAID' AND pay_date = p_d),
  (SELECT coalesce(-sum(amount_signed), 0) FROM live_txn.cash_move WHERE move_date = p_d AND source_kind NOT IN ('receipt', 'payment')),
  live.cash_at(p_d), live.ar_at(p_d), live.ap_at(p_d), live.inventory_at(p_d, '1211'), live.inventory_at(p_d, '1213'), live.wip_at(p_d),
  (SELECT count(*) FROM live_txn.sales_order_line WHERE status = 'OPEN'),
  (SELECT count(*) FROM live_txn.sales_order_line WHERE status = 'OPEN' AND due_date <= p_d),
  (SELECT count(*) FROM live_txn.purchase_order_line l JOIN live_txn.purchase_order o USING (po_id) WHERE o.order_date = p_d),
  (SELECT count(*) FROM live_txn.work_order WHERE release_date = p_d),
  (SELECT count(*) FROM live_txn.work_order WHERE finish_date = p_d),
  (SELECT count(DISTINCT x.item) FROM live_txn.mrp_run m, jsonb_to_recordset(m.result->'planned_orders') x(item text, order_type text, release_period text)
   WHERE m.run_day = p_d AND x.order_type = 'WO' AND x.release_period = p_d::text
     AND NOT EXISTS (SELECT 1 FROM live_txn.work_order w WHERE w.release_date = p_d AND w.item_id = x.item)),
  (SELECT planned_order_count FROM live_txn.mrp_run WHERE run_day = p_d),
  (SELECT max((l->>'utilization_pct')::numeric) FROM live_txn.mrp_run m, jsonb_array_elements(m.capacity->'loads') l WHERE m.run_day = p_d AND l->>'period' = p_d::text),
  (SELECT count(*) FROM live_txn.mrp_run m, jsonb_array_elements(m.capacity->'loads') l WHERE m.run_day = p_d AND l->>'period' = p_d::text AND (l->>'is_bottleneck')::boolean);
$p$;

-- ---------- 推進一個營業日 ----------
-- 整天在呼叫端的一個交易裡；任何一步失敗都會讓整天回復。同一天不能處理兩次（主鍵、鎖與下一營業日檢查）。
CREATE PROCEDURE live.advance_day(p_day date DEFAULT NULL) LANGUAGE plpgsql AS $p$
DECLARE v_last date; v_d date; v_close boolean;
BEGIN
  LOCK TABLE live_txn.day_log IN EXCLUSIVE MODE;
  SELECT coalesce(max(day), live.cutover()) INTO v_last FROM live_txn.day_log;
  v_d := live.next_bd(v_last);
  IF v_d IS NULL THEN RAISE EXCEPTION '營業日曆已用完（已處理到 %）', v_last; END IF;
  IF p_day IS NOT NULL AND p_day <> v_d THEN
    RAISE EXCEPTION '指定日 % 不是下一個待處理營業日 %（已處理到 %），同一天不能重複處理', p_day, v_d, v_last;
  END IF;
  IF EXISTS (SELECT 1 FROM live_txn.period WHERE status = 'CLOSED' AND v_d BETWEEN start_day AND end_day) THEN
    RAISE EXCEPTION '% 所屬期間已關帳', v_d;
  END IF;

  CALL live.step_receive_po(v_d);
  CALL live.step_complete_wo(v_d);
  CALL live.step_order_intake(v_d, 'live');
  CALL live.step_ship(v_d);
  CALL live.step_plan(v_d);
  CALL live.step_settle(v_d);
  CALL live.step_post(v_d);

  v_close := (v_d = live.month_end_bd(v_d));
  IF v_close THEN CALL live.month_close(v_d); END IF;

  INSERT INTO live_txn.day_log (day, is_month_close, counts)
  SELECT v_d, v_close, jsonb_build_object(
    'acct_events', (SELECT count(*) FROM live_txn.acct_event WHERE event_date = v_d),
    'journal_entries', (SELECT count(*) FROM live_txn.journal_entry WHERE post_date = v_d),
    'orders', (SELECT count(*) FROM live_txn.sales_order WHERE order_date = v_d),
    'shipments', (SELECT count(*) FROM live_txn.shipment WHERE ship_date = v_d),
    'goods_receipts', (SELECT count(*) FROM live_txn.goods_receipt WHERE receipt_date = v_d),
    'work_orders_released', (SELECT count(*) FROM live_txn.work_order WHERE release_date = v_d));
  CALL live.snapshot(v_d);

  IF (SELECT text_value FROM live_cfg.param WHERE param_name = 'fail_on_day') = v_d::text THEN
    RAISE EXCEPTION '測試：fail_on_day = %，整天回復', v_d;
  END IF;
END $p$;
