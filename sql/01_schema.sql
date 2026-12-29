-- 01_schema.sql 青嵐照明 第一期：schema 與資料表
-- 可重複執行：先移除四個 schema 再建。
DROP SCHEMA IF EXISTS demo_check CASCADE;
DROP SCHEMA IF EXISTS demo_if CASCADE;
DROP SCHEMA IF EXISTS demo_txn CASCADE;
DROP SCHEMA IF EXISTS demo_src CASCADE;
CREATE SCHEMA demo_src;
CREATE SCHEMA demo_txn;
CREATE SCHEMA demo_if;
CREATE SCHEMA demo_check;

-- ===== demo_src：原始事實 =====
CREATE TABLE demo_src.company (
  company_id text PRIMARY KEY, name text NOT NULL, currency text NOT NULL,
  period_start date NOT NULL, period_end date NOT NULL, day_origin date NOT NULL);

CREATE TABLE demo_src.period_week (
  week_code text PRIMARY KEY, seq int NOT NULL UNIQUE, week_start date NOT NULL, week_end date NOT NULL);

CREATE TABLE demo_src.calendar_day (
  day date PRIMARY KEY, week_code text REFERENCES demo_src.period_week,
  is_weekend boolean NOT NULL, is_holiday boolean NOT NULL, holiday_name text);

CREATE TABLE demo_src.item_kind (kind_code text PRIMARY KEY, kind_name text NOT NULL);

CREATE TABLE demo_src.item (
  item_id text PRIMARY KEY,
  item_name text NOT NULL,
  kind_code text NOT NULL REFERENCES demo_src.item_kind,
  uom text NOT NULL,
  lead_time_periods int NOT NULL,
  order_type text NOT NULL CHECK (order_type IN ('PO','WO')),
  lot_policy text NOT NULL CHECK (lot_policy IN ('L4L','FOQ','MOQ')),
  fixed_qty numeric, min_qty numeric, multiple numeric,
  safety_stock numeric NOT NULL DEFAULT 0,
  std_material_cost numeric NOT NULL DEFAULT 0,
  purchase_price numeric,
  list_price numeric,
  supplier_id text,
  warehouse_id text NOT NULL);

CREATE TABLE demo_src.bom_edge (
  parent_item text NOT NULL REFERENCES demo_src.item,
  child_item text NOT NULL REFERENCES demo_src.item,
  qty numeric NOT NULL CHECK (qty > 0),
  scrap_rate numeric NOT NULL DEFAULT 0,
  eff_from date NOT NULL DEFAULT DATE '2026-01-01',
  seq int,
  PRIMARY KEY (parent_item, child_item, eff_from));

CREATE TABLE demo_src.work_center (work_center text PRIMARY KEY, wc_name text NOT NULL);

CREATE TABLE demo_src.routing_op (
  item_id text NOT NULL REFERENCES demo_src.item,
  work_center text NOT NULL REFERENCES demo_src.work_center,
  setup_hours numeric NOT NULL DEFAULT 0,
  run_hours_per_unit numeric NOT NULL,
  labor_rate numeric NOT NULL,
  overhead_rate numeric NOT NULL,
  PRIMARY KEY (item_id, work_center));

CREATE TABLE demo_src.work_center_calendar (
  work_center text REFERENCES demo_src.work_center,
  week_code text REFERENCES demo_src.period_week,
  available_hours numeric NOT NULL,
  PRIMARY KEY (work_center, week_code));

CREATE TABLE demo_src.warehouse (warehouse_id text PRIMARY KEY, wh_name text NOT NULL);

CREATE TABLE demo_src.supplier (
  supplier_id text PRIMARY KEY, supplier_name text NOT NULL,
  payment_terms_days int NOT NULL,
  bank_account text NOT NULL, address_norm text NOT NULL, phone_norm text NOT NULL, tax_id text NOT NULL);

CREATE TABLE demo_src.customer (
  customer_id text PRIMARY KEY, customer_name text NOT NULL, payment_terms_days int NOT NULL);

CREATE TABLE demo_src.employee (
  employee_id text PRIMARY KEY, employee_name text NOT NULL, department text NOT NULL,
  bank_account text NOT NULL, address_norm text NOT NULL, phone_norm text NOT NULL);

CREATE TABLE demo_src.account (acct_code text PRIMARY KEY, acct_name text NOT NULL);

CREATE TABLE demo_src.allowed_journal_pair (
  debit_acct text REFERENCES demo_src.account, credit_acct text REFERENCES demo_src.account,
  meaning text NOT NULL, PRIMARY KEY (debit_acct, credit_acct));

CREATE TABLE demo_src.stock_move_kind (kind_code text PRIMARY KEY, kind_name text NOT NULL, sign smallint NOT NULL);

CREATE TABLE demo_src.param (param_name text PRIMARY KEY, num_value numeric, text_value text, note text);

CREATE TABLE demo_src.sales_order (
  so_id text PRIMARY KEY, customer_id text NOT NULL REFERENCES demo_src.customer, order_date date NOT NULL);

CREATE TABLE demo_src.sales_order_line (
  so_id text REFERENCES demo_src.sales_order, line_no int, item_id text NOT NULL REFERENCES demo_src.item,
  qty numeric NOT NULL CHECK (qty > 0), unit_price numeric NOT NULL, due_week text NOT NULL REFERENCES demo_src.period_week,
  PRIMARY KEY (so_id, line_no));

CREATE TABLE demo_src.opening_stock (
  lot_id text PRIMARY KEY, item_id text NOT NULL REFERENCES demo_src.item, warehouse_id text NOT NULL REFERENCES demo_src.warehouse,
  qty numeric NOT NULL, received_date date NOT NULL);

CREATE TABLE demo_src.opening_gl (acct_code text PRIMARY KEY REFERENCES demo_src.account, balance numeric NOT NULL);

-- ===== demo_txn：計畫與執行 =====
CREATE TABLE demo_txn.plan_run (
  run_id int PRIMARY KEY, planned_at_label text NOT NULL,
  kw_version text NOT NULL, input_md5 text NOT NULL, mrp_result jsonb NOT NULL, cost_rollup jsonb NOT NULL);

CREATE TABLE demo_txn.planned_order (
  run_id int REFERENCES demo_txn.plan_run, seq int, item_id text NOT NULL, order_type text NOT NULL,
  release_period text NOT NULL, due_period text NOT NULL, qty numeric NOT NULL, past_due boolean NOT NULL,
  PRIMARY KEY (run_id, seq));

CREATE TABLE demo_txn.purchase_order (
  po_id text PRIMARY KEY, supplier_id text NOT NULL REFERENCES demo_src.supplier,
  order_date date NOT NULL, due_date date NOT NULL);

CREATE TABLE demo_txn.purchase_order_line (
  po_id text REFERENCES demo_txn.purchase_order, line_no int, item_id text NOT NULL REFERENCES demo_src.item,
  qty numeric NOT NULL, unit_price numeric NOT NULL,
  planned_run_id int, planned_seq int,
  PRIMARY KEY (po_id, line_no),
  FOREIGN KEY (planned_run_id, planned_seq) REFERENCES demo_txn.planned_order (run_id, seq));

CREATE TABLE demo_txn.goods_receipt (
  gr_id text PRIMARY KEY, po_id text NOT NULL, line_no int NOT NULL, receipt_date date NOT NULL,
  qty numeric NOT NULL, unit_price numeric NOT NULL, lot_id text NOT NULL,
  FOREIGN KEY (po_id, line_no) REFERENCES demo_txn.purchase_order_line);

CREATE TABLE demo_txn.supplier_invoice (
  ap_inv_id text PRIMARY KEY, supplier_id text NOT NULL REFERENCES demo_src.supplier,
  gr_id text NOT NULL REFERENCES demo_txn.goods_receipt, invoice_no text NOT NULL,
  invoice_date date NOT NULL, amount numeric NOT NULL, due_date date NOT NULL);

CREATE TABLE demo_txn.work_order (
  wo_id text PRIMARY KEY, item_id text NOT NULL REFERENCES demo_src.item,
  release_date date NOT NULL, finish_date date NOT NULL,
  planned_qty numeric NOT NULL, good_qty numeric NOT NULL, scrap_qty numeric NOT NULL DEFAULT 0,
  planned_run_id int, planned_seq int,
  FOREIGN KEY (planned_run_id, planned_seq) REFERENCES demo_txn.planned_order (run_id, seq));

CREATE TABLE demo_txn.material_issue (
  issue_id text PRIMARY KEY, wo_id text NOT NULL REFERENCES demo_txn.work_order,
  item_id text NOT NULL REFERENCES demo_src.item, issue_date date NOT NULL, qty numeric NOT NULL);

CREATE TABLE demo_txn.production_receipt (
  pr_id text PRIMARY KEY, wo_id text NOT NULL REFERENCES demo_txn.work_order,
  item_id text NOT NULL REFERENCES demo_src.item, receipt_date date NOT NULL, qty numeric NOT NULL, lot_id text NOT NULL);

CREATE TABLE demo_txn.shipment (
  ship_id text PRIMARY KEY, so_id text NOT NULL REFERENCES demo_src.sales_order, ship_date date NOT NULL);

CREATE TABLE demo_txn.shipment_line (
  ship_id text REFERENCES demo_txn.shipment, line_no int, item_id text NOT NULL REFERENCES demo_src.item,
  qty numeric NOT NULL, unit_price numeric NOT NULL, PRIMARY KEY (ship_id, line_no));

CREATE TABLE demo_txn.customer_invoice (
  ar_inv_id text PRIMARY KEY, customer_id text NOT NULL REFERENCES demo_src.customer,
  ship_id text NOT NULL REFERENCES demo_txn.shipment, invoice_date date NOT NULL, amount numeric NOT NULL, due_date date NOT NULL);

CREATE TABLE demo_txn.payment (
  payment_id text PRIMARY KEY, supplier_id text NOT NULL REFERENCES demo_src.supplier,
  pay_date date NOT NULL, amount numeric NOT NULL CHECK (amount > 0), method text NOT NULL DEFAULT '匯款');

CREATE TABLE demo_txn.payment_allocation (
  payment_id text REFERENCES demo_txn.payment, ap_inv_id text REFERENCES demo_txn.supplier_invoice,
  amount numeric NOT NULL, PRIMARY KEY (payment_id, ap_inv_id));

CREATE TABLE demo_txn.receipt (
  receipt_id text PRIMARY KEY, customer_id text NOT NULL REFERENCES demo_src.customer,
  receipt_date date NOT NULL, amount numeric NOT NULL CHECK (amount > 0));

CREATE TABLE demo_txn.receipt_allocation (
  receipt_id text REFERENCES demo_txn.receipt, ar_inv_id text REFERENCES demo_txn.customer_invoice,
  amount numeric NOT NULL, PRIMARY KEY (receipt_id, ar_inv_id));

CREATE TABLE demo_txn.stock_move (
  move_id text PRIMARY KEY, move_date date NOT NULL, item_id text NOT NULL REFERENCES demo_src.item,
  warehouse_id text NOT NULL REFERENCES demo_src.warehouse, lot_id text NOT NULL,
  qty_signed numeric NOT NULL, kind_code text NOT NULL REFERENCES demo_src.stock_move_kind,
  source_kind text NOT NULL, source_id text NOT NULL);

CREATE TABLE demo_txn.cash_move (
  cash_id text PRIMARY KEY, move_date date NOT NULL, amount_signed numeric NOT NULL,
  source_kind text NOT NULL, source_id text NOT NULL);

CREATE TABLE demo_txn.journal_entry (
  entry_id text PRIMARY KEY, post_date date NOT NULL, posted_at timestamp NOT NULL,
  debit_acct text NOT NULL REFERENCES demo_src.account, credit_acct text NOT NULL REFERENCES demo_src.account,
  amount numeric NOT NULL CHECK (amount > 0),
  is_reversal boolean NOT NULL DEFAULT false, orig_entry_id text,
  is_manual boolean NOT NULL DEFAULT false, description text,
  source_kind text NOT NULL, source_id text NOT NULL);

CREATE TABLE demo_txn.anomaly_truth (
  case_id text PRIMARY KEY, case_name text NOT NULL, detector text NOT NULL,
  target_table text NOT NULL, target_id text NOT NULL, note text);
