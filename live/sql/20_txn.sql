-- 20_txn.sql 事實表（live_txn）：只由 live 的預存程序寫入
CREATE TABLE live_txn.period (
  period text PRIMARY KEY, start_day date NOT NULL, end_day date NOT NULL, status text NOT NULL DEFAULT 'OPEN', closed_on date);
INSERT INTO live_txn.period
SELECT to_char(m, 'YYYY-MM'), m::date, (m + INTERVAL '1 month - 1 day')::date, 'OPEN', NULL
FROM generate_series(DATE '2026-12-01', DATE '2027-12-01', INTERVAL '1 month') m;

CREATE TABLE live_txn.day_log (
  day date PRIMARY KEY, is_month_close boolean NOT NULL, counts jsonb NOT NULL,
  processed_at timestamptz NOT NULL DEFAULT clock_timestamp());

CREATE TABLE live_txn.opening_gl (acct_code text PRIMARY KEY REFERENCES live_cfg.account, balance numeric NOT NULL);

CREATE TABLE live_txn.sales_order (
  so_id text PRIMARY KEY, customer_id text NOT NULL REFERENCES demo_src.customer, order_date date NOT NULL, source text NOT NULL);
CREATE TABLE live_txn.sales_order_line (
  so_id text REFERENCES live_txn.sales_order, line_no int, item_id text NOT NULL REFERENCES demo_src.item,
  qty numeric NOT NULL CHECK (qty > 0), unit_price numeric NOT NULL, due_date date NOT NULL,
  status text NOT NULL DEFAULT 'OPEN', PRIMARY KEY (so_id, line_no));

CREATE TABLE live_txn.mrp_run (
  run_day date PRIMARY KEY, input_md5 text NOT NULL, planned_order_count int NOT NULL, result jsonb NOT NULL, capacity jsonb NOT NULL);

CREATE TABLE live_txn.purchase_order (
  po_id text PRIMARY KEY, supplier_id text NOT NULL REFERENCES demo_src.supplier, order_date date NOT NULL,
  mrp_run_day date REFERENCES live_txn.mrp_run);
-- 到期日記在每一行：各行依自己的前置期
CREATE TABLE live_txn.purchase_order_line (
  po_id text REFERENCES live_txn.purchase_order, line_no int, item_id text NOT NULL REFERENCES demo_src.item,
  qty numeric NOT NULL CHECK (qty > 0), unit_price numeric NOT NULL, lead_time_bd int NOT NULL, due_date date NOT NULL,
  past_due_plan boolean NOT NULL, status text NOT NULL DEFAULT 'OPEN', PRIMARY KEY (po_id, line_no));

CREATE TABLE live_txn.goods_receipt (
  gr_id text PRIMARY KEY, po_id text NOT NULL, line_no int NOT NULL, receipt_date date NOT NULL,
  qty numeric NOT NULL, unit_price numeric NOT NULL, lot_id text NOT NULL,
  FOREIGN KEY (po_id, line_no) REFERENCES live_txn.purchase_order_line);

CREATE TABLE live_txn.ap_invoice (
  ap_inv_id text PRIMARY KEY, supplier_id text NOT NULL REFERENCES demo_src.supplier, gr_id text REFERENCES live_txn.goods_receipt,
  invoice_no text NOT NULL, invoice_date date NOT NULL, amount numeric NOT NULL CHECK (amount > 0), due_date date NOT NULL,
  status text NOT NULL DEFAULT 'OPEN', source text NOT NULL);

CREATE TABLE live_txn.work_order (
  wo_id text PRIMARY KEY, item_id text NOT NULL REFERENCES demo_src.item, release_date date NOT NULL, due_date date NOT NULL,
  planned_qty numeric NOT NULL CHECK (planned_qty > 0), good_qty numeric, scrap_qty numeric, finish_date date,
  past_due_plan boolean NOT NULL, mrp_run_day date REFERENCES live_txn.mrp_run, status text NOT NULL DEFAULT 'RELEASED');

-- 批次：庫存不可為負由 CHECK 保證
CREATE TABLE live_txn.stock_lot (
  lot_id text PRIMARY KEY, item_id text NOT NULL REFERENCES demo_src.item, warehouse_id text NOT NULL REFERENCES demo_src.warehouse,
  received_date date NOT NULL, qty_in numeric NOT NULL CHECK (qty_in > 0), qty_out numeric NOT NULL DEFAULT 0,
  source_kind text NOT NULL, source_id text NOT NULL,
  CHECK (qty_out >= 0 AND qty_out <= qty_in));

CREATE TABLE live_txn.stock_move (
  move_id text PRIMARY KEY, move_date date NOT NULL, item_id text NOT NULL REFERENCES demo_src.item,
  lot_id text NOT NULL REFERENCES live_txn.stock_lot, qty_signed numeric NOT NULL, value_std numeric NOT NULL,
  kind_code text NOT NULL REFERENCES demo_src.stock_move_kind, source_kind text NOT NULL, source_id text NOT NULL);
CREATE INDEX ON live_txn.stock_move (move_date);
CREATE INDEX ON live_txn.stock_move (source_id);

CREATE TABLE live_txn.material_issue (
  issue_id text PRIMARY KEY, wo_id text NOT NULL REFERENCES live_txn.work_order, item_id text NOT NULL REFERENCES demo_src.item,
  issue_date date NOT NULL, qty numeric NOT NULL CHECK (qty > 0));

CREATE TABLE live_txn.production_receipt (
  pr_id text PRIMARY KEY, wo_id text NOT NULL REFERENCES live_txn.work_order, item_id text NOT NULL, receipt_date date NOT NULL,
  qty numeric NOT NULL, lot_id text NOT NULL REFERENCES live_txn.stock_lot);

CREATE TABLE live_txn.shipment (ship_id text PRIMARY KEY, so_id text NOT NULL REFERENCES live_txn.sales_order, ship_date date NOT NULL);
CREATE TABLE live_txn.shipment_line (
  ship_id text REFERENCES live_txn.shipment, line_no int, item_id text NOT NULL, qty numeric NOT NULL, unit_price numeric NOT NULL,
  PRIMARY KEY (ship_id, line_no));

CREATE TABLE live_txn.ar_invoice (
  ar_inv_id text PRIMARY KEY, customer_id text NOT NULL REFERENCES demo_src.customer, ship_id text REFERENCES live_txn.shipment,
  invoice_date date NOT NULL, amount numeric NOT NULL CHECK (amount > 0), due_date date NOT NULL,
  status text NOT NULL DEFAULT 'OPEN', source text NOT NULL);

CREATE TABLE live_txn.receipt (
  receipt_id text PRIMARY KEY, customer_id text NOT NULL, receipt_date date NOT NULL, amount numeric NOT NULL CHECK (amount > 0));
CREATE TABLE live_txn.receipt_allocation (
  receipt_id text REFERENCES live_txn.receipt, ar_inv_id text REFERENCES live_txn.ar_invoice, amount numeric NOT NULL,
  PRIMARY KEY (receipt_id, ar_inv_id));

CREATE TABLE live_txn.payment (
  payment_id text PRIMARY KEY, supplier_id text NOT NULL REFERENCES demo_src.supplier, pay_date date NOT NULL,
  amount numeric NOT NULL CHECK (amount > 0), event_kind text NOT NULL REFERENCES live_cfg.posting_rule,
  invoice_ref text, scenario_code text REFERENCES live_cfg.scenario, status text NOT NULL DEFAULT 'SCHEDULED');
CREATE TABLE live_txn.payment_allocation (
  payment_id text REFERENCES live_txn.payment, ap_inv_id text REFERENCES live_txn.ap_invoice, amount numeric NOT NULL CHECK (amount > 0),
  PRIMARY KEY (payment_id, ap_inv_id));

CREATE TABLE live_txn.cash_move (
  cash_id text PRIMARY KEY, move_date date NOT NULL, amount_signed numeric NOT NULL, source_kind text NOT NULL, source_id text NOT NULL);

CREATE TABLE live_txn.acct_event (
  event_id text PRIMARY KEY, event_date date NOT NULL, event_kind text NOT NULL REFERENCES live_cfg.posting_rule,
  amount numeric NOT NULL CHECK (amount > 0), source_kind text NOT NULL, source_id text NOT NULL, note text);

CREATE TABLE live_txn.journal_entry (
  entry_id text PRIMARY KEY, post_date date NOT NULL, posted_at timestamp NOT NULL,
  debit_acct text NOT NULL REFERENCES live_cfg.account, credit_acct text NOT NULL REFERENCES live_cfg.account,
  amount numeric NOT NULL CHECK (amount > 0), is_manual boolean NOT NULL DEFAULT false, description text,
  source_kind text NOT NULL, source_id text NOT NULL, event_id text UNIQUE REFERENCES live_txn.acct_event,
  CHECK (is_manual OR event_id IS NOT NULL));

CREATE TABLE live_txn.scenario_run (code text PRIMARY KEY REFERENCES live_cfg.scenario, run_day date NOT NULL, detail jsonb);

CREATE TABLE live_txn.ext_result (
  period text REFERENCES live_txn.period, result_name text, extension text NOT NULL, function_name text NOT NULL,
  ext_version text NOT NULL, result jsonb NOT NULL, PRIMARY KEY (period, result_name));

CREATE TABLE live_txn.audit_finding (
  period text REFERENCES live_txn.period, detector text REFERENCES live_cfg.audit_rule, target_key text, severity text NOT NULL,
  detail jsonb NOT NULL, PRIMARY KEY (period, detector, target_key));

CREATE TABLE live_txn.close_check_result (
  period text REFERENCES live_txn.period, check_code text REFERENCES live_cfg.recon_rule, gl_value numeric, sub_value numeric,
  reconciling numeric, diff numeric, passed boolean NOT NULL, note text, PRIMARY KEY (period, check_code));

CREATE TABLE live_txn.daily_snapshot (
  day date PRIMARY KEY REFERENCES live_txn.day_log DEFERRABLE INITIALLY DEFERRED,
  orders int, order_value numeric, ship_lines int, revenue numeric, cogs numeric, receipts numeric, payments numeric,
  other_cash_out numeric, cash numeric, ar numeric, ap numeric, inv_rm_sa numeric, inv_fg numeric, wip numeric,
  open_so_lines int, late_so_lines int, po_lines_released int, wo_released int, wo_completed int, wo_blocked int,
  mrp_planned_orders int, max_wc_util_pct numeric, bottlenecks int);

-- ---------- 狀態轉換觸發器：只允許轉換表裡的轉換 ----------
CREATE FUNCTION live.check_status() RETURNS trigger LANGUAGE plpgsql AS $f$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NOT EXISTS (SELECT 1 FROM live_cfg.doc_status s WHERE s.doc_type = TG_ARGV[0] AND s.status = NEW.status AND s.is_initial) THEN
      RAISE EXCEPTION '% 不能以狀態 % 建立', TG_ARGV[0], NEW.status;
    END IF;
  ELSIF NEW.status IS DISTINCT FROM OLD.status THEN
    IF NOT EXISTS (SELECT 1 FROM live_cfg.status_transition t
                   WHERE t.doc_type = TG_ARGV[0] AND t.from_status = OLD.status AND t.to_status = NEW.status) THEN
      RAISE EXCEPTION '% 不允許的狀態轉換：% → %', TG_ARGV[0], OLD.status, NEW.status;
    END IF;
  END IF;
  RETURN NEW;
END $f$;
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.sales_order_line FOR EACH ROW EXECUTE FUNCTION live.check_status('so_line');
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.purchase_order_line FOR EACH ROW EXECUTE FUNCTION live.check_status('po_line');
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.work_order FOR EACH ROW EXECUTE FUNCTION live.check_status('work_order');
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.ar_invoice FOR EACH ROW EXECUTE FUNCTION live.check_status('ar_invoice');
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.ap_invoice FOR EACH ROW EXECUTE FUNCTION live.check_status('ap_invoice');
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.payment FOR EACH ROW EXECUTE FUNCTION live.check_status('payment');
CREATE TRIGGER trg_status BEFORE INSERT OR UPDATE OF status ON live_txn.period FOR EACH ROW EXECUTE FUNCTION live.check_status('period');

-- 已關帳期間不得過帳
CREATE FUNCTION live.check_period_open() RETURNS trigger LANGUAGE plpgsql AS $f$
BEGIN
  IF EXISTS (SELECT 1 FROM live_txn.period p WHERE p.status = 'CLOSED' AND NEW.post_date BETWEEN p.start_day AND p.end_day) THEN
    RAISE EXCEPTION '期間已關帳，不能過帳到 %（分錄 %）', NEW.post_date, NEW.entry_id;
  END IF;
  IF NEW.post_date <= (SELECT text_value::date FROM live_cfg.param WHERE param_name = 'cutover_date') THEN
    RAISE EXCEPTION '切帳日以前的分錄屬於已發布版資料，不能在本系統過帳（%）', NEW.entry_id;
  END IF;
  RETURN NEW;
END $f$;
CREATE TRIGGER trg_period_open BEFORE INSERT OR UPDATE ON live_txn.journal_entry FOR EACH ROW EXECUTE FUNCTION live.check_period_open();
