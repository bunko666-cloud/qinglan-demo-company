-- 07_views.sql 接口 view、餘額 view 與對帳 view

-- ---------- 批次餘額：出庫依先進先出分配到批次 ----------
CREATE VIEW demo_if.v_lot_balance AS
WITH lots AS (
  SELECT lot_id, item_id, warehouse_id, received_date AS lot_date, qty AS lot_qty, 'opening' AS lot_source FROM demo_src.opening_stock
  UNION ALL
  SELECT g.lot_id, l.item_id, i.warehouse_id, g.receipt_date, g.qty, 'purchase'
  FROM demo_txn.goods_receipt g JOIN demo_txn.purchase_order_line l USING (po_id, line_no) JOIN demo_src.item i ON i.item_id = l.item_id
  UNION ALL
  SELECT p.lot_id, p.item_id, i.warehouse_id, p.receipt_date, p.qty, 'production'
  FROM demo_txn.production_receipt p JOIN demo_src.item i USING (item_id)
), rng AS (
  SELECT *, sum(lot_qty) OVER w AS cum_qty, coalesce(sum(lot_qty) OVER w_prev, 0) AS prev_qty
  FROM lots
  WINDOW w AS (PARTITION BY item_id ORDER BY lot_date, lot_id),
         w_prev AS (PARTITION BY item_id ORDER BY lot_date, lot_id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING)
), outq AS (
  SELECT item_id, -sum(qty_signed) AS out_qty FROM demo_txn.stock_move WHERE qty_signed < 0 GROUP BY item_id
)
SELECT r.lot_id, r.item_id, r.warehouse_id, r.lot_date, r.lot_source, r.lot_qty,
       r.lot_qty - least(r.lot_qty, greatest(coalesce(o.out_qty, 0) - r.prev_qty, 0)) AS remaining_qty
FROM rng r LEFT JOIN outq o USING (item_id);

-- ---------- 綠蠵龜 ----------
CREATE VIEW demo_if.v_lxg_lots AS
SELECT jsonb_agg(jsonb_build_object('lot_id', b.lot_id, 'sku', b.item_id, 'received_date', to_char(b.lot_date, 'YYYY-MM-DD'),
         'qty', b.remaining_qty, 'unit_cost', sc.std_unit_cost) ORDER BY b.item_id, b.lot_date, b.lot_id) AS lots
FROM demo_if.v_lot_balance b JOIN demo_txn.std_cost sc USING (item_id)
WHERE b.remaining_qty > 0;

CREATE VIEW demo_if.v_lxg_rop_input AS
WITH daily AS (
  SELECT item_id, -sum(qty_signed) AS used FROM demo_txn.stock_move WHERE kind_code IN ('ISSUE', 'SHIP') GROUP BY item_id
), wk AS (
  SELECT m.item_id, w.week_code, -sum(m.qty_signed) AS q
  FROM demo_txn.stock_move m JOIN demo_src.calendar_day c ON c.day = m.move_date JOIN demo_src.period_week w ON w.week_code = c.week_code
  WHERE m.kind_code IN ('ISSUE', 'SHIP') GROUP BY m.item_id, w.week_code
), stat AS (
  SELECT i.item_id, coalesce(avg(coalesce(wk.q, 0)), 0) AS mean_w, coalesce(stddev_samp(coalesce(wk.q, 0)), 0) AS std_w
  FROM demo_src.item i CROSS JOIN demo_src.period_week pw
  LEFT JOIN wk ON wk.item_id = i.item_id AND wk.week_code = pw.week_code
  GROUP BY i.item_id
), bal AS (
  SELECT item_id, sum(qty_signed) AS on_hand FROM demo_txn.stock_move GROUP BY item_id
), oo AS (
  SELECT l.item_id, sum(l.qty) AS on_order
  FROM demo_txn.purchase_order_line l
  WHERE NOT EXISTS (SELECT 1 FROM demo_txn.goods_receipt g WHERE g.po_id = l.po_id AND g.line_no = l.line_no)
  GROUP BY l.item_id
)
SELECT i.item_id,
       jsonb_strip_nulls(jsonb_build_object(
         'sku', i.item_id, 'policy_type', 'sQ',
         'on_hand', round(coalesce(b.on_hand, 0), 4), 'on_order', coalesce(oo.on_order, 0), 'allocated', 0,
         'demand_mean', round(s.mean_w / 7, 4), 'demand_std', round(s.std_w / 7, 4),
         'lead_time_days', i.lead_time_periods * 7, 'lead_time_std', 0,
         'service_level', (SELECT num_value FROM demo_src.param WHERE param_name = 'service_level'),
         'min_order_qty', i.min_qty, 'lot_multiple', i.multiple)) AS payload
FROM demo_src.item i
LEFT JOIN stat s USING (item_id) LEFT JOIN bal b USING (item_id) LEFT JOIN oo USING (item_id);

-- ---------- 飛鼠 ----------
CREATE VIEW demo_if.v_fs_week_cash AS
SELECT w.seq, w.week_code,
       coalesce(sum(c.amount_signed) FILTER (WHERE c.amount_signed > 0), 0) AS inflow,
       coalesce(-sum(c.amount_signed) FILTER (WHERE c.amount_signed < 0), 0) AS outflow
FROM demo_src.period_week w
LEFT JOIN demo_src.calendar_day d ON d.week_code = w.week_code
LEFT JOIN demo_txn.cash_move c ON c.move_date = d.day
GROUP BY w.seq, w.week_code;

CREATE VIEW demo_if.v_fs_cashflow_input AS
SELECT (SELECT balance FROM demo_src.opening_gl WHERE acct_code = '1101') AS opening_cash,
       (SELECT jsonb_agg(inflow ORDER BY seq) FROM demo_if.v_fs_week_cash) AS inflows,
       (SELECT jsonb_agg(outflow ORDER BY seq) FROM demo_if.v_fs_week_cash) AS outflows,
       (SELECT num_value FROM demo_src.param WHERE param_name = 'min_cash_buffer') AS min_cash_buffer;

-- ---------- 食蟹獴 ----------
-- 付款的發票號碼：付款所沖發票中最小的發票號碼；重複付款沿用原付款的發票號碼
CREATE VIEW demo_if.v_payment_invoice AS
SELECT p.payment_id, p.supplier_id, p.pay_date, p.amount,
       CASE WHEN p.payment_id IN ('PAY-S01-1124-A', 'PAY-S01-1125-B', 'PAY-S01-1126-C') THEN 'PART-' || p.payment_id END AS split_ref,
       coalesce(min(i.invoice_no),
                (SELECT min(i2.invoice_no) FROM demo_txn.payment p2
                 JOIN demo_txn.payment_allocation a2 ON a2.payment_id = p2.payment_id
                 JOIN demo_txn.supplier_invoice i2 USING (ap_inv_id)
                 WHERE p2.payment_id NOT LIKE '%-DUP' AND p2.supplier_id = p.supplier_id AND p2.amount = p.amount AND p2.pay_date < p.pay_date)) AS invoice_no
FROM demo_txn.payment p
LEFT JOIN demo_txn.payment_allocation a USING (payment_id)
LEFT JOIN demo_txn.supplier_invoice i USING (ap_inv_id)
GROUP BY p.payment_id, p.supplier_id, p.pay_date, p.amount;

CREATE VIEW demo_if.v_sxm_payments AS
SELECT jsonb_agg(jsonb_build_object('payment_id', payment_id, 'vendor_id', supplier_id, 'invoice_no', invoice_no2,
         'amount_cents', round(amount * 100)::bigint, 'pay_day', pay_date - (SELECT day_origin FROM demo_src.company))
       ORDER BY pay_date, payment_id)::text AS payments
FROM (SELECT *, coalesce(split_ref, invoice_no) AS invoice_no2 FROM demo_if.v_payment_invoice) v;

CREATE VIEW demo_if.v_sxm_structuring AS
SELECT jsonb_agg(jsonb_build_object('payment_id', payment_id, 'counterparty_id', supplier_id,
         'amount_cents', round(amount * 100)::bigint, 'pay_day', pay_date - (SELECT day_origin FROM demo_src.company))
       ORDER BY pay_date, payment_id)::text AS payments
FROM demo_txn.payment;

CREATE VIEW demo_if.v_sxm_vendors AS
SELECT jsonb_agg(jsonb_build_object('vendor_id', supplier_id, 'bank_account', bank_account, 'address_norm', address_norm,
         'phone_norm', phone_norm, 'tax_id', tax_id) ORDER BY supplier_id)::text AS vendors
FROM demo_src.supplier;

CREATE VIEW demo_if.v_sxm_employees AS
SELECT jsonb_agg(jsonb_build_object('employee_id', employee_id, 'bank_account', bank_account, 'address_norm', address_norm,
         'phone_norm', phone_norm) ORDER BY employee_id)::text AS employees
FROM demo_src.employee;

CREATE VIEW demo_if.v_sxm_postings AS
SELECT jsonb_agg(jsonb_build_object('entry_id', j.entry_id, 'amount_cents', round(j.amount * 100)::bigint,
         'is_weekend', extract(isodow FROM j.post_date) >= 6,
         'is_holiday', coalesce(c.is_holiday, false),
         'is_after_hours', extract(hour FROM j.posted_at) < 8 OR extract(hour FROM j.posted_at) >= 19,
         'is_manual', j.is_manual) ORDER BY j.entry_id)::text AS postings
FROM demo_txn.journal_entry j LEFT JOIN demo_src.calendar_day c ON c.day = j.post_date;

CREATE VIEW demo_if.v_sxm_journal AS
SELECT jsonb_agg(jsonb_build_object('entry_id', entry_id, 'debit_acct', debit_acct, 'credit_acct', credit_acct,
         'amount_cents', round(amount * 100)::bigint, 'post_day', post_date - (SELECT day_origin FROM demo_src.company),
         'is_reversal', is_reversal, 'orig_post_day', NULL, 'is_manual', is_manual,
         'description_empty', coalesce(description, '') = '') ORDER BY entry_id)::text AS entries
FROM demo_txn.journal_entry;

CREATE VIEW demo_if.v_sxm_allowed_pairs AS
SELECT jsonb_agg(jsonb_build_object('debit_acct', debit_acct, 'credit_acct', credit_acct) ORDER BY debit_acct, credit_acct)::text AS pairs
FROM demo_src.allowed_journal_pair;

-- ---------- 餘額 ----------
CREATE VIEW demo_check.v_stock_balance AS
SELECT m.item_id, i.kind_code, sum(m.qty_signed) AS qty, round(sum(m.qty_signed) * sc.std_unit_cost, 2) AS value_std
FROM demo_txn.stock_move m JOIN demo_src.item i USING (item_id) JOIN demo_txn.std_cost sc USING (item_id)
GROUP BY m.item_id, i.kind_code, sc.std_unit_cost;

CREATE VIEW demo_check.v_ap_balance AS
SELECT s.supplier_id,
       coalesce((SELECT sum(amount) FROM demo_txn.supplier_invoice i WHERE i.supplier_id = s.supplier_id), 0) AS invoiced,
       coalesce((SELECT sum(a.amount) FROM demo_txn.payment_allocation a JOIN demo_txn.supplier_invoice i USING (ap_inv_id) WHERE i.supplier_id = s.supplier_id), 0) AS paid
FROM demo_src.supplier s;

CREATE VIEW demo_check.v_ar_balance AS
SELECT c.customer_id,
       coalesce((SELECT sum(amount) FROM demo_txn.customer_invoice i WHERE i.customer_id = c.customer_id), 0) AS invoiced,
       coalesce((SELECT sum(a.amount) FROM demo_txn.receipt_allocation a JOIN demo_txn.customer_invoice i USING (ar_inv_id) WHERE i.customer_id = c.customer_id), 0) AS received
FROM demo_src.customer c;

CREATE VIEW demo_check.v_gl_balance AS
WITH lines AS (
  SELECT debit_acct AS acct, amount FROM demo_txn.journal_entry
  UNION ALL SELECT credit_acct, -amount FROM demo_txn.journal_entry
  UNION ALL SELECT acct_code, CASE WHEN acct_code = '3101' THEN -balance ELSE balance END FROM demo_src.opening_gl
)
SELECT a.acct_code, a.acct_name, coalesce(sum(l.amount), 0) AS balance
FROM demo_src.account a LEFT JOIN lines l ON l.acct = a.acct_code
GROUP BY a.acct_code, a.acct_name;

-- ---------- 共用期間指標接口 ----------
-- 綠蠵龜週轉與飛鼠現金循環都從這裡取數，同一個指標只有一個定義。
-- 存貨：標準成本，含原物料、半成品、製成品。平均存貨＝（期初＋期末）÷ 2。
-- 銷貨成本：總帳 5111 淨額。營收（主要定義）：總帳 4101 淨額，含人工分錄。
-- 營收（明細帳）：客戶發票合計，只作對照，不作主要營收。
-- 應收、應付：期末明細帳餘額（發票－沖帳）。
CREATE VIEW demo_if.v_period_metrics AS
SELECT (SELECT max(week_end) - min(week_start) + 1 FROM demo_src.period_week)::numeric AS period_days,
       (SELECT sum(o.qty * sc.std_unit_cost) FROM demo_src.opening_stock o JOIN demo_txn.std_cost sc USING (item_id)) AS opening_inventory,
       (SELECT sum(value_std) FROM demo_check.v_stock_balance) AS ending_inventory,
       ((SELECT sum(o.qty * sc.std_unit_cost) FROM demo_src.opening_stock o JOIN demo_txn.std_cost sc USING (item_id))
        + (SELECT sum(value_std) FROM demo_check.v_stock_balance)) / 2 AS avg_inventory,
       (SELECT coalesce(sum(amount), 0) FROM demo_txn.journal_entry WHERE debit_acct = '5111')
         - (SELECT coalesce(sum(amount), 0) FROM demo_txn.journal_entry WHERE credit_acct = '5111') AS cogs,
       -(SELECT balance FROM demo_check.v_gl_balance WHERE acct_code = '4101') AS revenue,
       (SELECT sum(amount) FROM demo_txn.customer_invoice) AS revenue_subledger,
       (SELECT sum(invoiced - received) FROM demo_check.v_ar_balance) AS ar,
       (SELECT sum(invoiced - paid) FROM demo_check.v_ap_balance) AS ap;

-- 製造差異：kw_manufacturing_variance 以成品的葉節點原料比較，所以把成品領用的半成品
-- 依半成品工單的實際領料比例換算成原料，再加上成品直接領用的原料。
CREATE VIEW demo_if.v_kw_variance_input AS
WITH fg_issue AS (   -- 成品工單領料
  SELECT w.item_id AS root, mi.item_id AS comp, sum(mi.qty) AS qty
  FROM demo_txn.material_issue mi JOIN demo_txn.work_order w USING (wo_id)
  JOIN demo_src.item i ON i.item_id = w.item_id AND i.kind_code = 'FG'
  GROUP BY 1, 2
), sa_issue AS (     -- 半成品工單領料
  SELECT w.item_id AS sa, mi.item_id AS comp, sum(mi.qty) AS qty
  FROM demo_txn.material_issue mi JOIN demo_txn.work_order w USING (wo_id)
  JOIN demo_src.item i ON i.item_id = w.item_id AND i.kind_code = 'SA'
  GROUP BY 1, 2
), sa_used AS (      -- 各半成品被成品領用的總量
  SELECT f.comp AS sa, sum(f.qty) AS qty FROM fg_issue f JOIN demo_src.item i ON i.item_id = f.comp AND i.kind_code = 'SA' GROUP BY 1
), leaf AS (
  SELECT f.root, f.comp AS item_id, f.qty FROM fg_issue f JOIN demo_src.item i ON i.item_id = f.comp AND i.kind_code = 'RM'
  UNION ALL
  SELECT f.root, s.comp, s.qty * f.qty / u.qty
  FROM fg_issue f JOIN demo_src.item i ON i.item_id = f.comp AND i.kind_code = 'SA'
  JOIN sa_issue s ON s.sa = f.comp JOIN sa_used u ON u.sa = f.comp
), agg AS (
  SELECT root, item_id, sum(qty) AS qty FROM leaf GROUP BY 1, 2
), price AS (
  SELECT l.item_id, round(sum(g.qty * g.unit_price) / sum(g.qty), 6) AS avg_price
  FROM demo_txn.goods_receipt g JOIN demo_txn.purchase_order_line l USING (po_id, line_no) GROUP BY l.item_id
)
SELECT fg.item_id AS root,
  (SELECT jsonb_agg(jsonb_build_object('item', a.item_id, 'actual_qty', round(a.qty, 4),
            'actual_unit_cost', coalesce(p.avg_price, sc.std_unit_cost)) ORDER BY a.item_id)
   FROM agg a JOIN demo_txn.std_cost sc ON sc.item_id = a.item_id LEFT JOIN price p ON p.item_id = a.item_id
   WHERE a.root = fg.item_id) AS actual_consumption,
  jsonb_build_object('root', fg.item_id,
     'good_qty', (SELECT sum(good_qty) FROM demo_txn.work_order w WHERE w.item_id = fg.item_id),
     'scrap_qty', (SELECT sum(scrap_qty) FROM demo_txn.work_order w WHERE w.item_id = fg.item_id),
     'as_of', '2026-09-28') AS actual_output
FROM demo_src.item fg WHERE fg.kind_code = 'FG';
