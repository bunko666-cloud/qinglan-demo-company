--
-- PostgreSQL database dump
--

\restrict Dkiy8ceJfRcfbm0LavqGZ1GvdVjP2FuSCKbsaHErIkfcFUnnyo3XXekTyn9XAdk

-- Dumped from database version 19.0 (Debian 19.0-2.pgdg13+1)
-- Dumped by pg_dump version 19.0 (Debian 19.0-2.pgdg13+1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: demo_check; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA demo_check;


--
-- Name: demo_if; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA demo_if;


--
-- Name: demo_src; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA demo_src;


--
-- Name: demo_txn; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA demo_txn;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: supplier; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.supplier (
    supplier_id text NOT NULL,
    supplier_name text NOT NULL,
    payment_terms_days integer NOT NULL,
    bank_account text NOT NULL,
    address_norm text NOT NULL,
    phone_norm text NOT NULL,
    tax_id text NOT NULL
);


--
-- Name: payment_allocation; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.payment_allocation (
    payment_id text NOT NULL,
    ap_inv_id text NOT NULL,
    amount numeric NOT NULL
);


--
-- Name: supplier_invoice; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.supplier_invoice (
    ap_inv_id text NOT NULL,
    supplier_id text NOT NULL,
    gr_id text NOT NULL,
    invoice_no text NOT NULL,
    invoice_date date NOT NULL,
    amount numeric NOT NULL,
    due_date date NOT NULL
);


--
-- Name: v_ap_balance; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_ap_balance AS
 SELECT supplier_id,
    COALESCE(( SELECT sum(i.amount) AS sum
           FROM demo_txn.supplier_invoice i
          WHERE (i.supplier_id = s.supplier_id)), (0)::numeric) AS invoiced,
    COALESCE(( SELECT sum(a.amount) AS sum
           FROM (demo_txn.payment_allocation a
             JOIN demo_txn.supplier_invoice i USING (ap_inv_id))
          WHERE (i.supplier_id = s.supplier_id)), (0)::numeric) AS paid
   FROM demo_src.supplier s;


--
-- Name: customer; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.customer (
    customer_id text NOT NULL,
    customer_name text NOT NULL,
    payment_terms_days integer NOT NULL
);


--
-- Name: customer_invoice; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.customer_invoice (
    ar_inv_id text NOT NULL,
    customer_id text NOT NULL,
    ship_id text NOT NULL,
    invoice_date date NOT NULL,
    amount numeric NOT NULL,
    due_date date NOT NULL
);


--
-- Name: receipt_allocation; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.receipt_allocation (
    receipt_id text NOT NULL,
    ar_inv_id text NOT NULL,
    amount numeric NOT NULL
);


--
-- Name: v_ar_balance; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_ar_balance AS
 SELECT customer_id,
    COALESCE(( SELECT sum(i.amount) AS sum
           FROM demo_txn.customer_invoice i
          WHERE (i.customer_id = c.customer_id)), (0)::numeric) AS invoiced,
    COALESCE(( SELECT sum(a.amount) AS sum
           FROM (demo_txn.receipt_allocation a
             JOIN demo_txn.customer_invoice i USING (ar_inv_id))
          WHERE (i.customer_id = c.customer_id)), (0)::numeric) AS received
   FROM demo_src.customer c;


--
-- Name: ext_result; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.ext_result (
    result_name text NOT NULL,
    extension text NOT NULL,
    function_name text NOT NULL,
    ext_version text NOT NULL,
    result jsonb NOT NULL
);


--
-- Name: v_audit_finding; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_audit_finding AS
 SELECT 'sxm_duplicate_payment'::text AS detector,
    (x.value ->> 'payment_b'::text) AS target_id,
    (x.value ->> 'match_type'::text) AS detail
   FROM demo_txn.ext_result r,
    LATERAL jsonb_array_elements((r.result -> 'pairs'::text)) x(value)
  WHERE (r.result_name = 'sxm_duplicate_payment'::text)
UNION ALL
 SELECT 'sxm_structuring_detect'::text AS detector,
    (x.value ->> 'counterparty_id'::text) AS target_id,
    (x.value ->> 'payment_ids'::text) AS detail
   FROM demo_txn.ext_result r,
    LATERAL jsonb_array_elements((r.result -> 'clusters'::text)) x(value)
  WHERE (r.result_name = 'sxm_structuring_detect'::text)
UNION ALL
 SELECT 'sxm_vendor_employee_collision'::text AS detector,
    (x.value ->> 'vendor_id'::text) AS target_id,
    (x.value ->> 'matched_fields'::text) AS detail
   FROM demo_txn.ext_result r,
    LATERAL jsonb_array_elements((r.result -> 'matches'::text)) x(value)
  WHERE (r.result_name = 'sxm_vendor_employee_collision'::text)
UNION ALL
 SELECT 'sxm_offhours_posting'::text AS detector,
    x.value AS target_id,
    'offhours_manual_or_holiday'::text AS detail
   FROM demo_txn.ext_result r,
    LATERAL jsonb_array_elements_text((r.result -> 'flagged_ids'::text)) x(value)
  WHERE (r.result_name = 'sxm_offhours_posting'::text)
UNION ALL
 SELECT 'sxm_journal_anomaly'::text AS detector,
    (x.value ->> 'entry_id'::text) AS target_id,
    (x.value ->> 'flags'::text) AS detail
   FROM demo_txn.ext_result r,
    LATERAL jsonb_array_elements((r.result -> 'flagged_entries'::text)) x(value)
  WHERE (r.result_name = 'sxm_journal_anomaly'::text)
UNION ALL
 SELECT 'lxg_inventory_aging'::text AS detector,
    (x.value ->> 'lot_id'::text) AS target_id,
    (x.value ->> 'bucket'::text) AS detail
   FROM demo_txn.ext_result r,
    LATERAL jsonb_array_elements((r.result -> 'lots'::text)) x(value)
  WHERE ((r.result_name = 'lxg_inventory_aging'::text) AND ((x.value ->> 'bucket'::text) = '180+'::text));


--
-- Name: account; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.account (
    acct_code text NOT NULL,
    acct_name text NOT NULL
);


--
-- Name: opening_gl; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.opening_gl (
    acct_code text NOT NULL,
    balance numeric NOT NULL
);


--
-- Name: journal_entry; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.journal_entry (
    entry_id text NOT NULL,
    post_date date NOT NULL,
    posted_at timestamp without time zone NOT NULL,
    debit_acct text NOT NULL,
    credit_acct text NOT NULL,
    amount numeric NOT NULL,
    is_reversal boolean DEFAULT false NOT NULL,
    orig_entry_id text,
    is_manual boolean DEFAULT false NOT NULL,
    description text,
    source_kind text NOT NULL,
    source_id text NOT NULL,
    CONSTRAINT journal_entry_amount_check CHECK ((amount > (0)::numeric))
);


--
-- Name: v_gl_balance; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_gl_balance AS
 WITH lines AS (
         SELECT journal_entry.debit_acct AS acct,
            journal_entry.amount
           FROM demo_txn.journal_entry
        UNION ALL
         SELECT journal_entry.credit_acct,
            (- journal_entry.amount)
           FROM demo_txn.journal_entry
        UNION ALL
         SELECT opening_gl.acct_code,
                CASE
                    WHEN (opening_gl.acct_code = '3101'::text) THEN (- opening_gl.balance)
                    ELSE opening_gl.balance
                END AS balance
           FROM demo_src.opening_gl
        )
 SELECT a.acct_code,
    a.acct_name,
    COALESCE(sum(l.amount), (0)::numeric) AS balance
   FROM (demo_src.account a
     LEFT JOIN lines l ON ((l.acct = a.acct_code)))
  GROUP BY a.acct_code, a.acct_name;


--
-- Name: item; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.item (
    item_id text NOT NULL,
    item_name text NOT NULL,
    kind_code text NOT NULL,
    uom text NOT NULL,
    lead_time_periods integer NOT NULL,
    order_type text NOT NULL,
    lot_policy text NOT NULL,
    fixed_qty numeric,
    min_qty numeric,
    multiple numeric,
    safety_stock numeric DEFAULT 0 NOT NULL,
    std_material_cost numeric DEFAULT 0 NOT NULL,
    purchase_price numeric,
    list_price numeric,
    supplier_id text,
    warehouse_id text NOT NULL,
    CONSTRAINT item_lot_policy_check CHECK ((lot_policy = ANY (ARRAY['L4L'::text, 'FOQ'::text, 'MOQ'::text]))),
    CONSTRAINT item_order_type_check CHECK ((order_type = ANY (ARRAY['PO'::text, 'WO'::text])))
);


--
-- Name: std_cost; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.std_cost (
    item_id text NOT NULL,
    std_unit_cost numeric,
    this_level_conversion numeric
);


--
-- Name: stock_move; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.stock_move (
    move_id text NOT NULL,
    move_date date NOT NULL,
    item_id text NOT NULL,
    warehouse_id text NOT NULL,
    lot_id text NOT NULL,
    qty_signed numeric NOT NULL,
    kind_code text NOT NULL,
    source_kind text NOT NULL,
    source_id text NOT NULL
);


--
-- Name: v_stock_balance; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_stock_balance AS
 SELECT m.item_id,
    i.kind_code,
    sum(m.qty_signed) AS qty,
    round((sum(m.qty_signed) * sc.std_unit_cost), 2) AS value_std
   FROM ((demo_txn.stock_move m
     JOIN demo_src.item i USING (item_id))
     JOIN demo_txn.std_cost sc USING (item_id))
  GROUP BY m.item_id, i.kind_code, sc.std_unit_cost;


--
-- Name: calendar_day; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.calendar_day (
    day date NOT NULL,
    week_code text,
    is_weekend boolean NOT NULL,
    is_holiday boolean NOT NULL,
    holiday_name text
);


--
-- Name: period_week; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.period_week (
    week_code text NOT NULL,
    seq integer NOT NULL,
    week_start date NOT NULL,
    week_end date NOT NULL
);


--
-- Name: cash_move; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.cash_move (
    cash_id text NOT NULL,
    move_date date NOT NULL,
    amount_signed numeric NOT NULL,
    source_kind text NOT NULL,
    source_id text NOT NULL
);


--
-- Name: v_fs_week_cash; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_fs_week_cash AS
 SELECT w.seq,
    w.week_code,
    COALESCE(sum(c.amount_signed) FILTER (WHERE (c.amount_signed > (0)::numeric)), (0)::numeric) AS inflow,
    COALESCE((- sum(c.amount_signed) FILTER (WHERE (c.amount_signed < (0)::numeric))), (0)::numeric) AS outflow
   FROM ((demo_src.period_week w
     LEFT JOIN demo_src.calendar_day d ON ((d.week_code = w.week_code)))
     LEFT JOIN demo_txn.cash_move c ON ((c.move_date = d.day)))
  GROUP BY w.seq, w.week_code;


--
-- Name: opening_stock; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.opening_stock (
    lot_id text NOT NULL,
    item_id text NOT NULL,
    warehouse_id text NOT NULL,
    qty numeric NOT NULL,
    received_date date NOT NULL
);


--
-- Name: goods_receipt; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.goods_receipt (
    gr_id text NOT NULL,
    po_id text NOT NULL,
    line_no integer NOT NULL,
    receipt_date date NOT NULL,
    qty numeric NOT NULL,
    unit_price numeric NOT NULL,
    lot_id text NOT NULL
);


--
-- Name: production_receipt; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.production_receipt (
    pr_id text NOT NULL,
    wo_id text NOT NULL,
    item_id text NOT NULL,
    receipt_date date NOT NULL,
    qty numeric NOT NULL,
    lot_id text NOT NULL
);


--
-- Name: purchase_order_line; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.purchase_order_line (
    po_id text NOT NULL,
    line_no integer NOT NULL,
    item_id text NOT NULL,
    qty numeric NOT NULL,
    unit_price numeric NOT NULL,
    planned_run_id integer,
    planned_seq integer
);


--
-- Name: v_lot_balance; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_lot_balance AS
 WITH lots AS (
         SELECT opening_stock.lot_id,
            opening_stock.item_id,
            opening_stock.warehouse_id,
            opening_stock.received_date AS lot_date,
            opening_stock.qty AS lot_qty,
            'opening'::text AS lot_source
           FROM demo_src.opening_stock
        UNION ALL
         SELECT g.lot_id,
            l.item_id,
            i.warehouse_id,
            g.receipt_date,
            g.qty,
            'purchase'::text
           FROM ((demo_txn.goods_receipt g
             JOIN demo_txn.purchase_order_line l USING (po_id, line_no))
             JOIN demo_src.item i ON ((i.item_id = l.item_id)))
        UNION ALL
         SELECT p.lot_id,
            p.item_id,
            i.warehouse_id,
            p.receipt_date,
            p.qty,
            'production'::text
           FROM (demo_txn.production_receipt p
             JOIN demo_src.item i USING (item_id))
        ), rng AS (
         SELECT lots.lot_id,
            lots.item_id,
            lots.warehouse_id,
            lots.lot_date,
            lots.lot_qty,
            lots.lot_source,
            sum(lots.lot_qty) OVER w AS cum_qty,
            COALESCE(sum(lots.lot_qty) OVER w_prev, (0)::numeric) AS prev_qty
           FROM lots
          WINDOW w AS (PARTITION BY lots.item_id ORDER BY lots.lot_date, lots.lot_id), w_prev AS (PARTITION BY lots.item_id ORDER BY lots.lot_date, lots.lot_id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING)
        ), outq AS (
         SELECT stock_move.item_id,
            (- sum(stock_move.qty_signed)) AS out_qty
           FROM demo_txn.stock_move
          WHERE (stock_move.qty_signed < (0)::numeric)
          GROUP BY stock_move.item_id
        )
 SELECT r.lot_id,
    r.item_id,
    r.warehouse_id,
    r.lot_date,
    r.lot_source,
    r.lot_qty,
    (r.lot_qty - LEAST(r.lot_qty, GREATEST((COALESCE(o.out_qty, (0)::numeric) - r.prev_qty), (0)::numeric))) AS remaining_qty
   FROM (rng r
     LEFT JOIN outq o USING (item_id));


--
-- Name: v_period_metrics; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_period_metrics AS
 SELECT (( SELECT ((max(period_week.week_end) - min(period_week.week_start)) + 1)
           FROM demo_src.period_week))::numeric AS period_days,
    ( SELECT sum((o.qty * sc.std_unit_cost)) AS sum
           FROM (demo_src.opening_stock o
             JOIN demo_txn.std_cost sc USING (item_id))) AS opening_inventory,
    ( SELECT sum(v_stock_balance.value_std) AS sum
           FROM demo_check.v_stock_balance) AS ending_inventory,
    ((( SELECT sum((o.qty * sc.std_unit_cost)) AS sum
           FROM (demo_src.opening_stock o
             JOIN demo_txn.std_cost sc USING (item_id))) + ( SELECT sum(v_stock_balance.value_std) AS sum
           FROM demo_check.v_stock_balance)) / (2)::numeric) AS avg_inventory,
    (( SELECT COALESCE(sum(journal_entry.amount), (0)::numeric) AS "coalesce"
           FROM demo_txn.journal_entry
          WHERE (journal_entry.debit_acct = '5111'::text)) - ( SELECT COALESCE(sum(journal_entry.amount), (0)::numeric) AS "coalesce"
           FROM demo_txn.journal_entry
          WHERE (journal_entry.credit_acct = '5111'::text))) AS cogs,
    (- ( SELECT v_gl_balance.balance
           FROM demo_check.v_gl_balance
          WHERE (v_gl_balance.acct_code = '4101'::text))) AS revenue,
    ( SELECT sum(customer_invoice.amount) AS sum
           FROM demo_txn.customer_invoice) AS revenue_subledger,
    ( SELECT sum((v_ar_balance.invoiced - v_ar_balance.received)) AS sum
           FROM demo_check.v_ar_balance) AS ar,
    ( SELECT sum((v_ap_balance.invoiced - v_ap_balance.paid)) AS sum
           FROM demo_check.v_ap_balance) AS ap;


--
-- Name: sales_order_line; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.sales_order_line (
    so_id text NOT NULL,
    line_no integer NOT NULL,
    item_id text NOT NULL,
    qty numeric NOT NULL,
    unit_price numeric NOT NULL,
    due_week text NOT NULL,
    CONSTRAINT sales_order_line_qty_check CHECK ((qty > (0)::numeric))
);


--
-- Name: material_issue; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.material_issue (
    issue_id text NOT NULL,
    wo_id text NOT NULL,
    item_id text NOT NULL,
    issue_date date NOT NULL,
    qty numeric NOT NULL
);


--
-- Name: payment; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.payment (
    payment_id text NOT NULL,
    supplier_id text NOT NULL,
    pay_date date NOT NULL,
    amount numeric NOT NULL,
    method text DEFAULT '匯款'::text NOT NULL,
    CONSTRAINT payment_amount_check CHECK ((amount > (0)::numeric))
);


--
-- Name: plan_run; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.plan_run (
    run_id integer NOT NULL,
    planned_at_label text NOT NULL,
    kw_version text NOT NULL,
    input_md5 text NOT NULL,
    mrp_result jsonb NOT NULL,
    cost_rollup jsonb NOT NULL
);


--
-- Name: planned_order; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.planned_order (
    run_id integer NOT NULL,
    seq integer NOT NULL,
    item_id text NOT NULL,
    order_type text NOT NULL,
    release_period text NOT NULL,
    due_period text NOT NULL,
    qty numeric NOT NULL,
    past_due boolean NOT NULL
);


--
-- Name: receipt; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.receipt (
    receipt_id text NOT NULL,
    customer_id text NOT NULL,
    receipt_date date NOT NULL,
    amount numeric NOT NULL,
    CONSTRAINT receipt_amount_check CHECK ((amount > (0)::numeric))
);


--
-- Name: shipment_line; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.shipment_line (
    ship_id text NOT NULL,
    line_no integer NOT NULL,
    item_id text NOT NULL,
    qty numeric NOT NULL,
    unit_price numeric NOT NULL
);


--
-- Name: work_order; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.work_order (
    wo_id text NOT NULL,
    item_id text NOT NULL,
    release_date date NOT NULL,
    finish_date date NOT NULL,
    planned_qty numeric NOT NULL,
    good_qty numeric NOT NULL,
    scrap_qty numeric DEFAULT 0 NOT NULL,
    planned_run_id integer,
    planned_seq integer
);


--
-- Name: v_reconcile; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_reconcile AS
 WITH stock AS (
         SELECT stock_move.item_id,
            COALESCE(sum(stock_move.qty_signed) FILTER (WHERE (stock_move.kind_code = 'OPEN'::text)), (0)::numeric) AS opening,
            COALESCE(sum(stock_move.qty_signed) FILTER (WHERE (stock_move.kind_code = 'GR'::text)), (0)::numeric) AS gr,
            COALESCE(sum(stock_move.qty_signed) FILTER (WHERE (stock_move.kind_code = 'PROD'::text)), (0)::numeric) AS prod,
            COALESCE((- sum(stock_move.qty_signed) FILTER (WHERE (stock_move.kind_code = 'ISSUE'::text))), (0)::numeric) AS issue,
            COALESCE((- sum(stock_move.qty_signed) FILTER (WHERE (stock_move.kind_code = 'SHIP'::text))), (0)::numeric) AS ship,
            sum(stock_move.qty_signed) AS ending
           FROM demo_txn.stock_move
          GROUP BY stock_move.item_id
        ), gl AS (
         SELECT v_gl_balance.acct_code,
            v_gl_balance.balance
           FROM demo_check.v_gl_balance
        )
 SELECT 'R1'::text AS check_id,
    '庫存數量：期初＋入庫－出庫＝期末（逐料，列出不平的料數）'::text AS check_name,
    (count(*))::numeric AS left_value,
    (count(*) FILTER (WHERE (((((stock.opening + stock.gr) + stock.prod) - stock.issue) - stock.ship) = stock.ending)))::numeric AS right_value,
    (count(*) FILTER (WHERE (((((stock.opening + stock.gr) + stock.prod) - stock.issue) - stock.ship) <> stock.ending)))::numeric AS difference
   FROM stock
UNION ALL
 SELECT 'R2'::text AS check_id,
    '採購：收料數量＝庫存異動的採購入庫數量'::text AS check_name,
    ( SELECT sum(goods_receipt.qty) AS sum
           FROM demo_txn.goods_receipt) AS left_value,
    ( SELECT sum(stock_move.qty_signed) AS sum
           FROM demo_txn.stock_move
          WHERE (stock_move.kind_code = 'GR'::text)) AS right_value,
    (( SELECT sum(goods_receipt.qty) AS sum
           FROM demo_txn.goods_receipt) - ( SELECT sum(stock_move.qty_signed) AS sum
           FROM demo_txn.stock_move
          WHERE (stock_move.kind_code = 'GR'::text))) AS difference
UNION ALL
 SELECT 'R3'::text AS check_id,
    '應付帳款：發票－沖帳＝總帳應付帳款（貸方）'::text AS check_name,
    ( SELECT sum((v_ap_balance.invoiced - v_ap_balance.paid)) AS sum
           FROM demo_check.v_ap_balance) AS left_value,
    ( SELECT (- gl.balance)
           FROM gl
          WHERE (gl.acct_code = '2111'::text)) AS right_value,
    (( SELECT sum((v_ap_balance.invoiced - v_ap_balance.paid)) AS sum
           FROM demo_check.v_ap_balance) - ( SELECT (- gl.balance)
           FROM gl
          WHERE (gl.acct_code = '2111'::text))) AS difference
UNION ALL
 SELECT 'R4'::text AS check_id,
    '應收帳款：發票－沖帳＝總帳應收帳款'::text AS check_name,
    ( SELECT sum((v_ar_balance.invoiced - v_ar_balance.received)) AS sum
           FROM demo_check.v_ar_balance) AS left_value,
    ( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1141'::text)) AS right_value,
    (( SELECT sum((v_ar_balance.invoiced - v_ar_balance.received)) AS sum
           FROM demo_check.v_ar_balance) - ( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1141'::text))) AS difference
UNION ALL
 SELECT 'R5'::text AS check_id,
    '現金：期初＋現金異動＝總帳銀行存款＝飛鼠期末現金'::text AS check_name,
    (( SELECT opening_gl.balance
           FROM demo_src.opening_gl
          WHERE (opening_gl.acct_code = '1101'::text)) + ( SELECT sum(cash_move.amount_signed) AS sum
           FROM demo_txn.cash_move)) AS left_value,
    ( SELECT ((ext_result.result ->> 'ending_cash'::text))::numeric AS "numeric"
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'fs_cashflow_13w'::text)) AS right_value,
    (((( SELECT opening_gl.balance
           FROM demo_src.opening_gl
          WHERE (opening_gl.acct_code = '1101'::text)) + ( SELECT sum(cash_move.amount_signed) AS sum
           FROM demo_txn.cash_move)) - ( SELECT ((ext_result.result ->> 'ending_cash'::text))::numeric AS "numeric"
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'fs_cashflow_13w'::text))) + abs((( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1101'::text)) - ( SELECT ((ext_result.result ->> 'ending_cash'::text))::numeric AS "numeric"
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'fs_cashflow_13w'::text))))) AS difference
UNION ALL
 SELECT 'R6'::text AS check_id,
    '每週現金：現金異動彙總＝飛鼠 schedule（流入與流出差額合計）'::text AS check_name,
    ( SELECT sum((v_fs_week_cash.inflow + v_fs_week_cash.outflow)) AS sum
           FROM demo_if.v_fs_week_cash) AS left_value,
    ( SELECT sum((((x.value ->> 'inflow'::text))::numeric + ((x.value ->> 'outflow'::text))::numeric)) AS sum
           FROM demo_txn.ext_result r,
            LATERAL jsonb_array_elements((r.result -> 'schedule'::text)) x(value)
          WHERE (r.result_name = 'fs_cashflow_13w'::text)) AS right_value,
    (( SELECT sum((v_fs_week_cash.inflow + v_fs_week_cash.outflow)) AS sum
           FROM demo_if.v_fs_week_cash) - ( SELECT sum((((x.value ->> 'inflow'::text))::numeric + ((x.value ->> 'outflow'::text))::numeric)) AS sum
           FROM demo_txn.ext_result r,
            LATERAL jsonb_array_elements((r.result -> 'schedule'::text)) x(value)
          WHERE (r.result_name = 'fs_cashflow_13w'::text))) AS difference
UNION ALL
 SELECT 'R7'::text AS check_id,
    '生產：kw_manufacturing_variance 兩個成品都 reconciled'::text AS check_name,
    2 AS left_value,
    ( SELECT count(*) AS count
           FROM demo_txn.ext_result
          WHERE ((ext_result.result_name ~~ 'kw_manufacturing_variance:%'::text) AND ((ext_result.result ->> 'reconciled'::text))::boolean)) AS right_value,
    (2 - ( SELECT count(*) AS count
           FROM demo_txn.ext_result
          WHERE ((ext_result.result_name ~~ 'kw_manufacturing_variance:%'::text) AND ((ext_result.result ->> 'reconciled'::text))::boolean))) AS difference
UNION ALL
 SELECT 'R8'::text AS check_id,
    '計畫與執行：計畫 PO 數量＝採購單數量；計畫 WO 數量＝工單數量'::text AS check_name,
    ( SELECT sum(planned_order.qty) AS sum
           FROM demo_txn.planned_order) AS left_value,
    (( SELECT sum(purchase_order_line.qty) AS sum
           FROM demo_txn.purchase_order_line) + ( SELECT sum(work_order.planned_qty) AS sum
           FROM demo_txn.work_order)) AS right_value,
    ((( SELECT sum(planned_order.qty) AS sum
           FROM demo_txn.planned_order) - ( SELECT sum(purchase_order_line.qty) AS sum
           FROM demo_txn.purchase_order_line)) - ( SELECT sum(work_order.planned_qty) AS sum
           FROM demo_txn.work_order)) AS difference
UNION ALL
 SELECT 'R8b'::text AS check_id,
    '計畫與執行：每張採購單明細與工單都連到一筆計畫訂單，且數量相同（不符筆數）'::text AS check_name,
    ( SELECT count(*) AS count
           FROM demo_txn.planned_order) AS left_value,
    ( SELECT count(*) AS count
           FROM demo_txn.planned_order p
          WHERE (p.qty = COALESCE(( SELECT sum(l.qty) AS sum
                   FROM demo_txn.purchase_order_line l
                  WHERE ((l.planned_run_id = p.run_id) AND (l.planned_seq = p.seq))), ( SELECT sum(w.planned_qty) AS sum
                   FROM demo_txn.work_order w
                  WHERE ((w.planned_run_id = p.run_id) AND (w.planned_seq = p.seq)))))) AS right_value,
    ( SELECT count(*) AS count
           FROM demo_txn.planned_order p
          WHERE (p.qty <> COALESCE(( SELECT sum(l.qty) AS sum
                   FROM demo_txn.purchase_order_line l
                  WHERE ((l.planned_run_id = p.run_id) AND (l.planned_seq = p.seq))), ( SELECT sum(w.planned_qty) AS sum
                   FROM demo_txn.work_order w
                  WHERE ((w.planned_run_id = p.run_id) AND (w.planned_seq = p.seq))), ('-1'::integer)::numeric))) AS difference
UNION ALL
 SELECT 'R9'::text AS check_id,
    '分錄：總帳借貸平衡（全部科目合計）'::text AS check_name,
    ( SELECT sum(journal_entry.amount) AS sum
           FROM demo_txn.journal_entry) AS left_value,
    ( SELECT sum(journal_entry.amount) AS sum
           FROM demo_txn.journal_entry) AS right_value,
    ( SELECT sum(gl.balance) AS sum
           FROM gl) AS difference
UNION ALL
 SELECT 'R9b'::text AS check_id,
    '分錄：來源單據金額＝對應分錄金額（不符的來源種類數）'::text AS check_name,
    6 AS left_value,
    ( SELECT count(*) AS count
           FROM ( VALUES ('goods_receipt'::text,( SELECT sum(round((goods_receipt.qty * goods_receipt.unit_price), 2)) AS sum
                           FROM demo_txn.goods_receipt)), ('customer_invoice'::text,( SELECT sum(customer_invoice.amount) AS sum
                           FROM demo_txn.customer_invoice)), ('payment'::text,( SELECT sum(payment.amount) AS sum
                           FROM demo_txn.payment)), ('receipt'::text,( SELECT sum(receipt.amount) AS sum
                           FROM demo_txn.receipt)), ('material_issue'::text,( SELECT sum(round((m.qty * sc.std_unit_cost), 2)) AS sum
                           FROM (demo_txn.material_issue m
                             JOIN demo_txn.std_cost sc USING (item_id)))), ('shipment'::text,( SELECT sum(round((l.qty * sc.std_unit_cost), 2)) AS sum
                           FROM (demo_txn.shipment_line l
                             JOIN demo_txn.std_cost sc USING (item_id))))) s(k, amt)
          WHERE (s.amt = ( SELECT sum(j.amount) AS sum
                   FROM demo_txn.journal_entry j
                  WHERE (j.source_kind = s.k)))) AS right_value,
    (6 - ( SELECT count(*) AS count
           FROM ( VALUES ('goods_receipt'::text,( SELECT sum(round((goods_receipt.qty * goods_receipt.unit_price), 2)) AS sum
                           FROM demo_txn.goods_receipt)), ('customer_invoice'::text,( SELECT sum(customer_invoice.amount) AS sum
                           FROM demo_txn.customer_invoice)), ('payment'::text,( SELECT sum(payment.amount) AS sum
                           FROM demo_txn.payment)), ('receipt'::text,( SELECT sum(receipt.amount) AS sum
                           FROM demo_txn.receipt)), ('material_issue'::text,( SELECT sum(round((m.qty * sc.std_unit_cost), 2)) AS sum
                           FROM (demo_txn.material_issue m
                             JOIN demo_txn.std_cost sc USING (item_id)))), ('shipment'::text,( SELECT sum(round((l.qty * sc.std_unit_cost), 2)) AS sum
                           FROM (demo_txn.shipment_line l
                             JOIN demo_txn.std_cost sc USING (item_id))))) s(k, amt)
          WHERE (s.amt = ( SELECT sum(j.amount) AS sum
                   FROM demo_txn.journal_entry j
                  WHERE (j.source_kind = s.k))))) AS difference
UNION ALL
 SELECT 'R10'::text AS check_id,
    '標準成本：成品單位成本＝四桶合計（差額）'::text AS check_name,
    ( SELECT sum(((e.value ->> 'total_unit_cost'::text))::numeric) AS sum
           FROM demo_txn.plan_run p,
            (LATERAL jsonb_each((p.cost_rollup -> 'items'::text)) e(key, value)
             JOIN demo_src.item i ON ((i.item_id = e.key)))
          WHERE (i.kind_code = 'FG'::text)) AS left_value,
    ( SELECT sum(((((((e.value -> 'total_buckets'::text) ->> 'material'::text))::numeric + (((e.value -> 'total_buckets'::text) ->> 'labor'::text))::numeric) + (((e.value -> 'total_buckets'::text) ->> 'overhead'::text))::numeric) + (((e.value -> 'total_buckets'::text) ->> 'subcontract'::text))::numeric)) AS sum
           FROM demo_txn.plan_run p,
            (LATERAL jsonb_each((p.cost_rollup -> 'items'::text)) e(key, value)
             JOIN demo_src.item i ON ((i.item_id = e.key)))
          WHERE (i.kind_code = 'FG'::text)) AS right_value,
    ( SELECT sum((((e.value ->> 'total_unit_cost'::text))::numeric - ((((((e.value -> 'total_buckets'::text) ->> 'material'::text))::numeric + (((e.value -> 'total_buckets'::text) ->> 'labor'::text))::numeric) + (((e.value -> 'total_buckets'::text) ->> 'overhead'::text))::numeric) + (((e.value -> 'total_buckets'::text) ->> 'subcontract'::text))::numeric))) AS sum
           FROM demo_txn.plan_run p,
            (LATERAL jsonb_each((p.cost_rollup -> 'items'::text)) e(key, value)
             JOIN demo_src.item i ON ((i.item_id = e.key)))
          WHERE (i.kind_code = 'FG'::text)) AS difference
UNION ALL
 SELECT 'R11'::text AS check_id,
    '存貨：原物料＋半成品庫存標準成本＝總帳原物料（差額為逐筆分錄四捨五入到分的累積，容許 0.05）'::text AS check_name,
    ( SELECT round(sum((b.qty * sc.std_unit_cost)), 2) AS round
           FROM (demo_check.v_stock_balance b
             JOIN demo_txn.std_cost sc USING (item_id))
          WHERE (b.kind_code = ANY (ARRAY['RM'::text, 'SA'::text]))) AS left_value,
    ( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1211'::text)) AS right_value,
    (( SELECT round(sum((b.qty * sc.std_unit_cost)), 2) AS round
           FROM (demo_check.v_stock_balance b
             JOIN demo_txn.std_cost sc USING (item_id))
          WHERE (b.kind_code = ANY (ARRAY['RM'::text, 'SA'::text]))) - ( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1211'::text))) AS difference
UNION ALL
 SELECT 'R12'::text AS check_id,
    '存貨：製成品庫存標準成本＝總帳製成品（不含人工調整分錄 JE-M-A5A）'::text AS check_name,
    ( SELECT sum(v_stock_balance.value_std) AS sum
           FROM demo_check.v_stock_balance
          WHERE (v_stock_balance.kind_code = 'FG'::text)) AS left_value,
    (( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1213'::text)) - ( SELECT COALESCE(sum(journal_entry.amount), (0)::numeric) AS "coalesce"
           FROM demo_txn.journal_entry
          WHERE (journal_entry.entry_id = 'JE-M-A5A'::text))) AS right_value,
    (( SELECT sum(v_stock_balance.value_std) AS sum
           FROM demo_check.v_stock_balance
          WHERE (v_stock_balance.kind_code = 'FG'::text)) - (( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1213'::text)) - ( SELECT COALESCE(sum(journal_entry.amount), (0)::numeric) AS "coalesce"
           FROM demo_txn.journal_entry
          WHERE (journal_entry.entry_id = 'JE-M-A5A'::text)))) AS difference
UNION ALL
 SELECT 'R13'::text AS check_id,
    '在製品：期末總帳在製品＝0'::text AS check_name,
    0 AS left_value,
    ( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1212'::text)) AS right_value,
    ( SELECT gl.balance
           FROM gl
          WHERE (gl.acct_code = '1212'::text)) AS difference
UNION ALL
 SELECT 'R14'::text AS check_id,
    '期別：需求期別都在 period_week 內（不在的筆數）'::text AS check_name,
    0 AS left_value,
    ( SELECT count(*) AS count
           FROM demo_src.sales_order_line l
          WHERE (NOT (EXISTS ( SELECT 1
                   FROM demo_src.period_week w
                  WHERE (w.week_code = l.due_week))))) AS right_value,
    ( SELECT count(*) AS count
           FROM demo_src.sales_order_line l
          WHERE (NOT (EXISTS ( SELECT 1
                   FROM demo_src.period_week w
                  WHERE (w.week_code = l.due_week))))) AS difference
UNION ALL
 SELECT 'R15'::text AS check_id,
    '庫存：任何一天沒有負庫存，且沒有負批次餘額（筆數）'::text AS check_name,
    0 AS left_value,
    ( SELECT count(*) AS count
           FROM demo_if.v_lot_balance
          WHERE (v_lot_balance.remaining_qty < (0)::numeric)) AS right_value,
    ( SELECT count(*) AS count
           FROM demo_if.v_lot_balance
          WHERE (v_lot_balance.remaining_qty < (0)::numeric)) AS difference
UNION ALL
 SELECT 'R16'::text AS check_id,
    '存貨天數：綠蠵龜 dio_days＝飛鼠 dio_days，兩者都用共用接口的平均存貨（綠蠵龜四捨五入到小數 2 位，故比較到 2 位）'::text AS check_name,
    ( SELECT round(((ext_result.result ->> 'dio_days'::text))::numeric, 2) AS round
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'lxg_turnover_metrics'::text)) AS left_value,
    ( SELECT round(((ext_result.result ->> 'dio_days'::text))::numeric, 2) AS round
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'fs_working_capital_ccc'::text)) AS right_value,
    (( SELECT round(((ext_result.result ->> 'dio_days'::text))::numeric, 2) AS round
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'lxg_turnover_metrics'::text)) - ( SELECT round(((ext_result.result ->> 'dio_days'::text))::numeric, 2) AS round
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'fs_working_capital_ccc'::text))) AS difference
UNION ALL
 SELECT 'R17'::text AS check_id,
    '營收：總帳銷貨收入－客戶發票合計＝人工調整分錄 JE-M-A5A 貸記銷貨收入的金額'::text AS check_name,
    ( SELECT (v_period_metrics.revenue - v_period_metrics.revenue_subledger)
           FROM demo_if.v_period_metrics) AS left_value,
    ( SELECT COALESCE(sum(journal_entry.amount), (0)::numeric) AS "coalesce"
           FROM demo_txn.journal_entry
          WHERE ((journal_entry.entry_id = 'JE-M-A5A'::text) AND (journal_entry.credit_acct = '4101'::text))) AS right_value,
    (( SELECT (v_period_metrics.revenue - v_period_metrics.revenue_subledger)
           FROM demo_if.v_period_metrics) - ( SELECT COALESCE(sum(journal_entry.amount), (0)::numeric) AS "coalesce"
           FROM demo_txn.journal_entry
          WHERE ((journal_entry.entry_id = 'JE-M-A5A'::text) AND (journal_entry.credit_acct = '4101'::text)))) AS difference
UNION ALL
 SELECT 'R18'::text AS check_id,
    '共用接口：綠蠵龜與飛鼠結果中的銷貨成本、平均存貨、期間天數、營收都等於 demo_if.v_period_metrics（不符項數）'::text AS check_name,
    0 AS left_value,
    ( SELECT count(*) AS count
           FROM ( SELECT ((l.result ->> 'cogs'::text))::numeric AS v,
                    m.cogs AS e
                   FROM demo_txn.ext_result l,
                    demo_if.v_period_metrics m
                  WHERE (l.result_name = 'lxg_turnover_metrics'::text)
                UNION ALL
                 SELECT ((l.result ->> 'avg_inventory'::text))::numeric AS "numeric",
                    m.avg_inventory
                   FROM demo_txn.ext_result l,
                    demo_if.v_period_metrics m
                  WHERE (l.result_name = 'lxg_turnover_metrics'::text)
                UNION ALL
                 SELECT ((l.result ->> 'period_days'::text))::numeric AS "numeric",
                    m.period_days
                   FROM demo_txn.ext_result l,
                    demo_if.v_period_metrics m
                  WHERE (l.result_name = 'lxg_turnover_metrics'::text)
                UNION ALL
                 SELECT ((f.result ->> 'period_days'::text))::numeric AS "numeric",
                    m.period_days
                   FROM demo_txn.ext_result f,
                    demo_if.v_period_metrics m
                  WHERE (f.result_name = 'fs_working_capital_ccc'::text)
                UNION ALL
                 SELECT round(((((f.result ->> 'dio_days'::text))::numeric * m.cogs) / m.period_days), 2) AS round,
                    round(m.avg_inventory, 2) AS round
                   FROM demo_txn.ext_result f,
                    demo_if.v_period_metrics m
                  WHERE (f.result_name = 'fs_working_capital_ccc'::text)
                UNION ALL
                 SELECT round(((((f.result ->> 'dso_days'::text))::numeric * m.revenue) / m.period_days), 2) AS round,
                    round(m.ar, 2) AS round
                   FROM demo_txn.ext_result f,
                    demo_if.v_period_metrics m
                  WHERE (f.result_name = 'fs_working_capital_ccc'::text)) x
          WHERE (abs((x.v - x.e)) > 0.05)) AS right_value,
    ( SELECT count(*) AS count
           FROM ( SELECT ((l.result ->> 'cogs'::text))::numeric AS v,
                    m.cogs AS e
                   FROM demo_txn.ext_result l,
                    demo_if.v_period_metrics m
                  WHERE (l.result_name = 'lxg_turnover_metrics'::text)
                UNION ALL
                 SELECT ((l.result ->> 'avg_inventory'::text))::numeric AS "numeric",
                    m.avg_inventory
                   FROM demo_txn.ext_result l,
                    demo_if.v_period_metrics m
                  WHERE (l.result_name = 'lxg_turnover_metrics'::text)
                UNION ALL
                 SELECT ((l.result ->> 'period_days'::text))::numeric AS "numeric",
                    m.period_days
                   FROM demo_txn.ext_result l,
                    demo_if.v_period_metrics m
                  WHERE (l.result_name = 'lxg_turnover_metrics'::text)
                UNION ALL
                 SELECT ((f.result ->> 'period_days'::text))::numeric AS "numeric",
                    m.period_days
                   FROM demo_txn.ext_result f,
                    demo_if.v_period_metrics m
                  WHERE (f.result_name = 'fs_working_capital_ccc'::text)
                UNION ALL
                 SELECT round(((((f.result ->> 'dio_days'::text))::numeric * m.cogs) / m.period_days), 2) AS round,
                    round(m.avg_inventory, 2) AS round
                   FROM demo_txn.ext_result f,
                    demo_if.v_period_metrics m
                  WHERE (f.result_name = 'fs_working_capital_ccc'::text)
                UNION ALL
                 SELECT round(((((f.result ->> 'dso_days'::text))::numeric * m.revenue) / m.period_days), 2) AS round,
                    round(m.ar, 2) AS round
                   FROM demo_txn.ext_result f,
                    demo_if.v_period_metrics m
                  WHERE (f.result_name = 'fs_working_capital_ccc'::text)) x
          WHERE (abs((x.v - x.e)) > 0.05)) AS difference;


--
-- Name: company; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.company (
    company_id text NOT NULL,
    name text NOT NULL,
    currency text NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    day_origin date NOT NULL
);


--
-- Name: v_company_overview; Type: VIEW; Schema: demo_check; Owner: -
--

CREATE VIEW demo_check.v_company_overview AS
 SELECT ( SELECT company.name
           FROM demo_src.company) AS company,
    ( SELECT min(period_week.week_start) AS min
           FROM demo_src.period_week) AS period_start,
    ( SELECT max(period_week.week_end) AS max
           FROM demo_src.period_week) AS period_end,
    ( SELECT v_period_metrics.revenue
           FROM demo_if.v_period_metrics) AS revenue,
    ( SELECT v_period_metrics.revenue_subledger
           FROM demo_if.v_period_metrics) AS revenue_subledger_invoices,
    ( SELECT (v_period_metrics.revenue - v_period_metrics.revenue_subledger)
           FROM demo_if.v_period_metrics) AS revenue_gap_manual_entry,
    ( SELECT sum(round((goods_receipt.qty * goods_receipt.unit_price), 2)) AS sum
           FROM demo_txn.goods_receipt) AS purchases,
    ( SELECT sum(v_stock_balance.value_std) AS sum
           FROM demo_check.v_stock_balance) AS ending_inventory_std,
    ( SELECT sum((v_ar_balance.invoiced - v_ar_balance.received)) AS sum
           FROM demo_check.v_ar_balance) AS ar_balance,
    ( SELECT sum((v_ap_balance.invoiced - v_ap_balance.paid)) AS sum
           FROM demo_check.v_ap_balance) AS ap_balance,
    ( SELECT v_gl_balance.balance
           FROM demo_check.v_gl_balance
          WHERE (v_gl_balance.acct_code = '1191'::text)) AS vendor_overpayment,
    ( SELECT ((ext_result.result ->> 'ending_cash'::text))::numeric AS "numeric"
           FROM demo_txn.ext_result
          WHERE (ext_result.result_name = 'fs_cashflow_13w'::text)) AS ending_cash,
    ( SELECT count(*) AS count
           FROM demo_check.v_reconcile
          WHERE
                CASE
                    WHEN (v_reconcile.check_id = 'R11'::text) THEN (abs(v_reconcile.difference) <= 0.05)
                    ELSE (v_reconcile.difference = (0)::numeric)
                END) AS checks_passed,
    ( SELECT count(*) AS count
           FROM demo_check.v_reconcile) AS checks_total;


--
-- Name: param; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.param (
    param_name text NOT NULL,
    num_value numeric,
    text_value text,
    note text
);


--
-- Name: v_fs_cashflow_input; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_fs_cashflow_input AS
 SELECT ( SELECT opening_gl.balance
           FROM demo_src.opening_gl
          WHERE (opening_gl.acct_code = '1101'::text)) AS opening_cash,
    ( SELECT jsonb_agg(v_fs_week_cash.inflow ORDER BY v_fs_week_cash.seq) AS jsonb_agg
           FROM demo_if.v_fs_week_cash) AS inflows,
    ( SELECT jsonb_agg(v_fs_week_cash.outflow ORDER BY v_fs_week_cash.seq) AS jsonb_agg
           FROM demo_if.v_fs_week_cash) AS outflows,
    ( SELECT param.num_value
           FROM demo_src.param
          WHERE (param.param_name = 'min_cash_buffer'::text)) AS min_cash_buffer;


--
-- Name: bom_edge; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.bom_edge (
    parent_item text NOT NULL,
    child_item text NOT NULL,
    qty numeric NOT NULL,
    scrap_rate numeric DEFAULT 0 NOT NULL,
    eff_from date DEFAULT '2026-01-01'::date NOT NULL,
    seq integer,
    CONSTRAINT bom_edge_qty_check CHECK ((qty > (0)::numeric))
);


--
-- Name: v_kw_bom; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_bom AS
 SELECT jsonb_agg(jsonb_build_object('parent', parent_item, 'child', child_item, 'qty', qty, 'scrap_rate', scrap_rate, 'eff_from', to_char((eff_from)::timestamp with time zone, 'YYYY-MM-DD'::text), 'seq', seq) ORDER BY parent_item, seq, child_item) AS bom
   FROM demo_src.bom_edge;


--
-- Name: v_kw_costs; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_costs AS
 SELECT jsonb_agg((jsonb_build_object('item', item_id, 'material', std_material_cost, 'currency', 'TWD') ||
        CASE
            WHEN (list_price IS NOT NULL) THEN jsonb_build_object('list_price', list_price)
            ELSE '{}'::jsonb
        END) ORDER BY item_id) AS costs
   FROM demo_src.item;


--
-- Name: v_kw_demand; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_demand AS
 SELECT jsonb_agg(jsonb_build_object('item', item_id, 'period', due_week, 'qty', qty) ORDER BY due_week, item_id) AS demand
   FROM ( SELECT sales_order_line.item_id,
            sales_order_line.due_week,
            sum(sales_order_line.qty) AS qty
           FROM demo_src.sales_order_line
          GROUP BY sales_order_line.item_id, sales_order_line.due_week) d;


--
-- Name: v_kw_inventory; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_inventory AS
 SELECT jsonb_agg(jsonb_build_object('item', i.item_id, 'on_hand', COALESCE(o.qty, (0)::numeric), 'safety_stock', i.safety_stock, 'scheduled_receipts', '[]'::jsonb) ORDER BY i.item_id) AS inventory
   FROM (demo_src.item i
     LEFT JOIN ( SELECT opening_stock.item_id,
            sum(opening_stock.qty) AS qty
           FROM demo_src.opening_stock
          GROUP BY opening_stock.item_id) o USING (item_id));


--
-- Name: v_kw_lead_times; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_lead_times AS
 SELECT jsonb_agg(jsonb_build_object('item', item_id, 'lead_time_periods', lead_time_periods, 'order_type', order_type) ORDER BY item_id) AS lead_times
   FROM demo_src.item;


--
-- Name: v_kw_lot_rules; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_lot_rules AS
 SELECT jsonb_agg(jsonb_strip_nulls(jsonb_build_object('item', item_id, 'policy', lot_policy, 'fixed_qty', fixed_qty, 'min_qty', min_qty, 'multiple', multiple)) ORDER BY item_id) AS lot_rules
   FROM demo_src.item;


--
-- Name: v_kw_mrp_opts; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_mrp_opts AS
 SELECT jsonb_build_object('periods', ( SELECT jsonb_agg(period_week.week_code ORDER BY period_week.seq) AS jsonb_agg
           FROM demo_src.period_week), 'as_of', '2026-09-28', 'scrap_mode', 'additive') AS opts;


--
-- Name: routing_op; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.routing_op (
    item_id text NOT NULL,
    work_center text NOT NULL,
    setup_hours numeric DEFAULT 0 NOT NULL,
    run_hours_per_unit numeric NOT NULL,
    labor_rate numeric NOT NULL,
    overhead_rate numeric NOT NULL
);


--
-- Name: v_kw_routing; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_routing AS
 SELECT jsonb_agg(jsonb_build_object('item', item_id, 'work_center', work_center, 'setup_hours', setup_hours, 'run_hours_per_unit', run_hours_per_unit, 'labor_rate', labor_rate, 'overhead_rate', overhead_rate) ORDER BY item_id, work_center) AS routing
   FROM demo_src.routing_op;


--
-- Name: v_kw_variance_input; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_kw_variance_input AS
 WITH fg_issue AS (
         SELECT w.item_id AS root,
            mi.item_id AS comp,
            sum(mi.qty) AS qty
           FROM ((demo_txn.material_issue mi
             JOIN demo_txn.work_order w USING (wo_id))
             JOIN demo_src.item i ON (((i.item_id = w.item_id) AND (i.kind_code = 'FG'::text))))
          GROUP BY w.item_id, mi.item_id
        ), sa_issue AS (
         SELECT w.item_id AS sa,
            mi.item_id AS comp,
            sum(mi.qty) AS qty
           FROM ((demo_txn.material_issue mi
             JOIN demo_txn.work_order w USING (wo_id))
             JOIN demo_src.item i ON (((i.item_id = w.item_id) AND (i.kind_code = 'SA'::text))))
          GROUP BY w.item_id, mi.item_id
        ), sa_used AS (
         SELECT f.comp AS sa,
            sum(f.qty) AS qty
           FROM (fg_issue f
             JOIN demo_src.item i ON (((i.item_id = f.comp) AND (i.kind_code = 'SA'::text))))
          GROUP BY f.comp
        ), leaf AS (
         SELECT f.root,
            f.comp AS item_id,
            f.qty
           FROM (fg_issue f
             JOIN demo_src.item i ON (((i.item_id = f.comp) AND (i.kind_code = 'RM'::text))))
        UNION ALL
         SELECT f.root,
            s.comp,
            ((s.qty * f.qty) / u.qty)
           FROM (((fg_issue f
             JOIN demo_src.item i ON (((i.item_id = f.comp) AND (i.kind_code = 'SA'::text))))
             JOIN sa_issue s ON ((s.sa = f.comp)))
             JOIN sa_used u ON ((u.sa = f.comp)))
        ), agg AS (
         SELECT leaf.root,
            leaf.item_id,
            sum(leaf.qty) AS qty
           FROM leaf
          GROUP BY leaf.root, leaf.item_id
        ), price AS (
         SELECT l.item_id,
            round((sum((g.qty * g.unit_price)) / sum(g.qty)), 6) AS avg_price
           FROM (demo_txn.goods_receipt g
             JOIN demo_txn.purchase_order_line l USING (po_id, line_no))
          GROUP BY l.item_id
        )
 SELECT item_id AS root,
    ( SELECT jsonb_agg(jsonb_build_object('item', a.item_id, 'actual_qty', round(a.qty, 4), 'actual_unit_cost', COALESCE(p.avg_price, sc.std_unit_cost)) ORDER BY a.item_id) AS jsonb_agg
           FROM ((agg a
             JOIN demo_txn.std_cost sc ON ((sc.item_id = a.item_id)))
             LEFT JOIN price p ON ((p.item_id = a.item_id)))
          WHERE (a.root = fg.item_id)) AS actual_consumption,
    jsonb_build_object('root', item_id, 'good_qty', ( SELECT sum(w.good_qty) AS sum
           FROM demo_txn.work_order w
          WHERE (w.item_id = fg.item_id)), 'scrap_qty', ( SELECT sum(w.scrap_qty) AS sum
           FROM demo_txn.work_order w
          WHERE (w.item_id = fg.item_id)), 'as_of', '2026-09-28') AS actual_output
   FROM demo_src.item fg
  WHERE (kind_code = 'FG'::text);


--
-- Name: v_lxg_lots; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_lxg_lots AS
 SELECT jsonb_agg(jsonb_build_object('lot_id', b.lot_id, 'sku', b.item_id, 'received_date', to_char((b.lot_date)::timestamp with time zone, 'YYYY-MM-DD'::text), 'qty', b.remaining_qty, 'unit_cost', sc.std_unit_cost) ORDER BY b.item_id, b.lot_date, b.lot_id) AS lots
   FROM (demo_if.v_lot_balance b
     JOIN demo_txn.std_cost sc USING (item_id))
  WHERE (b.remaining_qty > (0)::numeric);


--
-- Name: v_lxg_rop_input; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_lxg_rop_input AS
 WITH daily AS (
         SELECT stock_move.item_id,
            (- sum(stock_move.qty_signed)) AS used
           FROM demo_txn.stock_move
          WHERE (stock_move.kind_code = ANY (ARRAY['ISSUE'::text, 'SHIP'::text]))
          GROUP BY stock_move.item_id
        ), wk AS (
         SELECT m.item_id,
            w.week_code,
            (- sum(m.qty_signed)) AS q
           FROM ((demo_txn.stock_move m
             JOIN demo_src.calendar_day c ON ((c.day = m.move_date)))
             JOIN demo_src.period_week w ON ((w.week_code = c.week_code)))
          WHERE (m.kind_code = ANY (ARRAY['ISSUE'::text, 'SHIP'::text]))
          GROUP BY m.item_id, w.week_code
        ), stat AS (
         SELECT i_1.item_id,
            COALESCE(avg(COALESCE(wk.q, (0)::numeric)), (0)::numeric) AS mean_w,
            COALESCE(stddev_samp(COALESCE(wk.q, (0)::numeric)), (0)::numeric) AS std_w
           FROM ((demo_src.item i_1
             CROSS JOIN demo_src.period_week pw)
             LEFT JOIN wk ON (((wk.item_id = i_1.item_id) AND (wk.week_code = pw.week_code))))
          GROUP BY i_1.item_id
        ), bal AS (
         SELECT stock_move.item_id,
            sum(stock_move.qty_signed) AS on_hand
           FROM demo_txn.stock_move
          GROUP BY stock_move.item_id
        ), oo AS (
         SELECT l.item_id,
            sum(l.qty) AS on_order
           FROM demo_txn.purchase_order_line l
          WHERE (NOT (EXISTS ( SELECT 1
                   FROM demo_txn.goods_receipt g
                  WHERE ((g.po_id = l.po_id) AND (g.line_no = l.line_no)))))
          GROUP BY l.item_id
        )
 SELECT i.item_id,
    jsonb_strip_nulls(jsonb_build_object('sku', i.item_id, 'policy_type', 'sQ', 'on_hand', round(COALESCE(b.on_hand, (0)::numeric), 4), 'on_order', COALESCE(oo.on_order, (0)::numeric), 'allocated', 0, 'demand_mean', round((s.mean_w / (7)::numeric), 4), 'demand_std', round((s.std_w / (7)::numeric), 4), 'lead_time_days', (i.lead_time_periods * 7), 'lead_time_std', 0, 'service_level', ( SELECT param.num_value
           FROM demo_src.param
          WHERE (param.param_name = 'service_level'::text)), 'min_order_qty', i.min_qty, 'lot_multiple', i.multiple)) AS payload
   FROM (((demo_src.item i
     LEFT JOIN stat s USING (item_id))
     LEFT JOIN bal b USING (item_id))
     LEFT JOIN oo USING (item_id));


--
-- Name: v_payment_invoice; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_payment_invoice AS
 SELECT p.payment_id,
    p.supplier_id,
    p.pay_date,
    p.amount,
        CASE
            WHEN (p.payment_id = ANY (ARRAY['PAY-S01-1124-A'::text, 'PAY-S01-1125-B'::text, 'PAY-S01-1126-C'::text])) THEN ('PART-'::text || p.payment_id)
            ELSE NULL::text
        END AS split_ref,
    COALESCE(min(i.invoice_no), ( SELECT min(i2.invoice_no) AS min
           FROM ((demo_txn.payment p2
             JOIN demo_txn.payment_allocation a2 ON ((a2.payment_id = p2.payment_id)))
             JOIN demo_txn.supplier_invoice i2 USING (ap_inv_id))
          WHERE ((p2.payment_id !~~ '%-DUP'::text) AND (p2.supplier_id = p.supplier_id) AND (p2.amount = p.amount) AND (p2.pay_date < p.pay_date)))) AS invoice_no
   FROM ((demo_txn.payment p
     LEFT JOIN demo_txn.payment_allocation a USING (payment_id))
     LEFT JOIN demo_txn.supplier_invoice i USING (ap_inv_id))
  GROUP BY p.payment_id, p.supplier_id, p.pay_date, p.amount;


--
-- Name: allowed_journal_pair; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.allowed_journal_pair (
    debit_acct text NOT NULL,
    credit_acct text NOT NULL,
    meaning text NOT NULL
);


--
-- Name: v_sxm_allowed_pairs; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_allowed_pairs AS
 SELECT (jsonb_agg(jsonb_build_object('debit_acct', debit_acct, 'credit_acct', credit_acct) ORDER BY debit_acct, credit_acct))::text AS pairs
   FROM demo_src.allowed_journal_pair;


--
-- Name: employee; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.employee (
    employee_id text NOT NULL,
    employee_name text NOT NULL,
    department text NOT NULL,
    bank_account text NOT NULL,
    address_norm text NOT NULL,
    phone_norm text NOT NULL
);


--
-- Name: v_sxm_employees; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_employees AS
 SELECT (jsonb_agg(jsonb_build_object('employee_id', employee_id, 'bank_account', bank_account, 'address_norm', address_norm, 'phone_norm', phone_norm) ORDER BY employee_id))::text AS employees
   FROM demo_src.employee;


--
-- Name: v_sxm_journal; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_journal AS
 SELECT (jsonb_agg(jsonb_build_object('entry_id', entry_id, 'debit_acct', debit_acct, 'credit_acct', credit_acct, 'amount_cents', (round((amount * (100)::numeric)))::bigint, 'post_day', (post_date - ( SELECT company.day_origin
           FROM demo_src.company)), 'is_reversal', is_reversal, 'orig_post_day', NULL::unknown, 'is_manual', is_manual, 'description_empty', (COALESCE(description, ''::text) = ''::text)) ORDER BY entry_id))::text AS entries
   FROM demo_txn.journal_entry;


--
-- Name: v_sxm_payments; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_payments AS
 SELECT (jsonb_agg(jsonb_build_object('payment_id', payment_id, 'vendor_id', supplier_id, 'invoice_no', invoice_no2, 'amount_cents', (round((amount * (100)::numeric)))::bigint, 'pay_day', (pay_date - ( SELECT company.day_origin
           FROM demo_src.company))) ORDER BY pay_date, payment_id))::text AS payments
   FROM ( SELECT v_payment_invoice.payment_id,
            v_payment_invoice.supplier_id,
            v_payment_invoice.pay_date,
            v_payment_invoice.amount,
            v_payment_invoice.split_ref,
            v_payment_invoice.invoice_no,
            COALESCE(v_payment_invoice.split_ref, v_payment_invoice.invoice_no) AS invoice_no2
           FROM demo_if.v_payment_invoice) v;


--
-- Name: v_sxm_postings; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_postings AS
 SELECT (jsonb_agg(jsonb_build_object('entry_id', j.entry_id, 'amount_cents', (round((j.amount * (100)::numeric)))::bigint, 'is_weekend', (EXTRACT(isodow FROM j.post_date) >= (6)::numeric), 'is_holiday', COALESCE(c.is_holiday, false), 'is_after_hours', ((EXTRACT(hour FROM j.posted_at) < (8)::numeric) OR (EXTRACT(hour FROM j.posted_at) >= (19)::numeric)), 'is_manual', j.is_manual) ORDER BY j.entry_id))::text AS postings
   FROM (demo_txn.journal_entry j
     LEFT JOIN demo_src.calendar_day c ON ((c.day = j.post_date)));


--
-- Name: v_sxm_structuring; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_structuring AS
 SELECT (jsonb_agg(jsonb_build_object('payment_id', payment_id, 'counterparty_id', supplier_id, 'amount_cents', (round((amount * (100)::numeric)))::bigint, 'pay_day', (pay_date - ( SELECT company.day_origin
           FROM demo_src.company))) ORDER BY pay_date, payment_id))::text AS payments
   FROM demo_txn.payment;


--
-- Name: v_sxm_vendors; Type: VIEW; Schema: demo_if; Owner: -
--

CREATE VIEW demo_if.v_sxm_vendors AS
 SELECT (jsonb_agg(jsonb_build_object('vendor_id', supplier_id, 'bank_account', bank_account, 'address_norm', address_norm, 'phone_norm', phone_norm, 'tax_id', tax_id) ORDER BY supplier_id))::text AS vendors
   FROM demo_src.supplier;


--
-- Name: item_kind; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.item_kind (
    kind_code text NOT NULL,
    kind_name text NOT NULL
);


--
-- Name: sales_order; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.sales_order (
    so_id text NOT NULL,
    customer_id text NOT NULL,
    order_date date NOT NULL
);


--
-- Name: stock_move_kind; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.stock_move_kind (
    kind_code text NOT NULL,
    kind_name text NOT NULL,
    sign smallint NOT NULL
);


--
-- Name: warehouse; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.warehouse (
    warehouse_id text NOT NULL,
    wh_name text NOT NULL
);


--
-- Name: work_center; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.work_center (
    work_center text NOT NULL,
    wc_name text NOT NULL
);


--
-- Name: work_center_calendar; Type: TABLE; Schema: demo_src; Owner: -
--

CREATE TABLE demo_src.work_center_calendar (
    work_center text NOT NULL,
    week_code text NOT NULL,
    available_hours numeric NOT NULL
);


--
-- Name: anomaly_truth; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.anomaly_truth (
    case_id text NOT NULL,
    case_name text NOT NULL,
    detector text NOT NULL,
    target_table text NOT NULL,
    target_id text NOT NULL,
    note text
);


--
-- Name: purchase_order; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.purchase_order (
    po_id text NOT NULL,
    supplier_id text NOT NULL,
    order_date date NOT NULL,
    due_date date NOT NULL
);


--
-- Name: shipment; Type: TABLE; Schema: demo_txn; Owner: -
--

CREATE TABLE demo_txn.shipment (
    ship_id text NOT NULL,
    so_id text NOT NULL,
    ship_date date NOT NULL
);


--
-- Data for Name: account; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.account (acct_code, acct_name) FROM stdin;
1101	銀行存款
1141	應收帳款
1191	其他應收款－供應商
1211	原物料
1212	在製品
1213	製成品
2111	應付帳款
2141	應付費用
4101	銷貨收入
5111	銷貨成本
5121	進料價格差異
5131	物料用量差異
5141	生產報廢損失
6111	薪資費用
3101	權益－期初餘額
\.


--
-- Data for Name: allowed_journal_pair; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.allowed_journal_pair (debit_acct, credit_acct, meaning) FROM stdin;
1211	2111	收料：原物料／應付帳款
5121	2111	收料價差不利
1211	5121	收料價差有利
2111	1101	支付供應商貨款
1212	1211	領料：在製品／原物料
1211	1212	半成品完工入庫
1213	1212	成品完工入庫
5131	1212	結轉不利用量差異
1212	5131	結轉有利用量差異
5141	1212	結轉報廢損失
1141	4101	出貨開立發票
5111	1213	出貨結轉銷貨成本
1101	1141	收到客戶貨款
1191	1101	重複付款形成對供應商的其他應收款
6111	1101	支付薪資
2111	1191	以供應商退款以外的方式沖轉溢付（備用）
1212	2141	工單吸收加工成本
6111	2141	補登應付薪資
\.


--
-- Data for Name: bom_edge; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.bom_edge (parent_item, child_item, qty, scrap_rate, eff_from, seq) FROM stdin;
FG-PANEL-40	SA-LED-MOD	1	0	2026-01-01	10
FG-PANEL-40	SA-DRV	1	0	2026-01-01	20
FG-PANEL-40	RM-FRAME	1	0	2026-01-01	30
FG-PANEL-40	RM-DIFF	1	0.02	2026-01-01	40
FG-PANEL-40	RM-SCREW	1	0	2026-01-01	50
FG-PANEL-40	RM-BOX	1	0	2026-01-01	60
FG-HIGHBAY-150	SA-LED-MOD	2	0	2026-01-01	10
FG-HIGHBAY-150	SA-DRV	1	0	2026-01-01	20
FG-HIGHBAY-150	RM-HOUSING	1	0	2026-01-01	30
FG-HIGHBAY-150	RM-LENS	1	0.01	2026-01-01	40
FG-HIGHBAY-150	RM-SCREW	1	0	2026-01-01	50
FG-HIGHBAY-150	RM-BOX	1	0	2026-01-01	60
SA-LED-MOD	RM-LED	30	0.03	2026-01-01	10
SA-LED-MOD	RM-PCB	1	0	2026-01-01	20
SA-LED-MOD	RM-PASTE	0.01	0	2026-01-01	30
SA-DRV	RM-IC	1	0	2026-01-01	10
SA-DRV	RM-CAP	4	0.02	2026-01-01	20
SA-DRV	RM-PCB-D	1	0	2026-01-01	30
\.


--
-- Data for Name: calendar_day; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.calendar_day (day, week_code, is_weekend, is_holiday, holiday_name) FROM stdin;
2026-09-28	2026-W40	f	f	\N
2026-09-29	2026-W40	f	f	\N
2026-09-30	2026-W40	f	f	\N
2026-10-01	2026-W40	f	f	\N
2026-10-02	2026-W40	f	f	\N
2026-10-03	2026-W40	t	f	\N
2026-10-04	2026-W40	t	f	\N
2026-10-05	2026-W41	f	f	\N
2026-10-06	2026-W41	f	f	\N
2026-10-07	2026-W41	f	f	\N
2026-10-08	2026-W41	f	f	\N
2026-10-09	2026-W41	f	t	國慶日補假
2026-10-10	2026-W41	t	f	\N
2026-10-11	2026-W41	t	f	\N
2026-10-12	2026-W42	f	f	\N
2026-10-13	2026-W42	f	f	\N
2026-10-14	2026-W42	f	f	\N
2026-10-15	2026-W42	f	f	\N
2026-10-16	2026-W42	f	f	\N
2026-10-17	2026-W42	t	f	\N
2026-10-18	2026-W42	t	f	\N
2026-10-19	2026-W43	f	f	\N
2026-10-20	2026-W43	f	f	\N
2026-10-21	2026-W43	f	f	\N
2026-10-22	2026-W43	f	f	\N
2026-10-23	2026-W43	f	f	\N
2026-10-24	2026-W43	t	f	\N
2026-10-25	2026-W43	t	f	\N
2026-10-26	2026-W44	f	t	光復節補假
2026-10-27	2026-W44	f	f	\N
2026-10-28	2026-W44	f	f	\N
2026-10-29	2026-W44	f	f	\N
2026-10-30	2026-W44	f	f	\N
2026-10-31	2026-W44	t	f	\N
2026-11-01	2026-W44	t	f	\N
2026-11-02	2026-W45	f	f	\N
2026-11-03	2026-W45	f	f	\N
2026-11-04	2026-W45	f	f	\N
2026-11-05	2026-W45	f	f	\N
2026-11-06	2026-W45	f	f	\N
2026-11-07	2026-W45	t	f	\N
2026-11-08	2026-W45	t	f	\N
2026-11-09	2026-W46	f	f	\N
2026-11-10	2026-W46	f	f	\N
2026-11-11	2026-W46	f	f	\N
2026-11-12	2026-W46	f	f	\N
2026-11-13	2026-W46	f	f	\N
2026-11-14	2026-W46	t	f	\N
2026-11-15	2026-W46	t	f	\N
2026-11-16	2026-W47	f	f	\N
2026-11-17	2026-W47	f	f	\N
2026-11-18	2026-W47	f	f	\N
2026-11-19	2026-W47	f	f	\N
2026-11-20	2026-W47	f	f	\N
2026-11-21	2026-W47	t	f	\N
2026-11-22	2026-W47	t	f	\N
2026-11-23	2026-W48	f	f	\N
2026-11-24	2026-W48	f	f	\N
2026-11-25	2026-W48	f	f	\N
2026-11-26	2026-W48	f	f	\N
2026-11-27	2026-W48	f	f	\N
2026-11-28	2026-W48	t	f	\N
2026-11-29	2026-W48	t	f	\N
2026-11-30	2026-W49	f	f	\N
2026-12-01	2026-W49	f	f	\N
2026-12-02	2026-W49	f	f	\N
2026-12-03	2026-W49	f	f	\N
2026-12-04	2026-W49	f	f	\N
2026-12-05	2026-W49	t	f	\N
2026-12-06	2026-W49	t	f	\N
2026-12-07	2026-W50	f	f	\N
2026-12-08	2026-W50	f	f	\N
2026-12-09	2026-W50	f	f	\N
2026-12-10	2026-W50	f	f	\N
2026-12-11	2026-W50	f	f	\N
2026-12-12	2026-W50	t	f	\N
2026-12-13	2026-W50	t	f	\N
2026-12-14	2026-W51	f	f	\N
2026-12-15	2026-W51	f	f	\N
2026-12-16	2026-W51	f	f	\N
2026-12-17	2026-W51	f	f	\N
2026-12-18	2026-W51	f	f	\N
2026-12-19	2026-W51	t	f	\N
2026-12-20	2026-W51	t	f	\N
2026-12-21	2026-W52	f	f	\N
2026-12-22	2026-W52	f	f	\N
2026-12-23	2026-W52	f	f	\N
2026-12-24	2026-W52	f	f	\N
2026-12-25	2026-W52	f	f	\N
2026-12-26	2026-W52	t	f	\N
2026-12-27	2026-W52	t	f	\N
\.


--
-- Data for Name: company; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.company (company_id, name, currency, period_start, period_end, day_origin) FROM stdin;
QL	青嵐照明股份有限公司	TWD	2026-09-28	2026-12-27	2026-01-01
\.


--
-- Data for Name: customer; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.customer (customer_id, customer_name, payment_terms_days) FROM stdin;
C01	北辰電機行	30
C02	家亮燈飾有限公司	30
C03	大買家居通路	60
C04	東陽工程股份有限公司	45
C05	新光照明材料行	30
C06	富城水電工程行	30
C07	南方建材量販	60
C08	和順機電有限公司	45
\.


--
-- Data for Name: employee; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.employee (employee_id, employee_name, department, bank_account, address_norm, phone_norm) FROM stdin;
E01	林志明	採購	101-111-000001	台中市北屯區崇德路二段100號	0422410001
E02	陳美玲	採購	101-111-000002	台中市西區美村路一段50號	0422410002
E03	黃俊傑	財務	101-111-000003	台中市南屯區文心路一段20號	0422410003
E04	張淑芬	財務	101-111-000004	台中市北區進化路300號	0422410004
E05	李建宏	倉管	101-111-000005	台中市大里區中興路二段8號	0422410005
E06	王雅婷	生管	101-111-000006	台中市西屯區河南路二段66號	0422410006
E07	吳宗翰	業務	101-111-000007	彰化縣彰化市中正路一段15號	0472410007
E08	蔡宜蓁	會計	101-111-000008	台中市東區復興路四段120號	0422410008
\.


--
-- Data for Name: item; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.item (item_id, item_name, kind_code, uom, lead_time_periods, order_type, lot_policy, fixed_qty, min_qty, multiple, safety_stock, std_material_cost, purchase_price, list_price, supplier_id, warehouse_id) FROM stdin;
FG-PANEL-40	LED 平板燈 40W	FG	台	1	WO	L4L	\N	\N	\N	20	0	\N	1250	\N	FG
FG-HIGHBAY-150	LED 天井燈 150W	FG	台	1	WO	L4L	\N	\N	\N	10	0	\N	3200	\N	FG
SA-LED-MOD	LED 光源模組	SA	片	1	WO	L4L	\N	\N	\N	50	0	\N	\N	\N	RM
SA-DRV	LED 驅動器	SA	個	1	WO	FOQ	100	\N	\N	30	0	\N	\N	\N	RM
RM-LED	LED 晶片 2835	RM	顆	1	PO	MOQ	\N	5000	1000	2000	6.5	6.5	\N	S01	RM
RM-PCB	鋁基板	RM	片	1	PO	L4L	\N	\N	\N	100	32	32	\N	S01	RM
RM-PASTE	錫膏	RM	公斤	2	PO	FOQ	10	\N	\N	2	1200	1200	\N	S02	RM
RM-IC	驅動 IC	RM	個	2	PO	L4L	\N	\N	\N	100	38	38	\N	S02	RM
RM-CAP	電解電容	RM	個	1	PO	MOQ	\N	1000	500	500	2.2	2.2	\N	S02	RM
RM-PCB-D	驅動電路板	RM	片	1	PO	L4L	\N	\N	\N	50	24	24	\N	S02	RM
RM-FRAME	平板燈鋁框	RM	個	1	PO	L4L	\N	\N	\N	40	85	85	\N	S03	RM
RM-DIFF	擴散板	RM	片	1	PO	L4L	\N	\N	\N	40	46	46	\N	S04	RM
RM-HOUSING	天井燈外殼	RM	個	2	PO	L4L	\N	\N	\N	20	260	260	\N	S03	RM
RM-LENS	天井燈透鏡	RM	片	1	PO	L4L	\N	\N	\N	20	95	95	\N	S04	RM
RM-SCREW	螺絲包	RM	包	1	PO	FOQ	500	\N	\N	200	3	3	\N	S05	RM
RM-BOX	包裝紙箱	RM	個	1	PO	MOQ	\N	200	50	100	14	14	\N	S06	RM
RM-DRV-OLD	舊款驅動器（已停用）	RM	個	1	PO	L4L	\N	\N	\N	0	150	150	\N	S02	RM
\.


--
-- Data for Name: item_kind; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.item_kind (kind_code, kind_name) FROM stdin;
FG	成品
SA	半成品
RM	原料
\.


--
-- Data for Name: opening_gl; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.opening_gl (acct_code, balance) FROM stdin;
1101	3000000
1211	160169.84
1213	64805.41
3101	3224975.25
\.


--
-- Data for Name: opening_stock; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.opening_stock (lot_id, item_id, warehouse_id, qty, received_date) FROM stdin;
LOT-OP-PANEL	FG-PANEL-40	FG	60	2026-09-10
LOT-OP-HB	FG-HIGHBAY-150	FG	25	2026-09-12
LOT-OP-MOD	SA-LED-MOD	RM	120	2026-09-15
LOT-OP-DRV	SA-DRV	RM	90	2026-09-15
LOT-OP-LED	RM-LED	RM	6000	2026-09-01
LOT-OP-PCB	RM-PCB	RM	300	2026-09-01
LOT-OP-PASTE	RM-PASTE	RM	6	2026-08-20
LOT-OP-IC	RM-IC	RM	250	2026-09-05
LOT-OP-CAP	RM-CAP	RM	1500	2026-09-05
LOT-OP-PCBD	RM-PCB-D	RM	200	2026-09-05
LOT-OP-FRAME	RM-FRAME	RM	120	2026-09-08
LOT-OP-DIFF	RM-DIFF	RM	100	2026-09-08
LOT-OP-HOUSE	RM-HOUSING	RM	60	2026-09-08
LOT-OP-LENS	RM-LENS	RM	40	2026-03-16
LOT-OP-SCREW	RM-SCREW	RM	800	2026-09-03
LOT-OP-BOX	RM-BOX	RM	300	2026-09-03
LOT-OP-DRVOLD	RM-DRV-OLD	RM	36	2026-03-16
\.


--
-- Data for Name: param; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.param (param_name, num_value, text_value, note) FROM stdin;
seed	20261001	\N	產生用固定種子
approval_threshold	20000	\N	付款簽核門檻（元）
dup_window_days	5	\N	重複付款比對天數
dup_amount_tol	0	\N	重複付款金額容許差（元）
struct_window_days	3	\N	拆單偵測視窗天數
struct_min_split	3	\N	拆單最少筆數
late_reversal_days	30	\N	遲延迴轉天數
min_cash_buffer	1500000	\N	最低現金水位
service_level	0.95	\N	補貨服務水準
monthly_payroll	420000	\N	每月薪資（元）
scrap_wo_item	\N	FG-PANEL-40	刻意報廢的工單成品
panel_scrap_qty	3	\N	該工單報廢數量
lens_overissue	0.06	\N	天井燈透鏡超領比例
\.


--
-- Data for Name: period_week; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.period_week (week_code, seq, week_start, week_end) FROM stdin;
2026-W40	1	2026-09-28	2026-10-04
2026-W41	2	2026-10-05	2026-10-11
2026-W42	3	2026-10-12	2026-10-18
2026-W43	4	2026-10-19	2026-10-25
2026-W44	5	2026-10-26	2026-11-01
2026-W45	6	2026-11-02	2026-11-08
2026-W46	7	2026-11-09	2026-11-15
2026-W47	8	2026-11-16	2026-11-22
2026-W48	9	2026-11-23	2026-11-29
2026-W49	10	2026-11-30	2026-12-06
2026-W50	11	2026-12-07	2026-12-13
2026-W51	12	2026-12-14	2026-12-20
2026-W52	13	2026-12-21	2026-12-27
\.


--
-- Data for Name: routing_op; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.routing_op (item_id, work_center, setup_hours, run_hours_per_unit, labor_rate, overhead_rate) FROM stdin;
SA-LED-MOD	WC-SMT	0.5	0.05	320	180
SA-DRV	WC-SMT	0.5	0.04	320	180
FG-PANEL-40	WC-ASSY	0.5	0.20	280	160
FG-HIGHBAY-150	WC-ASSY	0.5	0.35	280	160
\.


--
-- Data for Name: sales_order; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.sales_order (so_id, customer_id, order_date) FROM stdin;
SO-0001	C01	2026-09-14
SO-0002	C03	2026-09-14
SO-0003	C04	2026-09-14
SO-0004	C07	2026-09-14
SO-0005	C02	2026-09-21
SO-0006	C05	2026-09-21
SO-0007	C08	2026-09-21
SO-0008	C01	2026-09-28
SO-0009	C03	2026-09-28
SO-0010	C05	2026-09-28
SO-0011	C06	2026-09-28
SO-0012	C08	2026-09-28
SO-0013	C03	2026-10-05
SO-0014	C04	2026-10-05
SO-0015	C07	2026-10-05
SO-0016	C08	2026-10-05
SO-0017	C06	2026-10-12
SO-0018	C07	2026-10-12
SO-0019	C08	2026-10-12
SO-0020	C02	2026-10-19
SO-0021	C03	2026-10-19
SO-0022	C06	2026-10-19
SO-0023	C07	2026-10-19
SO-0024	C02	2026-10-26
SO-0025	C05	2026-10-26
SO-0026	C01	2026-11-02
SO-0027	C02	2026-11-02
SO-0028	C03	2026-11-02
SO-0029	C04	2026-11-02
SO-0030	C06	2026-11-02
SO-0031	C08	2026-11-02
SO-0032	C04	2026-11-09
SO-0033	C05	2026-11-09
SO-0034	C06	2026-11-09
SO-0035	C07	2026-11-09
SO-0036	C08	2026-11-09
SO-0037	C01	2026-11-16
SO-0038	C02	2026-11-16
SO-0039	C03	2026-11-16
SO-0040	C04	2026-11-16
SO-0041	C01	2026-11-23
SO-0042	C03	2026-11-23
SO-0043	C04	2026-11-23
SO-0044	C08	2026-11-23
SO-0045	C01	2026-11-30
SO-0046	C02	2026-11-30
SO-0047	C04	2026-11-30
SO-0048	C05	2026-11-30
SO-0049	C07	2026-11-30
SO-0050	C01	2026-12-07
SO-0051	C02	2026-12-07
SO-0052	C03	2026-12-07
SO-0053	C06	2026-12-07
SO-0054	C07	2026-12-07
SO-0055	C08	2026-12-07
\.


--
-- Data for Name: sales_order_line; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.sales_order_line (so_id, line_no, item_id, qty, unit_price, due_week) FROM stdin;
SO-0001	1	FG-PANEL-40	27	1250	2026-W40
SO-0002	1	FG-HIGHBAY-150	13	3200	2026-W40
SO-0003	1	FG-PANEL-40	21	1250	2026-W40
SO-0004	1	FG-PANEL-40	39	1250	2026-W40
SO-0005	1	FG-PANEL-40	35	1250	2026-W41
SO-0006	1	FG-PANEL-40	19	1250	2026-W41
SO-0007	1	FG-PANEL-40	15	1250	2026-W41
SO-0008	1	FG-PANEL-40	39	1250	2026-W42
SO-0009	1	FG-PANEL-40	40	1250	2026-W42
SO-0010	1	FG-PANEL-40	36	1250	2026-W42
SO-0011	1	FG-PANEL-40	16	1250	2026-W42
SO-0012	1	FG-HIGHBAY-150	6	3200	2026-W42
SO-0013	1	FG-PANEL-40	37	1250	2026-W43
SO-0014	1	FG-PANEL-40	40	1250	2026-W43
SO-0015	1	FG-PANEL-40	31	1250	2026-W43
SO-0016	1	FG-PANEL-40	17	1250	2026-W43
SO-0017	1	FG-HIGHBAY-150	10	3200	2026-W44
SO-0018	1	FG-HIGHBAY-150	13	3200	2026-W44
SO-0019	1	FG-HIGHBAY-150	13	3200	2026-W44
SO-0020	1	FG-PANEL-40	40	1250	2026-W45
SO-0021	1	FG-PANEL-40	33	1250	2026-W45
SO-0022	1	FG-PANEL-40	28	1250	2026-W45
SO-0023	1	FG-HIGHBAY-150	7	3200	2026-W45
SO-0024	1	FG-HIGHBAY-150	10	3200	2026-W46
SO-0025	1	FG-PANEL-40	32	1250	2026-W46
SO-0026	1	FG-PANEL-40	24	1250	2026-W47
SO-0027	1	FG-PANEL-40	18	1250	2026-W47
SO-0028	1	FG-HIGHBAY-150	15	3200	2026-W47
SO-0029	1	FG-PANEL-40	22	1250	2026-W47
SO-0030	1	FG-PANEL-40	28	1250	2026-W47
SO-0031	1	FG-PANEL-40	40	1250	2026-W47
SO-0032	1	FG-PANEL-40	34	1250	2026-W48
SO-0033	1	FG-HIGHBAY-150	12	3200	2026-W48
SO-0034	1	FG-PANEL-40	34	1250	2026-W48
SO-0035	1	FG-PANEL-40	29	1250	2026-W48
SO-0036	1	FG-PANEL-40	33	1250	2026-W48
SO-0037	1	FG-PANEL-40	21	1250	2026-W49
SO-0038	1	FG-HIGHBAY-150	9	3200	2026-W49
SO-0039	1	FG-PANEL-40	18	1250	2026-W49
SO-0040	1	FG-PANEL-40	15	1250	2026-W49
SO-0041	1	FG-PANEL-40	37	1250	2026-W50
SO-0042	1	FG-PANEL-40	38	1250	2026-W50
SO-0043	1	FG-PANEL-40	25	1250	2026-W50
SO-0044	1	FG-HIGHBAY-150	12	3200	2026-W50
SO-0045	1	FG-HIGHBAY-150	7	3200	2026-W51
SO-0046	1	FG-PANEL-40	34	1250	2026-W51
SO-0047	1	FG-HIGHBAY-150	14	3200	2026-W51
SO-0048	1	FG-PANEL-40	29	1250	2026-W51
SO-0049	1	FG-PANEL-40	31	1250	2026-W51
SO-0050	1	FG-PANEL-40	33	1250	2026-W52
SO-0051	1	FG-PANEL-40	39	1250	2026-W52
SO-0052	1	FG-PANEL-40	21	1250	2026-W52
SO-0053	1	FG-PANEL-40	39	1250	2026-W52
SO-0054	1	FG-PANEL-40	25	1250	2026-W52
SO-0055	1	FG-HIGHBAY-150	9	3200	2026-W52
SO-0001	2	FG-HIGHBAY-150	7	3200	2026-W40
SO-0007	2	FG-HIGHBAY-150	7	3200	2026-W41
SO-0009	2	FG-HIGHBAY-150	6	3200	2026-W42
SO-0015	2	FG-HIGHBAY-150	5	3200	2026-W43
SO-0016	2	FG-HIGHBAY-150	9	3200	2026-W43
SO-0020	2	FG-HIGHBAY-150	9	3200	2026-W45
SO-0024	2	FG-PANEL-40	20	1250	2026-W46
SO-0025	2	FG-HIGHBAY-150	5	3200	2026-W46
SO-0027	2	FG-HIGHBAY-150	5	3200	2026-W47
SO-0030	2	FG-HIGHBAY-150	9	3200	2026-W47
SO-0032	2	FG-HIGHBAY-150	6	3200	2026-W48
SO-0034	2	FG-HIGHBAY-150	6	3200	2026-W48
SO-0039	2	FG-HIGHBAY-150	5	3200	2026-W49
SO-0040	2	FG-HIGHBAY-150	5	3200	2026-W49
SO-0052	2	FG-HIGHBAY-150	6	3200	2026-W52
SO-0055	2	FG-PANEL-40	12	1250	2026-W52
\.


--
-- Data for Name: stock_move_kind; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.stock_move_kind (kind_code, kind_name, sign) FROM stdin;
OPEN	期初	1
GR	採購入庫	1
ISSUE	生產領料	-1
PROD	完工入庫	1
SHIP	銷售出貨	-1
\.


--
-- Data for Name: supplier; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.supplier (supplier_id, supplier_name, payment_terms_days, bank_account, address_norm, phone_norm, tax_id) FROM stdin;
S01	晶耀光電有限公司	30	012-345-678901	台中市西屯區工業區一路12號	0423511001	24567891
S02	宏基電子股份有限公司	30	023-456-789012	新北市中和區建一路88號	0222461002	53219876
S03	大昌鋁業有限公司	45	034-567-890123	彰化縣鹿港鎮彰濱工業區	0478121003	86123457
S04	永光光學有限公司	30	045-678-901234	台南市安南區工業二路5號	0626511004	27894561
S05	合興五金有限公司	30	056-789-012345	台中市太平區永豐路210號	0422751005	28456712
S06	順發包裝材料有限公司	30	101-111-000004	台中市北區進化路300號	0423381006	54781236
\.


--
-- Data for Name: warehouse; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.warehouse (warehouse_id, wh_name) FROM stdin;
RM	原料倉
FG	成品倉
\.


--
-- Data for Name: work_center; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.work_center (work_center, wc_name) FROM stdin;
WC-SMT	SMT 貼片線
WC-ASSY	組裝線
WC-PACK	包裝線
\.


--
-- Data for Name: work_center_calendar; Type: TABLE DATA; Schema: demo_src; Owner: -
--

COPY demo_src.work_center_calendar (work_center, week_code, available_hours) FROM stdin;
WC-SMT	2026-W40	80
WC-ASSY	2026-W40	120
WC-PACK	2026-W40	120
WC-SMT	2026-W41	80
WC-ASSY	2026-W41	120
WC-PACK	2026-W41	120
WC-SMT	2026-W42	80
WC-ASSY	2026-W42	120
WC-PACK	2026-W42	120
WC-SMT	2026-W43	80
WC-ASSY	2026-W43	120
WC-PACK	2026-W43	120
WC-SMT	2026-W44	80
WC-ASSY	2026-W44	120
WC-PACK	2026-W44	120
WC-SMT	2026-W45	80
WC-ASSY	2026-W45	120
WC-PACK	2026-W45	120
WC-SMT	2026-W46	80
WC-ASSY	2026-W46	120
WC-PACK	2026-W46	120
WC-SMT	2026-W47	80
WC-ASSY	2026-W47	120
WC-PACK	2026-W47	120
WC-SMT	2026-W48	80
WC-ASSY	2026-W48	120
WC-PACK	2026-W48	120
WC-SMT	2026-W49	80
WC-ASSY	2026-W49	120
WC-PACK	2026-W49	120
WC-SMT	2026-W50	80
WC-ASSY	2026-W50	120
WC-PACK	2026-W50	120
WC-SMT	2026-W51	80
WC-ASSY	2026-W51	120
WC-PACK	2026-W51	120
WC-SMT	2026-W52	80
WC-ASSY	2026-W52	120
WC-PACK	2026-W52	120
\.


--
-- Data for Name: anomaly_truth; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.anomaly_truth (case_id, case_name, detector, target_table, target_id, note) FROM stdin;
\.


--
-- Data for Name: cash_move; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.cash_move (cash_id, move_date, amount_signed, source_kind, source_id) FROM stdin;
PAY-S04-1202	2026-12-02	-3879.09	payment	PAY-S04-1202
PAY-S02-1223	2026-12-23	-6200.00	payment	PAY-S02-1223
PAY-S01-1104	2026-11-04	-38896.00	payment	PAY-S01-1104
PAY-S03-1126	2026-11-26	-10625.00	payment	PAY-S03-1126
PAY-S02-1028	2026-10-28	-11500.00	payment	PAY-S02-1028
PAY-S04-1104	2026-11-04	-6549.32	payment	PAY-S04-1104
PAY-S01-1111	2026-11-11	-2304.00	payment	PAY-S01-1111
PAY-S01-1118	2026-11-18	-38256.00	payment	PAY-S01-1118
PAY-S04-1223	2026-12-23	-4356.73	payment	PAY-S04-1223
PAY-S04-1125	2026-11-25	-6274.12	payment	PAY-S04-1125
PAY-S02-1104	2026-11-04	-6200.00	payment	PAY-S02-1104
PAY-S01-1028	2026-10-28	-34800.00	payment	PAY-S01-1028
PAY-S04-1209	2026-12-09	-8975.99	payment	PAY-S04-1209
PAY-S05-1202	2026-12-02	-1500.00	payment	PAY-S05-1202
PAY-S03-1224	2026-12-24	-18760.00	payment	PAY-S03-1224
PAY-S04-1216	2026-12-16	-8402.40	payment	PAY-S04-1216
PAY-S04-1028	2026-10-28	-2682.72	payment	PAY-S04-1028
PAY-S04-1118	2026-11-18	-3454.20	payment	PAY-S04-1118
PAY-S03-1112	2026-11-12	-3060.00	payment	PAY-S03-1112
PAY-S01-1223	2026-12-23	-3968.00	payment	PAY-S01-1223
PAY-S03-1217	2026-12-17	-8320.00	payment	PAY-S03-1217
PAY-S04-1111	2026-11-11	-7208.30	payment	PAY-S04-1111
PAY-S06-1104	2026-11-04	-2800.00	payment	PAY-S06-1104
PAY-S02-1111	2026-11-11	-12000.00	payment	PAY-S02-1111
PAY-S06-1202	2026-12-02	-2800.00	payment	PAY-S06-1202
PAY-S02-1209	2026-12-09	-6200.00	payment	PAY-S02-1209
PAY-S03-1203	2026-12-03	-8840.00	payment	PAY-S03-1203
PAY-S03-1119	2026-11-19	-11135.00	payment	PAY-S03-1119
PAY-S01-1202	2026-12-02	-40080.00	payment	PAY-S01-1202
PAY-S06-1216	2026-12-16	-2800.00	payment	PAY-S06-1216
PAY-S06-1111	2026-11-11	-2800.00	payment	PAY-S06-1111
PAY-S02-1202	2026-12-02	-14600.00	payment	PAY-S02-1202
PAY-S03-1210	2026-12-10	-12745.00	payment	PAY-S03-1210
PAY-S01-1216	2026-12-16	-36944.00	payment	PAY-S01-1216
PAY-S01-1209	2026-12-09	-39696.00	payment	PAY-S01-1209
PAY-S02-1118	2026-11-18	-14600.00	payment	PAY-S02-1118
PAY-S02-1216	2026-12-16	-8400.00	payment	PAY-S02-1216
PAY-S06-1223	2026-12-23	-2800.00	payment	PAY-S06-1223
PAY-S01-1124-A	2026-11-24	-12624	payment	PAY-S01-1124-A
PAY-S01-1125-B	2026-11-25	-12100	payment	PAY-S01-1125-B
PAY-S01-1126-C	2026-11-26	-11900	payment	PAY-S01-1126-C
PAY-S03-1214-DUP	2026-12-14	-12745.00	payment	PAY-S03-1214-DUP
RC-AR-SO-0001	2026-11-02	56150.00	receipt	RC-AR-SO-0001
RC-AR-SO-0002	2026-12-01	41600.00	receipt	RC-AR-SO-0002
RC-AR-SO-0003	2026-11-16	26250.00	receipt	RC-AR-SO-0003
RC-AR-SO-0004	2026-12-01	48750.00	receipt	RC-AR-SO-0004
RC-AR-SO-0005	2026-11-09	43750.00	receipt	RC-AR-SO-0005
RC-AR-SO-0006	2026-11-09	23750.00	receipt	RC-AR-SO-0006
RC-AR-SO-0007	2026-11-23	41150.00	receipt	RC-AR-SO-0007
RC-AR-SO-0008	2026-11-16	48750.00	receipt	RC-AR-SO-0008
RC-AR-SO-0009	2026-12-15	69200.00	receipt	RC-AR-SO-0009
RC-AR-SO-0010	2026-11-16	45000.00	receipt	RC-AR-SO-0010
RC-AR-SO-0011	2026-11-16	20000.00	receipt	RC-AR-SO-0011
RC-AR-SO-0012	2026-11-30	19200.00	receipt	RC-AR-SO-0012
RC-AR-SO-0013	2026-12-22	46250.00	receipt	RC-AR-SO-0013
RC-AR-SO-0014	2026-12-07	50000.00	receipt	RC-AR-SO-0014
RC-AR-SO-0015	2026-12-22	54750.00	receipt	RC-AR-SO-0015
RC-AR-SO-0016	2026-12-07	50050.00	receipt	RC-AR-SO-0016
RC-AR-SO-0017	2026-11-30	32000.00	receipt	RC-AR-SO-0017
RC-AR-SO-0019	2026-12-14	41600.00	receipt	RC-AR-SO-0019
RC-AR-SO-0020	2026-12-07	78800.00	receipt	RC-AR-SO-0020
RC-AR-SO-0022	2026-12-07	35000.00	receipt	RC-AR-SO-0022
RC-AR-SO-0024	2026-12-14	57000.00	receipt	RC-AR-SO-0024
RC-AR-SO-0025	2026-12-14	56000.00	receipt	RC-AR-SO-0025
RC-AR-SO-0026	2026-12-21	30000.00	receipt	RC-AR-SO-0026
RC-AR-SO-0027	2026-12-21	38500.00	receipt	RC-AR-SO-0027
RC-AR-SO-0030	2026-12-21	63800.00	receipt	RC-AR-SO-0030
SAL-10	2026-10-05	-420000	payroll	SAL-10
SAL-11	2026-11-05	-420000	payroll	SAL-11
SAL-12	2026-12-04	-420000	payroll	SAL-12
\.


--
-- Data for Name: customer_invoice; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.customer_invoice (ar_inv_id, customer_id, ship_id, invoice_date, amount, due_date) FROM stdin;
AR-SO-0001	C01	SH-SO-0001	2026-10-02	56150.00	2026-11-01
AR-SO-0002	C03	SH-SO-0002	2026-10-02	41600.00	2026-12-01
AR-SO-0003	C04	SH-SO-0003	2026-10-02	26250.00	2026-11-16
AR-SO-0004	C07	SH-SO-0004	2026-10-02	48750.00	2026-12-01
AR-SO-0008	C01	SH-SO-0008	2026-10-16	48750.00	2026-11-15
AR-SO-0009	C03	SH-SO-0009	2026-10-16	69200.00	2026-12-15
AR-SO-0010	C05	SH-SO-0010	2026-10-16	45000.00	2026-11-15
AR-SO-0011	C06	SH-SO-0011	2026-10-16	20000.00	2026-11-15
AR-SO-0012	C08	SH-SO-0012	2026-10-16	19200.00	2026-11-30
AR-SO-0013	C03	SH-SO-0013	2026-10-23	46250.00	2026-12-22
AR-SO-0014	C04	SH-SO-0014	2026-10-23	50000.00	2026-12-07
AR-SO-0015	C07	SH-SO-0015	2026-10-23	54750.00	2026-12-22
AR-SO-0016	C08	SH-SO-0016	2026-10-23	50050.00	2026-12-07
AR-SO-0017	C06	SH-SO-0017	2026-10-30	32000.00	2026-11-29
AR-SO-0018	C07	SH-SO-0018	2026-10-30	41600.00	2026-12-29
AR-SO-0019	C08	SH-SO-0019	2026-10-30	41600.00	2026-12-14
AR-SO-0020	C02	SH-SO-0020	2026-11-06	78800.00	2026-12-06
AR-SO-0021	C03	SH-SO-0021	2026-11-06	41250.00	2027-01-05
AR-SO-0022	C06	SH-SO-0022	2026-11-06	35000.00	2026-12-06
AR-SO-0023	C07	SH-SO-0023	2026-11-06	22400.00	2027-01-05
AR-SO-0024	C02	SH-SO-0024	2026-11-13	57000.00	2026-12-13
AR-SO-0025	C05	SH-SO-0025	2026-11-13	56000.00	2026-12-13
AR-SO-0026	C01	SH-SO-0026	2026-11-20	30000.00	2026-12-20
AR-SO-0027	C02	SH-SO-0027	2026-11-20	38500.00	2026-12-20
AR-SO-0028	C03	SH-SO-0028	2026-11-20	48000.00	2027-01-19
AR-SO-0029	C04	SH-SO-0029	2026-11-20	27500.00	2027-01-04
AR-SO-0030	C06	SH-SO-0030	2026-11-20	63800.00	2026-12-20
AR-SO-0031	C08	SH-SO-0031	2026-11-20	50000.00	2027-01-04
AR-SO-0032	C04	SH-SO-0032	2026-11-27	61700.00	2027-01-11
AR-SO-0033	C05	SH-SO-0033	2026-11-27	38400.00	2026-12-27
AR-SO-0034	C06	SH-SO-0034	2026-11-27	61700.00	2026-12-27
AR-SO-0035	C07	SH-SO-0035	2026-11-27	36250.00	2027-01-26
AR-SO-0036	C08	SH-SO-0036	2026-11-27	41250.00	2027-01-11
AR-SO-0037	C01	SH-SO-0037	2026-12-04	26250.00	2027-01-03
AR-SO-0038	C02	SH-SO-0038	2026-12-04	28800.00	2027-01-03
AR-SO-0039	C03	SH-SO-0039	2026-12-04	38500.00	2027-02-02
AR-SO-0040	C04	SH-SO-0040	2026-12-04	34750.00	2027-01-18
AR-SO-0041	C01	SH-SO-0041	2026-12-11	46250.00	2027-01-10
AR-SO-0042	C03	SH-SO-0042	2026-12-11	47500.00	2027-02-09
AR-SO-0043	C04	SH-SO-0043	2026-12-11	31250.00	2027-01-25
AR-SO-0044	C08	SH-SO-0044	2026-12-11	38400.00	2027-01-25
AR-SO-0045	C01	SH-SO-0045	2026-12-18	22400.00	2027-01-17
AR-SO-0046	C02	SH-SO-0046	2026-12-18	42500.00	2027-01-17
AR-SO-0047	C04	SH-SO-0047	2026-12-18	44800.00	2027-02-01
AR-SO-0048	C05	SH-SO-0048	2026-12-18	36250.00	2027-01-17
AR-SO-0049	C07	SH-SO-0049	2026-12-18	38750.00	2027-02-16
AR-SO-0050	C01	SH-SO-0050	2026-12-25	41250.00	2027-01-24
AR-SO-0051	C02	SH-SO-0051	2026-12-25	48750.00	2027-01-24
AR-SO-0052	C03	SH-SO-0052	2026-12-25	45450.00	2027-02-23
AR-SO-0053	C06	SH-SO-0053	2026-12-25	48750.00	2027-01-24
AR-SO-0054	C07	SH-SO-0054	2026-12-25	31250.00	2027-02-23
AR-SO-0055	C08	SH-SO-0055	2026-12-25	43800.00	2027-02-08
AR-SO-0005	C02	SH-SO-0005	2026-10-08	43750.00	2026-11-07
AR-SO-0006	C05	SH-SO-0006	2026-10-08	23750.00	2026-11-07
AR-SO-0007	C08	SH-SO-0007	2026-10-08	41150.00	2026-11-22
\.


--
-- Data for Name: ext_result; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.ext_result (result_name, extension, function_name, ext_version, result) FROM stdin;
kw_validate_bom	kuanwei	kw_validate_bom	0.2.0	{"valid": true, "cycles": [], "edge_count": 18, "leaf_items": ["RM-BOX", "RM-CAP", "RM-DIFF", "RM-FRAME", "RM-HOUSING", "RM-IC", "RM-LED", "RM-LENS", "RM-PASTE", "RM-PCB", "RM-PCB-D", "RM-SCREW"], "node_count": 16, "root_items": ["FG-HIGHBAY-150", "FG-PANEL-40"], "invalid_edges": [], "duplicate_edges": []}
kw_cost_rollup	kuanwei	kw_cost_rollup	0.2.0	{"as_of": "2026-09-28", "items": {"RM-IC": {"llc": 2, "item": "RM-IC", "this_level": {"labor": 0, "material": 38, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 38, "overhead": 0, "subcontract": 0}, "total_unit_cost": 38}, "RM-BOX": {"llc": 1, "item": "RM-BOX", "this_level": {"labor": 0, "material": 14, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 14, "overhead": 0, "subcontract": 0}, "total_unit_cost": 14}, "RM-CAP": {"llc": 2, "item": "RM-CAP", "this_level": {"labor": 0, "material": 2.2, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 2.2, "overhead": 0, "subcontract": 0}, "total_unit_cost": 2.2}, "RM-LED": {"llc": 2, "item": "RM-LED", "this_level": {"labor": 0, "material": 6.5, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 6.5, "overhead": 0, "subcontract": 0}, "total_unit_cost": 6.5}, "RM-PCB": {"llc": 2, "item": "RM-PCB", "this_level": {"labor": 0, "material": 32, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 32, "overhead": 0, "subcontract": 0}, "total_unit_cost": 32}, "SA-DRV": {"llc": 1, "item": "SA-DRV", "this_level": {"labor": 12.8, "material": 0, "overhead": 7.2, "subcontract": 0}, "lower_level": {"labor": 0, "material": 70.976, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 12.8, "material": 70.976, "overhead": 7.2, "subcontract": 0}, "total_unit_cost": 90.976}, "RM-DIFF": {"llc": 1, "item": "RM-DIFF", "this_level": {"labor": 0, "material": 46, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 46, "overhead": 0, "subcontract": 0}, "total_unit_cost": 46}, "RM-LENS": {"llc": 1, "item": "RM-LENS", "this_level": {"labor": 0, "material": 95, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 95, "overhead": 0, "subcontract": 0}, "total_unit_cost": 95}, "RM-FRAME": {"llc": 1, "item": "RM-FRAME", "this_level": {"labor": 0, "material": 85, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 85, "overhead": 0, "subcontract": 0}, "total_unit_cost": 85}, "RM-PASTE": {"llc": 2, "item": "RM-PASTE", "this_level": {"labor": 0, "material": 1200, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 1200, "overhead": 0, "subcontract": 0}, "total_unit_cost": 1200}, "RM-PCB-D": {"llc": 2, "item": "RM-PCB-D", "this_level": {"labor": 0, "material": 24, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 24, "overhead": 0, "subcontract": 0}, "total_unit_cost": 24}, "RM-SCREW": {"llc": 1, "item": "RM-SCREW", "this_level": {"labor": 0, "material": 3, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 3, "overhead": 0, "subcontract": 0}, "total_unit_cost": 3}, "RM-DRV-OLD": {"llc": 3, "item": "RM-DRV-OLD", "this_level": {"labor": 0, "material": 150, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 150, "overhead": 0, "subcontract": 0}, "total_unit_cost": 150}, "RM-HOUSING": {"llc": 1, "item": "RM-HOUSING", "this_level": {"labor": 0, "material": 260, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 260, "overhead": 0, "subcontract": 0}, "total_unit_cost": 260}, "SA-LED-MOD": {"llc": 1, "item": "SA-LED-MOD", "this_level": {"labor": 16, "material": 0, "overhead": 9, "subcontract": 0}, "lower_level": {"labor": 0, "material": 244.85, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 16, "material": 244.85, "overhead": 9, "subcontract": 0}, "total_unit_cost": 269.85}, "FG-PANEL-40": {"llc": 0, "item": "FG-PANEL-40", "this_level": {"labor": 56, "material": 0, "overhead": 32, "subcontract": 0}, "lower_level": {"labor": 28.8, "material": 464.746, "overhead": 16.2, "subcontract": 0}, "total_buckets": {"labor": 84.8, "material": 464.746, "overhead": 48.2, "subcontract": 0}, "total_unit_cost": 597.746}, "FG-HIGHBAY-150": {"llc": 0, "item": "FG-HIGHBAY-150", "this_level": {"labor": 98, "material": 0, "overhead": 56, "subcontract": 0}, "lower_level": {"labor": 44.8, "material": 933.626, "overhead": 25.2, "subcontract": 0}, "total_buckets": {"labor": 142.8, "material": 933.626, "overhead": 81.2, "subcontract": 0}, "total_unit_cost": 1157.626}}, "item_count": 17, "scrap_mode": "additive"}
kw_mrp_net	kuanwei	kw_mrp_net	0.2.0	{"periods": ["2026-W40", "2026-W41", "2026-W42", "2026-W43", "2026-W44", "2026-W45", "2026-W46", "2026-W47", "2026-W48", "2026-W49", "2026-W50", "2026-W51", "2026-W52"], "item_count": 17, "item_plans": [{"llc": 0, "item": "FG-HIGHBAY-150", "periods": [{"period": "2026-W40", "net_req": 5, "gross_req": 20, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 5, "planned_order_release": 12}, {"period": "2026-W41", "net_req": 7, "gross_req": 7, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 7, "planned_order_release": 12}, {"period": "2026-W42", "net_req": 12, "gross_req": 12, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 12, "planned_order_release": 14}, {"period": "2026-W43", "net_req": 14, "gross_req": 14, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 14, "planned_order_release": 36}, {"period": "2026-W44", "net_req": 36, "gross_req": 36, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 36, "planned_order_release": 16}, {"period": "2026-W45", "net_req": 16, "gross_req": 16, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 16, "planned_order_release": 15}, {"period": "2026-W46", "net_req": 15, "gross_req": 15, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 29}, {"period": "2026-W47", "net_req": 29, "gross_req": 29, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 29, "planned_order_release": 24}, {"period": "2026-W48", "net_req": 24, "gross_req": 24, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 24, "planned_order_release": 19}, {"period": "2026-W49", "net_req": 19, "gross_req": 19, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 19, "planned_order_release": 12}, {"period": "2026-W50", "net_req": 12, "gross_req": 12, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 12, "planned_order_release": 21}, {"period": "2026-W51", "net_req": 21, "gross_req": 21, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 21, "planned_order_release": 15}, {"period": "2026-W52", "net_req": 15, "gross_req": 15, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "WO", "safety_stock": 10, "initial_on_hand": 25, "lead_time_periods": 1}, {"llc": 0, "item": "FG-PANEL-40", "periods": [{"period": "2026-W40", "net_req": 47, "gross_req": 87, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 47, "planned_order_release": 116}, {"period": "2026-W41", "net_req": 69, "gross_req": 69, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 69, "planned_order_release": 131}, {"period": "2026-W42", "net_req": 131, "gross_req": 131, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 131, "planned_order_release": 125}, {"period": "2026-W43", "net_req": 125, "gross_req": 125, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 125, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 101}, {"period": "2026-W45", "net_req": 101, "gross_req": 101, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 101, "planned_order_release": 52}, {"period": "2026-W46", "net_req": 52, "gross_req": 52, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 52, "planned_order_release": 132}, {"period": "2026-W47", "net_req": 132, "gross_req": 132, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 132, "planned_order_release": 130}, {"period": "2026-W48", "net_req": 130, "gross_req": 130, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 130, "planned_order_release": 54}, {"period": "2026-W49", "net_req": 54, "gross_req": 54, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 54, "planned_order_release": 100}, {"period": "2026-W50", "net_req": 100, "gross_req": 100, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 94}, {"period": "2026-W51", "net_req": 94, "gross_req": 94, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 94, "planned_order_release": 169}, {"period": "2026-W52", "net_req": 169, "gross_req": 169, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 169, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "WO", "safety_stock": 20, "initial_on_hand": 60, "lead_time_periods": 1}, {"llc": 0, "item": "RM-DRV-OLD", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W41", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W45", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W47", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W49", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 0, "initial_on_hand": 36, "lead_time_periods": 1}, {"llc": 1, "item": "RM-BOX", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 128, "projected_on_hand": 172, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W41", "net_req": 71, "gross_req": 143, "projected_on_hand": 229, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W42", "net_req": 10, "gross_req": 139, "projected_on_hand": 290, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 36, "projected_on_hand": 254, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 117, "projected_on_hand": 137, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W45", "net_req": 30, "gross_req": 67, "projected_on_hand": 270, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 161, "projected_on_hand": 109, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W47", "net_req": 145, "gross_req": 154, "projected_on_hand": 155, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W48", "net_req": 18, "gross_req": 73, "projected_on_hand": 282, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W49", "net_req": 0, "gross_req": 112, "projected_on_hand": 170, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W50", "net_req": 45, "gross_req": 115, "projected_on_hand": 255, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W51", "net_req": 29, "gross_req": 184, "projected_on_hand": 271, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 271, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "MOQ", "order_type": "PO", "safety_stock": 100, "initial_on_hand": 300, "lead_time_periods": 1}, {"llc": 1, "item": "RM-DIFF", "periods": [{"period": "2026-W40", "net_req": 58.32, "gross_req": 118.32, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 58.32, "planned_order_release": 191.94}, {"period": "2026-W41", "net_req": 133.62, "gross_req": 133.62, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 133.62, "planned_order_release": 127.5}, {"period": "2026-W42", "net_req": 127.5, "gross_req": 127.5, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 127.5, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 103.02}, {"period": "2026-W44", "net_req": 103.02, "gross_req": 103.02, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 103.02, "planned_order_release": 53.04}, {"period": "2026-W45", "net_req": 53.04, "gross_req": 53.04, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 53.04, "planned_order_release": 134.64}, {"period": "2026-W46", "net_req": 134.64, "gross_req": 134.64, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 134.64, "planned_order_release": 132.6}, {"period": "2026-W47", "net_req": 132.6, "gross_req": 132.6, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 132.6, "planned_order_release": 55.08}, {"period": "2026-W48", "net_req": 55.08, "gross_req": 55.08, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 55.08, "planned_order_release": 102}, {"period": "2026-W49", "net_req": 102, "gross_req": 102, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 102, "planned_order_release": 95.88}, {"period": "2026-W50", "net_req": 95.88, "gross_req": 95.88, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 95.88, "planned_order_release": 172.38}, {"period": "2026-W51", "net_req": 172.38, "gross_req": 172.38, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 172.38, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 40, "initial_on_hand": 100, "lead_time_periods": 1}, {"llc": 1, "item": "RM-FRAME", "periods": [{"period": "2026-W40", "net_req": 36, "gross_req": 116, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 36, "planned_order_release": 167}, {"period": "2026-W41", "net_req": 131, "gross_req": 131, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 131, "planned_order_release": 125}, {"period": "2026-W42", "net_req": 125, "gross_req": 125, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 125, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 101}, {"period": "2026-W44", "net_req": 101, "gross_req": 101, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 101, "planned_order_release": 52}, {"period": "2026-W45", "net_req": 52, "gross_req": 52, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 52, "planned_order_release": 132}, {"period": "2026-W46", "net_req": 132, "gross_req": 132, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 132, "planned_order_release": 130}, {"period": "2026-W47", "net_req": 130, "gross_req": 130, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 130, "planned_order_release": 54}, {"period": "2026-W48", "net_req": 54, "gross_req": 54, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 54, "planned_order_release": 100}, {"period": "2026-W49", "net_req": 100, "gross_req": 100, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 94}, {"period": "2026-W50", "net_req": 94, "gross_req": 94, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 94, "planned_order_release": 169}, {"period": "2026-W51", "net_req": 169, "gross_req": 169, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 169, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 40, "initial_on_hand": 120, "lead_time_periods": 1}, {"llc": 1, "item": "RM-HOUSING", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 12, "projected_on_hand": 48, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W41", "net_req": 0, "gross_req": 12, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 34}, {"period": "2026-W42", "net_req": 0, "gross_req": 14, "projected_on_hand": 22, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 16}, {"period": "2026-W43", "net_req": 34, "gross_req": 36, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 34, "planned_order_release": 15}, {"period": "2026-W44", "net_req": 16, "gross_req": 16, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 16, "planned_order_release": 29}, {"period": "2026-W45", "net_req": 15, "gross_req": 15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 24}, {"period": "2026-W46", "net_req": 29, "gross_req": 29, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 29, "planned_order_release": 19}, {"period": "2026-W47", "net_req": 24, "gross_req": 24, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 24, "planned_order_release": 12}, {"period": "2026-W48", "net_req": 19, "gross_req": 19, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 19, "planned_order_release": 21}, {"period": "2026-W49", "net_req": 12, "gross_req": 12, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 12, "planned_order_release": 15}, {"period": "2026-W50", "net_req": 21, "gross_req": 21, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 21, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 15, "gross_req": 15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 20, "initial_on_hand": 60, "lead_time_periods": 2}, {"llc": 1, "item": "RM-LENS", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 12.12, "projected_on_hand": 27.88, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 4.24}, {"period": "2026-W41", "net_req": 4.24, "gross_req": 12.12, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 4.24, "planned_order_release": 14.14}, {"period": "2026-W42", "net_req": 14.14, "gross_req": 14.14, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 14.14, "planned_order_release": 36.36}, {"period": "2026-W43", "net_req": 36.36, "gross_req": 36.36, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 36.36, "planned_order_release": 16.16}, {"period": "2026-W44", "net_req": 16.16, "gross_req": 16.16, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 16.16, "planned_order_release": 15.15}, {"period": "2026-W45", "net_req": 15.15, "gross_req": 15.15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15.15, "planned_order_release": 29.29}, {"period": "2026-W46", "net_req": 29.29, "gross_req": 29.29, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 29.29, "planned_order_release": 24.24}, {"period": "2026-W47", "net_req": 24.24, "gross_req": 24.24, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 24.24, "planned_order_release": 19.19}, {"period": "2026-W48", "net_req": 19.19, "gross_req": 19.19, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 19.19, "planned_order_release": 12.12}, {"period": "2026-W49", "net_req": 12.12, "gross_req": 12.12, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 12.12, "planned_order_release": 21.21}, {"period": "2026-W50", "net_req": 21.21, "gross_req": 21.21, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 21.21, "planned_order_release": 15.15}, {"period": "2026-W51", "net_req": 15.15, "gross_req": 15.15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15.15, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 20, "initial_on_hand": 40, "lead_time_periods": 1}, {"llc": 1, "item": "RM-SCREW", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 128, "projected_on_hand": 672, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W41", "net_req": 0, "gross_req": 143, "projected_on_hand": 529, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 139, "projected_on_hand": 390, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 36, "projected_on_hand": 354, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 117, "projected_on_hand": 237, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 500}, {"period": "2026-W45", "net_req": 30, "gross_req": 67, "projected_on_hand": 670, "scheduled_receipts": 0, "planned_order_receipt": 500, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 161, "projected_on_hand": 509, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W47", "net_req": 0, "gross_req": 154, "projected_on_hand": 355, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 73, "projected_on_hand": 282, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 500}, {"period": "2026-W49", "net_req": 30, "gross_req": 112, "projected_on_hand": 670, "scheduled_receipts": 0, "planned_order_receipt": 500, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 0, "gross_req": 115, "projected_on_hand": 555, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 184, "projected_on_hand": 371, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 371, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "FOQ", "order_type": "PO", "safety_stock": 200, "initial_on_hand": 800, "lead_time_periods": 1}, {"llc": 1, "item": "SA-DRV", "periods": [{"period": "2026-W40", "net_req": 68, "gross_req": 128, "projected_on_hand": 62, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 300}, {"period": "2026-W41", "net_req": 111, "gross_req": 143, "projected_on_hand": 119, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W42", "net_req": 50, "gross_req": 139, "projected_on_hand": 80, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 36, "projected_on_hand": 44, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W44", "net_req": 103, "gross_req": 117, "projected_on_hand": 127, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W45", "net_req": 0, "gross_req": 67, "projected_on_hand": 60, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W46", "net_req": 131, "gross_req": 161, "projected_on_hand": 99, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W47", "net_req": 85, "gross_req": 154, "projected_on_hand": 45, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W48", "net_req": 58, "gross_req": 73, "projected_on_hand": 72, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W49", "net_req": 70, "gross_req": 112, "projected_on_hand": 60, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W50", "net_req": 85, "gross_req": 115, "projected_on_hand": 45, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W51", "net_req": 169, "gross_req": 184, "projected_on_hand": 61, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 61, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "FOQ", "order_type": "WO", "safety_stock": 30, "initial_on_hand": 90, "lead_time_periods": 1}, {"llc": 1, "item": "SA-LED-MOD", "periods": [{"period": "2026-W40", "net_req": 70, "gross_req": 140, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 70, "planned_order_release": 225}, {"period": "2026-W41", "net_req": 155, "gross_req": 155, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 155, "planned_order_release": 153}, {"period": "2026-W42", "net_req": 153, "gross_req": 153, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 153, "planned_order_release": 72}, {"period": "2026-W43", "net_req": 72, "gross_req": 72, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 72, "planned_order_release": 133}, {"period": "2026-W44", "net_req": 133, "gross_req": 133, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 133, "planned_order_release": 82}, {"period": "2026-W45", "net_req": 82, "gross_req": 82, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 82, "planned_order_release": 190}, {"period": "2026-W46", "net_req": 190, "gross_req": 190, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 190, "planned_order_release": 178}, {"period": "2026-W47", "net_req": 178, "gross_req": 178, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 178, "planned_order_release": 92}, {"period": "2026-W48", "net_req": 92, "gross_req": 92, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 92, "planned_order_release": 124}, {"period": "2026-W49", "net_req": 124, "gross_req": 124, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 124, "planned_order_release": 136}, {"period": "2026-W50", "net_req": 136, "gross_req": 136, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 136, "planned_order_release": 199}, {"period": "2026-W51", "net_req": 199, "gross_req": 199, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 199, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "WO", "safety_stock": 50, "initial_on_hand": 120, "lead_time_periods": 1}, {"llc": 2, "item": "RM-CAP", "periods": [{"period": "2026-W40", "net_req": 224, "gross_req": 1224, "projected_on_hand": 1276, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 1000}, {"period": "2026-W41", "net_req": 0, "gross_req": 408, "projected_on_hand": 868, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 868, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W43", "net_req": 448, "gross_req": 816, "projected_on_hand": 1052, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 1052, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W45", "net_req": 264, "gross_req": 816, "projected_on_hand": 1236, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 408, "projected_on_hand": 828, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W47", "net_req": 80, "gross_req": 408, "projected_on_hand": 1420, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 408, "projected_on_hand": 1012, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W49", "net_req": 0, "gross_req": 408, "projected_on_hand": 604, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W50", "net_req": 712, "gross_req": 816, "projected_on_hand": 788, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 788, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 788, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "MOQ", "order_type": "PO", "safety_stock": 500, "initial_on_hand": 1500, "lead_time_periods": 1}, {"llc": 2, "item": "RM-IC", "periods": [{"period": "2026-W40", "net_req": 150, "gross_req": 300, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 150, "planned_order_release": 250}, {"period": "2026-W41", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 200, "gross_req": 200, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 100}, {"period": "2026-W45", "net_req": 200, "gross_req": 200, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W46", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W47", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W48", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W49", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 200, "gross_req": 200, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 100, "initial_on_hand": 250, "lead_time_periods": 2}, {"llc": 2, "item": "RM-LED", "periods": [{"period": "2026-W40", "net_req": 2952.5, "gross_req": 6952.5, "projected_on_hand": 4047.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 10000}, {"period": "2026-W41", "net_req": 2680.2, "gross_req": 4727.7, "projected_on_hand": 4319.8, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 2224.8, "projected_on_hand": 2095, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 5000}, {"period": "2026-W43", "net_req": 4014.7, "gross_req": 4109.7, "projected_on_hand": 2985.3, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W44", "net_req": 1548.5, "gross_req": 2533.8, "projected_on_hand": 5451.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W45", "net_req": 2419.5, "gross_req": 5871, "projected_on_hand": 4580.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W46", "net_req": 2919.7, "gross_req": 5500.2, "projected_on_hand": 4080.3, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W47", "net_req": 762.5, "gross_req": 2842.8, "projected_on_hand": 6237.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 3831.6, "projected_on_hand": 2405.9, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 5000}, {"period": "2026-W49", "net_req": 3796.5, "gross_req": 4202.4, "projected_on_hand": 3203.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W50", "net_req": 4945.6, "gross_req": 6149.1, "projected_on_hand": 2054.4, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 2054.4, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 2054.4, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "MOQ", "order_type": "PO", "safety_stock": 2000, "initial_on_hand": 6000, "lead_time_periods": 1}, {"llc": 2, "item": "RM-PASTE", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 2.25, "projected_on_hand": 3.75, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 10}, {"period": "2026-W41", "net_req": 0, "gross_req": 1.53, "projected_on_hand": 2.22, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0.5, "gross_req": 0.72, "projected_on_hand": 11.5, "scheduled_receipts": 0, "planned_order_receipt": 10, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 1.33, "projected_on_hand": 10.17, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0.82, "projected_on_hand": 9.35, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W45", "net_req": 0, "gross_req": 1.9, "projected_on_hand": 7.45, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 1.78, "projected_on_hand": 5.67, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W47", "net_req": 0, "gross_req": 0.92, "projected_on_hand": 4.75, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 1.24, "projected_on_hand": 3.51, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 10}, {"period": "2026-W49", "net_req": 0, "gross_req": 1.36, "projected_on_hand": 2.15, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 1.84, "gross_req": 1.99, "projected_on_hand": 10.16, "scheduled_receipts": 0, "planned_order_receipt": 10, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 10.16, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 10.16, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "FOQ", "order_type": "PO", "safety_stock": 2, "initial_on_hand": 6, "lead_time_periods": 2}, {"llc": 2, "item": "RM-PCB", "periods": [{"period": "2026-W40", "net_req": 25, "gross_req": 225, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 25, "planned_order_release": 178}, {"period": "2026-W41", "net_req": 153, "gross_req": 153, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 153, "planned_order_release": 72}, {"period": "2026-W42", "net_req": 72, "gross_req": 72, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 72, "planned_order_release": 133}, {"period": "2026-W43", "net_req": 133, "gross_req": 133, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 133, "planned_order_release": 82}, {"period": "2026-W44", "net_req": 82, "gross_req": 82, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 82, "planned_order_release": 190}, {"period": "2026-W45", "net_req": 190, "gross_req": 190, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 190, "planned_order_release": 178}, {"period": "2026-W46", "net_req": 178, "gross_req": 178, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 178, "planned_order_release": 92}, {"period": "2026-W47", "net_req": 92, "gross_req": 92, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 92, "planned_order_release": 124}, {"period": "2026-W48", "net_req": 124, "gross_req": 124, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 124, "planned_order_release": 136}, {"period": "2026-W49", "net_req": 136, "gross_req": 136, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 136, "planned_order_release": 199}, {"period": "2026-W50", "net_req": 199, "gross_req": 199, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 199, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 100, "initial_on_hand": 300, "lead_time_periods": 1}, {"llc": 2, "item": "RM-PCB-D", "periods": [{"period": "2026-W40", "net_req": 150, "gross_req": 300, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 150, "planned_order_release": 250}, {"period": "2026-W41", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W43", "net_req": 200, "gross_req": 200, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W45", "net_req": 200, "gross_req": 200, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W46", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W47", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W48", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W49", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W50", "net_req": 200, "gross_req": 200, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 50, "initial_on_hand": 200, "lead_time_periods": 1}], "planned_orders": [{"qty": 5, "item": "FG-HIGHBAY-150", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 7, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 12, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 14, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W43", "order_type": "WO", "release_period": "2026-W42"}, {"qty": 36, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W44", "order_type": "WO", "release_period": "2026-W43"}, {"qty": 16, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W45", "order_type": "WO", "release_period": "2026-W44"}, {"qty": 15, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 29, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 24, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 19, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 12, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 21, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 15, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W52", "order_type": "WO", "release_period": "2026-W51"}, {"qty": 47, "item": "FG-PANEL-40", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 69, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 131, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 125, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W43", "order_type": "WO", "release_period": "2026-W42"}, {"qty": 101, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W45", "order_type": "WO", "release_period": "2026-W44"}, {"qty": 52, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 132, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 130, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 54, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 100, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 94, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 169, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W52", "order_type": "WO", "release_period": "2026-W51"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 58.32, "item": "RM-DIFF", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 133.62, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 127.5, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 103.02, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 53.04, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 134.64, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 132.6, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 55.08, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 102, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 95.88, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 172.38, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 36, "item": "RM-FRAME", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 131, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 125, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 101, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 52, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 132, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 130, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 54, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 100, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 94, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 169, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 34, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 16, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 15, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 29, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 24, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 19, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 12, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 21, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 15, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 4.24, "item": "RM-LENS", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 14.14, "item": "RM-LENS", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 36.36, "item": "RM-LENS", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 16.16, "item": "RM-LENS", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 15.15, "item": "RM-LENS", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 29.29, "item": "RM-LENS", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 24.24, "item": "RM-LENS", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 19.19, "item": "RM-LENS", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 12.12, "item": "RM-LENS", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 21.21, "item": "RM-LENS", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 15.15, "item": "RM-LENS", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 500, "item": "RM-SCREW", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 500, "item": "RM-SCREW", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 100, "item": "SA-DRV", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W44", "order_type": "WO", "release_period": "2026-W43"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 70, "item": "SA-LED-MOD", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 155, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 153, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 72, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W43", "order_type": "WO", "release_period": "2026-W42"}, {"qty": 133, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W44", "order_type": "WO", "release_period": "2026-W43"}, {"qty": 82, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W45", "order_type": "WO", "release_period": "2026-W44"}, {"qty": 190, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 178, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 92, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 124, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 136, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 199, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 1000, "item": "RM-CAP", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 150, "item": "RM-IC", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 100, "item": "RM-IC", "past_due": true, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 200, "item": "RM-IC", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 200, "item": "RM-IC", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 200, "item": "RM-IC", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 5000, "item": "RM-LED", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 10, "item": "RM-PASTE", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 10, "item": "RM-PASTE", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 25, "item": "RM-PCB", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 153, "item": "RM-PCB", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 72, "item": "RM-PCB", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 133, "item": "RM-PCB", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 82, "item": "RM-PCB", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 190, "item": "RM-PCB", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 178, "item": "RM-PCB", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 92, "item": "RM-PCB", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 124, "item": "RM-PCB", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 136, "item": "RM-PCB", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 199, "item": "RM-PCB", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 150, "item": "RM-PCB-D", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 200, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 200, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 200, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}], "planned_order_count": 143}
kw_manufacturing_variance:FG-PANEL-40	kuanwei	kw_manufacturing_variance	0.2.0	{"root": "FG-PANEL-40", "good_qty": 1204, "scrap_qty": 3, "total_ppv": 10695.9576, "components": [{"ppv": 0, "item": "RM-BOX", "actual_qty": 1207, "std_qty_good": 1204, "std_unit_cost": 14, "total_variance": 42, "usage_variance": 0, "yield_variance": 42, "actual_unit_cost": 14, "routing_variance": 0, "std_qty_total_output": 1207}, {"ppv": 0, "item": "RM-CAP", "actual_qty": 4814.514, "std_qty_good": 4912.32, "std_unit_cost": 2.2, "total_variance": -215.1732, "usage_variance": -242.1012, "yield_variance": 26.928, "actual_unit_cost": 2.2, "routing_variance": 0, "std_qty_total_output": 4924.56}, {"ppv": 0, "item": "RM-DIFF", "actual_qty": 1231.14, "std_qty_good": 1228.08, "std_unit_cost": 46, "total_variance": 140.76, "usage_variance": 0, "yield_variance": 140.76, "actual_unit_cost": 46, "routing_variance": 0, "std_qty_total_output": 1231.14}, {"ppv": 0, "item": "RM-FRAME", "actual_qty": 1207, "std_qty_good": 1204, "std_unit_cost": 85, "total_variance": 255, "usage_variance": 0, "yield_variance": 255, "actual_unit_cost": 85, "routing_variance": 0, "std_qty_total_output": 1207}, {"ppv": 0, "item": "RM-IC", "actual_qty": 1180.0279, "std_qty_good": 1204, "std_unit_cost": 38, "total_variance": -910.9398, "usage_variance": -1024.9398, "yield_variance": 114, "actual_unit_cost": 38, "routing_variance": 0, "std_qty_total_output": 1207}, {"ppv": 10695.9576, "item": "RM-LED", "actual_qty": 35653.192, "std_qty_good": 37203.6, "std_unit_cost": 6.5, "total_variance": 618.3056, "usage_variance": -10680.202, "yield_variance": 602.55, "actual_unit_cost": 6.8, "routing_variance": 0, "std_qty_total_output": 37296.3}, {"ppv": 0, "item": "RM-PASTE", "actual_qty": 11.5382, "std_qty_good": 12.04, "std_unit_cost": 1200, "total_variance": -602.16, "usage_variance": -638.16, "yield_variance": 36, "actual_unit_cost": 1200, "routing_variance": 0, "std_qty_total_output": 12.07}, {"ppv": 0, "item": "RM-PCB", "actual_qty": 1153.825, "std_qty_good": 1204, "std_unit_cost": 32, "total_variance": -1605.6, "usage_variance": -1701.6, "yield_variance": 96, "actual_unit_cost": 32, "routing_variance": 0, "std_qty_total_output": 1207}, {"ppv": 0, "item": "RM-PCB-D", "actual_qty": 1180.0279, "std_qty_good": 1204, "std_unit_cost": 24, "total_variance": -575.3304, "usage_variance": -647.3304, "yield_variance": 72, "actual_unit_cost": 24, "routing_variance": 0, "std_qty_total_output": 1207}, {"ppv": 0, "item": "RM-SCREW", "actual_qty": 1207, "std_qty_good": 1204, "std_unit_cost": 3, "total_variance": 9, "usage_variance": 0, "yield_variance": 9, "actual_unit_cost": 3, "routing_variance": 0, "std_qty_total_output": 1207}], "reconciled": true, "total_variance": -2844.1378, "total_output_qty": 1207, "total_usage_variance": -14934.3334, "total_yield_variance": 1394.238, "total_routing_variance": 0}
kw_manufacturing_variance:FG-HIGHBAY-150	kuanwei	kw_manufacturing_variance	0.2.0	{"root": "FG-HIGHBAY-150", "good_qty": 225, "scrap_qty": 0, "total_ppv": 3987.7224, "components": [{"ppv": 0, "item": "RM-BOX", "actual_qty": 225, "std_qty_good": 225, "std_unit_cost": 14, "total_variance": 0, "usage_variance": 0, "yield_variance": 0, "actual_unit_cost": 14, "routing_variance": 0, "std_qty_total_output": 225}, {"ppv": 0, "item": "RM-CAP", "actual_qty": 897.486, "std_qty_good": 918, "std_unit_cost": 2.2, "total_variance": -45.1308, "usage_variance": -45.1308, "yield_variance": 0, "actual_unit_cost": 2.2, "routing_variance": 0, "std_qty_total_output": 918}, {"ppv": 0, "item": "RM-HOUSING", "actual_qty": 225, "std_qty_good": 225, "std_unit_cost": 260, "total_variance": 0, "usage_variance": 0, "yield_variance": 0, "actual_unit_cost": 260, "routing_variance": 0, "std_qty_total_output": 225}, {"ppv": 0, "item": "RM-IC", "actual_qty": 219.9721, "std_qty_good": 225, "std_unit_cost": 38, "total_variance": -191.0602, "usage_variance": -191.0602, "yield_variance": 0, "actual_unit_cost": 38, "routing_variance": 0, "std_qty_total_output": 225}, {"ppv": 3987.7224, "item": "RM-LED", "actual_qty": 13292.408, "std_qty_good": 13905, "std_unit_cost": 6.5, "total_variance": 5.8744, "usage_variance": -3981.848, "yield_variance": 0, "actual_unit_cost": 6.8, "routing_variance": 0, "std_qty_total_output": 13905}, {"ppv": 0, "item": "RM-LENS", "actual_qty": 240.885, "std_qty_good": 227.25, "std_unit_cost": 95, "total_variance": 1295.325, "usage_variance": 1295.325, "yield_variance": 0, "actual_unit_cost": 95, "routing_variance": 0, "std_qty_total_output": 227.25}, {"ppv": 0, "item": "RM-PASTE", "actual_qty": 4.3018, "std_qty_good": 4.5, "std_unit_cost": 1200, "total_variance": -237.84, "usage_variance": -237.84, "yield_variance": 0, "actual_unit_cost": 1200, "routing_variance": 0, "std_qty_total_output": 4.5}, {"ppv": 0, "item": "RM-PCB", "actual_qty": 430.175, "std_qty_good": 450, "std_unit_cost": 32, "total_variance": -634.4, "usage_variance": -634.4, "yield_variance": 0, "actual_unit_cost": 32, "routing_variance": 0, "std_qty_total_output": 450}, {"ppv": 0, "item": "RM-PCB-D", "actual_qty": 219.9721, "std_qty_good": 225, "std_unit_cost": 24, "total_variance": -120.6696, "usage_variance": -120.6696, "yield_variance": 0, "actual_unit_cost": 24, "routing_variance": 0, "std_qty_total_output": 225}, {"ppv": 0, "item": "RM-SCREW", "actual_qty": 225, "std_qty_good": 225, "std_unit_cost": 3, "total_variance": 0, "usage_variance": 0, "yield_variance": 0, "actual_unit_cost": 3, "routing_variance": 0, "std_qty_total_output": 225}], "reconciled": true, "total_variance": 72.0988, "total_output_qty": 225, "total_usage_variance": -3915.6236, "total_yield_variance": 0, "total_routing_variance": 0}
lxg_inventory_aging	luxigui	lxg_inventory_aging	luxigui 0.2.0	{"lots": [{"qty": 36, "sku": "RM-DRV-OLD", "value": 5400, "bucket": "180+", "lot_id": "LOT-OP-DRVOLD", "age_days": 286, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 0.16, "sku": "RM-PASTE", "value": 192, "bucket": "61-90", "lot_id": "LOT-PO-2026-W40-S02-6", "age_days": 76, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 368, "sku": "RM-SCREW", "value": 1104, "bucket": "0-30", "lot_id": "LOT-PO-2026-W48-S05-1", "age_days": 27, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 100, "sku": "RM-IC", "value": 3800, "bucket": "0-30", "lot_id": "LOT-PO-2026-W48-S02-2", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 10, "sku": "RM-PASTE", "value": 12000, "bucket": "0-30", "lot_id": "LOT-PO-2026-W48-S02-3", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 5, "sku": "RM-HOUSING", "value": 1300, "bucket": "0-30", "lot_id": "LOT-PO-2026-W48-S03-2", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 2054.4, "sku": "RM-LED", "value": 13353.6, "bucket": "0-30", "lot_id": "LOT-PO-2026-W49-S01-1", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 100, "sku": "RM-PCB", "value": 3200, "bucket": "0-30", "lot_id": "LOT-PO-2026-W49-S01-2", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 788, "sku": "RM-CAP", "value": 1733.6, "bucket": "0-30", "lot_id": "LOT-PO-2026-W49-S02-1", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 50, "sku": "RM-PCB-D", "value": 1200, "bucket": "0-30", "lot_id": "LOT-PO-2026-W49-S02-2", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 68, "sku": "RM-BOX", "value": 952, "bucket": "0-30", "lot_id": "LOT-PO-2026-W49-S06-1", "age_days": 20, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 15, "sku": "RM-HOUSING", "value": 3900, "bucket": "0-30", "lot_id": "LOT-PO-2026-W49-S03-2", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 37, "sku": "RM-FRAME", "value": 3145, "bucket": "0-30", "lot_id": "LOT-PO-2026-W50-S03-1", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 36.94, "sku": "RM-DIFF", "value": 1699.24, "bucket": "0-30", "lot_id": "LOT-PO-2026-W50-S04-1", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 6.365, "sku": "RM-LENS", "value": 604.68, "bucket": "0-30", "lot_id": "LOT-PO-2026-W50-S04-2", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 200, "sku": "RM-BOX", "value": 2800, "bucket": "0-30", "lot_id": "LOT-PO-2026-W50-S06-1", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 58, "sku": "SA-DRV", "value": 5276.61, "bucket": "0-30", "lot_id": "LOT-WO-2026-W51-SA-DRV", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 47, "sku": "SA-LED-MOD", "value": 12682.95, "bucket": "0-30", "lot_id": "LOT-WO-2026-W51-SA-LED-MOD", "age_days": 13, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 10, "sku": "FG-HIGHBAY-150", "value": 11576.26, "bucket": "0-30", "lot_id": "LOT-WO-2026-W52-FG-HIGHBAY-150", "age_days": 6, "expiry_status": "non_perishable", "days_to_expiry": null}, {"qty": 20, "sku": "FG-PANEL-40", "value": 11954.92, "bucket": "0-30", "lot_id": "LOT-WO-2026-W52-FG-PANEL-40", "age_days": 6, "expiry_status": "non_perishable", "days_to_expiry": null}], "buckets": [{"bucket": "0-30", "lot_count": 18, "total_qty": 3973.705, "total_value": 92282.85, "value_share_pct": 94.29}, {"bucket": "31-60", "lot_count": 0, "total_qty": 0, "total_value": 0, "value_share_pct": 0}, {"bucket": "61-90", "lot_count": 1, "total_qty": 0.16, "total_value": 192, "value_share_pct": 0.2}, {"bucket": "91-180", "lot_count": 0, "total_qty": 0, "total_value": 0, "value_share_pct": 0}, {"bucket": "180+", "lot_count": 1, "total_qty": 36, "total_value": 5400, "value_share_pct": 5.52}], "total_qty": 4009.865, "as_of_date": "2026-12-27", "total_lots": 20, "total_value": 97874.85, "expired_value": 0, "obsolete_value": 5400, "slow_moving_value": 5400, "expiring_30d_value": 0, "weighted_avg_age_days": 29.35}
lxg_turnover_metrics	luxigui	lxg_turnover_metrics	luxigui 0.2.0	{"cogs": 1021426.24, "dio_days": 14.38, "period_days": 91, "avg_inventory": 161425.055, "turnover_ratio": 6.3276, "annualized_turns": 25.3798, "annualized_dio_days": 14.38, "gmroi_per_1pct_margin": 0.2538, "inventory_to_cogs_ratio": 0.158}
lxg_rop_policy	luxigui	lxg_rop_policy	luxigui 0.2.0	{"RM-IC": {"sku": "RM-IC", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 83.8831, "reorder_point": 299.2675, "order_triggered": true, "order_up_to_level": null, "post_order_position": 299.2675, "recommended_order_qty": 199.2675, "net_inventory_position": 100, "protection_period_days": 14}, "RM-BOX": {"sku": "RM-BOX", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 32.8253, "reorder_point": 142.9794, "order_triggered": false, "order_up_to_level": null, "post_order_position": 268, "recommended_order_qty": 0, "net_inventory_position": 268, "protection_period_days": 7}, "RM-CAP": {"sku": "RM-CAP", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 242.0029, "reorder_point": 681.3873, "order_triggered": false, "order_up_to_level": null, "post_order_position": 788, "recommended_order_qty": 0, "net_inventory_position": 788, "protection_period_days": 7}, "RM-LED": {"sku": "RM-LED", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 1362.3114, "reorder_point": 5127.3573, "order_triggered": true, "order_up_to_level": null, "post_order_position": 7054.4, "recommended_order_qty": 5000, "net_inventory_position": 2054.4, "protection_period_days": 7}, "RM-PCB": {"sku": "RM-PCB", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 44.088, "reorder_point": 165.9342, "order_triggered": true, "order_up_to_level": null, "post_order_position": 165.9342, "recommended_order_qty": 65.9342, "net_inventory_position": 100, "protection_period_days": 7}, "SA-DRV": {"sku": "SA-DRV", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 32.8253, "reorder_point": 142.9794, "order_triggered": true, "order_up_to_level": null, "post_order_position": 142.9794, "recommended_order_qty": 84.9794, "net_inventory_position": 58, "protection_period_days": 7}, "RM-DIFF": {"sku": "RM-DIFF", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 33.0111, "reorder_point": 127.7141, "order_triggered": true, "order_up_to_level": null, "post_order_position": 127.7141, "recommended_order_qty": 90.7741, "net_inventory_position": 36.94, "protection_period_days": 7}, "RM-LENS": {"sku": "RM-LENS", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 5.9368, "reorder_point": 24.4665, "order_triggered": true, "order_up_to_level": null, "post_order_position": 24.4665, "recommended_order_qty": 18.1015, "net_inventory_position": 6.365, "protection_period_days": 7}, "RM-FRAME": {"sku": "RM-FRAME", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 32.364, "reorder_point": 125.2099, "order_triggered": true, "order_up_to_level": null, "post_order_position": 125.2099, "recommended_order_qty": 88.2099, "net_inventory_position": 37, "protection_period_days": 7}, "RM-PASTE": {"sku": "RM-PASTE", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 0.6234, "reorder_point": 3.0608, "order_triggered": false, "order_up_to_level": null, "post_order_position": 10.16, "recommended_order_qty": 0, "net_inventory_position": 10.16, "protection_period_days": 14}, "RM-PCB-D": {"sku": "RM-PCB-D", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 59.3143, "reorder_point": 167.0065, "order_triggered": true, "order_up_to_level": null, "post_order_position": 167.0065, "recommended_order_qty": 117.0065, "net_inventory_position": 50, "protection_period_days": 7}, "RM-SCREW": {"sku": "RM-SCREW", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 32.8253, "reorder_point": 142.9794, "order_triggered": false, "order_up_to_level": null, "post_order_position": 368, "recommended_order_qty": 0, "net_inventory_position": 368, "protection_period_days": 7}, "RM-DRV-OLD": {"sku": "RM-DRV-OLD", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 0, "reorder_point": 0, "order_triggered": false, "order_up_to_level": null, "post_order_position": 36, "recommended_order_qty": 0, "net_inventory_position": 36, "protection_period_days": 7}, "RM-HOUSING": {"sku": "RM-HOUSING", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 7.8427, "reorder_point": 42.4577, "order_triggered": true, "order_up_to_level": null, "post_order_position": 42.4577, "recommended_order_qty": 22.4577, "net_inventory_position": 20, "protection_period_days": 14}, "SA-LED-MOD": {"sku": "SA-LED-MOD", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 34.1918, "reorder_point": 161.6534, "order_triggered": true, "order_up_to_level": null, "post_order_position": 161.6534, "recommended_order_qty": 114.6534, "net_inventory_position": 47, "protection_period_days": 7}, "FG-PANEL-40": {"sku": "FG-PANEL-40", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 27.5804, "reorder_point": 123.2725, "order_triggered": true, "order_up_to_level": null, "post_order_position": 123.2725, "recommended_order_qty": 103.2725, "net_inventory_position": 20, "protection_period_days": 7}, "FG-HIGHBAY-150": {"sku": "FG-HIGHBAY-150", "z_score": 1.6449, "policy_type": "sQ", "safety_stock": 4.8262, "reorder_point": 23.288, "order_triggered": true, "order_up_to_level": null, "post_order_position": 23.288, "recommended_order_qty": 13.288, "net_inventory_position": 10, "protection_period_days": 7}}
fs_cashflow_13w	feishu	fs_cashflow_13w	0.2.0	{"schedule": [{"week": 1, "inflow": 0, "outflow": 0, "net_flow": 0, "shortfall": 0, "below_buffer": false, "closing_cash": 3000000, "opening_cash": 3000000}, {"week": 2, "inflow": 0, "outflow": 420000, "net_flow": -420000, "shortfall": 0, "below_buffer": false, "closing_cash": 2580000, "opening_cash": 3000000}, {"week": 3, "inflow": 0, "outflow": 0, "net_flow": 0, "shortfall": 0, "below_buffer": false, "closing_cash": 2580000, "opening_cash": 2580000}, {"week": 4, "inflow": 0, "outflow": 0, "net_flow": 0, "shortfall": 0, "below_buffer": false, "closing_cash": 2580000, "opening_cash": 2580000}, {"week": 5, "inflow": 0, "outflow": 48982.72, "net_flow": -48982.72, "shortfall": 0, "below_buffer": false, "closing_cash": 2531017.28, "opening_cash": 2580000}, {"week": 6, "inflow": 56150, "outflow": 474445.32, "net_flow": -418295.32, "shortfall": 0, "below_buffer": false, "closing_cash": 2112721.96, "opening_cash": 2531017.28}, {"week": 7, "inflow": 67500, "outflow": 27372.3, "net_flow": 40127.7, "shortfall": 0, "below_buffer": false, "closing_cash": 2152849.66, "opening_cash": 2112721.96}, {"week": 8, "inflow": 140000, "outflow": 67445.2, "net_flow": 72554.8, "shortfall": 0, "below_buffer": false, "closing_cash": 2225404.46, "opening_cash": 2152849.66}, {"week": 9, "inflow": 41150, "outflow": 53523.12, "net_flow": -12373.12, "shortfall": 0, "below_buffer": false, "closing_cash": 2213031.34, "opening_cash": 2225404.46}, {"week": 10, "inflow": 141550, "outflow": 491699.09, "net_flow": -350149.09, "shortfall": 0, "below_buffer": false, "closing_cash": 1862882.25, "opening_cash": 2213031.34}, {"week": 11, "inflow": 213850, "outflow": 67616.99, "net_flow": 146233.01, "shortfall": 0, "below_buffer": false, "closing_cash": 2009115.26, "opening_cash": 1862882.25}, {"week": 12, "inflow": 223800, "outflow": 77611.4, "net_flow": 146188.6, "shortfall": 0, "below_buffer": false, "closing_cash": 2155303.86, "opening_cash": 2009115.26}, {"week": 13, "inflow": 233300, "outflow": 36084.73, "net_flow": 197215.27, "shortfall": 0, "below_buffer": false, "closing_cash": 2352519.13, "opening_cash": 2155303.86}], "ending_cash": 2352519.13, "weeks_count": 13, "opening_cash": 3000000, "min_cash_week": 10, "total_inflows": 1117300, "cash_conserved": true, "peak_shortfall": 0, "total_outflows": 1764780.87, "min_cash_buffer": 1500000, "net_cash_change": -647480.87, "min_closing_cash": 1862882.25, "weeks_below_buffer": 0, "conservation_residual": 0}
fs_working_capital_ccc	feishu	fs_working_capital_ccc	0.2.0	{"ccc_days": 42.493945, "dio_days": 14.381538, "dpo_days": 18.745889, "dso_days": 46.858296, "period_days": 91, "net_working_capital": 1156712.495, "cash_released_per_day_cogs": 11224.464176, "cash_released_per_day_revenue": 25730.769231}
sxm_duplicate_payment	shixiemeng	sxm_duplicate_payment	0.2.0	{"pairs": [{"day_diff": 4, "payment_a": "PAY-S03-1210", "payment_b": "PAY-S03-1214-DUP", "vendor_id": "S03", "match_type": "exact_duplicate", "pair_score": 100.0, "amount_diff_cents": 0}], "near_dup_count": 0, "total_payments": 42, "exact_dup_count": 1, "same_invoice_count": 0, "duplicate_pair_count": 1, "duplicate_risk_score": 36.0099, "duplicate_exposure_cents": 1274500}
sxm_structuring_detect	shixiemeng	sxm_structuring_detect	0.2.0	{"flagged": true, "clusters": [{"payment_ids": ["PAY-S01-1124-A", "PAY-S01-1125-B", "PAY-S01-1126-C"], "payment_count": 3, "window_end_day": 329, "counterparty_id": "S01", "threshold_ratio": 1.8312, "just_below_count": 0, "window_start_day": 327, "combined_amount_cents": 3662400}], "structuring_risk_score": 77.468, "approval_threshold_cents": 2000000, "suspicious_cluster_count": 1, "total_split_amount_cents": 3662400}
sxm_vendor_employee_collision	shixiemeng	sxm_vendor_employee_collision	0.2.0	{"matches": [{"severity": "CRITICAL", "vendor_id": "S06", "department": "", "employee_id": "E04", "match_score": 85.0, "matched_fields": ["bank_account", "address"]}], "vendor_count": 6, "employee_count": 8, "bank_collisions": 1, "collision_count": 1, "phone_collisions": 0, "address_collisions": 1, "collision_risk_score": 75.0}
sxm_offhours_posting	shixiemeng	sxm_offhours_posting	0.2.0	{"flagged_ids": ["JE-M-A4"], "holiday_count": 0, "weekend_count": 1, "offhours_ratio": 0.0016, "total_postings": 628, "after_hours_count": 1, "offhours_risk_score": 0.1541, "offhours_total_count": 1, "manual_offhours_count": 1, "offhours_exposure_cents": 360000, "manual_offhours_exposure_cents": 360000}
sxm_journal_anomaly	shixiemeng	sxm_journal_anomaly	0.2.0	{"total_entries": 628, "flagged_entries": [{"flags": ["UNUSUAL_ACCOUNT_PAIR"], "entry_id": "JE-M-A5A", "amount_cents": 1850000}, {"flags": ["MANUAL_EMPTY_DESC"], "entry_id": "JE-M-A5B", "amount_cents": 220000}], "journal_risk_score": 10.2156, "unusual_pair_count": 1, "late_reversal_count": 0, "anomalous_entry_count": 2, "empty_desc_manual_count": 1, "anomalous_exposure_cents": 2070000}
\.


--
-- Data for Name: goods_receipt; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.goods_receipt (gr_id, po_id, line_no, receipt_date, qty, unit_price, lot_id) FROM stdin;
GR-PO-2026-W40-S02-1	PO-2026-W40-S02	1	2026-09-28	1000	2.2	LOT-PO-2026-W40-S02-1
GR-PO-2026-W40-S04-1	PO-2026-W40-S04	1	2026-09-28	58.32	46	LOT-PO-2026-W40-S04-1
GR-PO-2026-W40-S03-1	PO-2026-W40-S03	1	2026-09-28	36	85	LOT-PO-2026-W40-S03-1
GR-PO-2026-W40-S02-2	PO-2026-W40-S02	2	2026-09-28	150	38	LOT-PO-2026-W40-S02-2
GR-PO-2026-W40-S01-1	PO-2026-W40-S01	1	2026-09-28	5000	6.8	LOT-PO-2026-W40-S01-1
GR-PO-2026-W40-S01-2	PO-2026-W40-S01	2	2026-09-28	25	32	LOT-PO-2026-W40-S01-2
GR-PO-2026-W40-S02-3	PO-2026-W40-S02	3	2026-09-28	150	24	LOT-PO-2026-W40-S02-3
GR-PO-2026-W40-S06-1	PO-2026-W40-S06	1	2026-10-05	200	14	LOT-PO-2026-W40-S06-1
GR-PO-2026-W40-S04-2	PO-2026-W40-S04	2	2026-10-05	133.62	46	LOT-PO-2026-W40-S04-2
GR-PO-2026-W40-S03-2	PO-2026-W40-S03	2	2026-10-05	131	85	LOT-PO-2026-W40-S03-2
GR-PO-2026-W40-S02-4	PO-2026-W40-S02	4	2026-10-05	100	38	LOT-PO-2026-W40-S02-4
GR-PO-2026-W40-S01-3	PO-2026-W40-S01	3	2026-10-05	5000	6.8	LOT-PO-2026-W40-S01-3
GR-PO-2026-W40-S04-3	PO-2026-W40-S04	3	2026-10-05	4.24	95	LOT-PO-2026-W40-S04-3
GR-PO-2026-W40-S01-4	PO-2026-W40-S01	4	2026-10-05	153	32	LOT-PO-2026-W40-S01-4
GR-PO-2026-W40-S02-5	PO-2026-W40-S02	5	2026-10-05	100	24	LOT-PO-2026-W40-S02-5
GR-PO-2026-W40-S02-6	PO-2026-W40-S02	6	2026-10-12	10	1200	LOT-PO-2026-W40-S02-6
GR-PO-2026-W41-S06-1	PO-2026-W41-S06	1	2026-10-12	200	14	LOT-PO-2026-W41-S06-1
GR-PO-2026-W41-S04-1	PO-2026-W41-S04	1	2026-10-12	127.5	46	LOT-PO-2026-W41-S04-1
GR-PO-2026-W41-S03-1	PO-2026-W41-S03	1	2026-10-12	125	85	LOT-PO-2026-W41-S03-1
GR-PO-2026-W41-S04-2	PO-2026-W41-S04	2	2026-10-12	14.14	95	LOT-PO-2026-W41-S04-2
GR-PO-2026-W41-S01-1	PO-2026-W41-S01	1	2026-10-12	72	32	LOT-PO-2026-W41-S01-1
GR-PO-2026-W41-S03-2	PO-2026-W41-S03	2	2026-10-19	34	260	LOT-PO-2026-W41-S03-2
GR-PO-2026-W41-S02-1	PO-2026-W41-S02	1	2026-10-19	200	38	LOT-PO-2026-W41-S02-1
GR-PO-2026-W42-S02-1	PO-2026-W42-S02	1	2026-10-19	1000	2.2	LOT-PO-2026-W42-S02-1
GR-PO-2026-W42-S01-1	PO-2026-W42-S01	1	2026-10-19	5000	6.8	LOT-PO-2026-W42-S01-1
GR-PO-2026-W42-S04-1	PO-2026-W42-S04	1	2026-10-19	36.36	95	LOT-PO-2026-W42-S04-1
GR-PO-2026-W42-S01-2	PO-2026-W42-S01	2	2026-10-19	133	32	LOT-PO-2026-W42-S01-2
GR-PO-2026-W42-S02-2	PO-2026-W42-S02	2	2026-10-19	200	24	LOT-PO-2026-W42-S02-2
GR-PO-2026-W43-S03-2	PO-2026-W43-S03	2	2026-11-02	15	260	LOT-PO-2026-W43-S03-2
GR-PO-2026-W43-S02-1	PO-2026-W43-S02	1	2026-11-02	200	38	LOT-PO-2026-W43-S02-1
GR-PO-2026-W44-S06-1	PO-2026-W44-S06	1	2026-11-02	200	14	LOT-PO-2026-W44-S06-1
GR-PO-2026-W44-S02-1	PO-2026-W44-S02	1	2026-11-02	1000	2.2	LOT-PO-2026-W44-S02-1
GR-PO-2026-W44-S04-1	PO-2026-W44-S04	1	2026-11-02	53.04	46	LOT-PO-2026-W44-S04-1
GR-PO-2026-W44-S03-1	PO-2026-W44-S03	1	2026-11-02	52	85	LOT-PO-2026-W44-S03-1
GR-PO-2026-W44-S01-1	PO-2026-W44-S01	1	2026-11-02	5000	6.8	LOT-PO-2026-W44-S01-1
GR-PO-2026-W44-S04-2	PO-2026-W44-S04	2	2026-11-02	15.15	95	LOT-PO-2026-W44-S04-2
GR-PO-2026-W44-S01-2	PO-2026-W44-S01	2	2026-11-02	190	32	LOT-PO-2026-W44-S01-2
GR-PO-2026-W44-S02-2	PO-2026-W44-S02	2	2026-11-02	200	24	LOT-PO-2026-W44-S02-2
GR-PO-2026-W44-S05-1	PO-2026-W44-S05	1	2026-11-02	500	3	LOT-PO-2026-W44-S05-1
GR-PO-2026-W44-S03-2	PO-2026-W44-S03	2	2026-11-09	29	260	LOT-PO-2026-W44-S03-2
GR-PO-2026-W44-S02-3	PO-2026-W44-S02	3	2026-11-09	100	38	LOT-PO-2026-W44-S02-3
GR-PO-2026-W45-S04-1	PO-2026-W45-S04	1	2026-11-09	134.64	46	LOT-PO-2026-W45-S04-1
GR-PO-2026-W45-S03-1	PO-2026-W45-S03	1	2026-11-09	132	85	LOT-PO-2026-W45-S03-1
GR-PO-2026-W45-S01-1	PO-2026-W45-S01	1	2026-11-09	5000	6.8	LOT-PO-2026-W45-S01-1
GR-PO-2026-W45-S04-2	PO-2026-W45-S04	2	2026-11-09	29.29	95	LOT-PO-2026-W45-S04-2
GR-PO-2026-W45-S01-2	PO-2026-W45-S01	2	2026-11-09	178	32	LOT-PO-2026-W45-S01-2
GR-PO-2026-W45-S02-1	PO-2026-W45-S02	1	2026-11-09	100	24	LOT-PO-2026-W45-S02-1
GR-PO-2026-W45-S03-2	PO-2026-W45-S03	2	2026-11-16	24	260	LOT-PO-2026-W45-S03-2
GR-PO-2026-W45-S02-2	PO-2026-W45-S02	2	2026-11-16	100	38	LOT-PO-2026-W45-S02-2
GR-PO-2026-W46-S06-1	PO-2026-W46-S06	1	2026-11-16	200	14	LOT-PO-2026-W46-S06-1
GR-PO-2026-W46-S02-1	PO-2026-W46-S02	1	2026-11-16	1000	2.2	LOT-PO-2026-W46-S02-1
GR-PO-2026-W46-S04-1	PO-2026-W46-S04	1	2026-11-16	132.6	46	LOT-PO-2026-W46-S04-1
GR-PO-2026-W46-S03-1	PO-2026-W46-S03	1	2026-11-16	130	85	LOT-PO-2026-W46-S03-1
GR-PO-2026-W46-S01-1	PO-2026-W46-S01	1	2026-11-16	5000	6.8	LOT-PO-2026-W46-S01-1
GR-PO-2026-W46-S04-2	PO-2026-W46-S04	2	2026-11-16	24.24	95	LOT-PO-2026-W46-S04-2
GR-PO-2026-W46-S01-2	PO-2026-W46-S01	2	2026-11-16	92	32	LOT-PO-2026-W46-S01-2
GR-PO-2026-W46-S02-2	PO-2026-W46-S02	2	2026-11-16	100	24	LOT-PO-2026-W46-S02-2
GR-PO-2026-W46-S03-2	PO-2026-W46-S03	2	2026-11-23	19	260	LOT-PO-2026-W46-S03-2
GR-PO-2026-W46-S02-3	PO-2026-W46-S02	3	2026-11-23	100	38	LOT-PO-2026-W46-S02-3
GR-PO-2026-W47-S06-1	PO-2026-W47-S06	1	2026-11-23	200	14	LOT-PO-2026-W47-S06-1
GR-PO-2026-W47-S04-1	PO-2026-W47-S04	1	2026-11-23	55.08	46	LOT-PO-2026-W47-S04-1
GR-PO-2026-W47-S03-1	PO-2026-W47-S03	1	2026-11-23	54	85	LOT-PO-2026-W47-S03-1
GR-PO-2026-W47-S04-2	PO-2026-W47-S04	2	2026-11-23	19.19	95	LOT-PO-2026-W47-S04-2
GR-PO-2026-W47-S01-1	PO-2026-W47-S01	1	2026-11-23	124	32	LOT-PO-2026-W47-S01-1
GR-PO-2026-W47-S02-1	PO-2026-W47-S02	1	2026-11-23	100	24	LOT-PO-2026-W47-S02-1
GR-PO-2026-W47-S03-2	PO-2026-W47-S03	2	2026-11-30	12	260	LOT-PO-2026-W47-S03-2
GR-PO-2026-W47-S02-2	PO-2026-W47-S02	2	2026-11-30	100	38	LOT-PO-2026-W47-S02-2
GR-PO-2026-W48-S04-1	PO-2026-W48-S04	1	2026-11-30	102	46	LOT-PO-2026-W48-S04-1
GR-PO-2026-W48-S03-1	PO-2026-W48-S03	1	2026-11-30	100	85	LOT-PO-2026-W48-S03-1
GR-PO-2026-W48-S01-1	PO-2026-W48-S01	1	2026-11-30	5000	6.8	LOT-PO-2026-W48-S01-1
GR-PO-2026-W48-S04-2	PO-2026-W48-S04	2	2026-11-30	12.12	95	LOT-PO-2026-W48-S04-2
GR-PO-2026-W48-S01-2	PO-2026-W48-S01	2	2026-11-30	136	32	LOT-PO-2026-W48-S01-2
GR-PO-2026-W48-S02-1	PO-2026-W48-S02	1	2026-11-30	100	24	LOT-PO-2026-W48-S02-1
GR-PO-2026-W48-S05-1	PO-2026-W48-S05	1	2026-11-30	500	3	LOT-PO-2026-W48-S05-1
GR-PO-2026-W48-S03-2	PO-2026-W48-S03	2	2026-12-07	21	260	LOT-PO-2026-W48-S03-2
GR-PO-2026-W48-S02-2	PO-2026-W48-S02	2	2026-12-07	200	38	LOT-PO-2026-W48-S02-2
GR-PO-2026-W48-S02-3	PO-2026-W48-S02	3	2026-12-07	10	1200	LOT-PO-2026-W48-S02-3
GR-PO-2026-W49-S06-1	PO-2026-W49-S06	1	2026-12-07	200	14	LOT-PO-2026-W49-S06-1
GR-PO-2026-W49-S02-1	PO-2026-W49-S02	1	2026-12-07	1000	2.2	LOT-PO-2026-W49-S02-1
GR-PO-2026-W49-S04-1	PO-2026-W49-S04	1	2026-12-07	95.88	46	LOT-PO-2026-W49-S04-1
GR-PO-2026-W49-S03-1	PO-2026-W49-S03	1	2026-12-07	94	85	LOT-PO-2026-W49-S03-1
GR-PO-2026-W49-S01-1	PO-2026-W49-S01	1	2026-12-07	5000	6.8	LOT-PO-2026-W49-S01-1
GR-PO-2026-W49-S04-2	PO-2026-W49-S04	2	2026-12-07	21.21	95	LOT-PO-2026-W49-S04-2
GR-PO-2026-W49-S01-2	PO-2026-W49-S01	2	2026-12-07	199	32	LOT-PO-2026-W49-S01-2
GR-PO-2026-W49-S02-2	PO-2026-W49-S02	2	2026-12-07	200	24	LOT-PO-2026-W49-S02-2
GR-PO-2026-W49-S03-2	PO-2026-W49-S03	2	2026-12-14	15	260	LOT-PO-2026-W49-S03-2
GR-PO-2026-W50-S06-1	PO-2026-W50-S06	1	2026-12-14	200	14	LOT-PO-2026-W50-S06-1
GR-PO-2026-W50-S04-1	PO-2026-W50-S04	1	2026-12-14	172.38	46	LOT-PO-2026-W50-S04-1
GR-PO-2026-W50-S03-1	PO-2026-W50-S03	1	2026-12-14	169	85	LOT-PO-2026-W50-S03-1
GR-PO-2026-W50-S04-2	PO-2026-W50-S04	2	2026-12-14	15.15	95	LOT-PO-2026-W50-S04-2
GR-PO-2026-W42-S03-1	PO-2026-W42-S03	1	2026-10-27	16	260	LOT-PO-2026-W42-S03-1
GR-PO-2026-W43-S04-1	PO-2026-W43-S04	1	2026-10-27	103.02	46	LOT-PO-2026-W43-S04-1
GR-PO-2026-W43-S03-1	PO-2026-W43-S03	1	2026-10-27	101	85	LOT-PO-2026-W43-S03-1
GR-PO-2026-W43-S01-1	PO-2026-W43-S01	1	2026-10-27	5000	6.8	LOT-PO-2026-W43-S01-1
GR-PO-2026-W43-S04-2	PO-2026-W43-S04	2	2026-10-27	16.16	95	LOT-PO-2026-W43-S04-2
GR-PO-2026-W43-S01-2	PO-2026-W43-S01	2	2026-10-27	82	32	LOT-PO-2026-W43-S01-2
\.


--
-- Data for Name: journal_entry; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_reversal, orig_entry_id, is_manual, description, source_kind, source_id) FROM stdin;
JE-GR-PO-2026-W40-S02-1-S	2026-09-28	2026-09-28 10:00:00	1211	2111	2200.00	f	\N	f	採購入庫 RM-CAP	goods_receipt	GR-PO-2026-W40-S02-1
JE-GR-PO-2026-W40-S04-1-S	2026-09-28	2026-09-28 10:00:00	1211	2111	2682.72	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W40-S04-1
JE-GR-PO-2026-W40-S03-1-S	2026-09-28	2026-09-28 10:00:00	1211	2111	3060.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W40-S03-1
JE-GR-PO-2026-W40-S02-2-S	2026-09-28	2026-09-28 10:00:00	1211	2111	5700.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W40-S02-2
JE-GR-PO-2026-W40-S01-1-S	2026-09-28	2026-09-28 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W40-S01-1
JE-GR-PO-2026-W40-S01-2-S	2026-09-28	2026-09-28 10:00:00	1211	2111	800.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W40-S01-2
JE-GR-PO-2026-W40-S02-3-S	2026-09-28	2026-09-28 10:00:00	1211	2111	3600.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W40-S02-3
JE-GR-PO-2026-W40-S06-1-S	2026-10-05	2026-10-05 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W40-S06-1
JE-GR-PO-2026-W40-S04-2-S	2026-10-05	2026-10-05 10:00:00	1211	2111	6146.52	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W40-S04-2
JE-GR-PO-2026-W40-S03-2-S	2026-10-05	2026-10-05 10:00:00	1211	2111	11135.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W40-S03-2
JE-GR-PO-2026-W40-S02-4-S	2026-10-05	2026-10-05 10:00:00	1211	2111	3800.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W40-S02-4
JE-GR-PO-2026-W40-S01-3-S	2026-10-05	2026-10-05 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W40-S01-3
JE-GR-PO-2026-W40-S04-3-S	2026-10-05	2026-10-05 10:00:00	1211	2111	402.80	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W40-S04-3
JE-GR-PO-2026-W40-S01-4-S	2026-10-05	2026-10-05 10:00:00	1211	2111	4896.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W40-S01-4
JE-GR-PO-2026-W40-S02-5-S	2026-10-05	2026-10-05 10:00:00	1211	2111	2400.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W40-S02-5
JE-GR-PO-2026-W40-S02-6-S	2026-10-12	2026-10-12 10:00:00	1211	2111	12000.00	f	\N	f	採購入庫 RM-PASTE	goods_receipt	GR-PO-2026-W40-S02-6
JE-GR-PO-2026-W41-S06-1-S	2026-10-12	2026-10-12 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W41-S06-1
JE-GR-PO-2026-W41-S04-1-S	2026-10-12	2026-10-12 10:00:00	1211	2111	5865.00	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W41-S04-1
JE-GR-PO-2026-W41-S03-1-S	2026-10-12	2026-10-12 10:00:00	1211	2111	10625.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W41-S03-1
JE-GR-PO-2026-W41-S04-2-S	2026-10-12	2026-10-12 10:00:00	1211	2111	1343.30	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W41-S04-2
JE-GR-PO-2026-W41-S01-1-S	2026-10-12	2026-10-12 10:00:00	1211	2111	2304.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W41-S01-1
JE-GR-PO-2026-W41-S03-2-S	2026-10-19	2026-10-19 10:00:00	1211	2111	8840.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W41-S03-2
JE-GR-PO-2026-W41-S02-1-S	2026-10-19	2026-10-19 10:00:00	1211	2111	7600.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W41-S02-1
JE-GR-PO-2026-W42-S02-1-S	2026-10-19	2026-10-19 10:00:00	1211	2111	2200.00	f	\N	f	採購入庫 RM-CAP	goods_receipt	GR-PO-2026-W42-S02-1
JE-GR-PO-2026-W42-S01-1-S	2026-10-19	2026-10-19 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W42-S01-1
JE-GR-PO-2026-W42-S04-1-S	2026-10-19	2026-10-19 10:00:00	1211	2111	3454.20	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W42-S04-1
JE-GR-PO-2026-W42-S01-2-S	2026-10-19	2026-10-19 10:00:00	1211	2111	4256.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W42-S01-2
JE-GR-PO-2026-W42-S02-2-S	2026-10-19	2026-10-19 10:00:00	1211	2111	4800.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W42-S02-2
JE-GR-PO-2026-W43-S03-2-S	2026-11-02	2026-11-02 10:00:00	1211	2111	3900.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W43-S03-2
JE-GR-PO-2026-W43-S02-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	7600.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W43-S02-1
JE-GR-PO-2026-W44-S06-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W44-S06-1
JE-GR-PO-2026-W44-S02-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	2200.00	f	\N	f	採購入庫 RM-CAP	goods_receipt	GR-PO-2026-W44-S02-1
JE-GR-PO-2026-W44-S04-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	2439.84	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W44-S04-1
JE-GR-PO-2026-W44-S03-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	4420.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W44-S03-1
JE-GR-PO-2026-W44-S01-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W44-S01-1
JE-GR-PO-2026-W44-S04-2-S	2026-11-02	2026-11-02 10:00:00	1211	2111	1439.25	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W44-S04-2
JE-GR-PO-2026-W44-S01-2-S	2026-11-02	2026-11-02 10:00:00	1211	2111	6080.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W44-S01-2
JE-GR-PO-2026-W44-S02-2-S	2026-11-02	2026-11-02 10:00:00	1211	2111	4800.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W44-S02-2
JE-GR-PO-2026-W44-S05-1-S	2026-11-02	2026-11-02 10:00:00	1211	2111	1500.00	f	\N	f	採購入庫 RM-SCREW	goods_receipt	GR-PO-2026-W44-S05-1
JE-GR-PO-2026-W44-S03-2-S	2026-11-09	2026-11-09 10:00:00	1211	2111	7540.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W44-S03-2
JE-GR-PO-2026-W44-S02-3-S	2026-11-09	2026-11-09 10:00:00	1211	2111	3800.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W44-S02-3
JE-GR-PO-2026-W45-S04-1-S	2026-11-09	2026-11-09 10:00:00	1211	2111	6193.44	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W45-S04-1
JE-GR-PO-2026-W45-S03-1-S	2026-11-09	2026-11-09 10:00:00	1211	2111	11220.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W45-S03-1
JE-GR-PO-2026-W45-S01-1-S	2026-11-09	2026-11-09 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W45-S01-1
JE-GR-PO-2026-W45-S04-2-S	2026-11-09	2026-11-09 10:00:00	1211	2111	2782.55	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W45-S04-2
JE-GR-PO-2026-W45-S01-2-S	2026-11-09	2026-11-09 10:00:00	1211	2111	5696.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W45-S01-2
JE-GR-PO-2026-W45-S02-1-S	2026-11-09	2026-11-09 10:00:00	1211	2111	2400.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W45-S02-1
JE-GR-PO-2026-W45-S03-2-S	2026-11-16	2026-11-16 10:00:00	1211	2111	6240.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W45-S03-2
JE-GR-PO-2026-W45-S02-2-S	2026-11-16	2026-11-16 10:00:00	1211	2111	3800.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W45-S02-2
JE-GR-PO-2026-W46-S06-1-S	2026-11-16	2026-11-16 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W46-S06-1
JE-GR-PO-2026-W46-S02-1-S	2026-11-16	2026-11-16 10:00:00	1211	2111	2200.00	f	\N	f	採購入庫 RM-CAP	goods_receipt	GR-PO-2026-W46-S02-1
JE-GR-PO-2026-W46-S04-1-S	2026-11-16	2026-11-16 10:00:00	1211	2111	6099.60	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W46-S04-1
JE-GR-PO-2026-W46-S03-1-S	2026-11-16	2026-11-16 10:00:00	1211	2111	11050.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W46-S03-1
JE-GR-PO-2026-W46-S01-1-S	2026-11-16	2026-11-16 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W46-S01-1
JE-GR-PO-2026-W46-S04-2-S	2026-11-16	2026-11-16 10:00:00	1211	2111	2302.80	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W46-S04-2
JE-GR-PO-2026-W46-S01-2-S	2026-11-16	2026-11-16 10:00:00	1211	2111	2944.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W46-S01-2
JE-GR-PO-2026-W46-S02-2-S	2026-11-16	2026-11-16 10:00:00	1211	2111	2400.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W46-S02-2
JE-GR-PO-2026-W46-S03-2-S	2026-11-23	2026-11-23 10:00:00	1211	2111	4940.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W46-S03-2
JE-GR-PO-2026-W46-S02-3-S	2026-11-23	2026-11-23 10:00:00	1211	2111	3800.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W46-S02-3
JE-GR-PO-2026-W47-S06-1-S	2026-11-23	2026-11-23 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W47-S06-1
JE-GR-PO-2026-W47-S04-1-S	2026-11-23	2026-11-23 10:00:00	1211	2111	2533.68	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W47-S04-1
JE-GR-PO-2026-W47-S03-1-S	2026-11-23	2026-11-23 10:00:00	1211	2111	4590.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W47-S03-1
JE-GR-PO-2026-W47-S04-2-S	2026-11-23	2026-11-23 10:00:00	1211	2111	1823.05	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W47-S04-2
JE-GR-PO-2026-W47-S01-1-S	2026-11-23	2026-11-23 10:00:00	1211	2111	3968.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W47-S01-1
JE-GR-PO-2026-W47-S02-1-S	2026-11-23	2026-11-23 10:00:00	1211	2111	2400.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W47-S02-1
JE-GR-PO-2026-W47-S03-2-S	2026-11-30	2026-11-30 10:00:00	1211	2111	3120.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W47-S03-2
JE-GR-PO-2026-W47-S02-2-S	2026-11-30	2026-11-30 10:00:00	1211	2111	3800.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W47-S02-2
JE-GR-PO-2026-W48-S04-1-S	2026-11-30	2026-11-30 10:00:00	1211	2111	4692.00	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W48-S04-1
JE-GR-PO-2026-W48-S03-1-S	2026-11-30	2026-11-30 10:00:00	1211	2111	8500.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W48-S03-1
JE-GR-PO-2026-W48-S01-1-S	2026-11-30	2026-11-30 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W48-S01-1
JE-GR-PO-2026-W48-S04-2-S	2026-11-30	2026-11-30 10:00:00	1211	2111	1151.40	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W48-S04-2
JE-GR-PO-2026-W48-S01-2-S	2026-11-30	2026-11-30 10:00:00	1211	2111	4352.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W48-S01-2
JE-GR-PO-2026-W48-S02-1-S	2026-11-30	2026-11-30 10:00:00	1211	2111	2400.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W48-S02-1
JE-GR-PO-2026-W48-S05-1-S	2026-11-30	2026-11-30 10:00:00	1211	2111	1500.00	f	\N	f	採購入庫 RM-SCREW	goods_receipt	GR-PO-2026-W48-S05-1
JE-GR-PO-2026-W48-S03-2-S	2026-12-07	2026-12-07 10:00:00	1211	2111	5460.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W48-S03-2
JE-GR-PO-2026-W48-S02-2-S	2026-12-07	2026-12-07 10:00:00	1211	2111	7600.00	f	\N	f	採購入庫 RM-IC	goods_receipt	GR-PO-2026-W48-S02-2
JE-GR-PO-2026-W48-S02-3-S	2026-12-07	2026-12-07 10:00:00	1211	2111	12000.00	f	\N	f	採購入庫 RM-PASTE	goods_receipt	GR-PO-2026-W48-S02-3
JE-GR-PO-2026-W49-S06-1-S	2026-12-07	2026-12-07 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W49-S06-1
JE-GR-PO-2026-W49-S02-1-S	2026-12-07	2026-12-07 10:00:00	1211	2111	2200.00	f	\N	f	採購入庫 RM-CAP	goods_receipt	GR-PO-2026-W49-S02-1
JE-GR-PO-2026-W49-S04-1-S	2026-12-07	2026-12-07 10:00:00	1211	2111	4410.48	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W49-S04-1
JE-GR-PO-2026-W49-S03-1-S	2026-12-07	2026-12-07 10:00:00	1211	2111	7990.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W49-S03-1
JE-GR-PO-2026-W49-S01-1-S	2026-12-07	2026-12-07 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W49-S01-1
JE-GR-PO-2026-W49-S04-2-S	2026-12-07	2026-12-07 10:00:00	1211	2111	2014.95	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W49-S04-2
JE-GR-PO-2026-W49-S01-2-S	2026-12-07	2026-12-07 10:00:00	1211	2111	6368.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W49-S01-2
JE-GR-PO-2026-W49-S02-2-S	2026-12-07	2026-12-07 10:00:00	1211	2111	4800.00	f	\N	f	採購入庫 RM-PCB-D	goods_receipt	GR-PO-2026-W49-S02-2
JE-GR-PO-2026-W49-S03-2-S	2026-12-14	2026-12-14 10:00:00	1211	2111	3900.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W49-S03-2
JE-GR-PO-2026-W50-S06-1-S	2026-12-14	2026-12-14 10:00:00	1211	2111	2800.00	f	\N	f	採購入庫 RM-BOX	goods_receipt	GR-PO-2026-W50-S06-1
JE-GR-PO-2026-W50-S04-1-S	2026-12-14	2026-12-14 10:00:00	1211	2111	7929.48	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W50-S04-1
JE-GR-PO-2026-W50-S03-1-S	2026-12-14	2026-12-14 10:00:00	1211	2111	14365.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W50-S03-1
JE-GR-PO-2026-W50-S04-2-S	2026-12-14	2026-12-14 10:00:00	1211	2111	1439.25	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W50-S04-2
JE-GR-PO-2026-W40-S01-1-P	2026-09-28	2026-09-28 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W40-S01-1
JE-GR-PO-2026-W40-S01-3-P	2026-10-05	2026-10-05 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W40-S01-3
JE-GR-PO-2026-W42-S01-1-P	2026-10-19	2026-10-19 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W42-S01-1
JE-GR-PO-2026-W44-S01-1-P	2026-11-02	2026-11-02 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W44-S01-1
JE-GR-PO-2026-W45-S01-1-P	2026-11-09	2026-11-09 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W45-S01-1
JE-GR-PO-2026-W46-S01-1-P	2026-11-16	2026-11-16 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W46-S01-1
JE-GR-PO-2026-W48-S01-1-P	2026-11-30	2026-11-30 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W48-S01-1
JE-GR-PO-2026-W49-S01-1-P	2026-12-07	2026-12-07 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W49-S01-1
JE-WO-2026-W40-SA-DRV-C	2026-09-28	2026-09-28 09:30:00	1212	2141	2000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W40-SA-DRV
JE-MI-WO-2026-W52-FG-PANEL-40-SA-LED-MOD	2026-12-14	2026-12-14 09:00:00	1212	1211	45604.65	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W52-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W51-FG-PANEL-40-SA-LED-MOD	2026-12-07	2026-12-07 09:00:00	1212	1211	25365.90	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W51-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W50-FG-PANEL-40-SA-LED-MOD	2026-11-30	2026-11-30 09:00:00	1212	1211	26985.00	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W50-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W49-FG-PANEL-40-SA-LED-MOD	2026-11-23	2026-11-23 09:00:00	1212	1211	14571.90	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W49-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W48-FG-PANEL-40-SA-LED-MOD	2026-11-16	2026-11-16 09:00:00	1212	1211	35080.50	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W48-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W47-FG-PANEL-40-SA-LED-MOD	2026-11-09	2026-11-09 09:00:00	1212	1211	36429.75	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W47-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W46-FG-PANEL-40-SA-LED-MOD	2026-11-02	2026-11-02 09:00:00	1212	1211	14032.20	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W46-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W43-FG-PANEL-40-SA-LED-MOD	2026-10-12	2026-10-12 09:00:00	1212	1211	33731.25	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W43-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W42-FG-PANEL-40-SA-LED-MOD	2026-10-05	2026-10-05 09:00:00	1212	1211	35350.35	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W42-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W41-FG-PANEL-40-SA-LED-MOD	2026-09-28	2026-09-28 09:00:00	1212	1211	18619.65	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W41-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W40-FG-PANEL-40-SA-LED-MOD	2026-09-28	2026-09-28 09:00:00	1212	1211	12682.95	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W40-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W52-FG-PANEL-40-SA-DRV	2026-12-14	2026-12-14 09:00:00	1212	1211	15374.94	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W52-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W51-FG-PANEL-40-SA-DRV	2026-12-07	2026-12-07 09:00:00	1212	1211	8551.74	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W51-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W50-FG-PANEL-40-SA-DRV	2026-11-30	2026-11-30 09:00:00	1212	1211	9097.60	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W50-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W49-FG-PANEL-40-SA-DRV	2026-11-23	2026-11-23 09:00:00	1212	1211	4912.70	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W49-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W48-FG-PANEL-40-SA-DRV	2026-11-16	2026-11-16 09:00:00	1212	1211	11826.88	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W48-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W47-FG-PANEL-40-SA-DRV	2026-11-09	2026-11-09 09:00:00	1212	1211	12281.76	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W47-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W46-FG-PANEL-40-SA-DRV	2026-11-02	2026-11-02 09:00:00	1212	1211	4730.75	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W46-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W43-FG-PANEL-40-SA-DRV	2026-10-12	2026-10-12 09:00:00	1212	1211	11372.00	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W43-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W42-FG-PANEL-40-SA-DRV	2026-10-05	2026-10-05 09:00:00	1212	1211	11917.86	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W42-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W41-FG-PANEL-40-SA-DRV	2026-09-28	2026-09-28 09:00:00	1212	1211	6277.34	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W41-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W40-FG-PANEL-40-SA-DRV	2026-09-28	2026-09-28 09:00:00	1212	1211	4275.87	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W40-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W52-FG-PANEL-40-RM-FRAME	2026-12-14	2026-12-14 09:00:00	1212	1211	14365.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W51-FG-PANEL-40-RM-FRAME	2026-12-07	2026-12-07 09:00:00	1212	1211	7990.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W50-FG-PANEL-40-RM-FRAME	2026-11-30	2026-11-30 09:00:00	1212	1211	8500.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W49-FG-PANEL-40-RM-FRAME	2026-11-23	2026-11-23 09:00:00	1212	1211	4590.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W48-FG-PANEL-40-RM-FRAME	2026-11-16	2026-11-16 09:00:00	1212	1211	11050.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W47-FG-PANEL-40-RM-FRAME	2026-11-09	2026-11-09 09:00:00	1212	1211	11475.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W46-FG-PANEL-40-RM-FRAME	2026-11-02	2026-11-02 09:00:00	1212	1211	4420.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W43-FG-PANEL-40-RM-FRAME	2026-10-12	2026-10-12 09:00:00	1212	1211	10625.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W42-FG-PANEL-40-RM-FRAME	2026-10-05	2026-10-05 09:00:00	1212	1211	11135.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W41-FG-PANEL-40-RM-FRAME	2026-09-28	2026-09-28 09:00:00	1212	1211	5865.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W40-FG-PANEL-40-RM-FRAME	2026-09-28	2026-09-28 09:00:00	1212	1211	3995.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W52-FG-PANEL-40-RM-DIFF	2026-12-14	2026-12-14 09:00:00	1212	1211	7929.48	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W51-FG-PANEL-40-RM-DIFF	2026-12-07	2026-12-07 09:00:00	1212	1211	4410.48	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W50-FG-PANEL-40-RM-DIFF	2026-11-30	2026-11-30 09:00:00	1212	1211	4692.00	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W49-FG-PANEL-40-RM-DIFF	2026-11-23	2026-11-23 09:00:00	1212	1211	2533.68	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W48-FG-PANEL-40-RM-DIFF	2026-11-16	2026-11-16 09:00:00	1212	1211	6099.60	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W47-FG-PANEL-40-RM-DIFF	2026-11-09	2026-11-09 09:00:00	1212	1211	6334.20	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W46-FG-PANEL-40-RM-DIFF	2026-11-02	2026-11-02 09:00:00	1212	1211	2439.84	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W43-FG-PANEL-40-RM-DIFF	2026-10-12	2026-10-12 09:00:00	1212	1211	5865.00	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W42-FG-PANEL-40-RM-DIFF	2026-10-05	2026-10-05 09:00:00	1212	1211	6146.52	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W41-FG-PANEL-40-RM-DIFF	2026-09-28	2026-09-28 09:00:00	1212	1211	3237.48	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W40-FG-PANEL-40-RM-DIFF	2026-09-28	2026-09-28 09:00:00	1212	1211	2205.24	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W52-FG-PANEL-40-RM-SCREW	2026-12-14	2026-12-14 09:00:00	1212	1211	507.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W51-FG-PANEL-40-RM-SCREW	2026-12-07	2026-12-07 09:00:00	1212	1211	282.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W50-FG-PANEL-40-RM-SCREW	2026-11-30	2026-11-30 09:00:00	1212	1211	300.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W49-FG-PANEL-40-RM-SCREW	2026-11-23	2026-11-23 09:00:00	1212	1211	162.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W48-FG-PANEL-40-RM-SCREW	2026-11-16	2026-11-16 09:00:00	1212	1211	390.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W47-FG-PANEL-40-RM-SCREW	2026-11-09	2026-11-09 09:00:00	1212	1211	405.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W46-FG-PANEL-40-RM-SCREW	2026-11-02	2026-11-02 09:00:00	1212	1211	156.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W43-FG-PANEL-40-RM-SCREW	2026-10-12	2026-10-12 09:00:00	1212	1211	375.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W42-FG-PANEL-40-RM-SCREW	2026-10-05	2026-10-05 09:00:00	1212	1211	393.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W41-FG-PANEL-40-RM-SCREW	2026-09-28	2026-09-28 09:00:00	1212	1211	207.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W40-FG-PANEL-40-RM-SCREW	2026-09-28	2026-09-28 09:00:00	1212	1211	141.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W52-FG-PANEL-40-RM-BOX	2026-12-14	2026-12-14 09:00:00	1212	1211	2366.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W51-FG-PANEL-40-RM-BOX	2026-12-07	2026-12-07 09:00:00	1212	1211	1316.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W50-FG-PANEL-40-RM-BOX	2026-11-30	2026-11-30 09:00:00	1212	1211	1400.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W49-FG-PANEL-40-RM-BOX	2026-11-23	2026-11-23 09:00:00	1212	1211	756.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W48-FG-PANEL-40-RM-BOX	2026-11-16	2026-11-16 09:00:00	1212	1211	1820.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W47-FG-PANEL-40-RM-BOX	2026-11-09	2026-11-09 09:00:00	1212	1211	1890.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W46-FG-PANEL-40-RM-BOX	2026-11-02	2026-11-02 09:00:00	1212	1211	728.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W43-FG-PANEL-40-RM-BOX	2026-10-12	2026-10-12 09:00:00	1212	1211	1750.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W42-FG-PANEL-40-RM-BOX	2026-10-05	2026-10-05 09:00:00	1212	1211	1834.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W41-FG-PANEL-40-RM-BOX	2026-09-28	2026-09-28 09:00:00	1212	1211	966.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W40-FG-PANEL-40-RM-BOX	2026-09-28	2026-09-28 09:00:00	1212	1211	658.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W52-FG-HIGHBAY-150-SA-LED-MOD	2026-12-14	2026-12-14 09:00:00	1212	1211	8095.50	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W51-FG-HIGHBAY-150-SA-LED-MOD	2026-12-07	2026-12-07 09:00:00	1212	1211	11333.70	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W50-FG-HIGHBAY-150-SA-LED-MOD	2026-11-30	2026-11-30 09:00:00	1212	1211	6476.40	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W49-FG-HIGHBAY-150-SA-LED-MOD	2026-11-23	2026-11-23 09:00:00	1212	1211	10254.30	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W48-FG-HIGHBAY-150-SA-LED-MOD	2026-11-16	2026-11-16 09:00:00	1212	1211	12952.80	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W47-FG-HIGHBAY-150-SA-LED-MOD	2026-11-09	2026-11-09 09:00:00	1212	1211	15651.30	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W46-FG-HIGHBAY-150-SA-LED-MOD	2026-11-02	2026-11-02 09:00:00	1212	1211	8095.50	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W44-FG-HIGHBAY-150-SA-LED-MOD	2026-10-19	2026-10-19 09:00:00	1212	1211	19429.20	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W43-FG-HIGHBAY-150-SA-LED-MOD	2026-10-12	2026-10-12 09:00:00	1212	1211	7555.80	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W42-FG-HIGHBAY-150-SA-LED-MOD	2026-10-05	2026-10-05 09:00:00	1212	1211	6476.40	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W41-FG-HIGHBAY-150-SA-LED-MOD	2026-09-28	2026-09-28 09:00:00	1212	1211	3777.90	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W40-FG-HIGHBAY-150-SA-LED-MOD	2026-09-28	2026-09-28 09:00:00	1212	1211	2698.50	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W52-FG-HIGHBAY-150-SA-DRV	2026-12-14	2026-12-14 09:00:00	1212	1211	1364.64	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W51-FG-HIGHBAY-150-SA-DRV	2026-12-07	2026-12-07 09:00:00	1212	1211	1910.50	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W50-FG-HIGHBAY-150-SA-DRV	2026-11-30	2026-11-30 09:00:00	1212	1211	1091.71	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W49-FG-HIGHBAY-150-SA-DRV	2026-11-23	2026-11-23 09:00:00	1212	1211	1728.54	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W48-FG-HIGHBAY-150-SA-DRV	2026-11-16	2026-11-16 09:00:00	1212	1211	2183.42	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W47-FG-HIGHBAY-150-SA-DRV	2026-11-09	2026-11-09 09:00:00	1212	1211	2638.30	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W46-FG-HIGHBAY-150-SA-DRV	2026-11-02	2026-11-02 09:00:00	1212	1211	1364.64	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W44-FG-HIGHBAY-150-SA-DRV	2026-10-19	2026-10-19 09:00:00	1212	1211	3275.14	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W43-FG-HIGHBAY-150-SA-DRV	2026-10-12	2026-10-12 09:00:00	1212	1211	1273.66	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W42-FG-HIGHBAY-150-SA-DRV	2026-10-05	2026-10-05 09:00:00	1212	1211	1091.71	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W41-FG-HIGHBAY-150-SA-DRV	2026-09-28	2026-09-28 09:00:00	1212	1211	636.83	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W40-FG-HIGHBAY-150-SA-DRV	2026-09-28	2026-09-28 09:00:00	1212	1211	454.88	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W52-FG-HIGHBAY-150-RM-HOUSING	2026-12-14	2026-12-14 09:00:00	1212	1211	3900.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W51-FG-HIGHBAY-150-RM-HOUSING	2026-12-07	2026-12-07 09:00:00	1212	1211	5460.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W50-FG-HIGHBAY-150-RM-HOUSING	2026-11-30	2026-11-30 09:00:00	1212	1211	3120.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W49-FG-HIGHBAY-150-RM-HOUSING	2026-11-23	2026-11-23 09:00:00	1212	1211	4940.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W48-FG-HIGHBAY-150-RM-HOUSING	2026-11-16	2026-11-16 09:00:00	1212	1211	6240.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W47-FG-HIGHBAY-150-RM-HOUSING	2026-11-09	2026-11-09 09:00:00	1212	1211	7540.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W46-FG-HIGHBAY-150-RM-HOUSING	2026-11-02	2026-11-02 09:00:00	1212	1211	3900.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W44-FG-HIGHBAY-150-RM-HOUSING	2026-10-19	2026-10-19 09:00:00	1212	1211	9360.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W43-FG-HIGHBAY-150-RM-HOUSING	2026-10-12	2026-10-12 09:00:00	1212	1211	3640.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W42-FG-HIGHBAY-150-RM-HOUSING	2026-10-05	2026-10-05 09:00:00	1212	1211	3120.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W41-FG-HIGHBAY-150-RM-HOUSING	2026-09-28	2026-09-28 09:00:00	1212	1211	1820.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W40-FG-HIGHBAY-150-RM-HOUSING	2026-09-28	2026-09-28 09:00:00	1212	1211	1300.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W52-FG-HIGHBAY-150-RM-LENS	2026-12-14	2026-12-14 09:00:00	1212	1211	1525.61	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W51-FG-HIGHBAY-150-RM-LENS	2026-12-07	2026-12-07 09:00:00	1212	1211	2135.85	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W50-FG-HIGHBAY-150-RM-LENS	2026-11-30	2026-11-30 09:00:00	1212	1211	1220.48	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W49-FG-HIGHBAY-150-RM-LENS	2026-11-23	2026-11-23 09:00:00	1212	1211	1932.43	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W48-FG-HIGHBAY-150-RM-LENS	2026-11-16	2026-11-16 09:00:00	1212	1211	2440.97	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W47-FG-HIGHBAY-150-RM-LENS	2026-11-09	2026-11-09 09:00:00	1212	1211	2949.50	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W46-FG-HIGHBAY-150-RM-LENS	2026-11-02	2026-11-02 09:00:00	1212	1211	1525.61	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W44-FG-HIGHBAY-150-RM-LENS	2026-10-19	2026-10-19 09:00:00	1212	1211	3661.45	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W43-FG-HIGHBAY-150-RM-LENS	2026-10-12	2026-10-12 09:00:00	1212	1211	1423.90	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W42-FG-HIGHBAY-150-RM-LENS	2026-10-05	2026-10-05 09:00:00	1212	1211	1220.48	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W41-FG-HIGHBAY-150-RM-LENS	2026-09-28	2026-09-28 09:00:00	1212	1211	711.95	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W40-FG-HIGHBAY-150-RM-LENS	2026-09-28	2026-09-28 09:00:00	1212	1211	508.54	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W52-FG-HIGHBAY-150-RM-SCREW	2026-12-14	2026-12-14 09:00:00	1212	1211	45.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W51-FG-HIGHBAY-150-RM-SCREW	2026-12-07	2026-12-07 09:00:00	1212	1211	63.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W50-FG-HIGHBAY-150-RM-SCREW	2026-11-30	2026-11-30 09:00:00	1212	1211	36.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W49-FG-HIGHBAY-150-RM-SCREW	2026-11-23	2026-11-23 09:00:00	1212	1211	57.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-SCREW
JE-WO-2026-W40-SA-LED-MOD-C	2026-09-28	2026-09-28 09:30:00	1212	2141	1750.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W40-SA-LED-MOD
JE-MI-WO-2026-W48-FG-HIGHBAY-150-RM-SCREW	2026-11-16	2026-11-16 09:00:00	1212	1211	72.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W47-FG-HIGHBAY-150-RM-SCREW	2026-11-09	2026-11-09 09:00:00	1212	1211	87.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W46-FG-HIGHBAY-150-RM-SCREW	2026-11-02	2026-11-02 09:00:00	1212	1211	45.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W44-FG-HIGHBAY-150-RM-SCREW	2026-10-19	2026-10-19 09:00:00	1212	1211	108.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W43-FG-HIGHBAY-150-RM-SCREW	2026-10-12	2026-10-12 09:00:00	1212	1211	42.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W42-FG-HIGHBAY-150-RM-SCREW	2026-10-05	2026-10-05 09:00:00	1212	1211	36.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W41-FG-HIGHBAY-150-RM-SCREW	2026-09-28	2026-09-28 09:00:00	1212	1211	21.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W40-FG-HIGHBAY-150-RM-SCREW	2026-09-28	2026-09-28 09:00:00	1212	1211	15.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W52-FG-HIGHBAY-150-RM-BOX	2026-12-14	2026-12-14 09:00:00	1212	1211	210.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W51-FG-HIGHBAY-150-RM-BOX	2026-12-07	2026-12-07 09:00:00	1212	1211	294.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W50-FG-HIGHBAY-150-RM-BOX	2026-11-30	2026-11-30 09:00:00	1212	1211	168.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W49-FG-HIGHBAY-150-RM-BOX	2026-11-23	2026-11-23 09:00:00	1212	1211	266.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W48-FG-HIGHBAY-150-RM-BOX	2026-11-16	2026-11-16 09:00:00	1212	1211	336.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W47-FG-HIGHBAY-150-RM-BOX	2026-11-09	2026-11-09 09:00:00	1212	1211	406.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W46-FG-HIGHBAY-150-RM-BOX	2026-11-02	2026-11-02 09:00:00	1212	1211	210.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W44-FG-HIGHBAY-150-RM-BOX	2026-10-19	2026-10-19 09:00:00	1212	1211	504.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W43-FG-HIGHBAY-150-RM-BOX	2026-10-12	2026-10-12 09:00:00	1212	1211	196.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W42-FG-HIGHBAY-150-RM-BOX	2026-10-05	2026-10-05 09:00:00	1212	1211	168.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W41-FG-HIGHBAY-150-RM-BOX	2026-09-28	2026-09-28 09:00:00	1212	1211	98.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W40-FG-HIGHBAY-150-RM-BOX	2026-09-28	2026-09-28 09:00:00	1212	1211	70.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W51-SA-LED-MOD-RM-LED	2026-12-07	2026-12-07 09:00:00	1212	1211	39969.15	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W51-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W50-SA-LED-MOD-RM-LED	2026-11-30	2026-11-30 09:00:00	1212	1211	27315.60	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W50-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W49-SA-LED-MOD-RM-LED	2026-11-23	2026-11-23 09:00:00	1212	1211	24905.40	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W49-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W48-SA-LED-MOD-RM-LED	2026-11-16	2026-11-16 09:00:00	1212	1211	18478.20	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W48-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W47-SA-LED-MOD-RM-LED	2026-11-09	2026-11-09 09:00:00	1212	1211	35751.30	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W47-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W46-SA-LED-MOD-RM-LED	2026-11-02	2026-11-02 09:00:00	1212	1211	38161.50	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W46-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W44-SA-LED-MOD-RM-LED	2026-10-19	2026-10-19 09:00:00	1212	1211	26713.05	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W44-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W43-SA-LED-MOD-RM-LED	2026-10-12	2026-10-12 09:00:00	1212	1211	14461.20	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W43-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W42-SA-LED-MOD-RM-LED	2026-10-05	2026-10-05 09:00:00	1212	1211	30730.05	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W42-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W41-SA-LED-MOD-RM-LED	2026-09-28	2026-09-28 09:00:00	1212	1211	31131.75	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W41-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W40-SA-LED-MOD-RM-LED	2026-09-28	2026-09-28 09:00:00	1212	1211	14059.50	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W40-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W51-SA-LED-MOD-RM-PCB	2026-12-07	2026-12-07 09:00:00	1212	1211	6368.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W51-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W50-SA-LED-MOD-RM-PCB	2026-11-30	2026-11-30 09:00:00	1212	1211	4352.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W50-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W49-SA-LED-MOD-RM-PCB	2026-11-23	2026-11-23 09:00:00	1212	1211	3968.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W49-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W48-SA-LED-MOD-RM-PCB	2026-11-16	2026-11-16 09:00:00	1212	1211	2944.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W48-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W47-SA-LED-MOD-RM-PCB	2026-11-09	2026-11-09 09:00:00	1212	1211	5696.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W47-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W46-SA-LED-MOD-RM-PCB	2026-11-02	2026-11-02 09:00:00	1212	1211	6080.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W46-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W44-SA-LED-MOD-RM-PCB	2026-10-19	2026-10-19 09:00:00	1212	1211	4256.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W44-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W43-SA-LED-MOD-RM-PCB	2026-10-12	2026-10-12 09:00:00	1212	1211	2304.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W43-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W42-SA-LED-MOD-RM-PCB	2026-10-05	2026-10-05 09:00:00	1212	1211	4896.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W42-SA-LED-MOD-RM-PCB
JE-AR-SO-0053	2026-12-25	2026-12-25 16:00:00	1141	4101	48750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0053
JE-MI-WO-2026-W41-SA-LED-MOD-RM-PCB	2026-09-28	2026-09-28 09:00:00	1212	1211	4960.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W41-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W40-SA-LED-MOD-RM-PCB	2026-09-28	2026-09-28 09:00:00	1212	1211	2240.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W40-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W51-SA-LED-MOD-RM-PASTE	2026-12-07	2026-12-07 09:00:00	1212	1211	2388.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W51-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W50-SA-LED-MOD-RM-PASTE	2026-11-30	2026-11-30 09:00:00	1212	1211	1632.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W50-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W49-SA-LED-MOD-RM-PASTE	2026-11-23	2026-11-23 09:00:00	1212	1211	1488.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W49-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W48-SA-LED-MOD-RM-PASTE	2026-11-16	2026-11-16 09:00:00	1212	1211	1104.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W48-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W47-SA-LED-MOD-RM-PASTE	2026-11-09	2026-11-09 09:00:00	1212	1211	2136.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W47-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W46-SA-LED-MOD-RM-PASTE	2026-11-02	2026-11-02 09:00:00	1212	1211	2280.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W46-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W44-SA-LED-MOD-RM-PASTE	2026-10-19	2026-10-19 09:00:00	1212	1211	1596.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W44-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W43-SA-LED-MOD-RM-PASTE	2026-10-12	2026-10-12 09:00:00	1212	1211	864.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W43-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W42-SA-LED-MOD-RM-PASTE	2026-10-05	2026-10-05 09:00:00	1212	1211	1836.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W42-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W41-SA-LED-MOD-RM-PASTE	2026-09-28	2026-09-28 09:00:00	1212	1211	1860.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W41-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W40-SA-LED-MOD-RM-PASTE	2026-09-28	2026-09-28 09:00:00	1212	1211	840.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W40-SA-LED-MOD-RM-PASTE
JE-MI-WO-2026-W51-SA-DRV-RM-IC	2026-12-07	2026-12-07 09:00:00	1212	1211	7600.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W51-SA-DRV-RM-IC
JE-MI-WO-2026-W50-SA-DRV-RM-IC	2026-11-30	2026-11-30 09:00:00	1212	1211	3800.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W50-SA-DRV-RM-IC
JE-MI-WO-2026-W49-SA-DRV-RM-IC	2026-11-23	2026-11-23 09:00:00	1212	1211	3800.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W49-SA-DRV-RM-IC
JE-MI-WO-2026-W48-SA-DRV-RM-IC	2026-11-16	2026-11-16 09:00:00	1212	1211	3800.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W48-SA-DRV-RM-IC
JE-MI-WO-2026-W47-SA-DRV-RM-IC	2026-11-09	2026-11-09 09:00:00	1212	1211	3800.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W47-SA-DRV-RM-IC
JE-MI-WO-2026-W46-SA-DRV-RM-IC	2026-11-02	2026-11-02 09:00:00	1212	1211	7600.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W46-SA-DRV-RM-IC
JE-MI-WO-2026-W44-SA-DRV-RM-IC	2026-10-19	2026-10-19 09:00:00	1212	1211	7600.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W44-SA-DRV-RM-IC
JE-MI-WO-2026-W42-SA-DRV-RM-IC	2026-10-05	2026-10-05 09:00:00	1212	1211	3800.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W42-SA-DRV-RM-IC
JE-MI-WO-2026-W41-SA-DRV-RM-IC	2026-09-28	2026-09-28 09:00:00	1212	1211	7600.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W41-SA-DRV-RM-IC
JE-MI-WO-2026-W40-SA-DRV-RM-IC	2026-09-28	2026-09-28 09:00:00	1212	1211	3800.00	f	\N	f	生產領料 RM-IC	material_issue	MI-WO-2026-W40-SA-DRV-RM-IC
JE-MI-WO-2026-W51-SA-DRV-RM-CAP	2026-12-07	2026-12-07 09:00:00	1212	1211	1795.20	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W51-SA-DRV-RM-CAP
JE-MI-WO-2026-W50-SA-DRV-RM-CAP	2026-11-30	2026-11-30 09:00:00	1212	1211	897.60	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W50-SA-DRV-RM-CAP
JE-MI-WO-2026-W49-SA-DRV-RM-CAP	2026-11-23	2026-11-23 09:00:00	1212	1211	897.60	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W49-SA-DRV-RM-CAP
JE-MI-WO-2026-W48-SA-DRV-RM-CAP	2026-11-16	2026-11-16 09:00:00	1212	1211	897.60	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W48-SA-DRV-RM-CAP
JE-MI-WO-2026-W47-SA-DRV-RM-CAP	2026-11-09	2026-11-09 09:00:00	1212	1211	897.60	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W47-SA-DRV-RM-CAP
JE-MI-WO-2026-W46-SA-DRV-RM-CAP	2026-11-02	2026-11-02 09:00:00	1212	1211	1795.20	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W46-SA-DRV-RM-CAP
JE-MI-WO-2026-W44-SA-DRV-RM-CAP	2026-10-19	2026-10-19 09:00:00	1212	1211	1795.20	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W44-SA-DRV-RM-CAP
JE-MI-WO-2026-W42-SA-DRV-RM-CAP	2026-10-05	2026-10-05 09:00:00	1212	1211	897.60	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W42-SA-DRV-RM-CAP
JE-MI-WO-2026-W41-SA-DRV-RM-CAP	2026-09-28	2026-09-28 09:00:00	1212	1211	1795.20	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W41-SA-DRV-RM-CAP
JE-MI-WO-2026-W40-SA-DRV-RM-CAP	2026-09-28	2026-09-28 09:00:00	1212	1211	897.60	f	\N	f	生產領料 RM-CAP	material_issue	MI-WO-2026-W40-SA-DRV-RM-CAP
JE-MI-WO-2026-W51-SA-DRV-RM-PCB-D	2026-12-07	2026-12-07 09:00:00	1212	1211	4800.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W51-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W50-SA-DRV-RM-PCB-D	2026-11-30	2026-11-30 09:00:00	1212	1211	2400.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W50-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W49-SA-DRV-RM-PCB-D	2026-11-23	2026-11-23 09:00:00	1212	1211	2400.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W49-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W48-SA-DRV-RM-PCB-D	2026-11-16	2026-11-16 09:00:00	1212	1211	2400.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W48-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W47-SA-DRV-RM-PCB-D	2026-11-09	2026-11-09 09:00:00	1212	1211	2400.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W47-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W46-SA-DRV-RM-PCB-D	2026-11-02	2026-11-02 09:00:00	1212	1211	4800.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W46-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W44-SA-DRV-RM-PCB-D	2026-10-19	2026-10-19 09:00:00	1212	1211	4800.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W44-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W42-SA-DRV-RM-PCB-D	2026-10-05	2026-10-05 09:00:00	1212	1211	2400.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W42-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W41-SA-DRV-RM-PCB-D	2026-09-28	2026-09-28 09:00:00	1212	1211	4800.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W41-SA-DRV-RM-PCB-D
JE-MI-WO-2026-W40-SA-DRV-RM-PCB-D	2026-09-28	2026-09-28 09:00:00	1212	1211	2400.00	f	\N	f	生產領料 RM-PCB-D	material_issue	MI-WO-2026-W40-SA-DRV-RM-PCB-D
JE-WO-2026-W40-FG-HIGHBAY-150-C	2026-09-28	2026-09-28 09:30:00	1212	2141	770.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W40-FG-HIGHBAY-150
JE-WO-2026-W40-FG-PANEL-40-C	2026-09-28	2026-09-28 09:30:00	1212	2141	4136.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W40-FG-PANEL-40
JE-AR-SO-0054	2026-12-25	2026-12-25 16:00:00	1141	4101	31250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0054
JE-WO-2026-W41-FG-HIGHBAY-150-C	2026-09-28	2026-09-28 09:30:00	1212	2141	1078.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W41-FG-HIGHBAY-150
JE-WO-2026-W41-FG-PANEL-40-C	2026-09-28	2026-09-28 09:30:00	1212	2141	6072.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W41-FG-PANEL-40
JE-WO-2026-W41-SA-DRV-C	2026-09-28	2026-09-28 09:30:00	1212	2141	4000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W41-SA-DRV
JE-WO-2026-W41-SA-LED-MOD-C	2026-09-28	2026-09-28 09:30:00	1212	2141	3875.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W41-SA-LED-MOD
JE-WO-2026-W42-FG-HIGHBAY-150-C	2026-10-05	2026-10-05 09:30:00	1212	2141	1848.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W42-FG-HIGHBAY-150
JE-WO-2026-W42-FG-PANEL-40-C	2026-10-05	2026-10-05 09:30:00	1212	2141	11528.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W42-FG-PANEL-40
JE-WO-2026-W42-SA-DRV-C	2026-10-05	2026-10-05 09:30:00	1212	2141	2000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W42-SA-DRV
JE-WO-2026-W42-SA-LED-MOD-C	2026-10-05	2026-10-05 09:30:00	1212	2141	3825.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W42-SA-LED-MOD
JE-WO-2026-W43-FG-HIGHBAY-150-C	2026-10-12	2026-10-12 09:30:00	1212	2141	2156.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W43-FG-HIGHBAY-150
JE-WO-2026-W43-FG-PANEL-40-C	2026-10-12	2026-10-12 09:30:00	1212	2141	11000.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W43-FG-PANEL-40
JE-WO-2026-W43-SA-LED-MOD-C	2026-10-12	2026-10-12 09:30:00	1212	2141	1800.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W43-SA-LED-MOD
JE-WO-2026-W44-FG-HIGHBAY-150-C	2026-10-19	2026-10-19 09:30:00	1212	2141	5544.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W44-FG-HIGHBAY-150
JE-WO-2026-W44-SA-DRV-C	2026-10-19	2026-10-19 09:30:00	1212	2141	4000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W44-SA-DRV
JE-WO-2026-W44-SA-LED-MOD-C	2026-10-19	2026-10-19 09:30:00	1212	2141	3325.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W44-SA-LED-MOD
JE-WO-2026-W46-FG-HIGHBAY-150-C	2026-11-02	2026-11-02 09:30:00	1212	2141	2310.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W46-FG-HIGHBAY-150
JE-WO-2026-W46-FG-PANEL-40-C	2026-11-02	2026-11-02 09:30:00	1212	2141	4576.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W46-FG-PANEL-40
JE-WO-2026-W46-SA-DRV-C	2026-11-02	2026-11-02 09:30:00	1212	2141	4000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W46-SA-DRV
JE-WO-2026-W46-SA-LED-MOD-C	2026-11-02	2026-11-02 09:30:00	1212	2141	4750.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W46-SA-LED-MOD
JE-WO-2026-W47-FG-HIGHBAY-150-C	2026-11-09	2026-11-09 09:30:00	1212	2141	4466.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W47-FG-HIGHBAY-150
JE-WO-2026-W47-FG-PANEL-40-C	2026-11-09	2026-11-09 09:30:00	1212	2141	11880.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W47-FG-PANEL-40
JE-WO-2026-W47-SA-DRV-C	2026-11-09	2026-11-09 09:30:00	1212	2141	2000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W47-SA-DRV
JE-WO-2026-W47-SA-LED-MOD-C	2026-11-09	2026-11-09 09:30:00	1212	2141	4450.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W47-SA-LED-MOD
JE-WO-2026-W48-FG-HIGHBAY-150-C	2026-11-16	2026-11-16 09:30:00	1212	2141	3696.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W48-FG-HIGHBAY-150
JE-WO-2026-W48-FG-PANEL-40-C	2026-11-16	2026-11-16 09:30:00	1212	2141	11440.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W48-FG-PANEL-40
JE-WO-2026-W48-SA-DRV-C	2026-11-16	2026-11-16 09:30:00	1212	2141	2000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W48-SA-DRV
JE-WO-2026-W48-SA-LED-MOD-C	2026-11-16	2026-11-16 09:30:00	1212	2141	2300.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W48-SA-LED-MOD
JE-WO-2026-W49-FG-HIGHBAY-150-C	2026-11-23	2026-11-23 09:30:00	1212	2141	2926.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W49-FG-HIGHBAY-150
JE-WO-2026-W49-FG-PANEL-40-C	2026-11-23	2026-11-23 09:30:00	1212	2141	4752.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W49-FG-PANEL-40
JE-WO-2026-W49-SA-DRV-C	2026-11-23	2026-11-23 09:30:00	1212	2141	2000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W49-SA-DRV
JE-WO-2026-W49-SA-LED-MOD-C	2026-11-23	2026-11-23 09:30:00	1212	2141	3100.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W49-SA-LED-MOD
JE-WO-2026-W50-FG-HIGHBAY-150-C	2026-11-30	2026-11-30 09:30:00	1212	2141	1848.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W50-FG-HIGHBAY-150
JE-WO-2026-W50-FG-PANEL-40-C	2026-11-30	2026-11-30 09:30:00	1212	2141	8800.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W50-FG-PANEL-40
JE-WO-2026-W50-SA-DRV-C	2026-11-30	2026-11-30 09:30:00	1212	2141	2000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W50-SA-DRV
JE-WO-2026-W50-SA-LED-MOD-C	2026-11-30	2026-11-30 09:30:00	1212	2141	3400.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W50-SA-LED-MOD
JE-WO-2026-W51-FG-HIGHBAY-150-C	2026-12-07	2026-12-07 09:30:00	1212	2141	3234.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W51-FG-HIGHBAY-150
JE-WO-2026-W51-FG-PANEL-40-C	2026-12-07	2026-12-07 09:30:00	1212	2141	8272.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W51-FG-PANEL-40
JE-WO-2026-W51-SA-DRV-C	2026-12-07	2026-12-07 09:30:00	1212	2141	4000.00	f	\N	f	工單加工成本 SA-DRV	work_order	WO-2026-W51-SA-DRV
JE-WO-2026-W51-SA-LED-MOD-C	2026-12-07	2026-12-07 09:30:00	1212	2141	4975.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W51-SA-LED-MOD
JE-WO-2026-W52-FG-HIGHBAY-150-C	2026-12-14	2026-12-14 09:30:00	1212	2141	2310.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W52-FG-HIGHBAY-150
JE-WO-2026-W52-FG-PANEL-40-C	2026-12-14	2026-12-14 09:30:00	1212	2141	14872.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W52-FG-PANEL-40
JE-PR-WO-2026-W40-FG-HIGHBAY-150	2026-09-28	2026-09-28 17:00:00	1213	1212	5788.13	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W40-FG-HIGHBAY-150
JE-PR-WO-2026-W40-FG-PANEL-40	2026-09-28	2026-09-28 17:00:00	1213	1212	28094.06	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W40-FG-PANEL-40
JE-PR-WO-2026-W40-SA-DRV	2026-09-28	2026-09-28 17:00:00	1211	1212	9097.60	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W40-SA-DRV
JE-PR-WO-2026-W40-SA-LED-MOD	2026-09-28	2026-09-28 17:00:00	1211	1212	18889.50	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W40-SA-LED-MOD
JE-PR-WO-2026-W41-FG-HIGHBAY-150	2026-10-05	2026-10-05 17:00:00	1213	1212	8103.38	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W41-FG-HIGHBAY-150
JE-PR-WO-2026-W41-FG-PANEL-40	2026-10-05	2026-10-05 17:00:00	1213	1212	41244.47	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W41-FG-PANEL-40
JE-PR-WO-2026-W41-SA-DRV	2026-10-05	2026-10-05 17:00:00	1211	1212	18195.20	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W41-SA-DRV
JE-PR-WO-2026-W41-SA-LED-MOD	2026-10-05	2026-10-05 17:00:00	1211	1212	41826.75	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W41-SA-LED-MOD
JE-PR-WO-2026-W42-FG-HIGHBAY-150	2026-10-12	2026-10-12 17:00:00	1213	1212	13891.51	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W42-FG-HIGHBAY-150
JE-PR-WO-2026-W42-FG-PANEL-40	2026-10-12	2026-10-12 17:00:00	1213	1212	78304.73	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W42-FG-PANEL-40
JE-PR-WO-2026-W42-SA-DRV	2026-10-12	2026-10-12 17:00:00	1211	1212	9097.60	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W42-SA-DRV
JE-PR-WO-2026-W42-SA-LED-MOD	2026-10-12	2026-10-12 17:00:00	1211	1212	41287.05	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W42-SA-LED-MOD
JE-PR-WO-2026-W43-FG-HIGHBAY-150	2026-10-19	2026-10-19 17:00:00	1213	1212	16206.76	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W43-FG-HIGHBAY-150
JE-PR-WO-2026-W43-FG-PANEL-40	2026-10-19	2026-10-19 17:00:00	1213	1212	74718.25	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W43-FG-PANEL-40
JE-PR-WO-2026-W43-SA-LED-MOD	2026-10-19	2026-10-19 17:00:00	1211	1212	19429.20	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W43-SA-LED-MOD
JE-PR-WO-2026-W45-FG-HIGHBAY-150	2026-11-02	2026-11-02 17:00:00	1213	1212	18522.02	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W45-FG-HIGHBAY-150
JE-PR-WO-2026-W45-FG-PANEL-40	2026-11-02	2026-11-02 17:00:00	1213	1212	60372.35	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W45-FG-PANEL-40
JE-PR-WO-2026-W45-SA-LED-MOD	2026-11-02	2026-11-02 17:00:00	1211	1212	22127.70	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W45-SA-LED-MOD
JE-PR-WO-2026-W46-FG-HIGHBAY-150	2026-11-09	2026-11-09 17:00:00	1213	1212	17364.39	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W46-FG-HIGHBAY-150
JE-PR-WO-2026-W46-FG-PANEL-40	2026-11-09	2026-11-09 17:00:00	1213	1212	31082.79	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W46-FG-PANEL-40
JE-PR-WO-2026-W46-SA-DRV	2026-11-09	2026-11-09 17:00:00	1211	1212	18195.20	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W46-SA-DRV
JE-PR-WO-2026-W46-SA-LED-MOD	2026-11-09	2026-11-09 17:00:00	1211	1212	51271.50	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W46-SA-LED-MOD
JE-PR-WO-2026-W47-FG-HIGHBAY-150	2026-11-16	2026-11-16 17:00:00	1213	1212	33571.15	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W47-FG-HIGHBAY-150
JE-PR-WO-2026-W47-FG-PANEL-40	2026-11-16	2026-11-16 17:00:00	1213	1212	78902.47	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W47-FG-PANEL-40
JE-PR-WO-2026-W47-SA-DRV	2026-11-16	2026-11-16 17:00:00	1211	1212	9097.60	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W47-SA-DRV
JE-PR-WO-2026-W47-SA-LED-MOD	2026-11-16	2026-11-16 17:00:00	1211	1212	48033.30	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W47-SA-LED-MOD
JE-PR-WO-2026-W48-FG-HIGHBAY-150	2026-11-23	2026-11-23 17:00:00	1213	1212	27783.02	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W48-FG-HIGHBAY-150
JE-PR-WO-2026-W48-FG-PANEL-40	2026-11-23	2026-11-23 17:00:00	1213	1212	77706.98	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W48-FG-PANEL-40
JE-PR-WO-2026-W48-SA-DRV	2026-11-23	2026-11-23 17:00:00	1211	1212	9097.60	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W48-SA-DRV
JE-PR-WO-2026-W48-SA-LED-MOD	2026-11-23	2026-11-23 17:00:00	1211	1212	24826.20	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W48-SA-LED-MOD
JE-PR-WO-2026-W49-FG-HIGHBAY-150	2026-11-30	2026-11-30 17:00:00	1213	1212	21994.89	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W49-FG-HIGHBAY-150
JE-PR-WO-2026-W49-FG-PANEL-40	2026-11-30	2026-11-30 17:00:00	1213	1212	32278.28	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W49-FG-PANEL-40
JE-PR-WO-2026-W49-SA-DRV	2026-11-30	2026-11-30 17:00:00	1211	1212	9097.60	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W49-SA-DRV
JE-PR-WO-2026-W49-SA-LED-MOD	2026-11-30	2026-11-30 17:00:00	1211	1212	33461.40	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W49-SA-LED-MOD
JE-PR-WO-2026-W50-FG-HIGHBAY-150	2026-12-07	2026-12-07 17:00:00	1213	1212	13891.51	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W50-FG-HIGHBAY-150
JE-PR-WO-2026-W50-FG-PANEL-40	2026-12-07	2026-12-07 17:00:00	1213	1212	59774.60	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W50-FG-PANEL-40
JE-PR-WO-2026-W50-SA-DRV	2026-12-07	2026-12-07 17:00:00	1211	1212	9097.60	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W50-SA-DRV
JE-PR-WO-2026-W50-SA-LED-MOD	2026-12-07	2026-12-07 17:00:00	1211	1212	36699.60	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W50-SA-LED-MOD
JE-PR-WO-2026-W51-FG-HIGHBAY-150	2026-12-14	2026-12-14 17:00:00	1213	1212	24310.15	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W51-FG-HIGHBAY-150
JE-PR-WO-2026-W51-FG-PANEL-40	2026-12-14	2026-12-14 17:00:00	1213	1212	56188.12	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W51-FG-PANEL-40
JE-PR-WO-2026-W51-SA-DRV	2026-12-14	2026-12-14 17:00:00	1211	1212	18195.20	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W51-SA-DRV
JE-PR-WO-2026-W51-SA-LED-MOD	2026-12-14	2026-12-14 17:00:00	1211	1212	53700.15	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W51-SA-LED-MOD
JE-PR-WO-2026-W52-FG-HIGHBAY-150	2026-12-21	2026-12-21 17:00:00	1213	1212	17364.39	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W52-FG-HIGHBAY-150
JE-PR-WO-2026-W52-FG-PANEL-40	2026-12-21	2026-12-21 17:00:00	1213	1212	101019.07	f	\N	f	完工入庫 FG-PANEL-40	production_receipt	PR-WO-2026-W52-FG-PANEL-40
JE-WO-2026-W47-FG-PANEL-40-X	2026-11-16	2026-11-16 17:10:00	5141	1212	1793.24	f	\N	f	工單報廢 FG-PANEL-40	work_order	WO-2026-W47-FG-PANEL-40
JE-WO-2026-W40-FG-HIGHBAY-150-V	2026-09-28	2026-09-28 17:20:00	5131	1212	28.79	f	\N	f	結轉用量差異	work_order	WO-2026-W40-FG-HIGHBAY-150
JE-WO-2026-W41-FG-HIGHBAY-150-V	2026-10-05	2026-10-05 17:20:00	5131	1212	40.30	f	\N	f	結轉用量差異	work_order	WO-2026-W41-FG-HIGHBAY-150
JE-WO-2026-W42-FG-HIGHBAY-150-V	2026-10-12	2026-10-12 17:20:00	5131	1212	69.08	f	\N	f	結轉用量差異	work_order	WO-2026-W42-FG-HIGHBAY-150
JE-WO-2026-W43-FG-HIGHBAY-150-V	2026-10-19	2026-10-19 17:20:00	5131	1212	80.60	f	\N	f	結轉用量差異	work_order	WO-2026-W43-FG-HIGHBAY-150
JE-WO-2026-W45-FG-HIGHBAY-150-V	2026-11-02	2026-11-02 17:20:00	5131	1212	92.11	f	\N	f	結轉用量差異	work_order	WO-2026-W45-FG-HIGHBAY-150
JE-WO-2026-W46-FG-HIGHBAY-150-V	2026-11-09	2026-11-09 17:20:00	5131	1212	86.36	f	\N	f	結轉用量差異	work_order	WO-2026-W46-FG-HIGHBAY-150
JE-WO-2026-W47-FG-HIGHBAY-150-V	2026-11-16	2026-11-16 17:20:00	5131	1212	166.95	f	\N	f	結轉用量差異	work_order	WO-2026-W47-FG-HIGHBAY-150
JE-WO-2026-W48-FG-HIGHBAY-150-V	2026-11-23	2026-11-23 17:20:00	5131	1212	138.17	f	\N	f	結轉用量差異	work_order	WO-2026-W48-FG-HIGHBAY-150
JE-WO-2026-W49-FG-HIGHBAY-150-V	2026-11-30	2026-11-30 17:20:00	5131	1212	109.38	f	\N	f	結轉用量差異	work_order	WO-2026-W49-FG-HIGHBAY-150
JE-WO-2026-W50-FG-HIGHBAY-150-V	2026-12-07	2026-12-07 17:20:00	5131	1212	69.08	f	\N	f	結轉用量差異	work_order	WO-2026-W50-FG-HIGHBAY-150
JE-WO-2026-W51-FG-HIGHBAY-150-V	2026-12-14	2026-12-14 17:20:00	5131	1212	120.90	f	\N	f	結轉用量差異	work_order	WO-2026-W51-FG-HIGHBAY-150
JE-WO-2026-W52-FG-HIGHBAY-150-V	2026-12-21	2026-12-21 17:20:00	5131	1212	86.36	f	\N	f	結轉用量差異	work_order	WO-2026-W52-FG-HIGHBAY-150
JE-AR-SO-0001	2026-10-02	2026-10-02 16:00:00	1141	4101	56150.00	f	\N	f	銷貨	customer_invoice	AR-SO-0001
JE-AR-SO-0002	2026-10-02	2026-10-02 16:00:00	1141	4101	41600.00	f	\N	f	銷貨	customer_invoice	AR-SO-0002
JE-AR-SO-0003	2026-10-02	2026-10-02 16:00:00	1141	4101	26250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0003
JE-AR-SO-0004	2026-10-02	2026-10-02 16:00:00	1141	4101	48750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0004
JE-AR-SO-0008	2026-10-16	2026-10-16 16:00:00	1141	4101	48750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0008
JE-AR-SO-0009	2026-10-16	2026-10-16 16:00:00	1141	4101	69200.00	f	\N	f	銷貨	customer_invoice	AR-SO-0009
JE-AR-SO-0010	2026-10-16	2026-10-16 16:00:00	1141	4101	45000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0010
JE-AR-SO-0011	2026-10-16	2026-10-16 16:00:00	1141	4101	20000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0011
JE-AR-SO-0012	2026-10-16	2026-10-16 16:00:00	1141	4101	19200.00	f	\N	f	銷貨	customer_invoice	AR-SO-0012
JE-AR-SO-0013	2026-10-23	2026-10-23 16:00:00	1141	4101	46250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0013
JE-AR-SO-0014	2026-10-23	2026-10-23 16:00:00	1141	4101	50000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0014
JE-AR-SO-0015	2026-10-23	2026-10-23 16:00:00	1141	4101	54750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0015
JE-AR-SO-0016	2026-10-23	2026-10-23 16:00:00	1141	4101	50050.00	f	\N	f	銷貨	customer_invoice	AR-SO-0016
JE-AR-SO-0017	2026-10-30	2026-10-30 16:00:00	1141	4101	32000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0017
JE-AR-SO-0018	2026-10-30	2026-10-30 16:00:00	1141	4101	41600.00	f	\N	f	銷貨	customer_invoice	AR-SO-0018
JE-AR-SO-0019	2026-10-30	2026-10-30 16:00:00	1141	4101	41600.00	f	\N	f	銷貨	customer_invoice	AR-SO-0019
JE-AR-SO-0020	2026-11-06	2026-11-06 16:00:00	1141	4101	78800.00	f	\N	f	銷貨	customer_invoice	AR-SO-0020
JE-AR-SO-0021	2026-11-06	2026-11-06 16:00:00	1141	4101	41250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0021
JE-AR-SO-0022	2026-11-06	2026-11-06 16:00:00	1141	4101	35000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0022
JE-AR-SO-0023	2026-11-06	2026-11-06 16:00:00	1141	4101	22400.00	f	\N	f	銷貨	customer_invoice	AR-SO-0023
JE-AR-SO-0024	2026-11-13	2026-11-13 16:00:00	1141	4101	57000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0024
JE-AR-SO-0025	2026-11-13	2026-11-13 16:00:00	1141	4101	56000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0025
JE-AR-SO-0026	2026-11-20	2026-11-20 16:00:00	1141	4101	30000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0026
JE-AR-SO-0027	2026-11-20	2026-11-20 16:00:00	1141	4101	38500.00	f	\N	f	銷貨	customer_invoice	AR-SO-0027
JE-AR-SO-0028	2026-11-20	2026-11-20 16:00:00	1141	4101	48000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0028
JE-AR-SO-0029	2026-11-20	2026-11-20 16:00:00	1141	4101	27500.00	f	\N	f	銷貨	customer_invoice	AR-SO-0029
JE-AR-SO-0030	2026-11-20	2026-11-20 16:00:00	1141	4101	63800.00	f	\N	f	銷貨	customer_invoice	AR-SO-0030
JE-AR-SO-0031	2026-11-20	2026-11-20 16:00:00	1141	4101	50000.00	f	\N	f	銷貨	customer_invoice	AR-SO-0031
JE-AR-SO-0032	2026-11-27	2026-11-27 16:00:00	1141	4101	61700.00	f	\N	f	銷貨	customer_invoice	AR-SO-0032
JE-AR-SO-0033	2026-11-27	2026-11-27 16:00:00	1141	4101	38400.00	f	\N	f	銷貨	customer_invoice	AR-SO-0033
JE-AR-SO-0034	2026-11-27	2026-11-27 16:00:00	1141	4101	61700.00	f	\N	f	銷貨	customer_invoice	AR-SO-0034
JE-AR-SO-0035	2026-11-27	2026-11-27 16:00:00	1141	4101	36250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0035
JE-AR-SO-0036	2026-11-27	2026-11-27 16:00:00	1141	4101	41250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0036
JE-AR-SO-0037	2026-12-04	2026-12-04 16:00:00	1141	4101	26250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0037
JE-AR-SO-0038	2026-12-04	2026-12-04 16:00:00	1141	4101	28800.00	f	\N	f	銷貨	customer_invoice	AR-SO-0038
JE-AR-SO-0039	2026-12-04	2026-12-04 16:00:00	1141	4101	38500.00	f	\N	f	銷貨	customer_invoice	AR-SO-0039
JE-AR-SO-0040	2026-12-04	2026-12-04 16:00:00	1141	4101	34750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0040
JE-AR-SO-0041	2026-12-11	2026-12-11 16:00:00	1141	4101	46250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0041
JE-AR-SO-0042	2026-12-11	2026-12-11 16:00:00	1141	4101	47500.00	f	\N	f	銷貨	customer_invoice	AR-SO-0042
JE-AR-SO-0043	2026-12-11	2026-12-11 16:00:00	1141	4101	31250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0043
JE-AR-SO-0044	2026-12-11	2026-12-11 16:00:00	1141	4101	38400.00	f	\N	f	銷貨	customer_invoice	AR-SO-0044
JE-AR-SO-0045	2026-12-18	2026-12-18 16:00:00	1141	4101	22400.00	f	\N	f	銷貨	customer_invoice	AR-SO-0045
JE-AR-SO-0046	2026-12-18	2026-12-18 16:00:00	1141	4101	42500.00	f	\N	f	銷貨	customer_invoice	AR-SO-0046
JE-AR-SO-0047	2026-12-18	2026-12-18 16:00:00	1141	4101	44800.00	f	\N	f	銷貨	customer_invoice	AR-SO-0047
JE-AR-SO-0048	2026-12-18	2026-12-18 16:00:00	1141	4101	36250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0048
JE-AR-SO-0049	2026-12-18	2026-12-18 16:00:00	1141	4101	38750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0049
JE-AR-SO-0050	2026-12-25	2026-12-25 16:00:00	1141	4101	41250.00	f	\N	f	銷貨	customer_invoice	AR-SO-0050
JE-AR-SO-0051	2026-12-25	2026-12-25 16:00:00	1141	4101	48750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0051
JE-AR-SO-0052	2026-12-25	2026-12-25 16:00:00	1141	4101	45450.00	f	\N	f	銷貨	customer_invoice	AR-SO-0052
JE-AR-SO-0055	2026-12-25	2026-12-25 16:00:00	1141	4101	43800.00	f	\N	f	銷貨	customer_invoice	AR-SO-0055
JE-SH-SO-0001-1-C	2026-10-02	2026-10-02 16:10:00	5111	1213	16139.14	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0001
JE-SH-SO-0002-1-C	2026-10-02	2026-10-02 16:10:00	5111	1213	15049.14	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0002
JE-SH-SO-0003-1-C	2026-10-02	2026-10-02 16:10:00	5111	1213	12552.67	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0003
JE-SH-SO-0004-1-C	2026-10-02	2026-10-02 16:10:00	5111	1213	23312.09	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0004
JE-SH-SO-0008-1-C	2026-10-16	2026-10-16 16:10:00	5111	1213	23312.09	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0008
JE-SH-SO-0009-1-C	2026-10-16	2026-10-16 16:10:00	5111	1213	23909.84	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0009
JE-SH-SO-0010-1-C	2026-10-16	2026-10-16 16:10:00	5111	1213	21518.86	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0010
JE-SH-SO-0011-1-C	2026-10-16	2026-10-16 16:10:00	5111	1213	9563.94	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0011
JE-SH-SO-0012-1-C	2026-10-16	2026-10-16 16:10:00	5111	1213	6945.76	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0012
JE-SH-SO-0013-1-C	2026-10-23	2026-10-23 16:10:00	5111	1213	22116.60	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0013
JE-SH-SO-0014-1-C	2026-10-23	2026-10-23 16:10:00	5111	1213	23909.84	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0014
JE-SH-SO-0015-1-C	2026-10-23	2026-10-23 16:10:00	5111	1213	18530.13	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0015
JE-SH-SO-0016-1-C	2026-10-23	2026-10-23 16:10:00	5111	1213	10161.68	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0016
JE-SH-SO-0017-1-C	2026-10-30	2026-10-30 16:10:00	5111	1213	11576.26	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0017
JE-SH-SO-0018-1-C	2026-10-30	2026-10-30 16:10:00	5111	1213	15049.14	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0018
JE-SH-SO-0019-1-C	2026-10-30	2026-10-30 16:10:00	5111	1213	15049.14	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0019
JE-SH-SO-0020-1-C	2026-11-06	2026-11-06 16:10:00	5111	1213	23909.84	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0020
JE-SH-SO-0021-1-C	2026-11-06	2026-11-06 16:10:00	5111	1213	19725.62	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0021
JE-SH-SO-0022-1-C	2026-11-06	2026-11-06 16:10:00	5111	1213	16736.89	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0022
JE-SH-SO-0023-1-C	2026-11-06	2026-11-06 16:10:00	5111	1213	8103.38	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0023
JE-SH-SO-0024-1-C	2026-11-13	2026-11-13 16:10:00	5111	1213	11576.26	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0024
JE-SH-SO-0025-1-C	2026-11-13	2026-11-13 16:10:00	5111	1213	19127.87	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0025
JE-SH-SO-0026-1-C	2026-11-20	2026-11-20 16:10:00	5111	1213	14345.90	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0026
JE-SH-SO-0027-1-C	2026-11-20	2026-11-20 16:10:00	5111	1213	10759.43	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0027
JE-SH-SO-0028-1-C	2026-11-20	2026-11-20 16:10:00	5111	1213	17364.39	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0028
JE-SH-SO-0029-1-C	2026-11-20	2026-11-20 16:10:00	5111	1213	13150.41	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0029
JE-SH-SO-0030-1-C	2026-11-20	2026-11-20 16:10:00	5111	1213	16736.89	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0030
JE-SH-SO-0031-1-C	2026-11-20	2026-11-20 16:10:00	5111	1213	23909.84	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0031
JE-SH-SO-0032-1-C	2026-11-27	2026-11-27 16:10:00	5111	1213	20323.36	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0032
JE-SH-SO-0033-1-C	2026-11-27	2026-11-27 16:10:00	5111	1213	13891.51	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0033
JE-SH-SO-0034-1-C	2026-11-27	2026-11-27 16:10:00	5111	1213	20323.36	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0034
JE-SH-SO-0035-1-C	2026-11-27	2026-11-27 16:10:00	5111	1213	17334.63	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0035
JE-SH-SO-0036-1-C	2026-11-27	2026-11-27 16:10:00	5111	1213	19725.62	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0036
JE-SH-SO-0037-1-C	2026-12-04	2026-12-04 16:10:00	5111	1213	12552.67	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0037
JE-SH-SO-0038-1-C	2026-12-04	2026-12-04 16:10:00	5111	1213	10418.63	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0038
JE-SH-SO-0039-1-C	2026-12-04	2026-12-04 16:10:00	5111	1213	10759.43	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0039
JE-SH-SO-0040-1-C	2026-12-04	2026-12-04 16:10:00	5111	1213	8966.19	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0040
JE-SH-SO-0041-1-C	2026-12-11	2026-12-11 16:10:00	5111	1213	22116.60	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0041
JE-SH-SO-0042-1-C	2026-12-11	2026-12-11 16:10:00	5111	1213	22714.35	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0042
JE-SH-SO-0043-1-C	2026-12-11	2026-12-11 16:10:00	5111	1213	14943.65	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0043
JE-SH-SO-0044-1-C	2026-12-11	2026-12-11 16:10:00	5111	1213	13891.51	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0044
JE-SH-SO-0045-1-C	2026-12-18	2026-12-18 16:10:00	5111	1213	8103.38	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0045
JE-SH-SO-0046-1-C	2026-12-18	2026-12-18 16:10:00	5111	1213	20323.36	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0046
JE-SH-SO-0047-1-C	2026-12-18	2026-12-18 16:10:00	5111	1213	16206.76	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0047
JE-SH-SO-0048-1-C	2026-12-18	2026-12-18 16:10:00	5111	1213	17334.63	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0048
JE-SH-SO-0049-1-C	2026-12-18	2026-12-18 16:10:00	5111	1213	18530.13	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0049
JE-SH-SO-0050-1-C	2026-12-25	2026-12-25 16:10:00	5111	1213	19725.62	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0050
JE-SH-SO-0051-1-C	2026-12-25	2026-12-25 16:10:00	5111	1213	23312.09	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0051
JE-SH-SO-0052-1-C	2026-12-25	2026-12-25 16:10:00	5111	1213	12552.67	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0052
JE-SH-SO-0053-1-C	2026-12-25	2026-12-25 16:10:00	5111	1213	23312.09	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0053
JE-SH-SO-0054-1-C	2026-12-25	2026-12-25 16:10:00	5111	1213	14943.65	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0054
JE-SH-SO-0055-1-C	2026-12-25	2026-12-25 16:10:00	5111	1213	10418.63	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0055
JE-SH-SO-0001-2-C	2026-10-02	2026-10-02 16:10:00	5111	1213	8103.38	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0001
JE-SH-SO-0009-2-C	2026-10-16	2026-10-16 16:10:00	5111	1213	6945.76	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0009
JE-SH-SO-0015-2-C	2026-10-23	2026-10-23 16:10:00	5111	1213	5788.13	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0015
JE-SH-SO-0016-2-C	2026-10-23	2026-10-23 16:10:00	5111	1213	10418.63	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0016
JE-SH-SO-0020-2-C	2026-11-06	2026-11-06 16:10:00	5111	1213	10418.63	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0020
JE-SH-SO-0024-2-C	2026-11-13	2026-11-13 16:10:00	5111	1213	11954.92	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0024
JE-SH-SO-0025-2-C	2026-11-13	2026-11-13 16:10:00	5111	1213	5788.13	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0025
JE-SH-SO-0027-2-C	2026-11-20	2026-11-20 16:10:00	5111	1213	5788.13	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0027
JE-SH-SO-0030-2-C	2026-11-20	2026-11-20 16:10:00	5111	1213	10418.63	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0030
JE-SH-SO-0032-2-C	2026-11-27	2026-11-27 16:10:00	5111	1213	6945.76	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0032
JE-SH-SO-0034-2-C	2026-11-27	2026-11-27 16:10:00	5111	1213	6945.76	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0034
JE-SH-SO-0039-2-C	2026-12-04	2026-12-04 16:10:00	5111	1213	5788.13	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0039
JE-SH-SO-0040-2-C	2026-12-04	2026-12-04 16:10:00	5111	1213	5788.13	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0040
JE-SH-SO-0052-2-C	2026-12-25	2026-12-25 16:10:00	5111	1213	6945.76	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0052
JE-SH-SO-0055-2-C	2026-12-25	2026-12-25 16:10:00	5111	1213	7172.95	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0055
JE-PAY-S04-1202	2026-12-02	2026-12-02 14:00:00	2111	1101	3879.09	f	\N	f	支付貨款	payment	PAY-S04-1202
JE-PAY-S02-1223	2026-12-23	2026-12-23 14:00:00	2111	1101	6200.00	f	\N	f	支付貨款	payment	PAY-S02-1223
JE-PAY-S01-1104	2026-11-04	2026-11-04 14:00:00	2111	1101	38896.00	f	\N	f	支付貨款	payment	PAY-S01-1104
JE-PAY-S03-1126	2026-11-26	2026-11-26 14:00:00	2111	1101	10625.00	f	\N	f	支付貨款	payment	PAY-S03-1126
JE-PAY-S02-1028	2026-10-28	2026-10-28 14:00:00	2111	1101	11500.00	f	\N	f	支付貨款	payment	PAY-S02-1028
JE-PAY-S04-1104	2026-11-04	2026-11-04 14:00:00	2111	1101	6549.32	f	\N	f	支付貨款	payment	PAY-S04-1104
JE-PAY-S01-1111	2026-11-11	2026-11-11 14:00:00	2111	1101	2304.00	f	\N	f	支付貨款	payment	PAY-S01-1111
JE-PAY-S01-1118	2026-11-18	2026-11-18 14:00:00	2111	1101	38256.00	f	\N	f	支付貨款	payment	PAY-S01-1118
JE-PAY-S04-1223	2026-12-23	2026-12-23 14:00:00	2111	1101	4356.73	f	\N	f	支付貨款	payment	PAY-S04-1223
JE-PAY-S04-1125	2026-11-25	2026-11-25 14:00:00	2111	1101	6274.12	f	\N	f	支付貨款	payment	PAY-S04-1125
JE-PAY-S02-1104	2026-11-04	2026-11-04 14:00:00	2111	1101	6200.00	f	\N	f	支付貨款	payment	PAY-S02-1104
JE-PAY-S01-1028	2026-10-28	2026-10-28 14:00:00	2111	1101	34800.00	f	\N	f	支付貨款	payment	PAY-S01-1028
JE-PAY-S04-1209	2026-12-09	2026-12-09 14:00:00	2111	1101	8975.99	f	\N	f	支付貨款	payment	PAY-S04-1209
JE-PAY-S05-1202	2026-12-02	2026-12-02 14:00:00	2111	1101	1500.00	f	\N	f	支付貨款	payment	PAY-S05-1202
JE-PAY-S03-1224	2026-12-24	2026-12-24 14:00:00	2111	1101	18760.00	f	\N	f	支付貨款	payment	PAY-S03-1224
JE-PAY-S04-1216	2026-12-16	2026-12-16 14:00:00	2111	1101	8402.40	f	\N	f	支付貨款	payment	PAY-S04-1216
JE-PAY-S04-1028	2026-10-28	2026-10-28 14:00:00	2111	1101	2682.72	f	\N	f	支付貨款	payment	PAY-S04-1028
JE-PAY-S04-1118	2026-11-18	2026-11-18 14:00:00	2111	1101	3454.20	f	\N	f	支付貨款	payment	PAY-S04-1118
JE-PAY-S03-1112	2026-11-12	2026-11-12 14:00:00	2111	1101	3060.00	f	\N	f	支付貨款	payment	PAY-S03-1112
JE-PAY-S01-1223	2026-12-23	2026-12-23 14:00:00	2111	1101	3968.00	f	\N	f	支付貨款	payment	PAY-S01-1223
JE-PAY-S03-1217	2026-12-17	2026-12-17 14:00:00	2111	1101	8320.00	f	\N	f	支付貨款	payment	PAY-S03-1217
JE-PAY-S04-1111	2026-11-11	2026-11-11 14:00:00	2111	1101	7208.30	f	\N	f	支付貨款	payment	PAY-S04-1111
JE-PAY-S06-1104	2026-11-04	2026-11-04 14:00:00	2111	1101	2800.00	f	\N	f	支付貨款	payment	PAY-S06-1104
JE-PAY-S02-1111	2026-11-11	2026-11-11 14:00:00	2111	1101	12000.00	f	\N	f	支付貨款	payment	PAY-S02-1111
JE-PAY-S06-1202	2026-12-02	2026-12-02 14:00:00	2111	1101	2800.00	f	\N	f	支付貨款	payment	PAY-S06-1202
JE-PAY-S02-1209	2026-12-09	2026-12-09 14:00:00	2111	1101	6200.00	f	\N	f	支付貨款	payment	PAY-S02-1209
JE-PAY-S03-1203	2026-12-03	2026-12-03 14:00:00	2111	1101	8840.00	f	\N	f	支付貨款	payment	PAY-S03-1203
JE-PAY-S03-1119	2026-11-19	2026-11-19 14:00:00	2111	1101	11135.00	f	\N	f	支付貨款	payment	PAY-S03-1119
JE-PAY-S01-1202	2026-12-02	2026-12-02 14:00:00	2111	1101	40080.00	f	\N	f	支付貨款	payment	PAY-S01-1202
JE-PAY-S06-1216	2026-12-16	2026-12-16 14:00:00	2111	1101	2800.00	f	\N	f	支付貨款	payment	PAY-S06-1216
JE-PAY-S06-1111	2026-11-11	2026-11-11 14:00:00	2111	1101	2800.00	f	\N	f	支付貨款	payment	PAY-S06-1111
JE-PAY-S02-1202	2026-12-02	2026-12-02 14:00:00	2111	1101	14600.00	f	\N	f	支付貨款	payment	PAY-S02-1202
JE-PAY-S03-1210	2026-12-10	2026-12-10 14:00:00	2111	1101	12745.00	f	\N	f	支付貨款	payment	PAY-S03-1210
JE-PAY-S01-1216	2026-12-16	2026-12-16 14:00:00	2111	1101	36944.00	f	\N	f	支付貨款	payment	PAY-S01-1216
JE-PAY-S01-1209	2026-12-09	2026-12-09 14:00:00	2111	1101	39696.00	f	\N	f	支付貨款	payment	PAY-S01-1209
JE-PAY-S02-1118	2026-11-18	2026-11-18 14:00:00	2111	1101	14600.00	f	\N	f	支付貨款	payment	PAY-S02-1118
JE-PAY-S02-1216	2026-12-16	2026-12-16 14:00:00	2111	1101	8400.00	f	\N	f	支付貨款	payment	PAY-S02-1216
JE-PAY-S06-1223	2026-12-23	2026-12-23 14:00:00	2111	1101	2800.00	f	\N	f	支付貨款	payment	PAY-S06-1223
JE-PAY-S01-1124-A	2026-11-24	2026-11-24 14:00:00	2111	1101	12624	f	\N	f	支付貨款	payment	PAY-S01-1124-A
JE-PAY-S01-1125-B	2026-11-25	2026-11-25 14:00:00	2111	1101	12100	f	\N	f	支付貨款	payment	PAY-S01-1125-B
JE-PAY-S01-1126-C	2026-11-26	2026-11-26 14:00:00	2111	1101	11900	f	\N	f	支付貨款	payment	PAY-S01-1126-C
JE-PAY-S03-1214-DUP	2026-12-14	2026-12-14 14:00:00	1191	1101	12745.00	f	\N	f	重複付款，列供應商溢付款	payment	PAY-S03-1214-DUP
JE-RC-AR-SO-0001	2026-11-02	2026-11-02 11:00:00	1101	1141	56150.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0001
JE-RC-AR-SO-0002	2026-12-01	2026-12-01 11:00:00	1101	1141	41600.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0002
JE-RC-AR-SO-0003	2026-11-16	2026-11-16 11:00:00	1101	1141	26250.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0003
JE-RC-AR-SO-0004	2026-12-01	2026-12-01 11:00:00	1101	1141	48750.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0004
JE-RC-AR-SO-0005	2026-11-09	2026-11-09 11:00:00	1101	1141	43750.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0005
JE-RC-AR-SO-0006	2026-11-09	2026-11-09 11:00:00	1101	1141	23750.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0006
JE-RC-AR-SO-0007	2026-11-23	2026-11-23 11:00:00	1101	1141	41150.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0007
JE-RC-AR-SO-0008	2026-11-16	2026-11-16 11:00:00	1101	1141	48750.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0008
JE-RC-AR-SO-0009	2026-12-15	2026-12-15 11:00:00	1101	1141	69200.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0009
JE-RC-AR-SO-0010	2026-11-16	2026-11-16 11:00:00	1101	1141	45000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0010
JE-RC-AR-SO-0011	2026-11-16	2026-11-16 11:00:00	1101	1141	20000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0011
JE-RC-AR-SO-0012	2026-11-30	2026-11-30 11:00:00	1101	1141	19200.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0012
JE-RC-AR-SO-0013	2026-12-22	2026-12-22 11:00:00	1101	1141	46250.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0013
JE-RC-AR-SO-0014	2026-12-07	2026-12-07 11:00:00	1101	1141	50000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0014
JE-RC-AR-SO-0015	2026-12-22	2026-12-22 11:00:00	1101	1141	54750.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0015
JE-RC-AR-SO-0016	2026-12-07	2026-12-07 11:00:00	1101	1141	50050.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0016
JE-RC-AR-SO-0017	2026-11-30	2026-11-30 11:00:00	1101	1141	32000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0017
JE-RC-AR-SO-0019	2026-12-14	2026-12-14 11:00:00	1101	1141	41600.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0019
JE-RC-AR-SO-0020	2026-12-07	2026-12-07 11:00:00	1101	1141	78800.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0020
JE-RC-AR-SO-0022	2026-12-07	2026-12-07 11:00:00	1101	1141	35000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0022
JE-RC-AR-SO-0024	2026-12-14	2026-12-14 11:00:00	1101	1141	57000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0024
JE-RC-AR-SO-0025	2026-12-14	2026-12-14 11:00:00	1101	1141	56000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0025
JE-RC-AR-SO-0026	2026-12-21	2026-12-21 11:00:00	1101	1141	30000.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0026
JE-RC-AR-SO-0027	2026-12-21	2026-12-21 11:00:00	1101	1141	38500.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0027
JE-RC-AR-SO-0030	2026-12-21	2026-12-21 11:00:00	1101	1141	63800.00	f	\N	f	收到貨款	receipt	RC-AR-SO-0030
JE-SAL-10	2026-10-05	2026-10-05 15:00:00	6111	1101	420000	f	\N	f	支付薪資	payroll	SAL-10
JE-SAL-11	2026-11-05	2026-11-05 15:00:00	6111	1101	420000	f	\N	f	支付薪資	payroll	SAL-11
JE-SAL-12	2026-12-04	2026-12-04 15:00:00	6111	1101	420000	f	\N	f	支付薪資	payroll	SAL-12
JE-M-A4	2026-11-22	2026-11-22 23:40:00	6111	2141	3600	f	\N	t	補登加班費	manual	JE-M-A4
JE-M-A5A	2026-12-03	2026-12-03 15:20:00	1213	4101	18500	f	\N	t	調整	manual	JE-M-A5A
JE-M-A5B	2026-12-15	2026-12-15 16:05:00	6111	2141	2200	f	\N	t	\N	manual	JE-M-A5B
JE-GR-PO-2026-W42-S03-1-S	2026-10-27	2026-10-27 10:00:00	1211	2111	4160.00	f	\N	f	採購入庫 RM-HOUSING	goods_receipt	GR-PO-2026-W42-S03-1
JE-GR-PO-2026-W43-S04-1-S	2026-10-27	2026-10-27 10:00:00	1211	2111	4738.92	f	\N	f	採購入庫 RM-DIFF	goods_receipt	GR-PO-2026-W43-S04-1
JE-GR-PO-2026-W43-S03-1-S	2026-10-27	2026-10-27 10:00:00	1211	2111	8585.00	f	\N	f	採購入庫 RM-FRAME	goods_receipt	GR-PO-2026-W43-S03-1
JE-GR-PO-2026-W43-S01-1-S	2026-10-27	2026-10-27 10:00:00	1211	2111	32500.00	f	\N	f	採購入庫 RM-LED	goods_receipt	GR-PO-2026-W43-S01-1
JE-GR-PO-2026-W43-S04-2-S	2026-10-27	2026-10-27 10:00:00	1211	2111	1535.20	f	\N	f	採購入庫 RM-LENS	goods_receipt	GR-PO-2026-W43-S04-2
JE-GR-PO-2026-W43-S01-2-S	2026-10-27	2026-10-27 10:00:00	1211	2111	2624.00	f	\N	f	採購入庫 RM-PCB	goods_receipt	GR-PO-2026-W43-S01-2
JE-GR-PO-2026-W43-S01-1-P	2026-10-27	2026-10-27 10:00:00	5121	2111	1500.00	f	\N	f	進料價格差異 RM-LED	goods_receipt	GR-PO-2026-W43-S01-1
JE-MI-WO-2026-W45-FG-PANEL-40-SA-LED-MOD	2026-10-27	2026-10-27 09:00:00	1212	1211	27254.85	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W45-FG-PANEL-40-SA-LED-MOD
JE-MI-WO-2026-W45-FG-PANEL-40-SA-DRV	2026-10-27	2026-10-27 09:00:00	1212	1211	9188.58	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W45-FG-PANEL-40-SA-DRV
JE-MI-WO-2026-W45-FG-PANEL-40-RM-FRAME	2026-10-27	2026-10-27 09:00:00	1212	1211	8585.00	f	\N	f	生產領料 RM-FRAME	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-FRAME
JE-MI-WO-2026-W45-FG-PANEL-40-RM-DIFF	2026-10-27	2026-10-27 09:00:00	1212	1211	4738.92	f	\N	f	生產領料 RM-DIFF	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-DIFF
JE-MI-WO-2026-W45-FG-PANEL-40-RM-SCREW	2026-10-27	2026-10-27 09:00:00	1212	1211	303.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-SCREW
JE-MI-WO-2026-W45-FG-PANEL-40-RM-BOX	2026-10-27	2026-10-27 09:00:00	1212	1211	1414.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-BOX
JE-MI-WO-2026-W45-FG-HIGHBAY-150-SA-LED-MOD	2026-10-27	2026-10-27 09:00:00	1212	1211	8635.20	f	\N	f	生產領料 SA-LED-MOD	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-SA-LED-MOD
JE-MI-WO-2026-W45-FG-HIGHBAY-150-SA-DRV	2026-10-27	2026-10-27 09:00:00	1212	1211	1455.62	f	\N	f	生產領料 SA-DRV	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-SA-DRV
JE-MI-WO-2026-W45-FG-HIGHBAY-150-RM-HOUSING	2026-10-27	2026-10-27 09:00:00	1212	1211	4160.00	f	\N	f	生產領料 RM-HOUSING	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-HOUSING
JE-MI-WO-2026-W45-FG-HIGHBAY-150-RM-LENS	2026-10-27	2026-10-27 09:00:00	1212	1211	1627.31	f	\N	f	生產領料 RM-LENS	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-LENS
JE-MI-WO-2026-W45-FG-HIGHBAY-150-RM-SCREW	2026-10-27	2026-10-27 09:00:00	1212	1211	48.00	f	\N	f	生產領料 RM-SCREW	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-SCREW
JE-MI-WO-2026-W45-FG-HIGHBAY-150-RM-BOX	2026-10-27	2026-10-27 09:00:00	1212	1211	224.00	f	\N	f	生產領料 RM-BOX	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-BOX
JE-MI-WO-2026-W45-SA-LED-MOD-RM-LED	2026-10-27	2026-10-27 09:00:00	1212	1211	16469.70	f	\N	f	生產領料 RM-LED	material_issue	MI-WO-2026-W45-SA-LED-MOD-RM-LED
JE-MI-WO-2026-W45-SA-LED-MOD-RM-PCB	2026-10-27	2026-10-27 09:00:00	1212	1211	2624.00	f	\N	f	生產領料 RM-PCB	material_issue	MI-WO-2026-W45-SA-LED-MOD-RM-PCB
JE-MI-WO-2026-W45-SA-LED-MOD-RM-PASTE	2026-10-27	2026-10-27 09:00:00	1212	1211	984.00	f	\N	f	生產領料 RM-PASTE	material_issue	MI-WO-2026-W45-SA-LED-MOD-RM-PASTE
JE-WO-2026-W45-FG-HIGHBAY-150-C	2026-10-27	2026-10-27 09:30:00	1212	2141	2464.00	f	\N	f	工單加工成本 FG-HIGHBAY-150	work_order	WO-2026-W45-FG-HIGHBAY-150
JE-WO-2026-W45-FG-PANEL-40-C	2026-10-27	2026-10-27 09:30:00	1212	2141	8888.00	f	\N	f	工單加工成本 FG-PANEL-40	work_order	WO-2026-W45-FG-PANEL-40
JE-WO-2026-W45-SA-LED-MOD-C	2026-10-27	2026-10-27 09:30:00	1212	2141	2050.00	f	\N	f	工單加工成本 SA-LED-MOD	work_order	WO-2026-W45-SA-LED-MOD
JE-PR-WO-2026-W44-FG-HIGHBAY-150	2026-10-27	2026-10-27 17:00:00	1213	1212	41674.54	f	\N	f	完工入庫 FG-HIGHBAY-150	production_receipt	PR-WO-2026-W44-FG-HIGHBAY-150
JE-PR-WO-2026-W44-SA-DRV	2026-10-27	2026-10-27 17:00:00	1211	1212	18195.20	f	\N	f	完工入庫 SA-DRV	production_receipt	PR-WO-2026-W44-SA-DRV
JE-PR-WO-2026-W44-SA-LED-MOD	2026-10-27	2026-10-27 17:00:00	1211	1212	35890.05	f	\N	f	完工入庫 SA-LED-MOD	production_receipt	PR-WO-2026-W44-SA-LED-MOD
JE-WO-2026-W44-FG-HIGHBAY-150-V	2026-10-27	2026-10-27 17:20:00	5131	1212	207.25	f	\N	f	結轉用量差異	work_order	WO-2026-W44-FG-HIGHBAY-150
JE-AR-SO-0005	2026-10-08	2026-10-08 16:00:00	1141	4101	43750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0005
JE-AR-SO-0006	2026-10-08	2026-10-08 16:00:00	1141	4101	23750.00	f	\N	f	銷貨	customer_invoice	AR-SO-0006
JE-AR-SO-0007	2026-10-08	2026-10-08 16:00:00	1141	4101	41150.00	f	\N	f	銷貨	customer_invoice	AR-SO-0007
JE-SH-SO-0005-1-C	2026-10-08	2026-10-08 16:10:00	5111	1213	20921.11	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0005
JE-SH-SO-0006-1-C	2026-10-08	2026-10-08 16:10:00	5111	1213	11357.17	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0006
JE-SH-SO-0007-1-C	2026-10-08	2026-10-08 16:10:00	5111	1213	8966.19	f	\N	f	結轉銷貨成本 FG-PANEL-40	shipment	SH-SO-0007
JE-SH-SO-0007-2-C	2026-10-08	2026-10-08 16:10:00	5111	1213	8103.38	f	\N	f	結轉銷貨成本 FG-HIGHBAY-150	shipment	SH-SO-0007
\.


--
-- Data for Name: material_issue; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.material_issue (issue_id, wo_id, item_id, issue_date, qty) FROM stdin;
MI-WO-2026-W52-FG-PANEL-40-SA-LED-MOD	WO-2026-W52-FG-PANEL-40	SA-LED-MOD	2026-12-14	169.0000
MI-WO-2026-W51-FG-PANEL-40-SA-LED-MOD	WO-2026-W51-FG-PANEL-40	SA-LED-MOD	2026-12-07	94.0000
MI-WO-2026-W50-FG-PANEL-40-SA-LED-MOD	WO-2026-W50-FG-PANEL-40	SA-LED-MOD	2026-11-30	100.0000
MI-WO-2026-W49-FG-PANEL-40-SA-LED-MOD	WO-2026-W49-FG-PANEL-40	SA-LED-MOD	2026-11-23	54.0000
MI-WO-2026-W48-FG-PANEL-40-SA-LED-MOD	WO-2026-W48-FG-PANEL-40	SA-LED-MOD	2026-11-16	130.0000
MI-WO-2026-W47-FG-PANEL-40-SA-LED-MOD	WO-2026-W47-FG-PANEL-40	SA-LED-MOD	2026-11-09	135.0000
MI-WO-2026-W46-FG-PANEL-40-SA-LED-MOD	WO-2026-W46-FG-PANEL-40	SA-LED-MOD	2026-11-02	52.0000
MI-WO-2026-W43-FG-PANEL-40-SA-LED-MOD	WO-2026-W43-FG-PANEL-40	SA-LED-MOD	2026-10-12	125.0000
MI-WO-2026-W42-FG-PANEL-40-SA-LED-MOD	WO-2026-W42-FG-PANEL-40	SA-LED-MOD	2026-10-05	131.0000
MI-WO-2026-W41-FG-PANEL-40-SA-LED-MOD	WO-2026-W41-FG-PANEL-40	SA-LED-MOD	2026-09-28	69.0000
MI-WO-2026-W40-FG-PANEL-40-SA-LED-MOD	WO-2026-W40-FG-PANEL-40	SA-LED-MOD	2026-09-28	47.0000
MI-WO-2026-W52-FG-PANEL-40-SA-DRV	WO-2026-W52-FG-PANEL-40	SA-DRV	2026-12-14	169.0000
MI-WO-2026-W51-FG-PANEL-40-SA-DRV	WO-2026-W51-FG-PANEL-40	SA-DRV	2026-12-07	94.0000
MI-WO-2026-W50-FG-PANEL-40-SA-DRV	WO-2026-W50-FG-PANEL-40	SA-DRV	2026-11-30	100.0000
MI-WO-2026-W49-FG-PANEL-40-SA-DRV	WO-2026-W49-FG-PANEL-40	SA-DRV	2026-11-23	54.0000
MI-WO-2026-W48-FG-PANEL-40-SA-DRV	WO-2026-W48-FG-PANEL-40	SA-DRV	2026-11-16	130.0000
MI-WO-2026-W47-FG-PANEL-40-SA-DRV	WO-2026-W47-FG-PANEL-40	SA-DRV	2026-11-09	135.0000
MI-WO-2026-W46-FG-PANEL-40-SA-DRV	WO-2026-W46-FG-PANEL-40	SA-DRV	2026-11-02	52.0000
MI-WO-2026-W43-FG-PANEL-40-SA-DRV	WO-2026-W43-FG-PANEL-40	SA-DRV	2026-10-12	125.0000
MI-WO-2026-W42-FG-PANEL-40-SA-DRV	WO-2026-W42-FG-PANEL-40	SA-DRV	2026-10-05	131.0000
MI-WO-2026-W41-FG-PANEL-40-SA-DRV	WO-2026-W41-FG-PANEL-40	SA-DRV	2026-09-28	69.0000
MI-WO-2026-W40-FG-PANEL-40-SA-DRV	WO-2026-W40-FG-PANEL-40	SA-DRV	2026-09-28	47.0000
MI-WO-2026-W52-FG-PANEL-40-RM-FRAME	WO-2026-W52-FG-PANEL-40	RM-FRAME	2026-12-14	169.0000
MI-WO-2026-W51-FG-PANEL-40-RM-FRAME	WO-2026-W51-FG-PANEL-40	RM-FRAME	2026-12-07	94.0000
MI-WO-2026-W50-FG-PANEL-40-RM-FRAME	WO-2026-W50-FG-PANEL-40	RM-FRAME	2026-11-30	100.0000
MI-WO-2026-W49-FG-PANEL-40-RM-FRAME	WO-2026-W49-FG-PANEL-40	RM-FRAME	2026-11-23	54.0000
MI-WO-2026-W48-FG-PANEL-40-RM-FRAME	WO-2026-W48-FG-PANEL-40	RM-FRAME	2026-11-16	130.0000
MI-WO-2026-W47-FG-PANEL-40-RM-FRAME	WO-2026-W47-FG-PANEL-40	RM-FRAME	2026-11-09	135.0000
MI-WO-2026-W46-FG-PANEL-40-RM-FRAME	WO-2026-W46-FG-PANEL-40	RM-FRAME	2026-11-02	52.0000
MI-WO-2026-W43-FG-PANEL-40-RM-FRAME	WO-2026-W43-FG-PANEL-40	RM-FRAME	2026-10-12	125.0000
MI-WO-2026-W42-FG-PANEL-40-RM-FRAME	WO-2026-W42-FG-PANEL-40	RM-FRAME	2026-10-05	131.0000
MI-WO-2026-W41-FG-PANEL-40-RM-FRAME	WO-2026-W41-FG-PANEL-40	RM-FRAME	2026-09-28	69.0000
MI-WO-2026-W40-FG-PANEL-40-RM-FRAME	WO-2026-W40-FG-PANEL-40	RM-FRAME	2026-09-28	47.0000
MI-WO-2026-W52-FG-PANEL-40-RM-DIFF	WO-2026-W52-FG-PANEL-40	RM-DIFF	2026-12-14	172.3800
MI-WO-2026-W51-FG-PANEL-40-RM-DIFF	WO-2026-W51-FG-PANEL-40	RM-DIFF	2026-12-07	95.8800
MI-WO-2026-W50-FG-PANEL-40-RM-DIFF	WO-2026-W50-FG-PANEL-40	RM-DIFF	2026-11-30	102.0000
MI-WO-2026-W49-FG-PANEL-40-RM-DIFF	WO-2026-W49-FG-PANEL-40	RM-DIFF	2026-11-23	55.0800
MI-WO-2026-W48-FG-PANEL-40-RM-DIFF	WO-2026-W48-FG-PANEL-40	RM-DIFF	2026-11-16	132.6000
MI-WO-2026-W47-FG-PANEL-40-RM-DIFF	WO-2026-W47-FG-PANEL-40	RM-DIFF	2026-11-09	137.7000
MI-WO-2026-W46-FG-PANEL-40-RM-DIFF	WO-2026-W46-FG-PANEL-40	RM-DIFF	2026-11-02	53.0400
MI-WO-2026-W43-FG-PANEL-40-RM-DIFF	WO-2026-W43-FG-PANEL-40	RM-DIFF	2026-10-12	127.5000
MI-WO-2026-W42-FG-PANEL-40-RM-DIFF	WO-2026-W42-FG-PANEL-40	RM-DIFF	2026-10-05	133.6200
MI-WO-2026-W41-FG-PANEL-40-RM-DIFF	WO-2026-W41-FG-PANEL-40	RM-DIFF	2026-09-28	70.3800
MI-WO-2026-W40-FG-PANEL-40-RM-DIFF	WO-2026-W40-FG-PANEL-40	RM-DIFF	2026-09-28	47.9400
MI-WO-2026-W52-FG-PANEL-40-RM-SCREW	WO-2026-W52-FG-PANEL-40	RM-SCREW	2026-12-14	169.0000
MI-WO-2026-W51-FG-PANEL-40-RM-SCREW	WO-2026-W51-FG-PANEL-40	RM-SCREW	2026-12-07	94.0000
MI-WO-2026-W50-FG-PANEL-40-RM-SCREW	WO-2026-W50-FG-PANEL-40	RM-SCREW	2026-11-30	100.0000
MI-WO-2026-W49-FG-PANEL-40-RM-SCREW	WO-2026-W49-FG-PANEL-40	RM-SCREW	2026-11-23	54.0000
MI-WO-2026-W48-FG-PANEL-40-RM-SCREW	WO-2026-W48-FG-PANEL-40	RM-SCREW	2026-11-16	130.0000
MI-WO-2026-W47-FG-PANEL-40-RM-SCREW	WO-2026-W47-FG-PANEL-40	RM-SCREW	2026-11-09	135.0000
MI-WO-2026-W46-FG-PANEL-40-RM-SCREW	WO-2026-W46-FG-PANEL-40	RM-SCREW	2026-11-02	52.0000
MI-WO-2026-W43-FG-PANEL-40-RM-SCREW	WO-2026-W43-FG-PANEL-40	RM-SCREW	2026-10-12	125.0000
MI-WO-2026-W42-FG-PANEL-40-RM-SCREW	WO-2026-W42-FG-PANEL-40	RM-SCREW	2026-10-05	131.0000
MI-WO-2026-W41-FG-PANEL-40-RM-SCREW	WO-2026-W41-FG-PANEL-40	RM-SCREW	2026-09-28	69.0000
MI-WO-2026-W40-FG-PANEL-40-RM-SCREW	WO-2026-W40-FG-PANEL-40	RM-SCREW	2026-09-28	47.0000
MI-WO-2026-W52-FG-PANEL-40-RM-BOX	WO-2026-W52-FG-PANEL-40	RM-BOX	2026-12-14	169.0000
MI-WO-2026-W51-FG-PANEL-40-RM-BOX	WO-2026-W51-FG-PANEL-40	RM-BOX	2026-12-07	94.0000
MI-WO-2026-W50-FG-PANEL-40-RM-BOX	WO-2026-W50-FG-PANEL-40	RM-BOX	2026-11-30	100.0000
MI-WO-2026-W49-FG-PANEL-40-RM-BOX	WO-2026-W49-FG-PANEL-40	RM-BOX	2026-11-23	54.0000
MI-WO-2026-W48-FG-PANEL-40-RM-BOX	WO-2026-W48-FG-PANEL-40	RM-BOX	2026-11-16	130.0000
MI-WO-2026-W47-FG-PANEL-40-RM-BOX	WO-2026-W47-FG-PANEL-40	RM-BOX	2026-11-09	135.0000
MI-WO-2026-W46-FG-PANEL-40-RM-BOX	WO-2026-W46-FG-PANEL-40	RM-BOX	2026-11-02	52.0000
MI-WO-2026-W43-FG-PANEL-40-RM-BOX	WO-2026-W43-FG-PANEL-40	RM-BOX	2026-10-12	125.0000
MI-WO-2026-W42-FG-PANEL-40-RM-BOX	WO-2026-W42-FG-PANEL-40	RM-BOX	2026-10-05	131.0000
MI-WO-2026-W41-FG-PANEL-40-RM-BOX	WO-2026-W41-FG-PANEL-40	RM-BOX	2026-09-28	69.0000
MI-WO-2026-W40-FG-PANEL-40-RM-BOX	WO-2026-W40-FG-PANEL-40	RM-BOX	2026-09-28	47.0000
MI-WO-2026-W52-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W52-FG-HIGHBAY-150	SA-LED-MOD	2026-12-14	30.0000
MI-WO-2026-W51-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W51-FG-HIGHBAY-150	SA-LED-MOD	2026-12-07	42.0000
MI-WO-2026-W50-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W50-FG-HIGHBAY-150	SA-LED-MOD	2026-11-30	24.0000
MI-WO-2026-W49-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W49-FG-HIGHBAY-150	SA-LED-MOD	2026-11-23	38.0000
MI-WO-2026-W48-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W48-FG-HIGHBAY-150	SA-LED-MOD	2026-11-16	48.0000
MI-WO-2026-W47-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W47-FG-HIGHBAY-150	SA-LED-MOD	2026-11-09	58.0000
MI-WO-2026-W46-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W46-FG-HIGHBAY-150	SA-LED-MOD	2026-11-02	30.0000
MI-WO-2026-W44-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W44-FG-HIGHBAY-150	SA-LED-MOD	2026-10-19	72.0000
MI-WO-2026-W43-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W43-FG-HIGHBAY-150	SA-LED-MOD	2026-10-12	28.0000
MI-WO-2026-W42-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W42-FG-HIGHBAY-150	SA-LED-MOD	2026-10-05	24.0000
MI-WO-2026-W41-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W41-FG-HIGHBAY-150	SA-LED-MOD	2026-09-28	14.0000
MI-WO-2026-W40-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W40-FG-HIGHBAY-150	SA-LED-MOD	2026-09-28	10.0000
MI-WO-2026-W52-FG-HIGHBAY-150-SA-DRV	WO-2026-W52-FG-HIGHBAY-150	SA-DRV	2026-12-14	15.0000
MI-WO-2026-W51-FG-HIGHBAY-150-SA-DRV	WO-2026-W51-FG-HIGHBAY-150	SA-DRV	2026-12-07	21.0000
MI-WO-2026-W50-FG-HIGHBAY-150-SA-DRV	WO-2026-W50-FG-HIGHBAY-150	SA-DRV	2026-11-30	12.0000
MI-WO-2026-W49-FG-HIGHBAY-150-SA-DRV	WO-2026-W49-FG-HIGHBAY-150	SA-DRV	2026-11-23	19.0000
MI-WO-2026-W48-FG-HIGHBAY-150-SA-DRV	WO-2026-W48-FG-HIGHBAY-150	SA-DRV	2026-11-16	24.0000
MI-WO-2026-W47-FG-HIGHBAY-150-SA-DRV	WO-2026-W47-FG-HIGHBAY-150	SA-DRV	2026-11-09	29.0000
MI-WO-2026-W46-FG-HIGHBAY-150-SA-DRV	WO-2026-W46-FG-HIGHBAY-150	SA-DRV	2026-11-02	15.0000
MI-WO-2026-W44-FG-HIGHBAY-150-SA-DRV	WO-2026-W44-FG-HIGHBAY-150	SA-DRV	2026-10-19	36.0000
MI-WO-2026-W43-FG-HIGHBAY-150-SA-DRV	WO-2026-W43-FG-HIGHBAY-150	SA-DRV	2026-10-12	14.0000
MI-WO-2026-W42-FG-HIGHBAY-150-SA-DRV	WO-2026-W42-FG-HIGHBAY-150	SA-DRV	2026-10-05	12.0000
MI-WO-2026-W41-FG-HIGHBAY-150-SA-DRV	WO-2026-W41-FG-HIGHBAY-150	SA-DRV	2026-09-28	7.0000
MI-WO-2026-W40-FG-HIGHBAY-150-SA-DRV	WO-2026-W40-FG-HIGHBAY-150	SA-DRV	2026-09-28	5.0000
MI-WO-2026-W52-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W52-FG-HIGHBAY-150	RM-HOUSING	2026-12-14	15.0000
MI-WO-2026-W51-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W51-FG-HIGHBAY-150	RM-HOUSING	2026-12-07	21.0000
MI-WO-2026-W50-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W50-FG-HIGHBAY-150	RM-HOUSING	2026-11-30	12.0000
MI-WO-2026-W49-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W49-FG-HIGHBAY-150	RM-HOUSING	2026-11-23	19.0000
MI-WO-2026-W48-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W48-FG-HIGHBAY-150	RM-HOUSING	2026-11-16	24.0000
MI-WO-2026-W47-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W47-FG-HIGHBAY-150	RM-HOUSING	2026-11-09	29.0000
MI-WO-2026-W46-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W46-FG-HIGHBAY-150	RM-HOUSING	2026-11-02	15.0000
MI-WO-2026-W44-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W44-FG-HIGHBAY-150	RM-HOUSING	2026-10-19	36.0000
MI-WO-2026-W43-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W43-FG-HIGHBAY-150	RM-HOUSING	2026-10-12	14.0000
MI-WO-2026-W42-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W42-FG-HIGHBAY-150	RM-HOUSING	2026-10-05	12.0000
MI-WO-2026-W41-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W41-FG-HIGHBAY-150	RM-HOUSING	2026-09-28	7.0000
MI-WO-2026-W40-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W40-FG-HIGHBAY-150	RM-HOUSING	2026-09-28	5.0000
MI-WO-2026-W52-FG-HIGHBAY-150-RM-LENS	WO-2026-W52-FG-HIGHBAY-150	RM-LENS	2026-12-14	16.0590
MI-WO-2026-W51-FG-HIGHBAY-150-RM-LENS	WO-2026-W51-FG-HIGHBAY-150	RM-LENS	2026-12-07	22.4826
MI-WO-2026-W50-FG-HIGHBAY-150-RM-LENS	WO-2026-W50-FG-HIGHBAY-150	RM-LENS	2026-11-30	12.8472
MI-WO-2026-W49-FG-HIGHBAY-150-RM-LENS	WO-2026-W49-FG-HIGHBAY-150	RM-LENS	2026-11-23	20.3414
MI-WO-2026-W48-FG-HIGHBAY-150-RM-LENS	WO-2026-W48-FG-HIGHBAY-150	RM-LENS	2026-11-16	25.6944
MI-WO-2026-W47-FG-HIGHBAY-150-RM-LENS	WO-2026-W47-FG-HIGHBAY-150	RM-LENS	2026-11-09	31.0474
MI-WO-2026-W46-FG-HIGHBAY-150-RM-LENS	WO-2026-W46-FG-HIGHBAY-150	RM-LENS	2026-11-02	16.0590
MI-WO-2026-W44-FG-HIGHBAY-150-RM-LENS	WO-2026-W44-FG-HIGHBAY-150	RM-LENS	2026-10-19	38.5416
MI-WO-2026-W43-FG-HIGHBAY-150-RM-LENS	WO-2026-W43-FG-HIGHBAY-150	RM-LENS	2026-10-12	14.9884
MI-WO-2026-W42-FG-HIGHBAY-150-RM-LENS	WO-2026-W42-FG-HIGHBAY-150	RM-LENS	2026-10-05	12.8472
MI-WO-2026-W41-FG-HIGHBAY-150-RM-LENS	WO-2026-W41-FG-HIGHBAY-150	RM-LENS	2026-09-28	7.4942
MI-WO-2026-W40-FG-HIGHBAY-150-RM-LENS	WO-2026-W40-FG-HIGHBAY-150	RM-LENS	2026-09-28	5.3530
MI-WO-2026-W52-FG-HIGHBAY-150-RM-SCREW	WO-2026-W52-FG-HIGHBAY-150	RM-SCREW	2026-12-14	15.0000
MI-WO-2026-W51-FG-HIGHBAY-150-RM-SCREW	WO-2026-W51-FG-HIGHBAY-150	RM-SCREW	2026-12-07	21.0000
MI-WO-2026-W50-FG-HIGHBAY-150-RM-SCREW	WO-2026-W50-FG-HIGHBAY-150	RM-SCREW	2026-11-30	12.0000
MI-WO-2026-W49-FG-HIGHBAY-150-RM-SCREW	WO-2026-W49-FG-HIGHBAY-150	RM-SCREW	2026-11-23	19.0000
MI-WO-2026-W48-FG-HIGHBAY-150-RM-SCREW	WO-2026-W48-FG-HIGHBAY-150	RM-SCREW	2026-11-16	24.0000
MI-WO-2026-W47-FG-HIGHBAY-150-RM-SCREW	WO-2026-W47-FG-HIGHBAY-150	RM-SCREW	2026-11-09	29.0000
MI-WO-2026-W46-FG-HIGHBAY-150-RM-SCREW	WO-2026-W46-FG-HIGHBAY-150	RM-SCREW	2026-11-02	15.0000
MI-WO-2026-W44-FG-HIGHBAY-150-RM-SCREW	WO-2026-W44-FG-HIGHBAY-150	RM-SCREW	2026-10-19	36.0000
MI-WO-2026-W43-FG-HIGHBAY-150-RM-SCREW	WO-2026-W43-FG-HIGHBAY-150	RM-SCREW	2026-10-12	14.0000
MI-WO-2026-W42-FG-HIGHBAY-150-RM-SCREW	WO-2026-W42-FG-HIGHBAY-150	RM-SCREW	2026-10-05	12.0000
MI-WO-2026-W41-FG-HIGHBAY-150-RM-SCREW	WO-2026-W41-FG-HIGHBAY-150	RM-SCREW	2026-09-28	7.0000
MI-WO-2026-W40-FG-HIGHBAY-150-RM-SCREW	WO-2026-W40-FG-HIGHBAY-150	RM-SCREW	2026-09-28	5.0000
MI-WO-2026-W52-FG-HIGHBAY-150-RM-BOX	WO-2026-W52-FG-HIGHBAY-150	RM-BOX	2026-12-14	15.0000
MI-WO-2026-W51-FG-HIGHBAY-150-RM-BOX	WO-2026-W51-FG-HIGHBAY-150	RM-BOX	2026-12-07	21.0000
MI-WO-2026-W50-FG-HIGHBAY-150-RM-BOX	WO-2026-W50-FG-HIGHBAY-150	RM-BOX	2026-11-30	12.0000
MI-WO-2026-W49-FG-HIGHBAY-150-RM-BOX	WO-2026-W49-FG-HIGHBAY-150	RM-BOX	2026-11-23	19.0000
MI-WO-2026-W48-FG-HIGHBAY-150-RM-BOX	WO-2026-W48-FG-HIGHBAY-150	RM-BOX	2026-11-16	24.0000
MI-WO-2026-W47-FG-HIGHBAY-150-RM-BOX	WO-2026-W47-FG-HIGHBAY-150	RM-BOX	2026-11-09	29.0000
MI-WO-2026-W46-FG-HIGHBAY-150-RM-BOX	WO-2026-W46-FG-HIGHBAY-150	RM-BOX	2026-11-02	15.0000
MI-WO-2026-W44-FG-HIGHBAY-150-RM-BOX	WO-2026-W44-FG-HIGHBAY-150	RM-BOX	2026-10-19	36.0000
MI-WO-2026-W43-FG-HIGHBAY-150-RM-BOX	WO-2026-W43-FG-HIGHBAY-150	RM-BOX	2026-10-12	14.0000
MI-WO-2026-W42-FG-HIGHBAY-150-RM-BOX	WO-2026-W42-FG-HIGHBAY-150	RM-BOX	2026-10-05	12.0000
MI-WO-2026-W41-FG-HIGHBAY-150-RM-BOX	WO-2026-W41-FG-HIGHBAY-150	RM-BOX	2026-09-28	7.0000
MI-WO-2026-W40-FG-HIGHBAY-150-RM-BOX	WO-2026-W40-FG-HIGHBAY-150	RM-BOX	2026-09-28	5.0000
MI-WO-2026-W51-SA-LED-MOD-RM-LED	WO-2026-W51-SA-LED-MOD	RM-LED	2026-12-07	6149.1000
MI-WO-2026-W50-SA-LED-MOD-RM-LED	WO-2026-W50-SA-LED-MOD	RM-LED	2026-11-30	4202.4000
MI-WO-2026-W49-SA-LED-MOD-RM-LED	WO-2026-W49-SA-LED-MOD	RM-LED	2026-11-23	3831.6000
MI-WO-2026-W48-SA-LED-MOD-RM-LED	WO-2026-W48-SA-LED-MOD	RM-LED	2026-11-16	2842.8000
MI-WO-2026-W47-SA-LED-MOD-RM-LED	WO-2026-W47-SA-LED-MOD	RM-LED	2026-11-09	5500.2000
MI-WO-2026-W46-SA-LED-MOD-RM-LED	WO-2026-W46-SA-LED-MOD	RM-LED	2026-11-02	5871.0000
MI-WO-2026-W44-SA-LED-MOD-RM-LED	WO-2026-W44-SA-LED-MOD	RM-LED	2026-10-19	4109.7000
MI-WO-2026-W43-SA-LED-MOD-RM-LED	WO-2026-W43-SA-LED-MOD	RM-LED	2026-10-12	2224.8000
MI-WO-2026-W42-SA-LED-MOD-RM-LED	WO-2026-W42-SA-LED-MOD	RM-LED	2026-10-05	4727.7000
MI-WO-2026-W41-SA-LED-MOD-RM-LED	WO-2026-W41-SA-LED-MOD	RM-LED	2026-09-28	4789.5000
MI-WO-2026-W40-SA-LED-MOD-RM-LED	WO-2026-W40-SA-LED-MOD	RM-LED	2026-09-28	2163.0000
MI-WO-2026-W51-SA-LED-MOD-RM-PCB	WO-2026-W51-SA-LED-MOD	RM-PCB	2026-12-07	199.0000
MI-WO-2026-W50-SA-LED-MOD-RM-PCB	WO-2026-W50-SA-LED-MOD	RM-PCB	2026-11-30	136.0000
MI-WO-2026-W49-SA-LED-MOD-RM-PCB	WO-2026-W49-SA-LED-MOD	RM-PCB	2026-11-23	124.0000
MI-WO-2026-W48-SA-LED-MOD-RM-PCB	WO-2026-W48-SA-LED-MOD	RM-PCB	2026-11-16	92.0000
MI-WO-2026-W47-SA-LED-MOD-RM-PCB	WO-2026-W47-SA-LED-MOD	RM-PCB	2026-11-09	178.0000
MI-WO-2026-W46-SA-LED-MOD-RM-PCB	WO-2026-W46-SA-LED-MOD	RM-PCB	2026-11-02	190.0000
MI-WO-2026-W44-SA-LED-MOD-RM-PCB	WO-2026-W44-SA-LED-MOD	RM-PCB	2026-10-19	133.0000
MI-WO-2026-W43-SA-LED-MOD-RM-PCB	WO-2026-W43-SA-LED-MOD	RM-PCB	2026-10-12	72.0000
MI-WO-2026-W42-SA-LED-MOD-RM-PCB	WO-2026-W42-SA-LED-MOD	RM-PCB	2026-10-05	153.0000
MI-WO-2026-W41-SA-LED-MOD-RM-PCB	WO-2026-W41-SA-LED-MOD	RM-PCB	2026-09-28	155.0000
MI-WO-2026-W40-SA-LED-MOD-RM-PCB	WO-2026-W40-SA-LED-MOD	RM-PCB	2026-09-28	70.0000
MI-WO-2026-W51-SA-LED-MOD-RM-PASTE	WO-2026-W51-SA-LED-MOD	RM-PASTE	2026-12-07	1.9900
MI-WO-2026-W50-SA-LED-MOD-RM-PASTE	WO-2026-W50-SA-LED-MOD	RM-PASTE	2026-11-30	1.3600
MI-WO-2026-W49-SA-LED-MOD-RM-PASTE	WO-2026-W49-SA-LED-MOD	RM-PASTE	2026-11-23	1.2400
MI-WO-2026-W48-SA-LED-MOD-RM-PASTE	WO-2026-W48-SA-LED-MOD	RM-PASTE	2026-11-16	0.9200
MI-WO-2026-W47-SA-LED-MOD-RM-PASTE	WO-2026-W47-SA-LED-MOD	RM-PASTE	2026-11-09	1.7800
MI-WO-2026-W46-SA-LED-MOD-RM-PASTE	WO-2026-W46-SA-LED-MOD	RM-PASTE	2026-11-02	1.9000
MI-WO-2026-W44-SA-LED-MOD-RM-PASTE	WO-2026-W44-SA-LED-MOD	RM-PASTE	2026-10-19	1.3300
MI-WO-2026-W43-SA-LED-MOD-RM-PASTE	WO-2026-W43-SA-LED-MOD	RM-PASTE	2026-10-12	0.7200
MI-WO-2026-W42-SA-LED-MOD-RM-PASTE	WO-2026-W42-SA-LED-MOD	RM-PASTE	2026-10-05	1.5300
MI-WO-2026-W41-SA-LED-MOD-RM-PASTE	WO-2026-W41-SA-LED-MOD	RM-PASTE	2026-09-28	1.5500
MI-WO-2026-W40-SA-LED-MOD-RM-PASTE	WO-2026-W40-SA-LED-MOD	RM-PASTE	2026-09-28	0.7000
MI-WO-2026-W51-SA-DRV-RM-IC	WO-2026-W51-SA-DRV	RM-IC	2026-12-07	200.0000
MI-WO-2026-W50-SA-DRV-RM-IC	WO-2026-W50-SA-DRV	RM-IC	2026-11-30	100.0000
MI-WO-2026-W49-SA-DRV-RM-IC	WO-2026-W49-SA-DRV	RM-IC	2026-11-23	100.0000
MI-WO-2026-W48-SA-DRV-RM-IC	WO-2026-W48-SA-DRV	RM-IC	2026-11-16	100.0000
MI-WO-2026-W47-SA-DRV-RM-IC	WO-2026-W47-SA-DRV	RM-IC	2026-11-09	100.0000
MI-WO-2026-W46-SA-DRV-RM-IC	WO-2026-W46-SA-DRV	RM-IC	2026-11-02	200.0000
MI-WO-2026-W44-SA-DRV-RM-IC	WO-2026-W44-SA-DRV	RM-IC	2026-10-19	200.0000
MI-WO-2026-W42-SA-DRV-RM-IC	WO-2026-W42-SA-DRV	RM-IC	2026-10-05	100.0000
MI-WO-2026-W41-SA-DRV-RM-IC	WO-2026-W41-SA-DRV	RM-IC	2026-09-28	200.0000
MI-WO-2026-W40-SA-DRV-RM-IC	WO-2026-W40-SA-DRV	RM-IC	2026-09-28	100.0000
MI-WO-2026-W51-SA-DRV-RM-CAP	WO-2026-W51-SA-DRV	RM-CAP	2026-12-07	816.0000
MI-WO-2026-W50-SA-DRV-RM-CAP	WO-2026-W50-SA-DRV	RM-CAP	2026-11-30	408.0000
MI-WO-2026-W49-SA-DRV-RM-CAP	WO-2026-W49-SA-DRV	RM-CAP	2026-11-23	408.0000
MI-WO-2026-W48-SA-DRV-RM-CAP	WO-2026-W48-SA-DRV	RM-CAP	2026-11-16	408.0000
MI-WO-2026-W47-SA-DRV-RM-CAP	WO-2026-W47-SA-DRV	RM-CAP	2026-11-09	408.0000
MI-WO-2026-W46-SA-DRV-RM-CAP	WO-2026-W46-SA-DRV	RM-CAP	2026-11-02	816.0000
MI-WO-2026-W44-SA-DRV-RM-CAP	WO-2026-W44-SA-DRV	RM-CAP	2026-10-19	816.0000
MI-WO-2026-W42-SA-DRV-RM-CAP	WO-2026-W42-SA-DRV	RM-CAP	2026-10-05	408.0000
MI-WO-2026-W41-SA-DRV-RM-CAP	WO-2026-W41-SA-DRV	RM-CAP	2026-09-28	816.0000
MI-WO-2026-W40-SA-DRV-RM-CAP	WO-2026-W40-SA-DRV	RM-CAP	2026-09-28	408.0000
MI-WO-2026-W51-SA-DRV-RM-PCB-D	WO-2026-W51-SA-DRV	RM-PCB-D	2026-12-07	200.0000
MI-WO-2026-W50-SA-DRV-RM-PCB-D	WO-2026-W50-SA-DRV	RM-PCB-D	2026-11-30	100.0000
MI-WO-2026-W49-SA-DRV-RM-PCB-D	WO-2026-W49-SA-DRV	RM-PCB-D	2026-11-23	100.0000
MI-WO-2026-W48-SA-DRV-RM-PCB-D	WO-2026-W48-SA-DRV	RM-PCB-D	2026-11-16	100.0000
MI-WO-2026-W47-SA-DRV-RM-PCB-D	WO-2026-W47-SA-DRV	RM-PCB-D	2026-11-09	100.0000
MI-WO-2026-W46-SA-DRV-RM-PCB-D	WO-2026-W46-SA-DRV	RM-PCB-D	2026-11-02	200.0000
MI-WO-2026-W44-SA-DRV-RM-PCB-D	WO-2026-W44-SA-DRV	RM-PCB-D	2026-10-19	200.0000
MI-WO-2026-W42-SA-DRV-RM-PCB-D	WO-2026-W42-SA-DRV	RM-PCB-D	2026-10-05	100.0000
MI-WO-2026-W41-SA-DRV-RM-PCB-D	WO-2026-W41-SA-DRV	RM-PCB-D	2026-09-28	200.0000
MI-WO-2026-W40-SA-DRV-RM-PCB-D	WO-2026-W40-SA-DRV	RM-PCB-D	2026-09-28	100.0000
MI-WO-2026-W45-FG-PANEL-40-SA-LED-MOD	WO-2026-W45-FG-PANEL-40	SA-LED-MOD	2026-10-27	101.0000
MI-WO-2026-W45-FG-PANEL-40-SA-DRV	WO-2026-W45-FG-PANEL-40	SA-DRV	2026-10-27	101.0000
MI-WO-2026-W45-FG-PANEL-40-RM-FRAME	WO-2026-W45-FG-PANEL-40	RM-FRAME	2026-10-27	101.0000
MI-WO-2026-W45-FG-PANEL-40-RM-DIFF	WO-2026-W45-FG-PANEL-40	RM-DIFF	2026-10-27	103.0200
MI-WO-2026-W45-FG-PANEL-40-RM-SCREW	WO-2026-W45-FG-PANEL-40	RM-SCREW	2026-10-27	101.0000
MI-WO-2026-W45-FG-PANEL-40-RM-BOX	WO-2026-W45-FG-PANEL-40	RM-BOX	2026-10-27	101.0000
MI-WO-2026-W45-FG-HIGHBAY-150-SA-LED-MOD	WO-2026-W45-FG-HIGHBAY-150	SA-LED-MOD	2026-10-27	32.0000
MI-WO-2026-W45-FG-HIGHBAY-150-SA-DRV	WO-2026-W45-FG-HIGHBAY-150	SA-DRV	2026-10-27	16.0000
MI-WO-2026-W45-FG-HIGHBAY-150-RM-HOUSING	WO-2026-W45-FG-HIGHBAY-150	RM-HOUSING	2026-10-27	16.0000
MI-WO-2026-W45-FG-HIGHBAY-150-RM-LENS	WO-2026-W45-FG-HIGHBAY-150	RM-LENS	2026-10-27	17.1296
MI-WO-2026-W45-FG-HIGHBAY-150-RM-SCREW	WO-2026-W45-FG-HIGHBAY-150	RM-SCREW	2026-10-27	16.0000
MI-WO-2026-W45-FG-HIGHBAY-150-RM-BOX	WO-2026-W45-FG-HIGHBAY-150	RM-BOX	2026-10-27	16.0000
MI-WO-2026-W45-SA-LED-MOD-RM-LED	WO-2026-W45-SA-LED-MOD	RM-LED	2026-10-27	2533.8000
MI-WO-2026-W45-SA-LED-MOD-RM-PCB	WO-2026-W45-SA-LED-MOD	RM-PCB	2026-10-27	82.0000
MI-WO-2026-W45-SA-LED-MOD-RM-PASTE	WO-2026-W45-SA-LED-MOD	RM-PASTE	2026-10-27	0.8200
\.


--
-- Data for Name: payment; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.payment (payment_id, supplier_id, pay_date, amount, method) FROM stdin;
PAY-S04-1202	S04	2026-12-02	3879.09	匯款
PAY-S02-1223	S02	2026-12-23	6200.00	匯款
PAY-S01-1104	S01	2026-11-04	38896.00	匯款
PAY-S03-1126	S03	2026-11-26	10625.00	匯款
PAY-S02-1028	S02	2026-10-28	11500.00	匯款
PAY-S04-1104	S04	2026-11-04	6549.32	匯款
PAY-S01-1111	S01	2026-11-11	2304.00	匯款
PAY-S01-1118	S01	2026-11-18	38256.00	匯款
PAY-S04-1223	S04	2026-12-23	4356.73	匯款
PAY-S04-1125	S04	2026-11-25	6274.12	匯款
PAY-S02-1104	S02	2026-11-04	6200.00	匯款
PAY-S01-1028	S01	2026-10-28	34800.00	匯款
PAY-S04-1209	S04	2026-12-09	8975.99	匯款
PAY-S05-1202	S05	2026-12-02	1500.00	匯款
PAY-S03-1224	S03	2026-12-24	18760.00	匯款
PAY-S04-1216	S04	2026-12-16	8402.40	匯款
PAY-S04-1028	S04	2026-10-28	2682.72	匯款
PAY-S04-1118	S04	2026-11-18	3454.20	匯款
PAY-S03-1112	S03	2026-11-12	3060.00	匯款
PAY-S01-1223	S01	2026-12-23	3968.00	匯款
PAY-S03-1217	S03	2026-12-17	8320.00	匯款
PAY-S04-1111	S04	2026-11-11	7208.30	匯款
PAY-S06-1104	S06	2026-11-04	2800.00	匯款
PAY-S02-1111	S02	2026-11-11	12000.00	匯款
PAY-S06-1202	S06	2026-12-02	2800.00	匯款
PAY-S02-1209	S02	2026-12-09	6200.00	匯款
PAY-S03-1203	S03	2026-12-03	8840.00	匯款
PAY-S03-1119	S03	2026-11-19	11135.00	匯款
PAY-S01-1202	S01	2026-12-02	40080.00	匯款
PAY-S06-1216	S06	2026-12-16	2800.00	匯款
PAY-S06-1111	S06	2026-11-11	2800.00	匯款
PAY-S02-1202	S02	2026-12-02	14600.00	匯款
PAY-S03-1210	S03	2026-12-10	12745.00	匯款
PAY-S01-1216	S01	2026-12-16	36944.00	匯款
PAY-S01-1209	S01	2026-12-09	39696.00	匯款
PAY-S02-1118	S02	2026-11-18	14600.00	匯款
PAY-S02-1216	S02	2026-12-16	8400.00	匯款
PAY-S06-1223	S06	2026-12-23	2800.00	匯款
PAY-S01-1124-A	S01	2026-11-24	12624	匯款
PAY-S01-1125-B	S01	2026-11-25	12100	匯款
PAY-S01-1126-C	S01	2026-11-26	11900	匯款
PAY-S03-1214-DUP	S03	2026-12-14	12745.00	匯款
\.


--
-- Data for Name: payment_allocation; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.payment_allocation (payment_id, ap_inv_id, amount) FROM stdin;
PAY-S01-1028	AP-PO-2026-W40-S01-1	34000.00
PAY-S01-1028	AP-PO-2026-W40-S01-2	800.00
PAY-S01-1104	AP-PO-2026-W40-S01-3	34000.00
PAY-S01-1104	AP-PO-2026-W40-S01-4	4896.00
PAY-S01-1111	AP-PO-2026-W41-S01-1	2304.00
PAY-S01-1118	AP-PO-2026-W42-S01-1	34000.00
PAY-S01-1118	AP-PO-2026-W42-S01-2	4256.00
PAY-S01-1202	AP-PO-2026-W44-S01-1	34000.00
PAY-S01-1202	AP-PO-2026-W44-S01-2	6080.00
PAY-S01-1209	AP-PO-2026-W45-S01-1	34000.00
PAY-S01-1209	AP-PO-2026-W45-S01-2	5696.00
PAY-S01-1216	AP-PO-2026-W46-S01-1	34000.00
PAY-S01-1216	AP-PO-2026-W46-S01-2	2944.00
PAY-S01-1223	AP-PO-2026-W47-S01-1	3968.00
PAY-S02-1028	AP-PO-2026-W40-S02-1	2200.00
PAY-S02-1028	AP-PO-2026-W40-S02-2	5700.00
PAY-S02-1028	AP-PO-2026-W40-S02-3	3600.00
PAY-S02-1104	AP-PO-2026-W40-S02-4	3800.00
PAY-S02-1104	AP-PO-2026-W40-S02-5	2400.00
PAY-S02-1111	AP-PO-2026-W40-S02-6	12000.00
PAY-S02-1118	AP-PO-2026-W41-S02-1	7600.00
PAY-S02-1118	AP-PO-2026-W42-S02-1	2200.00
PAY-S02-1118	AP-PO-2026-W42-S02-2	4800.00
PAY-S02-1202	AP-PO-2026-W43-S02-1	7600.00
PAY-S02-1202	AP-PO-2026-W44-S02-1	2200.00
PAY-S02-1202	AP-PO-2026-W44-S02-2	4800.00
PAY-S02-1209	AP-PO-2026-W44-S02-3	3800.00
PAY-S02-1209	AP-PO-2026-W45-S02-1	2400.00
PAY-S02-1216	AP-PO-2026-W45-S02-2	3800.00
PAY-S02-1216	AP-PO-2026-W46-S02-1	2200.00
PAY-S02-1216	AP-PO-2026-W46-S02-2	2400.00
PAY-S02-1223	AP-PO-2026-W46-S02-3	3800.00
PAY-S02-1223	AP-PO-2026-W47-S02-1	2400.00
PAY-S03-1112	AP-PO-2026-W40-S03-1	3060.00
PAY-S03-1119	AP-PO-2026-W40-S03-2	11135.00
PAY-S03-1126	AP-PO-2026-W41-S03-1	10625.00
PAY-S03-1203	AP-PO-2026-W41-S03-2	8840.00
PAY-S03-1210	AP-PO-2026-W42-S03-1	4160.00
PAY-S03-1210	AP-PO-2026-W43-S03-1	8585.00
PAY-S03-1217	AP-PO-2026-W43-S03-2	3900.00
PAY-S03-1217	AP-PO-2026-W44-S03-1	4420.00
PAY-S03-1224	AP-PO-2026-W44-S03-2	7540.00
PAY-S03-1224	AP-PO-2026-W45-S03-1	11220.00
PAY-S04-1028	AP-PO-2026-W40-S04-1	2682.72
PAY-S04-1104	AP-PO-2026-W40-S04-2	6146.52
PAY-S04-1104	AP-PO-2026-W40-S04-3	402.80
PAY-S04-1111	AP-PO-2026-W41-S04-1	5865.00
PAY-S04-1111	AP-PO-2026-W41-S04-2	1343.30
PAY-S04-1118	AP-PO-2026-W42-S04-1	3454.20
PAY-S04-1125	AP-PO-2026-W43-S04-1	4738.92
PAY-S04-1125	AP-PO-2026-W43-S04-2	1535.20
PAY-S04-1202	AP-PO-2026-W44-S04-1	2439.84
PAY-S04-1202	AP-PO-2026-W44-S04-2	1439.25
PAY-S04-1209	AP-PO-2026-W45-S04-1	6193.44
PAY-S04-1209	AP-PO-2026-W45-S04-2	2782.55
PAY-S04-1216	AP-PO-2026-W46-S04-1	6099.60
PAY-S04-1216	AP-PO-2026-W46-S04-2	2302.80
PAY-S04-1223	AP-PO-2026-W47-S04-1	2533.68
PAY-S04-1223	AP-PO-2026-W47-S04-2	1823.05
PAY-S05-1202	AP-PO-2026-W44-S05-1	1500.00
PAY-S06-1104	AP-PO-2026-W40-S06-1	2800.00
PAY-S06-1111	AP-PO-2026-W41-S06-1	2800.00
PAY-S06-1202	AP-PO-2026-W44-S06-1	2800.00
PAY-S06-1216	AP-PO-2026-W46-S06-1	2800.00
PAY-S06-1223	AP-PO-2026-W47-S06-1	2800.00
PAY-S01-1124-A	AP-PO-2026-W43-S01-1	11719.53
PAY-S01-1125-B	AP-PO-2026-W43-S01-1	11233.07
PAY-S01-1124-A	AP-PO-2026-W43-S01-2	904.47
PAY-S01-1125-B	AP-PO-2026-W43-S01-2	866.93
PAY-S01-1126-C	AP-PO-2026-W43-S01-1	11047.40
PAY-S01-1126-C	AP-PO-2026-W43-S01-2	852.60
\.


--
-- Data for Name: plan_run; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.plan_run (run_id, planned_at_label, kw_version, input_md5, mrp_result, cost_rollup) FROM stdin;
1	2026-09-28 08:30 計畫會議	0.2.0	cd92b5e600be075082edad65c5ad858e	{"periods": ["2026-W40", "2026-W41", "2026-W42", "2026-W43", "2026-W44", "2026-W45", "2026-W46", "2026-W47", "2026-W48", "2026-W49", "2026-W50", "2026-W51", "2026-W52"], "item_count": 17, "item_plans": [{"llc": 0, "item": "FG-HIGHBAY-150", "periods": [{"period": "2026-W40", "net_req": 5, "gross_req": 20, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 5, "planned_order_release": 12}, {"period": "2026-W41", "net_req": 7, "gross_req": 7, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 7, "planned_order_release": 12}, {"period": "2026-W42", "net_req": 12, "gross_req": 12, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 12, "planned_order_release": 14}, {"period": "2026-W43", "net_req": 14, "gross_req": 14, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 14, "planned_order_release": 36}, {"period": "2026-W44", "net_req": 36, "gross_req": 36, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 36, "planned_order_release": 16}, {"period": "2026-W45", "net_req": 16, "gross_req": 16, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 16, "planned_order_release": 15}, {"period": "2026-W46", "net_req": 15, "gross_req": 15, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 29}, {"period": "2026-W47", "net_req": 29, "gross_req": 29, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 29, "planned_order_release": 24}, {"period": "2026-W48", "net_req": 24, "gross_req": 24, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 24, "planned_order_release": 19}, {"period": "2026-W49", "net_req": 19, "gross_req": 19, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 19, "planned_order_release": 12}, {"period": "2026-W50", "net_req": 12, "gross_req": 12, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 12, "planned_order_release": 21}, {"period": "2026-W51", "net_req": 21, "gross_req": 21, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 21, "planned_order_release": 15}, {"period": "2026-W52", "net_req": 15, "gross_req": 15, "projected_on_hand": 10, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "WO", "safety_stock": 10, "initial_on_hand": 25, "lead_time_periods": 1}, {"llc": 0, "item": "FG-PANEL-40", "periods": [{"period": "2026-W40", "net_req": 47, "gross_req": 87, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 47, "planned_order_release": 116}, {"period": "2026-W41", "net_req": 69, "gross_req": 69, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 69, "planned_order_release": 131}, {"period": "2026-W42", "net_req": 131, "gross_req": 131, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 131, "planned_order_release": 125}, {"period": "2026-W43", "net_req": 125, "gross_req": 125, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 125, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 101}, {"period": "2026-W45", "net_req": 101, "gross_req": 101, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 101, "planned_order_release": 52}, {"period": "2026-W46", "net_req": 52, "gross_req": 52, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 52, "planned_order_release": 132}, {"period": "2026-W47", "net_req": 132, "gross_req": 132, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 132, "planned_order_release": 130}, {"period": "2026-W48", "net_req": 130, "gross_req": 130, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 130, "planned_order_release": 54}, {"period": "2026-W49", "net_req": 54, "gross_req": 54, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 54, "planned_order_release": 100}, {"period": "2026-W50", "net_req": 100, "gross_req": 100, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 94}, {"period": "2026-W51", "net_req": 94, "gross_req": 94, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 94, "planned_order_release": 169}, {"period": "2026-W52", "net_req": 169, "gross_req": 169, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 169, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "WO", "safety_stock": 20, "initial_on_hand": 60, "lead_time_periods": 1}, {"llc": 0, "item": "RM-DRV-OLD", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W41", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W45", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W47", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W49", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 0, "initial_on_hand": 36, "lead_time_periods": 1}, {"llc": 1, "item": "RM-BOX", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 128, "projected_on_hand": 172, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W41", "net_req": 71, "gross_req": 143, "projected_on_hand": 229, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W42", "net_req": 10, "gross_req": 139, "projected_on_hand": 290, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 36, "projected_on_hand": 254, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 117, "projected_on_hand": 137, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W45", "net_req": 30, "gross_req": 67, "projected_on_hand": 270, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 161, "projected_on_hand": 109, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W47", "net_req": 145, "gross_req": 154, "projected_on_hand": 155, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W48", "net_req": 18, "gross_req": 73, "projected_on_hand": 282, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W49", "net_req": 0, "gross_req": 112, "projected_on_hand": 170, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W50", "net_req": 45, "gross_req": 115, "projected_on_hand": 255, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W51", "net_req": 29, "gross_req": 184, "projected_on_hand": 271, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 271, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "MOQ", "order_type": "PO", "safety_stock": 100, "initial_on_hand": 300, "lead_time_periods": 1}, {"llc": 1, "item": "RM-DIFF", "periods": [{"period": "2026-W40", "net_req": 58.32, "gross_req": 118.32, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 58.32, "planned_order_release": 191.94}, {"period": "2026-W41", "net_req": 133.62, "gross_req": 133.62, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 133.62, "planned_order_release": 127.5}, {"period": "2026-W42", "net_req": 127.5, "gross_req": 127.5, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 127.5, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 103.02}, {"period": "2026-W44", "net_req": 103.02, "gross_req": 103.02, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 103.02, "planned_order_release": 53.04}, {"period": "2026-W45", "net_req": 53.04, "gross_req": 53.04, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 53.04, "planned_order_release": 134.64}, {"period": "2026-W46", "net_req": 134.64, "gross_req": 134.64, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 134.64, "planned_order_release": 132.6}, {"period": "2026-W47", "net_req": 132.6, "gross_req": 132.6, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 132.6, "planned_order_release": 55.08}, {"period": "2026-W48", "net_req": 55.08, "gross_req": 55.08, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 55.08, "planned_order_release": 102}, {"period": "2026-W49", "net_req": 102, "gross_req": 102, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 102, "planned_order_release": 95.88}, {"period": "2026-W50", "net_req": 95.88, "gross_req": 95.88, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 95.88, "planned_order_release": 172.38}, {"period": "2026-W51", "net_req": 172.38, "gross_req": 172.38, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 172.38, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 40, "initial_on_hand": 100, "lead_time_periods": 1}, {"llc": 1, "item": "RM-FRAME", "periods": [{"period": "2026-W40", "net_req": 36, "gross_req": 116, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 36, "planned_order_release": 167}, {"period": "2026-W41", "net_req": 131, "gross_req": 131, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 131, "planned_order_release": 125}, {"period": "2026-W42", "net_req": 125, "gross_req": 125, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 125, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 101}, {"period": "2026-W44", "net_req": 101, "gross_req": 101, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 101, "planned_order_release": 52}, {"period": "2026-W45", "net_req": 52, "gross_req": 52, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 52, "planned_order_release": 132}, {"period": "2026-W46", "net_req": 132, "gross_req": 132, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 132, "planned_order_release": 130}, {"period": "2026-W47", "net_req": 130, "gross_req": 130, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 130, "planned_order_release": 54}, {"period": "2026-W48", "net_req": 54, "gross_req": 54, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 54, "planned_order_release": 100}, {"period": "2026-W49", "net_req": 100, "gross_req": 100, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 94}, {"period": "2026-W50", "net_req": 94, "gross_req": 94, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 94, "planned_order_release": 169}, {"period": "2026-W51", "net_req": 169, "gross_req": 169, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 169, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 40, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 40, "initial_on_hand": 120, "lead_time_periods": 1}, {"llc": 1, "item": "RM-HOUSING", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 12, "projected_on_hand": 48, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W41", "net_req": 0, "gross_req": 12, "projected_on_hand": 36, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 34}, {"period": "2026-W42", "net_req": 0, "gross_req": 14, "projected_on_hand": 22, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 16}, {"period": "2026-W43", "net_req": 34, "gross_req": 36, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 34, "planned_order_release": 15}, {"period": "2026-W44", "net_req": 16, "gross_req": 16, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 16, "planned_order_release": 29}, {"period": "2026-W45", "net_req": 15, "gross_req": 15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 24}, {"period": "2026-W46", "net_req": 29, "gross_req": 29, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 29, "planned_order_release": 19}, {"period": "2026-W47", "net_req": 24, "gross_req": 24, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 24, "planned_order_release": 12}, {"period": "2026-W48", "net_req": 19, "gross_req": 19, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 19, "planned_order_release": 21}, {"period": "2026-W49", "net_req": 12, "gross_req": 12, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 12, "planned_order_release": 15}, {"period": "2026-W50", "net_req": 21, "gross_req": 21, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 21, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 15, "gross_req": 15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 20, "initial_on_hand": 60, "lead_time_periods": 2}, {"llc": 1, "item": "RM-LENS", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 12.12, "projected_on_hand": 27.88, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 4.24}, {"period": "2026-W41", "net_req": 4.24, "gross_req": 12.12, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 4.24, "planned_order_release": 14.14}, {"period": "2026-W42", "net_req": 14.14, "gross_req": 14.14, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 14.14, "planned_order_release": 36.36}, {"period": "2026-W43", "net_req": 36.36, "gross_req": 36.36, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 36.36, "planned_order_release": 16.16}, {"period": "2026-W44", "net_req": 16.16, "gross_req": 16.16, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 16.16, "planned_order_release": 15.15}, {"period": "2026-W45", "net_req": 15.15, "gross_req": 15.15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15.15, "planned_order_release": 29.29}, {"period": "2026-W46", "net_req": 29.29, "gross_req": 29.29, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 29.29, "planned_order_release": 24.24}, {"period": "2026-W47", "net_req": 24.24, "gross_req": 24.24, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 24.24, "planned_order_release": 19.19}, {"period": "2026-W48", "net_req": 19.19, "gross_req": 19.19, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 19.19, "planned_order_release": 12.12}, {"period": "2026-W49", "net_req": 12.12, "gross_req": 12.12, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 12.12, "planned_order_release": 21.21}, {"period": "2026-W50", "net_req": 21.21, "gross_req": 21.21, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 21.21, "planned_order_release": 15.15}, {"period": "2026-W51", "net_req": 15.15, "gross_req": 15.15, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 15.15, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 20, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 20, "initial_on_hand": 40, "lead_time_periods": 1}, {"llc": 1, "item": "RM-SCREW", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 128, "projected_on_hand": 672, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W41", "net_req": 0, "gross_req": 143, "projected_on_hand": 529, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 139, "projected_on_hand": 390, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 36, "projected_on_hand": 354, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 117, "projected_on_hand": 237, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 500}, {"period": "2026-W45", "net_req": 30, "gross_req": 67, "projected_on_hand": 670, "scheduled_receipts": 0, "planned_order_receipt": 500, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 161, "projected_on_hand": 509, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W47", "net_req": 0, "gross_req": 154, "projected_on_hand": 355, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 73, "projected_on_hand": 282, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 500}, {"period": "2026-W49", "net_req": 30, "gross_req": 112, "projected_on_hand": 670, "scheduled_receipts": 0, "planned_order_receipt": 500, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 0, "gross_req": 115, "projected_on_hand": 555, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 184, "projected_on_hand": 371, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 371, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "FOQ", "order_type": "PO", "safety_stock": 200, "initial_on_hand": 800, "lead_time_periods": 1}, {"llc": 1, "item": "SA-DRV", "periods": [{"period": "2026-W40", "net_req": 68, "gross_req": 128, "projected_on_hand": 62, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 300}, {"period": "2026-W41", "net_req": 111, "gross_req": 143, "projected_on_hand": 119, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W42", "net_req": 50, "gross_req": 139, "projected_on_hand": 80, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 36, "projected_on_hand": 44, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W44", "net_req": 103, "gross_req": 117, "projected_on_hand": 127, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W45", "net_req": 0, "gross_req": 67, "projected_on_hand": 60, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W46", "net_req": 131, "gross_req": 161, "projected_on_hand": 99, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W47", "net_req": 85, "gross_req": 154, "projected_on_hand": 45, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W48", "net_req": 58, "gross_req": 73, "projected_on_hand": 72, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W49", "net_req": 70, "gross_req": 112, "projected_on_hand": 60, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W50", "net_req": 85, "gross_req": 115, "projected_on_hand": 45, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W51", "net_req": 169, "gross_req": 184, "projected_on_hand": 61, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 61, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "FOQ", "order_type": "WO", "safety_stock": 30, "initial_on_hand": 90, "lead_time_periods": 1}, {"llc": 1, "item": "SA-LED-MOD", "periods": [{"period": "2026-W40", "net_req": 70, "gross_req": 140, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 70, "planned_order_release": 225}, {"period": "2026-W41", "net_req": 155, "gross_req": 155, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 155, "planned_order_release": 153}, {"period": "2026-W42", "net_req": 153, "gross_req": 153, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 153, "planned_order_release": 72}, {"period": "2026-W43", "net_req": 72, "gross_req": 72, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 72, "planned_order_release": 133}, {"period": "2026-W44", "net_req": 133, "gross_req": 133, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 133, "planned_order_release": 82}, {"period": "2026-W45", "net_req": 82, "gross_req": 82, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 82, "planned_order_release": 190}, {"period": "2026-W46", "net_req": 190, "gross_req": 190, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 190, "planned_order_release": 178}, {"period": "2026-W47", "net_req": 178, "gross_req": 178, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 178, "planned_order_release": 92}, {"period": "2026-W48", "net_req": 92, "gross_req": 92, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 92, "planned_order_release": 124}, {"period": "2026-W49", "net_req": 124, "gross_req": 124, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 124, "planned_order_release": 136}, {"period": "2026-W50", "net_req": 136, "gross_req": 136, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 136, "planned_order_release": 199}, {"period": "2026-W51", "net_req": 199, "gross_req": 199, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 199, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "WO", "safety_stock": 50, "initial_on_hand": 120, "lead_time_periods": 1}, {"llc": 2, "item": "RM-CAP", "periods": [{"period": "2026-W40", "net_req": 224, "gross_req": 1224, "projected_on_hand": 1276, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 1000}, {"period": "2026-W41", "net_req": 0, "gross_req": 408, "projected_on_hand": 868, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 868, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W43", "net_req": 448, "gross_req": 816, "projected_on_hand": 1052, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 1052, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W45", "net_req": 264, "gross_req": 816, "projected_on_hand": 1236, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 408, "projected_on_hand": 828, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W47", "net_req": 80, "gross_req": 408, "projected_on_hand": 1420, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 408, "projected_on_hand": 1012, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W49", "net_req": 0, "gross_req": 408, "projected_on_hand": 604, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 1000}, {"period": "2026-W50", "net_req": 712, "gross_req": 816, "projected_on_hand": 788, "scheduled_receipts": 0, "planned_order_receipt": 1000, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 788, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 788, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "MOQ", "order_type": "PO", "safety_stock": 500, "initial_on_hand": 1500, "lead_time_periods": 1}, {"llc": 2, "item": "RM-IC", "periods": [{"period": "2026-W40", "net_req": 150, "gross_req": 300, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 150, "planned_order_release": 250}, {"period": "2026-W41", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 200, "gross_req": 200, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 200}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 100}, {"period": "2026-W45", "net_req": 200, "gross_req": 200, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W46", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W47", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W48", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W49", "net_req": 100, "gross_req": 100, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 200, "gross_req": 200, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 100, "initial_on_hand": 250, "lead_time_periods": 2}, {"llc": 2, "item": "RM-LED", "periods": [{"period": "2026-W40", "net_req": 2952.5, "gross_req": 6952.5, "projected_on_hand": 4047.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 10000}, {"period": "2026-W41", "net_req": 2680.2, "gross_req": 4727.7, "projected_on_hand": 4319.8, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 2224.8, "projected_on_hand": 2095, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 5000}, {"period": "2026-W43", "net_req": 4014.7, "gross_req": 4109.7, "projected_on_hand": 2985.3, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W44", "net_req": 1548.5, "gross_req": 2533.8, "projected_on_hand": 5451.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W45", "net_req": 2419.5, "gross_req": 5871, "projected_on_hand": 4580.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W46", "net_req": 2919.7, "gross_req": 5500.2, "projected_on_hand": 4080.3, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W47", "net_req": 762.5, "gross_req": 2842.8, "projected_on_hand": 6237.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 3831.6, "projected_on_hand": 2405.9, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 5000}, {"period": "2026-W49", "net_req": 3796.5, "gross_req": 4202.4, "projected_on_hand": 3203.5, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 5000}, {"period": "2026-W50", "net_req": 4945.6, "gross_req": 6149.1, "projected_on_hand": 2054.4, "scheduled_receipts": 0, "planned_order_receipt": 5000, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 2054.4, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 2054.4, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "MOQ", "order_type": "PO", "safety_stock": 2000, "initial_on_hand": 6000, "lead_time_periods": 1}, {"llc": 2, "item": "RM-PASTE", "periods": [{"period": "2026-W40", "net_req": 0, "gross_req": 2.25, "projected_on_hand": 3.75, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 10}, {"period": "2026-W41", "net_req": 0, "gross_req": 1.53, "projected_on_hand": 2.22, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0.5, "gross_req": 0.72, "projected_on_hand": 11.5, "scheduled_receipts": 0, "planned_order_receipt": 10, "planned_order_release": 0}, {"period": "2026-W43", "net_req": 0, "gross_req": 1.33, "projected_on_hand": 10.17, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0.82, "projected_on_hand": 9.35, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W45", "net_req": 0, "gross_req": 1.9, "projected_on_hand": 7.45, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W46", "net_req": 0, "gross_req": 1.78, "projected_on_hand": 5.67, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W47", "net_req": 0, "gross_req": 0.92, "projected_on_hand": 4.75, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W48", "net_req": 0, "gross_req": 1.24, "projected_on_hand": 3.51, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 10}, {"period": "2026-W49", "net_req": 0, "gross_req": 1.36, "projected_on_hand": 2.15, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W50", "net_req": 1.84, "gross_req": 1.99, "projected_on_hand": 10.16, "scheduled_receipts": 0, "planned_order_receipt": 10, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 10.16, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 10.16, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "FOQ", "order_type": "PO", "safety_stock": 2, "initial_on_hand": 6, "lead_time_periods": 2}, {"llc": 2, "item": "RM-PCB", "periods": [{"period": "2026-W40", "net_req": 25, "gross_req": 225, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 25, "planned_order_release": 178}, {"period": "2026-W41", "net_req": 153, "gross_req": 153, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 153, "planned_order_release": 72}, {"period": "2026-W42", "net_req": 72, "gross_req": 72, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 72, "planned_order_release": 133}, {"period": "2026-W43", "net_req": 133, "gross_req": 133, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 133, "planned_order_release": 82}, {"period": "2026-W44", "net_req": 82, "gross_req": 82, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 82, "planned_order_release": 190}, {"period": "2026-W45", "net_req": 190, "gross_req": 190, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 190, "planned_order_release": 178}, {"period": "2026-W46", "net_req": 178, "gross_req": 178, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 178, "planned_order_release": 92}, {"period": "2026-W47", "net_req": 92, "gross_req": 92, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 92, "planned_order_release": 124}, {"period": "2026-W48", "net_req": 124, "gross_req": 124, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 124, "planned_order_release": 136}, {"period": "2026-W49", "net_req": 136, "gross_req": 136, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 136, "planned_order_release": 199}, {"period": "2026-W50", "net_req": 199, "gross_req": 199, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 199, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 100, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 100, "initial_on_hand": 300, "lead_time_periods": 1}, {"llc": 2, "item": "RM-PCB-D", "periods": [{"period": "2026-W40", "net_req": 150, "gross_req": 300, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 150, "planned_order_release": 250}, {"period": "2026-W41", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 0}, {"period": "2026-W42", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W43", "net_req": 200, "gross_req": 200, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W44", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 200}, {"period": "2026-W45", "net_req": 200, "gross_req": 200, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 100}, {"period": "2026-W46", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W47", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W48", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 100}, {"period": "2026-W49", "net_req": 100, "gross_req": 100, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 100, "planned_order_release": 200}, {"period": "2026-W50", "net_req": 200, "gross_req": 200, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 200, "planned_order_release": 0}, {"period": "2026-W51", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}, {"period": "2026-W52", "net_req": 0, "gross_req": 0, "projected_on_hand": 50, "scheduled_receipts": 0, "planned_order_receipt": 0, "planned_order_release": 0}], "lot_policy": "L4L", "order_type": "PO", "safety_stock": 50, "initial_on_hand": 200, "lead_time_periods": 1}], "planned_orders": [{"qty": 5, "item": "FG-HIGHBAY-150", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 7, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 12, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 14, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W43", "order_type": "WO", "release_period": "2026-W42"}, {"qty": 36, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W44", "order_type": "WO", "release_period": "2026-W43"}, {"qty": 16, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W45", "order_type": "WO", "release_period": "2026-W44"}, {"qty": 15, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 29, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 24, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 19, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 12, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 21, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 15, "item": "FG-HIGHBAY-150", "past_due": false, "due_period": "2026-W52", "order_type": "WO", "release_period": "2026-W51"}, {"qty": 47, "item": "FG-PANEL-40", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 69, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 131, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 125, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W43", "order_type": "WO", "release_period": "2026-W42"}, {"qty": 101, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W45", "order_type": "WO", "release_period": "2026-W44"}, {"qty": 52, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 132, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 130, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 54, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 100, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 94, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 169, "item": "FG-PANEL-40", "past_due": false, "due_period": "2026-W52", "order_type": "WO", "release_period": "2026-W51"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 200, "item": "RM-BOX", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 58.32, "item": "RM-DIFF", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 133.62, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 127.5, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 103.02, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 53.04, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 134.64, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 132.6, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 55.08, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 102, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 95.88, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 172.38, "item": "RM-DIFF", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 36, "item": "RM-FRAME", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 131, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 125, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 101, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 52, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 132, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 130, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 54, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 100, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 94, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 169, "item": "RM-FRAME", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 34, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 16, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 15, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 29, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 24, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 19, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 12, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 21, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 15, "item": "RM-HOUSING", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 4.24, "item": "RM-LENS", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 14.14, "item": "RM-LENS", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 36.36, "item": "RM-LENS", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 16.16, "item": "RM-LENS", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 15.15, "item": "RM-LENS", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 29.29, "item": "RM-LENS", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 24.24, "item": "RM-LENS", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 19.19, "item": "RM-LENS", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 12.12, "item": "RM-LENS", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 21.21, "item": "RM-LENS", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 15.15, "item": "RM-LENS", "past_due": false, "due_period": "2026-W51", "order_type": "PO", "release_period": "2026-W50"}, {"qty": 500, "item": "RM-SCREW", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 500, "item": "RM-SCREW", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 100, "item": "SA-DRV", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W44", "order_type": "WO", "release_period": "2026-W43"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 100, "item": "SA-DRV", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 200, "item": "SA-DRV", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 70, "item": "SA-LED-MOD", "past_due": true, "due_period": "2026-W40", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 155, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W41", "order_type": "WO", "release_period": "2026-W40"}, {"qty": 153, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W42", "order_type": "WO", "release_period": "2026-W41"}, {"qty": 72, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W43", "order_type": "WO", "release_period": "2026-W42"}, {"qty": 133, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W44", "order_type": "WO", "release_period": "2026-W43"}, {"qty": 82, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W45", "order_type": "WO", "release_period": "2026-W44"}, {"qty": 190, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W46", "order_type": "WO", "release_period": "2026-W45"}, {"qty": 178, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W47", "order_type": "WO", "release_period": "2026-W46"}, {"qty": 92, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W48", "order_type": "WO", "release_period": "2026-W47"}, {"qty": 124, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W49", "order_type": "WO", "release_period": "2026-W48"}, {"qty": 136, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W50", "order_type": "WO", "release_period": "2026-W49"}, {"qty": 199, "item": "SA-LED-MOD", "past_due": false, "due_period": "2026-W51", "order_type": "WO", "release_period": "2026-W50"}, {"qty": 1000, "item": "RM-CAP", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 1000, "item": "RM-CAP", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 150, "item": "RM-IC", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 100, "item": "RM-IC", "past_due": true, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 200, "item": "RM-IC", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 200, "item": "RM-IC", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 100, "item": "RM-IC", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 200, "item": "RM-IC", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 5000, "item": "RM-LED", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 5000, "item": "RM-LED", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 10, "item": "RM-PASTE", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 10, "item": "RM-PASTE", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 25, "item": "RM-PCB", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 153, "item": "RM-PCB", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 72, "item": "RM-PCB", "past_due": false, "due_period": "2026-W42", "order_type": "PO", "release_period": "2026-W41"}, {"qty": 133, "item": "RM-PCB", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 82, "item": "RM-PCB", "past_due": false, "due_period": "2026-W44", "order_type": "PO", "release_period": "2026-W43"}, {"qty": 190, "item": "RM-PCB", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 178, "item": "RM-PCB", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 92, "item": "RM-PCB", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 124, "item": "RM-PCB", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 136, "item": "RM-PCB", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 199, "item": "RM-PCB", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}, {"qty": 150, "item": "RM-PCB-D", "past_due": true, "due_period": "2026-W40", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W41", "order_type": "PO", "release_period": "2026-W40"}, {"qty": 200, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W43", "order_type": "PO", "release_period": "2026-W42"}, {"qty": 200, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W45", "order_type": "PO", "release_period": "2026-W44"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W46", "order_type": "PO", "release_period": "2026-W45"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W47", "order_type": "PO", "release_period": "2026-W46"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W48", "order_type": "PO", "release_period": "2026-W47"}, {"qty": 100, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W49", "order_type": "PO", "release_period": "2026-W48"}, {"qty": 200, "item": "RM-PCB-D", "past_due": false, "due_period": "2026-W50", "order_type": "PO", "release_period": "2026-W49"}], "planned_order_count": 143}	{"as_of": "2026-09-28", "items": {"RM-IC": {"llc": 2, "item": "RM-IC", "this_level": {"labor": 0, "material": 38, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 38, "overhead": 0, "subcontract": 0}, "total_unit_cost": 38}, "RM-BOX": {"llc": 1, "item": "RM-BOX", "this_level": {"labor": 0, "material": 14, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 14, "overhead": 0, "subcontract": 0}, "total_unit_cost": 14}, "RM-CAP": {"llc": 2, "item": "RM-CAP", "this_level": {"labor": 0, "material": 2.2, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 2.2, "overhead": 0, "subcontract": 0}, "total_unit_cost": 2.2}, "RM-LED": {"llc": 2, "item": "RM-LED", "this_level": {"labor": 0, "material": 6.5, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 6.5, "overhead": 0, "subcontract": 0}, "total_unit_cost": 6.5}, "RM-PCB": {"llc": 2, "item": "RM-PCB", "this_level": {"labor": 0, "material": 32, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 32, "overhead": 0, "subcontract": 0}, "total_unit_cost": 32}, "SA-DRV": {"llc": 1, "item": "SA-DRV", "this_level": {"labor": 12.8, "material": 0, "overhead": 7.2, "subcontract": 0}, "lower_level": {"labor": 0, "material": 70.976, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 12.8, "material": 70.976, "overhead": 7.2, "subcontract": 0}, "total_unit_cost": 90.976}, "RM-DIFF": {"llc": 1, "item": "RM-DIFF", "this_level": {"labor": 0, "material": 46, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 46, "overhead": 0, "subcontract": 0}, "total_unit_cost": 46}, "RM-LENS": {"llc": 1, "item": "RM-LENS", "this_level": {"labor": 0, "material": 95, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 95, "overhead": 0, "subcontract": 0}, "total_unit_cost": 95}, "RM-FRAME": {"llc": 1, "item": "RM-FRAME", "this_level": {"labor": 0, "material": 85, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 85, "overhead": 0, "subcontract": 0}, "total_unit_cost": 85}, "RM-PASTE": {"llc": 2, "item": "RM-PASTE", "this_level": {"labor": 0, "material": 1200, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 1200, "overhead": 0, "subcontract": 0}, "total_unit_cost": 1200}, "RM-PCB-D": {"llc": 2, "item": "RM-PCB-D", "this_level": {"labor": 0, "material": 24, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 24, "overhead": 0, "subcontract": 0}, "total_unit_cost": 24}, "RM-SCREW": {"llc": 1, "item": "RM-SCREW", "this_level": {"labor": 0, "material": 3, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 3, "overhead": 0, "subcontract": 0}, "total_unit_cost": 3}, "RM-DRV-OLD": {"llc": 3, "item": "RM-DRV-OLD", "this_level": {"labor": 0, "material": 150, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 150, "overhead": 0, "subcontract": 0}, "total_unit_cost": 150}, "RM-HOUSING": {"llc": 1, "item": "RM-HOUSING", "this_level": {"labor": 0, "material": 260, "overhead": 0, "subcontract": 0}, "lower_level": {"labor": 0, "material": 0, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 0, "material": 260, "overhead": 0, "subcontract": 0}, "total_unit_cost": 260}, "SA-LED-MOD": {"llc": 1, "item": "SA-LED-MOD", "this_level": {"labor": 16, "material": 0, "overhead": 9, "subcontract": 0}, "lower_level": {"labor": 0, "material": 244.85, "overhead": 0, "subcontract": 0}, "total_buckets": {"labor": 16, "material": 244.85, "overhead": 9, "subcontract": 0}, "total_unit_cost": 269.85}, "FG-PANEL-40": {"llc": 0, "item": "FG-PANEL-40", "this_level": {"labor": 56, "material": 0, "overhead": 32, "subcontract": 0}, "lower_level": {"labor": 28.8, "material": 464.746, "overhead": 16.2, "subcontract": 0}, "total_buckets": {"labor": 84.8, "material": 464.746, "overhead": 48.2, "subcontract": 0}, "total_unit_cost": 597.746}, "FG-HIGHBAY-150": {"llc": 0, "item": "FG-HIGHBAY-150", "this_level": {"labor": 98, "material": 0, "overhead": 56, "subcontract": 0}, "lower_level": {"labor": 44.8, "material": 933.626, "overhead": 25.2, "subcontract": 0}, "total_buckets": {"labor": 142.8, "material": 933.626, "overhead": 81.2, "subcontract": 0}, "total_unit_cost": 1157.626}}, "item_count": 17, "scrap_mode": "additive"}
\.


--
-- Data for Name: planned_order; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.planned_order (run_id, seq, item_id, order_type, release_period, due_period, qty, past_due) FROM stdin;
1	1	FG-HIGHBAY-150	WO	2026-W40	2026-W40	5	t
1	2	FG-PANEL-40	WO	2026-W40	2026-W40	47	t
1	3	RM-CAP	PO	2026-W40	2026-W40	1000	t
1	4	RM-DIFF	PO	2026-W40	2026-W40	58.32	t
1	5	RM-FRAME	PO	2026-W40	2026-W40	36	t
1	6	RM-IC	PO	2026-W40	2026-W40	150	t
1	7	RM-LED	PO	2026-W40	2026-W40	5000	t
1	8	RM-PCB	PO	2026-W40	2026-W40	25	t
1	9	RM-PCB-D	PO	2026-W40	2026-W40	150	t
1	10	SA-DRV	WO	2026-W40	2026-W40	100	t
1	11	SA-LED-MOD	WO	2026-W40	2026-W40	70	t
1	12	FG-HIGHBAY-150	WO	2026-W40	2026-W41	7	f
1	13	FG-PANEL-40	WO	2026-W40	2026-W41	69	f
1	14	RM-BOX	PO	2026-W40	2026-W41	200	f
1	15	RM-DIFF	PO	2026-W40	2026-W41	133.62	f
1	16	RM-FRAME	PO	2026-W40	2026-W41	131	f
1	17	RM-IC	PO	2026-W40	2026-W41	100	t
1	18	RM-LED	PO	2026-W40	2026-W41	5000	f
1	19	RM-LENS	PO	2026-W40	2026-W41	4.24	f
1	20	RM-PCB	PO	2026-W40	2026-W41	153	f
1	21	RM-PCB-D	PO	2026-W40	2026-W41	100	f
1	22	SA-DRV	WO	2026-W40	2026-W41	200	f
1	23	SA-LED-MOD	WO	2026-W40	2026-W41	155	f
1	24	RM-PASTE	PO	2026-W40	2026-W42	10	f
1	25	FG-HIGHBAY-150	WO	2026-W41	2026-W42	12	f
1	26	FG-PANEL-40	WO	2026-W41	2026-W42	131	f
1	27	RM-BOX	PO	2026-W41	2026-W42	200	f
1	28	RM-DIFF	PO	2026-W41	2026-W42	127.5	f
1	29	RM-FRAME	PO	2026-W41	2026-W42	125	f
1	30	RM-LENS	PO	2026-W41	2026-W42	14.14	f
1	31	RM-PCB	PO	2026-W41	2026-W42	72	f
1	32	SA-DRV	WO	2026-W41	2026-W42	100	f
1	33	SA-LED-MOD	WO	2026-W41	2026-W42	153	f
1	34	RM-HOUSING	PO	2026-W41	2026-W43	34	f
1	35	RM-IC	PO	2026-W41	2026-W43	200	f
1	36	FG-HIGHBAY-150	WO	2026-W42	2026-W43	14	f
1	37	FG-PANEL-40	WO	2026-W42	2026-W43	125	f
1	38	RM-CAP	PO	2026-W42	2026-W43	1000	f
1	39	RM-LED	PO	2026-W42	2026-W43	5000	f
1	40	RM-LENS	PO	2026-W42	2026-W43	36.36	f
1	41	RM-PCB	PO	2026-W42	2026-W43	133	f
1	42	RM-PCB-D	PO	2026-W42	2026-W43	200	f
1	43	SA-LED-MOD	WO	2026-W42	2026-W43	72	f
1	44	RM-HOUSING	PO	2026-W42	2026-W44	16	f
1	45	FG-HIGHBAY-150	WO	2026-W43	2026-W44	36	f
1	46	RM-DIFF	PO	2026-W43	2026-W44	103.02	f
1	47	RM-FRAME	PO	2026-W43	2026-W44	101	f
1	48	RM-LED	PO	2026-W43	2026-W44	5000	f
1	49	RM-LENS	PO	2026-W43	2026-W44	16.16	f
1	50	RM-PCB	PO	2026-W43	2026-W44	82	f
1	51	SA-DRV	WO	2026-W43	2026-W44	200	f
1	52	SA-LED-MOD	WO	2026-W43	2026-W44	133	f
1	53	RM-HOUSING	PO	2026-W43	2026-W45	15	f
1	54	RM-IC	PO	2026-W43	2026-W45	200	f
1	55	FG-HIGHBAY-150	WO	2026-W44	2026-W45	16	f
1	56	FG-PANEL-40	WO	2026-W44	2026-W45	101	f
1	57	RM-BOX	PO	2026-W44	2026-W45	200	f
1	58	RM-CAP	PO	2026-W44	2026-W45	1000	f
1	59	RM-DIFF	PO	2026-W44	2026-W45	53.04	f
1	60	RM-FRAME	PO	2026-W44	2026-W45	52	f
1	61	RM-LED	PO	2026-W44	2026-W45	5000	f
1	62	RM-LENS	PO	2026-W44	2026-W45	15.15	f
1	63	RM-PCB	PO	2026-W44	2026-W45	190	f
1	64	RM-PCB-D	PO	2026-W44	2026-W45	200	f
1	65	RM-SCREW	PO	2026-W44	2026-W45	500	f
1	66	SA-LED-MOD	WO	2026-W44	2026-W45	82	f
1	67	RM-HOUSING	PO	2026-W44	2026-W46	29	f
1	68	RM-IC	PO	2026-W44	2026-W46	100	f
1	69	FG-HIGHBAY-150	WO	2026-W45	2026-W46	15	f
1	70	FG-PANEL-40	WO	2026-W45	2026-W46	52	f
1	71	RM-DIFF	PO	2026-W45	2026-W46	134.64	f
1	72	RM-FRAME	PO	2026-W45	2026-W46	132	f
1	73	RM-LED	PO	2026-W45	2026-W46	5000	f
1	74	RM-LENS	PO	2026-W45	2026-W46	29.29	f
1	75	RM-PCB	PO	2026-W45	2026-W46	178	f
1	76	RM-PCB-D	PO	2026-W45	2026-W46	100	f
1	77	SA-DRV	WO	2026-W45	2026-W46	200	f
1	78	SA-LED-MOD	WO	2026-W45	2026-W46	190	f
1	79	RM-HOUSING	PO	2026-W45	2026-W47	24	f
1	80	RM-IC	PO	2026-W45	2026-W47	100	f
1	81	FG-HIGHBAY-150	WO	2026-W46	2026-W47	29	f
1	82	FG-PANEL-40	WO	2026-W46	2026-W47	132	f
1	83	RM-BOX	PO	2026-W46	2026-W47	200	f
1	84	RM-CAP	PO	2026-W46	2026-W47	1000	f
1	85	RM-DIFF	PO	2026-W46	2026-W47	132.6	f
1	86	RM-FRAME	PO	2026-W46	2026-W47	130	f
1	87	RM-LED	PO	2026-W46	2026-W47	5000	f
1	88	RM-LENS	PO	2026-W46	2026-W47	24.24	f
1	89	RM-PCB	PO	2026-W46	2026-W47	92	f
1	90	RM-PCB-D	PO	2026-W46	2026-W47	100	f
1	91	SA-DRV	WO	2026-W46	2026-W47	100	f
1	92	SA-LED-MOD	WO	2026-W46	2026-W47	178	f
1	93	RM-HOUSING	PO	2026-W46	2026-W48	19	f
1	94	RM-IC	PO	2026-W46	2026-W48	100	f
1	95	FG-HIGHBAY-150	WO	2026-W47	2026-W48	24	f
1	96	FG-PANEL-40	WO	2026-W47	2026-W48	130	f
1	97	RM-BOX	PO	2026-W47	2026-W48	200	f
1	98	RM-DIFF	PO	2026-W47	2026-W48	55.08	f
1	99	RM-FRAME	PO	2026-W47	2026-W48	54	f
1	100	RM-LENS	PO	2026-W47	2026-W48	19.19	f
1	101	RM-PCB	PO	2026-W47	2026-W48	124	f
1	102	RM-PCB-D	PO	2026-W47	2026-W48	100	f
1	103	SA-DRV	WO	2026-W47	2026-W48	100	f
1	104	SA-LED-MOD	WO	2026-W47	2026-W48	92	f
1	105	RM-HOUSING	PO	2026-W47	2026-W49	12	f
1	106	RM-IC	PO	2026-W47	2026-W49	100	f
1	107	FG-HIGHBAY-150	WO	2026-W48	2026-W49	19	f
1	108	FG-PANEL-40	WO	2026-W48	2026-W49	54	f
1	109	RM-DIFF	PO	2026-W48	2026-W49	102	f
1	110	RM-FRAME	PO	2026-W48	2026-W49	100	f
1	111	RM-LED	PO	2026-W48	2026-W49	5000	f
1	112	RM-LENS	PO	2026-W48	2026-W49	12.12	f
1	113	RM-PCB	PO	2026-W48	2026-W49	136	f
1	114	RM-PCB-D	PO	2026-W48	2026-W49	100	f
1	115	RM-SCREW	PO	2026-W48	2026-W49	500	f
1	116	SA-DRV	WO	2026-W48	2026-W49	100	f
1	117	SA-LED-MOD	WO	2026-W48	2026-W49	124	f
1	118	RM-HOUSING	PO	2026-W48	2026-W50	21	f
1	119	RM-IC	PO	2026-W48	2026-W50	200	f
1	120	RM-PASTE	PO	2026-W48	2026-W50	10	f
1	121	FG-HIGHBAY-150	WO	2026-W49	2026-W50	12	f
1	122	FG-PANEL-40	WO	2026-W49	2026-W50	100	f
1	123	RM-BOX	PO	2026-W49	2026-W50	200	f
1	124	RM-CAP	PO	2026-W49	2026-W50	1000	f
1	125	RM-DIFF	PO	2026-W49	2026-W50	95.88	f
1	126	RM-FRAME	PO	2026-W49	2026-W50	94	f
1	127	RM-LED	PO	2026-W49	2026-W50	5000	f
1	128	RM-LENS	PO	2026-W49	2026-W50	21.21	f
1	129	RM-PCB	PO	2026-W49	2026-W50	199	f
1	130	RM-PCB-D	PO	2026-W49	2026-W50	200	f
1	131	SA-DRV	WO	2026-W49	2026-W50	100	f
1	132	SA-LED-MOD	WO	2026-W49	2026-W50	136	f
1	133	RM-HOUSING	PO	2026-W49	2026-W51	15	f
1	134	FG-HIGHBAY-150	WO	2026-W50	2026-W51	21	f
1	135	FG-PANEL-40	WO	2026-W50	2026-W51	94	f
1	136	RM-BOX	PO	2026-W50	2026-W51	200	f
1	137	RM-DIFF	PO	2026-W50	2026-W51	172.38	f
1	138	RM-FRAME	PO	2026-W50	2026-W51	169	f
1	139	RM-LENS	PO	2026-W50	2026-W51	15.15	f
1	140	SA-DRV	WO	2026-W50	2026-W51	200	f
1	141	SA-LED-MOD	WO	2026-W50	2026-W51	199	f
1	142	FG-HIGHBAY-150	WO	2026-W51	2026-W52	15	f
1	143	FG-PANEL-40	WO	2026-W51	2026-W52	169	f
\.


--
-- Data for Name: production_receipt; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.production_receipt (pr_id, wo_id, item_id, receipt_date, qty, lot_id) FROM stdin;
PR-WO-2026-W40-FG-HIGHBAY-150	WO-2026-W40-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-09-28	5	LOT-WO-2026-W40-FG-HIGHBAY-150
PR-WO-2026-W40-FG-PANEL-40	WO-2026-W40-FG-PANEL-40	FG-PANEL-40	2026-09-28	47	LOT-WO-2026-W40-FG-PANEL-40
PR-WO-2026-W40-SA-DRV	WO-2026-W40-SA-DRV	SA-DRV	2026-09-28	100	LOT-WO-2026-W40-SA-DRV
PR-WO-2026-W40-SA-LED-MOD	WO-2026-W40-SA-LED-MOD	SA-LED-MOD	2026-09-28	70	LOT-WO-2026-W40-SA-LED-MOD
PR-WO-2026-W41-FG-HIGHBAY-150	WO-2026-W41-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-05	7	LOT-WO-2026-W41-FG-HIGHBAY-150
PR-WO-2026-W41-FG-PANEL-40	WO-2026-W41-FG-PANEL-40	FG-PANEL-40	2026-10-05	69	LOT-WO-2026-W41-FG-PANEL-40
PR-WO-2026-W41-SA-DRV	WO-2026-W41-SA-DRV	SA-DRV	2026-10-05	200	LOT-WO-2026-W41-SA-DRV
PR-WO-2026-W41-SA-LED-MOD	WO-2026-W41-SA-LED-MOD	SA-LED-MOD	2026-10-05	155	LOT-WO-2026-W41-SA-LED-MOD
PR-WO-2026-W42-FG-HIGHBAY-150	WO-2026-W42-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-12	12	LOT-WO-2026-W42-FG-HIGHBAY-150
PR-WO-2026-W42-FG-PANEL-40	WO-2026-W42-FG-PANEL-40	FG-PANEL-40	2026-10-12	131	LOT-WO-2026-W42-FG-PANEL-40
PR-WO-2026-W42-SA-DRV	WO-2026-W42-SA-DRV	SA-DRV	2026-10-12	100	LOT-WO-2026-W42-SA-DRV
PR-WO-2026-W42-SA-LED-MOD	WO-2026-W42-SA-LED-MOD	SA-LED-MOD	2026-10-12	153	LOT-WO-2026-W42-SA-LED-MOD
PR-WO-2026-W43-FG-HIGHBAY-150	WO-2026-W43-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-19	14	LOT-WO-2026-W43-FG-HIGHBAY-150
PR-WO-2026-W43-FG-PANEL-40	WO-2026-W43-FG-PANEL-40	FG-PANEL-40	2026-10-19	125	LOT-WO-2026-W43-FG-PANEL-40
PR-WO-2026-W43-SA-LED-MOD	WO-2026-W43-SA-LED-MOD	SA-LED-MOD	2026-10-19	72	LOT-WO-2026-W43-SA-LED-MOD
PR-WO-2026-W45-FG-HIGHBAY-150	WO-2026-W45-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-02	16	LOT-WO-2026-W45-FG-HIGHBAY-150
PR-WO-2026-W45-FG-PANEL-40	WO-2026-W45-FG-PANEL-40	FG-PANEL-40	2026-11-02	101	LOT-WO-2026-W45-FG-PANEL-40
PR-WO-2026-W45-SA-LED-MOD	WO-2026-W45-SA-LED-MOD	SA-LED-MOD	2026-11-02	82	LOT-WO-2026-W45-SA-LED-MOD
PR-WO-2026-W46-FG-HIGHBAY-150	WO-2026-W46-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-09	15	LOT-WO-2026-W46-FG-HIGHBAY-150
PR-WO-2026-W46-FG-PANEL-40	WO-2026-W46-FG-PANEL-40	FG-PANEL-40	2026-11-09	52	LOT-WO-2026-W46-FG-PANEL-40
PR-WO-2026-W46-SA-DRV	WO-2026-W46-SA-DRV	SA-DRV	2026-11-09	200	LOT-WO-2026-W46-SA-DRV
PR-WO-2026-W46-SA-LED-MOD	WO-2026-W46-SA-LED-MOD	SA-LED-MOD	2026-11-09	190	LOT-WO-2026-W46-SA-LED-MOD
PR-WO-2026-W47-FG-HIGHBAY-150	WO-2026-W47-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-16	29	LOT-WO-2026-W47-FG-HIGHBAY-150
PR-WO-2026-W47-FG-PANEL-40	WO-2026-W47-FG-PANEL-40	FG-PANEL-40	2026-11-16	132	LOT-WO-2026-W47-FG-PANEL-40
PR-WO-2026-W47-SA-DRV	WO-2026-W47-SA-DRV	SA-DRV	2026-11-16	100	LOT-WO-2026-W47-SA-DRV
PR-WO-2026-W47-SA-LED-MOD	WO-2026-W47-SA-LED-MOD	SA-LED-MOD	2026-11-16	178	LOT-WO-2026-W47-SA-LED-MOD
PR-WO-2026-W48-FG-HIGHBAY-150	WO-2026-W48-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-23	24	LOT-WO-2026-W48-FG-HIGHBAY-150
PR-WO-2026-W48-FG-PANEL-40	WO-2026-W48-FG-PANEL-40	FG-PANEL-40	2026-11-23	130	LOT-WO-2026-W48-FG-PANEL-40
PR-WO-2026-W48-SA-DRV	WO-2026-W48-SA-DRV	SA-DRV	2026-11-23	100	LOT-WO-2026-W48-SA-DRV
PR-WO-2026-W48-SA-LED-MOD	WO-2026-W48-SA-LED-MOD	SA-LED-MOD	2026-11-23	92	LOT-WO-2026-W48-SA-LED-MOD
PR-WO-2026-W49-FG-HIGHBAY-150	WO-2026-W49-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-30	19	LOT-WO-2026-W49-FG-HIGHBAY-150
PR-WO-2026-W49-FG-PANEL-40	WO-2026-W49-FG-PANEL-40	FG-PANEL-40	2026-11-30	54	LOT-WO-2026-W49-FG-PANEL-40
PR-WO-2026-W49-SA-DRV	WO-2026-W49-SA-DRV	SA-DRV	2026-11-30	100	LOT-WO-2026-W49-SA-DRV
PR-WO-2026-W49-SA-LED-MOD	WO-2026-W49-SA-LED-MOD	SA-LED-MOD	2026-11-30	124	LOT-WO-2026-W49-SA-LED-MOD
PR-WO-2026-W50-FG-HIGHBAY-150	WO-2026-W50-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-12-07	12	LOT-WO-2026-W50-FG-HIGHBAY-150
PR-WO-2026-W50-FG-PANEL-40	WO-2026-W50-FG-PANEL-40	FG-PANEL-40	2026-12-07	100	LOT-WO-2026-W50-FG-PANEL-40
PR-WO-2026-W50-SA-DRV	WO-2026-W50-SA-DRV	SA-DRV	2026-12-07	100	LOT-WO-2026-W50-SA-DRV
PR-WO-2026-W50-SA-LED-MOD	WO-2026-W50-SA-LED-MOD	SA-LED-MOD	2026-12-07	136	LOT-WO-2026-W50-SA-LED-MOD
PR-WO-2026-W51-FG-HIGHBAY-150	WO-2026-W51-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-12-14	21	LOT-WO-2026-W51-FG-HIGHBAY-150
PR-WO-2026-W51-FG-PANEL-40	WO-2026-W51-FG-PANEL-40	FG-PANEL-40	2026-12-14	94	LOT-WO-2026-W51-FG-PANEL-40
PR-WO-2026-W51-SA-DRV	WO-2026-W51-SA-DRV	SA-DRV	2026-12-14	200	LOT-WO-2026-W51-SA-DRV
PR-WO-2026-W51-SA-LED-MOD	WO-2026-W51-SA-LED-MOD	SA-LED-MOD	2026-12-14	199	LOT-WO-2026-W51-SA-LED-MOD
PR-WO-2026-W52-FG-HIGHBAY-150	WO-2026-W52-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-12-21	15	LOT-WO-2026-W52-FG-HIGHBAY-150
PR-WO-2026-W52-FG-PANEL-40	WO-2026-W52-FG-PANEL-40	FG-PANEL-40	2026-12-21	169	LOT-WO-2026-W52-FG-PANEL-40
PR-WO-2026-W44-FG-HIGHBAY-150	WO-2026-W44-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-27	36	LOT-WO-2026-W44-FG-HIGHBAY-150
PR-WO-2026-W44-SA-DRV	WO-2026-W44-SA-DRV	SA-DRV	2026-10-27	200	LOT-WO-2026-W44-SA-DRV
PR-WO-2026-W44-SA-LED-MOD	WO-2026-W44-SA-LED-MOD	SA-LED-MOD	2026-10-27	133	LOT-WO-2026-W44-SA-LED-MOD
\.


--
-- Data for Name: purchase_order; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.purchase_order (po_id, supplier_id, order_date, due_date) FROM stdin;
PO-2026-W41-S04	S04	2026-10-05	2026-10-12
PO-2026-W44-S03	S03	2026-10-26	2026-11-02
PO-2026-W41-S03	S03	2026-10-05	2026-10-12
PO-2026-W43-S04	S04	2026-10-19	2026-10-26
PO-2026-W44-S04	S04	2026-10-26	2026-11-02
PO-2026-W49-S04	S04	2026-11-30	2026-12-07
PO-2026-W46-S04	S04	2026-11-09	2026-11-16
PO-2026-W50-S03	S03	2026-12-07	2026-12-14
PO-2026-W41-S01	S01	2026-10-05	2026-10-12
PO-2026-W41-S02	S02	2026-10-05	2026-10-19
PO-2026-W49-S06	S06	2026-11-30	2026-12-07
PO-2026-W40-S04	S04	2026-09-28	2026-09-28
PO-2026-W45-S03	S03	2026-11-02	2026-11-09
PO-2026-W48-S05	S05	2026-11-23	2026-11-30
PO-2026-W40-S03	S03	2026-09-28	2026-09-28
PO-2026-W45-S02	S02	2026-11-02	2026-11-09
PO-2026-W47-S03	S03	2026-11-16	2026-11-23
PO-2026-W42-S02	S02	2026-10-12	2026-10-19
PO-2026-W49-S02	S02	2026-11-30	2026-12-07
PO-2026-W44-S01	S01	2026-10-26	2026-11-02
PO-2026-W45-S04	S04	2026-11-02	2026-11-09
PO-2026-W48-S04	S04	2026-11-23	2026-11-30
PO-2026-W40-S06	S06	2026-09-28	2026-10-05
PO-2026-W48-S03	S03	2026-11-23	2026-11-30
PO-2026-W43-S03	S03	2026-10-19	2026-10-26
PO-2026-W48-S02	S02	2026-11-23	2026-11-30
PO-2026-W50-S04	S04	2026-12-07	2026-12-14
PO-2026-W49-S01	S01	2026-11-30	2026-12-07
PO-2026-W40-S02	S02	2026-09-28	2026-09-28
PO-2026-W44-S06	S06	2026-10-26	2026-11-02
PO-2026-W46-S03	S03	2026-11-09	2026-11-16
PO-2026-W46-S01	S01	2026-11-09	2026-11-16
PO-2026-W49-S03	S03	2026-11-30	2026-12-07
PO-2026-W42-S03	S03	2026-10-12	2026-10-26
PO-2026-W47-S04	S04	2026-11-16	2026-11-23
PO-2026-W47-S02	S02	2026-11-16	2026-11-23
PO-2026-W45-S01	S01	2026-11-02	2026-11-09
PO-2026-W47-S06	S06	2026-11-16	2026-11-23
PO-2026-W48-S01	S01	2026-11-23	2026-11-30
PO-2026-W40-S01	S01	2026-09-28	2026-09-28
PO-2026-W46-S06	S06	2026-11-09	2026-11-16
PO-2026-W47-S01	S01	2026-11-16	2026-11-23
PO-2026-W43-S01	S01	2026-10-19	2026-10-26
PO-2026-W41-S06	S06	2026-10-05	2026-10-12
PO-2026-W43-S02	S02	2026-10-19	2026-11-02
PO-2026-W42-S04	S04	2026-10-12	2026-10-19
PO-2026-W44-S02	S02	2026-10-26	2026-11-02
PO-2026-W42-S01	S01	2026-10-12	2026-10-19
PO-2026-W44-S05	S05	2026-10-26	2026-11-02
PO-2026-W46-S02	S02	2026-11-09	2026-11-16
PO-2026-W50-S06	S06	2026-12-07	2026-12-14
\.


--
-- Data for Name: purchase_order_line; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.purchase_order_line (po_id, line_no, item_id, qty, unit_price, planned_run_id, planned_seq) FROM stdin;
PO-2026-W40-S01	1	RM-LED	5000	6.8	1	7
PO-2026-W40-S01	2	RM-PCB	25	32	1	8
PO-2026-W40-S01	3	RM-LED	5000	6.8	1	18
PO-2026-W40-S01	4	RM-PCB	153	32	1	20
PO-2026-W40-S02	1	RM-CAP	1000	2.2	1	3
PO-2026-W40-S02	2	RM-IC	150	38	1	6
PO-2026-W40-S02	3	RM-PCB-D	150	24	1	9
PO-2026-W40-S02	4	RM-IC	100	38	1	17
PO-2026-W40-S02	5	RM-PCB-D	100	24	1	21
PO-2026-W40-S02	6	RM-PASTE	10	1200	1	24
PO-2026-W40-S03	1	RM-FRAME	36	85	1	5
PO-2026-W40-S03	2	RM-FRAME	131	85	1	16
PO-2026-W40-S04	1	RM-DIFF	58.32	46	1	4
PO-2026-W40-S04	2	RM-DIFF	133.62	46	1	15
PO-2026-W40-S04	3	RM-LENS	4.24	95	1	19
PO-2026-W40-S06	1	RM-BOX	200	14	1	14
PO-2026-W41-S01	1	RM-PCB	72	32	1	31
PO-2026-W41-S02	1	RM-IC	200	38	1	35
PO-2026-W41-S03	1	RM-FRAME	125	85	1	29
PO-2026-W41-S03	2	RM-HOUSING	34	260	1	34
PO-2026-W41-S04	1	RM-DIFF	127.5	46	1	28
PO-2026-W41-S04	2	RM-LENS	14.14	95	1	30
PO-2026-W41-S06	1	RM-BOX	200	14	1	27
PO-2026-W42-S01	1	RM-LED	5000	6.8	1	39
PO-2026-W42-S01	2	RM-PCB	133	32	1	41
PO-2026-W42-S02	1	RM-CAP	1000	2.2	1	38
PO-2026-W42-S02	2	RM-PCB-D	200	24	1	42
PO-2026-W42-S03	1	RM-HOUSING	16	260	1	44
PO-2026-W42-S04	1	RM-LENS	36.36	95	1	40
PO-2026-W43-S01	1	RM-LED	5000	6.8	1	48
PO-2026-W43-S01	2	RM-PCB	82	32	1	50
PO-2026-W43-S02	1	RM-IC	200	38	1	54
PO-2026-W43-S03	1	RM-FRAME	101	85	1	47
PO-2026-W43-S03	2	RM-HOUSING	15	260	1	53
PO-2026-W43-S04	1	RM-DIFF	103.02	46	1	46
PO-2026-W43-S04	2	RM-LENS	16.16	95	1	49
PO-2026-W44-S01	1	RM-LED	5000	6.8	1	61
PO-2026-W44-S01	2	RM-PCB	190	32	1	63
PO-2026-W44-S02	1	RM-CAP	1000	2.2	1	58
PO-2026-W44-S02	2	RM-PCB-D	200	24	1	64
PO-2026-W44-S02	3	RM-IC	100	38	1	68
PO-2026-W44-S03	1	RM-FRAME	52	85	1	60
PO-2026-W44-S03	2	RM-HOUSING	29	260	1	67
PO-2026-W44-S04	1	RM-DIFF	53.04	46	1	59
PO-2026-W44-S04	2	RM-LENS	15.15	95	1	62
PO-2026-W44-S05	1	RM-SCREW	500	3	1	65
PO-2026-W44-S06	1	RM-BOX	200	14	1	57
PO-2026-W45-S01	1	RM-LED	5000	6.8	1	73
PO-2026-W45-S01	2	RM-PCB	178	32	1	75
PO-2026-W45-S02	1	RM-PCB-D	100	24	1	76
PO-2026-W45-S02	2	RM-IC	100	38	1	80
PO-2026-W45-S03	1	RM-FRAME	132	85	1	72
PO-2026-W45-S03	2	RM-HOUSING	24	260	1	79
PO-2026-W45-S04	1	RM-DIFF	134.64	46	1	71
PO-2026-W45-S04	2	RM-LENS	29.29	95	1	74
PO-2026-W46-S01	1	RM-LED	5000	6.8	1	87
PO-2026-W46-S01	2	RM-PCB	92	32	1	89
PO-2026-W46-S02	1	RM-CAP	1000	2.2	1	84
PO-2026-W46-S02	2	RM-PCB-D	100	24	1	90
PO-2026-W46-S02	3	RM-IC	100	38	1	94
PO-2026-W46-S03	1	RM-FRAME	130	85	1	86
PO-2026-W46-S03	2	RM-HOUSING	19	260	1	93
PO-2026-W46-S04	1	RM-DIFF	132.6	46	1	85
PO-2026-W46-S04	2	RM-LENS	24.24	95	1	88
PO-2026-W46-S06	1	RM-BOX	200	14	1	83
PO-2026-W47-S01	1	RM-PCB	124	32	1	101
PO-2026-W47-S02	1	RM-PCB-D	100	24	1	102
PO-2026-W47-S02	2	RM-IC	100	38	1	106
PO-2026-W47-S03	1	RM-FRAME	54	85	1	99
PO-2026-W47-S03	2	RM-HOUSING	12	260	1	105
PO-2026-W47-S04	1	RM-DIFF	55.08	46	1	98
PO-2026-W47-S04	2	RM-LENS	19.19	95	1	100
PO-2026-W47-S06	1	RM-BOX	200	14	1	97
PO-2026-W48-S01	1	RM-LED	5000	6.8	1	111
PO-2026-W48-S01	2	RM-PCB	136	32	1	113
PO-2026-W48-S02	1	RM-PCB-D	100	24	1	114
PO-2026-W48-S02	2	RM-IC	200	38	1	119
PO-2026-W48-S02	3	RM-PASTE	10	1200	1	120
PO-2026-W48-S03	1	RM-FRAME	100	85	1	110
PO-2026-W48-S03	2	RM-HOUSING	21	260	1	118
PO-2026-W48-S04	1	RM-DIFF	102	46	1	109
PO-2026-W48-S04	2	RM-LENS	12.12	95	1	112
PO-2026-W48-S05	1	RM-SCREW	500	3	1	115
PO-2026-W49-S01	1	RM-LED	5000	6.8	1	127
PO-2026-W49-S01	2	RM-PCB	199	32	1	129
PO-2026-W49-S02	1	RM-CAP	1000	2.2	1	124
PO-2026-W49-S02	2	RM-PCB-D	200	24	1	130
PO-2026-W49-S03	1	RM-FRAME	94	85	1	126
PO-2026-W49-S03	2	RM-HOUSING	15	260	1	133
PO-2026-W49-S04	1	RM-DIFF	95.88	46	1	125
PO-2026-W49-S04	2	RM-LENS	21.21	95	1	128
PO-2026-W49-S06	1	RM-BOX	200	14	1	123
PO-2026-W50-S03	1	RM-FRAME	169	85	1	138
PO-2026-W50-S04	1	RM-DIFF	172.38	46	1	137
PO-2026-W50-S04	2	RM-LENS	15.15	95	1	139
PO-2026-W50-S06	1	RM-BOX	200	14	1	136
\.


--
-- Data for Name: receipt; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.receipt (receipt_id, customer_id, receipt_date, amount) FROM stdin;
RC-AR-SO-0001	C01	2026-11-02	56150.00
RC-AR-SO-0002	C03	2026-12-01	41600.00
RC-AR-SO-0003	C04	2026-11-16	26250.00
RC-AR-SO-0004	C07	2026-12-01	48750.00
RC-AR-SO-0005	C02	2026-11-09	43750.00
RC-AR-SO-0006	C05	2026-11-09	23750.00
RC-AR-SO-0007	C08	2026-11-23	41150.00
RC-AR-SO-0008	C01	2026-11-16	48750.00
RC-AR-SO-0009	C03	2026-12-15	69200.00
RC-AR-SO-0010	C05	2026-11-16	45000.00
RC-AR-SO-0011	C06	2026-11-16	20000.00
RC-AR-SO-0012	C08	2026-11-30	19200.00
RC-AR-SO-0013	C03	2026-12-22	46250.00
RC-AR-SO-0014	C04	2026-12-07	50000.00
RC-AR-SO-0015	C07	2026-12-22	54750.00
RC-AR-SO-0016	C08	2026-12-07	50050.00
RC-AR-SO-0017	C06	2026-11-30	32000.00
RC-AR-SO-0019	C08	2026-12-14	41600.00
RC-AR-SO-0020	C02	2026-12-07	78800.00
RC-AR-SO-0022	C06	2026-12-07	35000.00
RC-AR-SO-0024	C02	2026-12-14	57000.00
RC-AR-SO-0025	C05	2026-12-14	56000.00
RC-AR-SO-0026	C01	2026-12-21	30000.00
RC-AR-SO-0027	C02	2026-12-21	38500.00
RC-AR-SO-0030	C06	2026-12-21	63800.00
\.


--
-- Data for Name: receipt_allocation; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.receipt_allocation (receipt_id, ar_inv_id, amount) FROM stdin;
RC-AR-SO-0001	AR-SO-0001	56150.00
RC-AR-SO-0002	AR-SO-0002	41600.00
RC-AR-SO-0003	AR-SO-0003	26250.00
RC-AR-SO-0004	AR-SO-0004	48750.00
RC-AR-SO-0005	AR-SO-0005	43750.00
RC-AR-SO-0006	AR-SO-0006	23750.00
RC-AR-SO-0007	AR-SO-0007	41150.00
RC-AR-SO-0008	AR-SO-0008	48750.00
RC-AR-SO-0009	AR-SO-0009	69200.00
RC-AR-SO-0010	AR-SO-0010	45000.00
RC-AR-SO-0011	AR-SO-0011	20000.00
RC-AR-SO-0012	AR-SO-0012	19200.00
RC-AR-SO-0013	AR-SO-0013	46250.00
RC-AR-SO-0014	AR-SO-0014	50000.00
RC-AR-SO-0015	AR-SO-0015	54750.00
RC-AR-SO-0016	AR-SO-0016	50050.00
RC-AR-SO-0017	AR-SO-0017	32000.00
RC-AR-SO-0019	AR-SO-0019	41600.00
RC-AR-SO-0020	AR-SO-0020	78800.00
RC-AR-SO-0022	AR-SO-0022	35000.00
RC-AR-SO-0024	AR-SO-0024	57000.00
RC-AR-SO-0025	AR-SO-0025	56000.00
RC-AR-SO-0026	AR-SO-0026	30000.00
RC-AR-SO-0027	AR-SO-0027	38500.00
RC-AR-SO-0030	AR-SO-0030	63800.00
\.


--
-- Data for Name: shipment; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.shipment (ship_id, so_id, ship_date) FROM stdin;
SH-SO-0001	SO-0001	2026-10-02
SH-SO-0002	SO-0002	2026-10-02
SH-SO-0003	SO-0003	2026-10-02
SH-SO-0004	SO-0004	2026-10-02
SH-SO-0008	SO-0008	2026-10-16
SH-SO-0009	SO-0009	2026-10-16
SH-SO-0010	SO-0010	2026-10-16
SH-SO-0011	SO-0011	2026-10-16
SH-SO-0012	SO-0012	2026-10-16
SH-SO-0013	SO-0013	2026-10-23
SH-SO-0014	SO-0014	2026-10-23
SH-SO-0015	SO-0015	2026-10-23
SH-SO-0016	SO-0016	2026-10-23
SH-SO-0017	SO-0017	2026-10-30
SH-SO-0018	SO-0018	2026-10-30
SH-SO-0019	SO-0019	2026-10-30
SH-SO-0020	SO-0020	2026-11-06
SH-SO-0021	SO-0021	2026-11-06
SH-SO-0022	SO-0022	2026-11-06
SH-SO-0023	SO-0023	2026-11-06
SH-SO-0024	SO-0024	2026-11-13
SH-SO-0025	SO-0025	2026-11-13
SH-SO-0026	SO-0026	2026-11-20
SH-SO-0027	SO-0027	2026-11-20
SH-SO-0028	SO-0028	2026-11-20
SH-SO-0029	SO-0029	2026-11-20
SH-SO-0030	SO-0030	2026-11-20
SH-SO-0031	SO-0031	2026-11-20
SH-SO-0032	SO-0032	2026-11-27
SH-SO-0033	SO-0033	2026-11-27
SH-SO-0034	SO-0034	2026-11-27
SH-SO-0035	SO-0035	2026-11-27
SH-SO-0036	SO-0036	2026-11-27
SH-SO-0037	SO-0037	2026-12-04
SH-SO-0038	SO-0038	2026-12-04
SH-SO-0039	SO-0039	2026-12-04
SH-SO-0040	SO-0040	2026-12-04
SH-SO-0041	SO-0041	2026-12-11
SH-SO-0042	SO-0042	2026-12-11
SH-SO-0043	SO-0043	2026-12-11
SH-SO-0044	SO-0044	2026-12-11
SH-SO-0045	SO-0045	2026-12-18
SH-SO-0046	SO-0046	2026-12-18
SH-SO-0047	SO-0047	2026-12-18
SH-SO-0048	SO-0048	2026-12-18
SH-SO-0049	SO-0049	2026-12-18
SH-SO-0050	SO-0050	2026-12-25
SH-SO-0051	SO-0051	2026-12-25
SH-SO-0052	SO-0052	2026-12-25
SH-SO-0053	SO-0053	2026-12-25
SH-SO-0054	SO-0054	2026-12-25
SH-SO-0055	SO-0055	2026-12-25
SH-SO-0005	SO-0005	2026-10-08
SH-SO-0006	SO-0006	2026-10-08
SH-SO-0007	SO-0007	2026-10-08
\.


--
-- Data for Name: shipment_line; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.shipment_line (ship_id, line_no, item_id, qty, unit_price) FROM stdin;
SH-SO-0001	1	FG-PANEL-40	27	1250
SH-SO-0002	1	FG-HIGHBAY-150	13	3200
SH-SO-0003	1	FG-PANEL-40	21	1250
SH-SO-0004	1	FG-PANEL-40	39	1250
SH-SO-0005	1	FG-PANEL-40	35	1250
SH-SO-0006	1	FG-PANEL-40	19	1250
SH-SO-0007	1	FG-PANEL-40	15	1250
SH-SO-0008	1	FG-PANEL-40	39	1250
SH-SO-0009	1	FG-PANEL-40	40	1250
SH-SO-0010	1	FG-PANEL-40	36	1250
SH-SO-0011	1	FG-PANEL-40	16	1250
SH-SO-0012	1	FG-HIGHBAY-150	6	3200
SH-SO-0013	1	FG-PANEL-40	37	1250
SH-SO-0014	1	FG-PANEL-40	40	1250
SH-SO-0015	1	FG-PANEL-40	31	1250
SH-SO-0016	1	FG-PANEL-40	17	1250
SH-SO-0017	1	FG-HIGHBAY-150	10	3200
SH-SO-0018	1	FG-HIGHBAY-150	13	3200
SH-SO-0019	1	FG-HIGHBAY-150	13	3200
SH-SO-0020	1	FG-PANEL-40	40	1250
SH-SO-0021	1	FG-PANEL-40	33	1250
SH-SO-0022	1	FG-PANEL-40	28	1250
SH-SO-0023	1	FG-HIGHBAY-150	7	3200
SH-SO-0024	1	FG-HIGHBAY-150	10	3200
SH-SO-0025	1	FG-PANEL-40	32	1250
SH-SO-0026	1	FG-PANEL-40	24	1250
SH-SO-0027	1	FG-PANEL-40	18	1250
SH-SO-0028	1	FG-HIGHBAY-150	15	3200
SH-SO-0029	1	FG-PANEL-40	22	1250
SH-SO-0030	1	FG-PANEL-40	28	1250
SH-SO-0031	1	FG-PANEL-40	40	1250
SH-SO-0032	1	FG-PANEL-40	34	1250
SH-SO-0033	1	FG-HIGHBAY-150	12	3200
SH-SO-0034	1	FG-PANEL-40	34	1250
SH-SO-0035	1	FG-PANEL-40	29	1250
SH-SO-0036	1	FG-PANEL-40	33	1250
SH-SO-0037	1	FG-PANEL-40	21	1250
SH-SO-0038	1	FG-HIGHBAY-150	9	3200
SH-SO-0039	1	FG-PANEL-40	18	1250
SH-SO-0040	1	FG-PANEL-40	15	1250
SH-SO-0041	1	FG-PANEL-40	37	1250
SH-SO-0042	1	FG-PANEL-40	38	1250
SH-SO-0043	1	FG-PANEL-40	25	1250
SH-SO-0044	1	FG-HIGHBAY-150	12	3200
SH-SO-0045	1	FG-HIGHBAY-150	7	3200
SH-SO-0046	1	FG-PANEL-40	34	1250
SH-SO-0047	1	FG-HIGHBAY-150	14	3200
SH-SO-0048	1	FG-PANEL-40	29	1250
SH-SO-0049	1	FG-PANEL-40	31	1250
SH-SO-0050	1	FG-PANEL-40	33	1250
SH-SO-0051	1	FG-PANEL-40	39	1250
SH-SO-0052	1	FG-PANEL-40	21	1250
SH-SO-0053	1	FG-PANEL-40	39	1250
SH-SO-0054	1	FG-PANEL-40	25	1250
SH-SO-0055	1	FG-HIGHBAY-150	9	3200
SH-SO-0001	2	FG-HIGHBAY-150	7	3200
SH-SO-0007	2	FG-HIGHBAY-150	7	3200
SH-SO-0009	2	FG-HIGHBAY-150	6	3200
SH-SO-0015	2	FG-HIGHBAY-150	5	3200
SH-SO-0016	2	FG-HIGHBAY-150	9	3200
SH-SO-0020	2	FG-HIGHBAY-150	9	3200
SH-SO-0024	2	FG-PANEL-40	20	1250
SH-SO-0025	2	FG-HIGHBAY-150	5	3200
SH-SO-0027	2	FG-HIGHBAY-150	5	3200
SH-SO-0030	2	FG-HIGHBAY-150	9	3200
SH-SO-0032	2	FG-HIGHBAY-150	6	3200
SH-SO-0034	2	FG-HIGHBAY-150	6	3200
SH-SO-0039	2	FG-HIGHBAY-150	5	3200
SH-SO-0040	2	FG-HIGHBAY-150	5	3200
SH-SO-0052	2	FG-HIGHBAY-150	6	3200
SH-SO-0055	2	FG-PANEL-40	12	1250
\.


--
-- Data for Name: std_cost; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.std_cost (item_id, std_unit_cost, this_level_conversion) FROM stdin;
RM-IC	38	0
RM-BOX	14	0
RM-CAP	2.2	0
RM-LED	6.5	0
RM-PCB	32	0
SA-DRV	90.976	20.0
RM-DIFF	46	0
RM-LENS	95	0
RM-FRAME	85	0
RM-PASTE	1200	0
RM-PCB-D	24	0
RM-SCREW	3	0
RM-DRV-OLD	150	0
RM-HOUSING	260	0
SA-LED-MOD	269.85	25
FG-PANEL-40	597.746	88
FG-HIGHBAY-150	1157.626	154
\.


--
-- Data for Name: stock_move; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.stock_move (move_id, move_date, item_id, warehouse_id, lot_id, qty_signed, kind_code, source_kind, source_id) FROM stdin;
LOT-OP-PANEL	2026-09-10	FG-PANEL-40	FG	LOT-OP-PANEL	60	OPEN	opening_stock	LOT-OP-PANEL
LOT-OP-HB	2026-09-12	FG-HIGHBAY-150	FG	LOT-OP-HB	25	OPEN	opening_stock	LOT-OP-HB
LOT-OP-MOD	2026-09-15	SA-LED-MOD	RM	LOT-OP-MOD	120	OPEN	opening_stock	LOT-OP-MOD
LOT-OP-DRV	2026-09-15	SA-DRV	RM	LOT-OP-DRV	90	OPEN	opening_stock	LOT-OP-DRV
LOT-OP-LED	2026-09-01	RM-LED	RM	LOT-OP-LED	6000	OPEN	opening_stock	LOT-OP-LED
LOT-OP-PCB	2026-09-01	RM-PCB	RM	LOT-OP-PCB	300	OPEN	opening_stock	LOT-OP-PCB
LOT-OP-PASTE	2026-08-20	RM-PASTE	RM	LOT-OP-PASTE	6	OPEN	opening_stock	LOT-OP-PASTE
LOT-OP-IC	2026-09-05	RM-IC	RM	LOT-OP-IC	250	OPEN	opening_stock	LOT-OP-IC
LOT-OP-CAP	2026-09-05	RM-CAP	RM	LOT-OP-CAP	1500	OPEN	opening_stock	LOT-OP-CAP
LOT-OP-PCBD	2026-09-05	RM-PCB-D	RM	LOT-OP-PCBD	200	OPEN	opening_stock	LOT-OP-PCBD
LOT-OP-FRAME	2026-09-08	RM-FRAME	RM	LOT-OP-FRAME	120	OPEN	opening_stock	LOT-OP-FRAME
LOT-OP-DIFF	2026-09-08	RM-DIFF	RM	LOT-OP-DIFF	100	OPEN	opening_stock	LOT-OP-DIFF
LOT-OP-HOUSE	2026-09-08	RM-HOUSING	RM	LOT-OP-HOUSE	60	OPEN	opening_stock	LOT-OP-HOUSE
LOT-OP-LENS	2026-03-16	RM-LENS	RM	LOT-OP-LENS	40	OPEN	opening_stock	LOT-OP-LENS
LOT-OP-SCREW	2026-09-03	RM-SCREW	RM	LOT-OP-SCREW	800	OPEN	opening_stock	LOT-OP-SCREW
LOT-OP-BOX	2026-09-03	RM-BOX	RM	LOT-OP-BOX	300	OPEN	opening_stock	LOT-OP-BOX
LOT-OP-DRVOLD	2026-03-16	RM-DRV-OLD	RM	LOT-OP-DRVOLD	36	OPEN	opening_stock	LOT-OP-DRVOLD
GR-PO-2026-W40-S02-1	2026-09-28	RM-CAP	RM	LOT-PO-2026-W40-S02-1	1000	GR	goods_receipt	GR-PO-2026-W40-S02-1
GR-PO-2026-W40-S04-1	2026-09-28	RM-DIFF	RM	LOT-PO-2026-W40-S04-1	58.32	GR	goods_receipt	GR-PO-2026-W40-S04-1
GR-PO-2026-W40-S03-1	2026-09-28	RM-FRAME	RM	LOT-PO-2026-W40-S03-1	36	GR	goods_receipt	GR-PO-2026-W40-S03-1
GR-PO-2026-W40-S02-2	2026-09-28	RM-IC	RM	LOT-PO-2026-W40-S02-2	150	GR	goods_receipt	GR-PO-2026-W40-S02-2
GR-PO-2026-W40-S01-1	2026-09-28	RM-LED	RM	LOT-PO-2026-W40-S01-1	5000	GR	goods_receipt	GR-PO-2026-W40-S01-1
GR-PO-2026-W40-S01-2	2026-09-28	RM-PCB	RM	LOT-PO-2026-W40-S01-2	25	GR	goods_receipt	GR-PO-2026-W40-S01-2
GR-PO-2026-W40-S02-3	2026-09-28	RM-PCB-D	RM	LOT-PO-2026-W40-S02-3	150	GR	goods_receipt	GR-PO-2026-W40-S02-3
GR-PO-2026-W40-S06-1	2026-10-05	RM-BOX	RM	LOT-PO-2026-W40-S06-1	200	GR	goods_receipt	GR-PO-2026-W40-S06-1
GR-PO-2026-W40-S04-2	2026-10-05	RM-DIFF	RM	LOT-PO-2026-W40-S04-2	133.62	GR	goods_receipt	GR-PO-2026-W40-S04-2
GR-PO-2026-W40-S03-2	2026-10-05	RM-FRAME	RM	LOT-PO-2026-W40-S03-2	131	GR	goods_receipt	GR-PO-2026-W40-S03-2
GR-PO-2026-W40-S02-4	2026-10-05	RM-IC	RM	LOT-PO-2026-W40-S02-4	100	GR	goods_receipt	GR-PO-2026-W40-S02-4
GR-PO-2026-W40-S01-3	2026-10-05	RM-LED	RM	LOT-PO-2026-W40-S01-3	5000	GR	goods_receipt	GR-PO-2026-W40-S01-3
GR-PO-2026-W40-S04-3	2026-10-05	RM-LENS	RM	LOT-PO-2026-W40-S04-3	4.24	GR	goods_receipt	GR-PO-2026-W40-S04-3
GR-PO-2026-W40-S01-4	2026-10-05	RM-PCB	RM	LOT-PO-2026-W40-S01-4	153	GR	goods_receipt	GR-PO-2026-W40-S01-4
GR-PO-2026-W40-S02-5	2026-10-05	RM-PCB-D	RM	LOT-PO-2026-W40-S02-5	100	GR	goods_receipt	GR-PO-2026-W40-S02-5
GR-PO-2026-W40-S02-6	2026-10-12	RM-PASTE	RM	LOT-PO-2026-W40-S02-6	10	GR	goods_receipt	GR-PO-2026-W40-S02-6
GR-PO-2026-W41-S06-1	2026-10-12	RM-BOX	RM	LOT-PO-2026-W41-S06-1	200	GR	goods_receipt	GR-PO-2026-W41-S06-1
GR-PO-2026-W41-S04-1	2026-10-12	RM-DIFF	RM	LOT-PO-2026-W41-S04-1	127.5	GR	goods_receipt	GR-PO-2026-W41-S04-1
GR-PO-2026-W41-S03-1	2026-10-12	RM-FRAME	RM	LOT-PO-2026-W41-S03-1	125	GR	goods_receipt	GR-PO-2026-W41-S03-1
GR-PO-2026-W41-S04-2	2026-10-12	RM-LENS	RM	LOT-PO-2026-W41-S04-2	14.14	GR	goods_receipt	GR-PO-2026-W41-S04-2
GR-PO-2026-W41-S01-1	2026-10-12	RM-PCB	RM	LOT-PO-2026-W41-S01-1	72	GR	goods_receipt	GR-PO-2026-W41-S01-1
GR-PO-2026-W41-S03-2	2026-10-19	RM-HOUSING	RM	LOT-PO-2026-W41-S03-2	34	GR	goods_receipt	GR-PO-2026-W41-S03-2
GR-PO-2026-W41-S02-1	2026-10-19	RM-IC	RM	LOT-PO-2026-W41-S02-1	200	GR	goods_receipt	GR-PO-2026-W41-S02-1
GR-PO-2026-W42-S02-1	2026-10-19	RM-CAP	RM	LOT-PO-2026-W42-S02-1	1000	GR	goods_receipt	GR-PO-2026-W42-S02-1
GR-PO-2026-W42-S01-1	2026-10-19	RM-LED	RM	LOT-PO-2026-W42-S01-1	5000	GR	goods_receipt	GR-PO-2026-W42-S01-1
GR-PO-2026-W42-S04-1	2026-10-19	RM-LENS	RM	LOT-PO-2026-W42-S04-1	36.36	GR	goods_receipt	GR-PO-2026-W42-S04-1
GR-PO-2026-W42-S01-2	2026-10-19	RM-PCB	RM	LOT-PO-2026-W42-S01-2	133	GR	goods_receipt	GR-PO-2026-W42-S01-2
GR-PO-2026-W42-S02-2	2026-10-19	RM-PCB-D	RM	LOT-PO-2026-W42-S02-2	200	GR	goods_receipt	GR-PO-2026-W42-S02-2
GR-PO-2026-W43-S03-2	2026-11-02	RM-HOUSING	RM	LOT-PO-2026-W43-S03-2	15	GR	goods_receipt	GR-PO-2026-W43-S03-2
GR-PO-2026-W43-S02-1	2026-11-02	RM-IC	RM	LOT-PO-2026-W43-S02-1	200	GR	goods_receipt	GR-PO-2026-W43-S02-1
GR-PO-2026-W44-S06-1	2026-11-02	RM-BOX	RM	LOT-PO-2026-W44-S06-1	200	GR	goods_receipt	GR-PO-2026-W44-S06-1
GR-PO-2026-W44-S02-1	2026-11-02	RM-CAP	RM	LOT-PO-2026-W44-S02-1	1000	GR	goods_receipt	GR-PO-2026-W44-S02-1
GR-PO-2026-W44-S04-1	2026-11-02	RM-DIFF	RM	LOT-PO-2026-W44-S04-1	53.04	GR	goods_receipt	GR-PO-2026-W44-S04-1
GR-PO-2026-W44-S03-1	2026-11-02	RM-FRAME	RM	LOT-PO-2026-W44-S03-1	52	GR	goods_receipt	GR-PO-2026-W44-S03-1
GR-PO-2026-W44-S01-1	2026-11-02	RM-LED	RM	LOT-PO-2026-W44-S01-1	5000	GR	goods_receipt	GR-PO-2026-W44-S01-1
GR-PO-2026-W44-S04-2	2026-11-02	RM-LENS	RM	LOT-PO-2026-W44-S04-2	15.15	GR	goods_receipt	GR-PO-2026-W44-S04-2
GR-PO-2026-W44-S01-2	2026-11-02	RM-PCB	RM	LOT-PO-2026-W44-S01-2	190	GR	goods_receipt	GR-PO-2026-W44-S01-2
GR-PO-2026-W44-S02-2	2026-11-02	RM-PCB-D	RM	LOT-PO-2026-W44-S02-2	200	GR	goods_receipt	GR-PO-2026-W44-S02-2
GR-PO-2026-W44-S05-1	2026-11-02	RM-SCREW	RM	LOT-PO-2026-W44-S05-1	500	GR	goods_receipt	GR-PO-2026-W44-S05-1
GR-PO-2026-W44-S03-2	2026-11-09	RM-HOUSING	RM	LOT-PO-2026-W44-S03-2	29	GR	goods_receipt	GR-PO-2026-W44-S03-2
GR-PO-2026-W44-S02-3	2026-11-09	RM-IC	RM	LOT-PO-2026-W44-S02-3	100	GR	goods_receipt	GR-PO-2026-W44-S02-3
GR-PO-2026-W45-S04-1	2026-11-09	RM-DIFF	RM	LOT-PO-2026-W45-S04-1	134.64	GR	goods_receipt	GR-PO-2026-W45-S04-1
GR-PO-2026-W45-S03-1	2026-11-09	RM-FRAME	RM	LOT-PO-2026-W45-S03-1	132	GR	goods_receipt	GR-PO-2026-W45-S03-1
GR-PO-2026-W45-S01-1	2026-11-09	RM-LED	RM	LOT-PO-2026-W45-S01-1	5000	GR	goods_receipt	GR-PO-2026-W45-S01-1
GR-PO-2026-W45-S04-2	2026-11-09	RM-LENS	RM	LOT-PO-2026-W45-S04-2	29.29	GR	goods_receipt	GR-PO-2026-W45-S04-2
GR-PO-2026-W45-S01-2	2026-11-09	RM-PCB	RM	LOT-PO-2026-W45-S01-2	178	GR	goods_receipt	GR-PO-2026-W45-S01-2
GR-PO-2026-W45-S02-1	2026-11-09	RM-PCB-D	RM	LOT-PO-2026-W45-S02-1	100	GR	goods_receipt	GR-PO-2026-W45-S02-1
GR-PO-2026-W45-S03-2	2026-11-16	RM-HOUSING	RM	LOT-PO-2026-W45-S03-2	24	GR	goods_receipt	GR-PO-2026-W45-S03-2
GR-PO-2026-W45-S02-2	2026-11-16	RM-IC	RM	LOT-PO-2026-W45-S02-2	100	GR	goods_receipt	GR-PO-2026-W45-S02-2
GR-PO-2026-W46-S06-1	2026-11-16	RM-BOX	RM	LOT-PO-2026-W46-S06-1	200	GR	goods_receipt	GR-PO-2026-W46-S06-1
GR-PO-2026-W46-S02-1	2026-11-16	RM-CAP	RM	LOT-PO-2026-W46-S02-1	1000	GR	goods_receipt	GR-PO-2026-W46-S02-1
GR-PO-2026-W46-S04-1	2026-11-16	RM-DIFF	RM	LOT-PO-2026-W46-S04-1	132.6	GR	goods_receipt	GR-PO-2026-W46-S04-1
GR-PO-2026-W46-S03-1	2026-11-16	RM-FRAME	RM	LOT-PO-2026-W46-S03-1	130	GR	goods_receipt	GR-PO-2026-W46-S03-1
GR-PO-2026-W46-S01-1	2026-11-16	RM-LED	RM	LOT-PO-2026-W46-S01-1	5000	GR	goods_receipt	GR-PO-2026-W46-S01-1
GR-PO-2026-W46-S04-2	2026-11-16	RM-LENS	RM	LOT-PO-2026-W46-S04-2	24.24	GR	goods_receipt	GR-PO-2026-W46-S04-2
GR-PO-2026-W46-S01-2	2026-11-16	RM-PCB	RM	LOT-PO-2026-W46-S01-2	92	GR	goods_receipt	GR-PO-2026-W46-S01-2
GR-PO-2026-W46-S02-2	2026-11-16	RM-PCB-D	RM	LOT-PO-2026-W46-S02-2	100	GR	goods_receipt	GR-PO-2026-W46-S02-2
GR-PO-2026-W46-S03-2	2026-11-23	RM-HOUSING	RM	LOT-PO-2026-W46-S03-2	19	GR	goods_receipt	GR-PO-2026-W46-S03-2
GR-PO-2026-W46-S02-3	2026-11-23	RM-IC	RM	LOT-PO-2026-W46-S02-3	100	GR	goods_receipt	GR-PO-2026-W46-S02-3
GR-PO-2026-W47-S06-1	2026-11-23	RM-BOX	RM	LOT-PO-2026-W47-S06-1	200	GR	goods_receipt	GR-PO-2026-W47-S06-1
GR-PO-2026-W47-S04-1	2026-11-23	RM-DIFF	RM	LOT-PO-2026-W47-S04-1	55.08	GR	goods_receipt	GR-PO-2026-W47-S04-1
GR-PO-2026-W47-S03-1	2026-11-23	RM-FRAME	RM	LOT-PO-2026-W47-S03-1	54	GR	goods_receipt	GR-PO-2026-W47-S03-1
GR-PO-2026-W47-S04-2	2026-11-23	RM-LENS	RM	LOT-PO-2026-W47-S04-2	19.19	GR	goods_receipt	GR-PO-2026-W47-S04-2
GR-PO-2026-W47-S01-1	2026-11-23	RM-PCB	RM	LOT-PO-2026-W47-S01-1	124	GR	goods_receipt	GR-PO-2026-W47-S01-1
GR-PO-2026-W47-S02-1	2026-11-23	RM-PCB-D	RM	LOT-PO-2026-W47-S02-1	100	GR	goods_receipt	GR-PO-2026-W47-S02-1
GR-PO-2026-W47-S03-2	2026-11-30	RM-HOUSING	RM	LOT-PO-2026-W47-S03-2	12	GR	goods_receipt	GR-PO-2026-W47-S03-2
GR-PO-2026-W47-S02-2	2026-11-30	RM-IC	RM	LOT-PO-2026-W47-S02-2	100	GR	goods_receipt	GR-PO-2026-W47-S02-2
GR-PO-2026-W48-S04-1	2026-11-30	RM-DIFF	RM	LOT-PO-2026-W48-S04-1	102	GR	goods_receipt	GR-PO-2026-W48-S04-1
GR-PO-2026-W48-S03-1	2026-11-30	RM-FRAME	RM	LOT-PO-2026-W48-S03-1	100	GR	goods_receipt	GR-PO-2026-W48-S03-1
GR-PO-2026-W48-S01-1	2026-11-30	RM-LED	RM	LOT-PO-2026-W48-S01-1	5000	GR	goods_receipt	GR-PO-2026-W48-S01-1
GR-PO-2026-W48-S04-2	2026-11-30	RM-LENS	RM	LOT-PO-2026-W48-S04-2	12.12	GR	goods_receipt	GR-PO-2026-W48-S04-2
GR-PO-2026-W48-S01-2	2026-11-30	RM-PCB	RM	LOT-PO-2026-W48-S01-2	136	GR	goods_receipt	GR-PO-2026-W48-S01-2
GR-PO-2026-W48-S02-1	2026-11-30	RM-PCB-D	RM	LOT-PO-2026-W48-S02-1	100	GR	goods_receipt	GR-PO-2026-W48-S02-1
GR-PO-2026-W48-S05-1	2026-11-30	RM-SCREW	RM	LOT-PO-2026-W48-S05-1	500	GR	goods_receipt	GR-PO-2026-W48-S05-1
GR-PO-2026-W48-S03-2	2026-12-07	RM-HOUSING	RM	LOT-PO-2026-W48-S03-2	21	GR	goods_receipt	GR-PO-2026-W48-S03-2
GR-PO-2026-W48-S02-2	2026-12-07	RM-IC	RM	LOT-PO-2026-W48-S02-2	200	GR	goods_receipt	GR-PO-2026-W48-S02-2
GR-PO-2026-W48-S02-3	2026-12-07	RM-PASTE	RM	LOT-PO-2026-W48-S02-3	10	GR	goods_receipt	GR-PO-2026-W48-S02-3
GR-PO-2026-W49-S06-1	2026-12-07	RM-BOX	RM	LOT-PO-2026-W49-S06-1	200	GR	goods_receipt	GR-PO-2026-W49-S06-1
GR-PO-2026-W49-S02-1	2026-12-07	RM-CAP	RM	LOT-PO-2026-W49-S02-1	1000	GR	goods_receipt	GR-PO-2026-W49-S02-1
GR-PO-2026-W49-S04-1	2026-12-07	RM-DIFF	RM	LOT-PO-2026-W49-S04-1	95.88	GR	goods_receipt	GR-PO-2026-W49-S04-1
GR-PO-2026-W49-S03-1	2026-12-07	RM-FRAME	RM	LOT-PO-2026-W49-S03-1	94	GR	goods_receipt	GR-PO-2026-W49-S03-1
GR-PO-2026-W49-S01-1	2026-12-07	RM-LED	RM	LOT-PO-2026-W49-S01-1	5000	GR	goods_receipt	GR-PO-2026-W49-S01-1
GR-PO-2026-W49-S04-2	2026-12-07	RM-LENS	RM	LOT-PO-2026-W49-S04-2	21.21	GR	goods_receipt	GR-PO-2026-W49-S04-2
GR-PO-2026-W49-S01-2	2026-12-07	RM-PCB	RM	LOT-PO-2026-W49-S01-2	199	GR	goods_receipt	GR-PO-2026-W49-S01-2
GR-PO-2026-W49-S02-2	2026-12-07	RM-PCB-D	RM	LOT-PO-2026-W49-S02-2	200	GR	goods_receipt	GR-PO-2026-W49-S02-2
GR-PO-2026-W49-S03-2	2026-12-14	RM-HOUSING	RM	LOT-PO-2026-W49-S03-2	15	GR	goods_receipt	GR-PO-2026-W49-S03-2
GR-PO-2026-W50-S06-1	2026-12-14	RM-BOX	RM	LOT-PO-2026-W50-S06-1	200	GR	goods_receipt	GR-PO-2026-W50-S06-1
GR-PO-2026-W50-S04-1	2026-12-14	RM-DIFF	RM	LOT-PO-2026-W50-S04-1	172.38	GR	goods_receipt	GR-PO-2026-W50-S04-1
GR-PO-2026-W50-S03-1	2026-12-14	RM-FRAME	RM	LOT-PO-2026-W50-S03-1	169	GR	goods_receipt	GR-PO-2026-W50-S03-1
GR-PO-2026-W50-S04-2	2026-12-14	RM-LENS	RM	LOT-PO-2026-W50-S04-2	15.15	GR	goods_receipt	GR-PO-2026-W50-S04-2
PR-WO-2026-W40-FG-HIGHBAY-150	2026-09-28	FG-HIGHBAY-150	FG	LOT-WO-2026-W40-FG-HIGHBAY-150	5	PROD	production_receipt	PR-WO-2026-W40-FG-HIGHBAY-150
PR-WO-2026-W40-FG-PANEL-40	2026-09-28	FG-PANEL-40	FG	LOT-WO-2026-W40-FG-PANEL-40	47	PROD	production_receipt	PR-WO-2026-W40-FG-PANEL-40
PR-WO-2026-W40-SA-DRV	2026-09-28	SA-DRV	RM	LOT-WO-2026-W40-SA-DRV	100	PROD	production_receipt	PR-WO-2026-W40-SA-DRV
PR-WO-2026-W40-SA-LED-MOD	2026-09-28	SA-LED-MOD	RM	LOT-WO-2026-W40-SA-LED-MOD	70	PROD	production_receipt	PR-WO-2026-W40-SA-LED-MOD
PR-WO-2026-W41-FG-HIGHBAY-150	2026-10-05	FG-HIGHBAY-150	FG	LOT-WO-2026-W41-FG-HIGHBAY-150	7	PROD	production_receipt	PR-WO-2026-W41-FG-HIGHBAY-150
PR-WO-2026-W41-FG-PANEL-40	2026-10-05	FG-PANEL-40	FG	LOT-WO-2026-W41-FG-PANEL-40	69	PROD	production_receipt	PR-WO-2026-W41-FG-PANEL-40
PR-WO-2026-W41-SA-DRV	2026-10-05	SA-DRV	RM	LOT-WO-2026-W41-SA-DRV	200	PROD	production_receipt	PR-WO-2026-W41-SA-DRV
PR-WO-2026-W41-SA-LED-MOD	2026-10-05	SA-LED-MOD	RM	LOT-WO-2026-W41-SA-LED-MOD	155	PROD	production_receipt	PR-WO-2026-W41-SA-LED-MOD
PR-WO-2026-W42-FG-HIGHBAY-150	2026-10-12	FG-HIGHBAY-150	FG	LOT-WO-2026-W42-FG-HIGHBAY-150	12	PROD	production_receipt	PR-WO-2026-W42-FG-HIGHBAY-150
PR-WO-2026-W42-FG-PANEL-40	2026-10-12	FG-PANEL-40	FG	LOT-WO-2026-W42-FG-PANEL-40	131	PROD	production_receipt	PR-WO-2026-W42-FG-PANEL-40
PR-WO-2026-W42-SA-DRV	2026-10-12	SA-DRV	RM	LOT-WO-2026-W42-SA-DRV	100	PROD	production_receipt	PR-WO-2026-W42-SA-DRV
PR-WO-2026-W42-SA-LED-MOD	2026-10-12	SA-LED-MOD	RM	LOT-WO-2026-W42-SA-LED-MOD	153	PROD	production_receipt	PR-WO-2026-W42-SA-LED-MOD
PR-WO-2026-W43-FG-HIGHBAY-150	2026-10-19	FG-HIGHBAY-150	FG	LOT-WO-2026-W43-FG-HIGHBAY-150	14	PROD	production_receipt	PR-WO-2026-W43-FG-HIGHBAY-150
PR-WO-2026-W43-FG-PANEL-40	2026-10-19	FG-PANEL-40	FG	LOT-WO-2026-W43-FG-PANEL-40	125	PROD	production_receipt	PR-WO-2026-W43-FG-PANEL-40
PR-WO-2026-W43-SA-LED-MOD	2026-10-19	SA-LED-MOD	RM	LOT-WO-2026-W43-SA-LED-MOD	72	PROD	production_receipt	PR-WO-2026-W43-SA-LED-MOD
PR-WO-2026-W45-FG-HIGHBAY-150	2026-11-02	FG-HIGHBAY-150	FG	LOT-WO-2026-W45-FG-HIGHBAY-150	16	PROD	production_receipt	PR-WO-2026-W45-FG-HIGHBAY-150
PR-WO-2026-W45-FG-PANEL-40	2026-11-02	FG-PANEL-40	FG	LOT-WO-2026-W45-FG-PANEL-40	101	PROD	production_receipt	PR-WO-2026-W45-FG-PANEL-40
PR-WO-2026-W45-SA-LED-MOD	2026-11-02	SA-LED-MOD	RM	LOT-WO-2026-W45-SA-LED-MOD	82	PROD	production_receipt	PR-WO-2026-W45-SA-LED-MOD
PR-WO-2026-W46-FG-HIGHBAY-150	2026-11-09	FG-HIGHBAY-150	FG	LOT-WO-2026-W46-FG-HIGHBAY-150	15	PROD	production_receipt	PR-WO-2026-W46-FG-HIGHBAY-150
PR-WO-2026-W46-FG-PANEL-40	2026-11-09	FG-PANEL-40	FG	LOT-WO-2026-W46-FG-PANEL-40	52	PROD	production_receipt	PR-WO-2026-W46-FG-PANEL-40
PR-WO-2026-W46-SA-DRV	2026-11-09	SA-DRV	RM	LOT-WO-2026-W46-SA-DRV	200	PROD	production_receipt	PR-WO-2026-W46-SA-DRV
PR-WO-2026-W46-SA-LED-MOD	2026-11-09	SA-LED-MOD	RM	LOT-WO-2026-W46-SA-LED-MOD	190	PROD	production_receipt	PR-WO-2026-W46-SA-LED-MOD
PR-WO-2026-W47-FG-HIGHBAY-150	2026-11-16	FG-HIGHBAY-150	FG	LOT-WO-2026-W47-FG-HIGHBAY-150	29	PROD	production_receipt	PR-WO-2026-W47-FG-HIGHBAY-150
PR-WO-2026-W47-FG-PANEL-40	2026-11-16	FG-PANEL-40	FG	LOT-WO-2026-W47-FG-PANEL-40	132	PROD	production_receipt	PR-WO-2026-W47-FG-PANEL-40
PR-WO-2026-W47-SA-DRV	2026-11-16	SA-DRV	RM	LOT-WO-2026-W47-SA-DRV	100	PROD	production_receipt	PR-WO-2026-W47-SA-DRV
PR-WO-2026-W47-SA-LED-MOD	2026-11-16	SA-LED-MOD	RM	LOT-WO-2026-W47-SA-LED-MOD	178	PROD	production_receipt	PR-WO-2026-W47-SA-LED-MOD
PR-WO-2026-W48-FG-HIGHBAY-150	2026-11-23	FG-HIGHBAY-150	FG	LOT-WO-2026-W48-FG-HIGHBAY-150	24	PROD	production_receipt	PR-WO-2026-W48-FG-HIGHBAY-150
PR-WO-2026-W48-FG-PANEL-40	2026-11-23	FG-PANEL-40	FG	LOT-WO-2026-W48-FG-PANEL-40	130	PROD	production_receipt	PR-WO-2026-W48-FG-PANEL-40
PR-WO-2026-W48-SA-DRV	2026-11-23	SA-DRV	RM	LOT-WO-2026-W48-SA-DRV	100	PROD	production_receipt	PR-WO-2026-W48-SA-DRV
PR-WO-2026-W48-SA-LED-MOD	2026-11-23	SA-LED-MOD	RM	LOT-WO-2026-W48-SA-LED-MOD	92	PROD	production_receipt	PR-WO-2026-W48-SA-LED-MOD
PR-WO-2026-W49-FG-HIGHBAY-150	2026-11-30	FG-HIGHBAY-150	FG	LOT-WO-2026-W49-FG-HIGHBAY-150	19	PROD	production_receipt	PR-WO-2026-W49-FG-HIGHBAY-150
PR-WO-2026-W49-FG-PANEL-40	2026-11-30	FG-PANEL-40	FG	LOT-WO-2026-W49-FG-PANEL-40	54	PROD	production_receipt	PR-WO-2026-W49-FG-PANEL-40
PR-WO-2026-W49-SA-DRV	2026-11-30	SA-DRV	RM	LOT-WO-2026-W49-SA-DRV	100	PROD	production_receipt	PR-WO-2026-W49-SA-DRV
PR-WO-2026-W49-SA-LED-MOD	2026-11-30	SA-LED-MOD	RM	LOT-WO-2026-W49-SA-LED-MOD	124	PROD	production_receipt	PR-WO-2026-W49-SA-LED-MOD
PR-WO-2026-W50-FG-HIGHBAY-150	2026-12-07	FG-HIGHBAY-150	FG	LOT-WO-2026-W50-FG-HIGHBAY-150	12	PROD	production_receipt	PR-WO-2026-W50-FG-HIGHBAY-150
PR-WO-2026-W50-FG-PANEL-40	2026-12-07	FG-PANEL-40	FG	LOT-WO-2026-W50-FG-PANEL-40	100	PROD	production_receipt	PR-WO-2026-W50-FG-PANEL-40
PR-WO-2026-W50-SA-DRV	2026-12-07	SA-DRV	RM	LOT-WO-2026-W50-SA-DRV	100	PROD	production_receipt	PR-WO-2026-W50-SA-DRV
PR-WO-2026-W50-SA-LED-MOD	2026-12-07	SA-LED-MOD	RM	LOT-WO-2026-W50-SA-LED-MOD	136	PROD	production_receipt	PR-WO-2026-W50-SA-LED-MOD
PR-WO-2026-W51-FG-HIGHBAY-150	2026-12-14	FG-HIGHBAY-150	FG	LOT-WO-2026-W51-FG-HIGHBAY-150	21	PROD	production_receipt	PR-WO-2026-W51-FG-HIGHBAY-150
PR-WO-2026-W51-FG-PANEL-40	2026-12-14	FG-PANEL-40	FG	LOT-WO-2026-W51-FG-PANEL-40	94	PROD	production_receipt	PR-WO-2026-W51-FG-PANEL-40
PR-WO-2026-W51-SA-DRV	2026-12-14	SA-DRV	RM	LOT-WO-2026-W51-SA-DRV	200	PROD	production_receipt	PR-WO-2026-W51-SA-DRV
PR-WO-2026-W51-SA-LED-MOD	2026-12-14	SA-LED-MOD	RM	LOT-WO-2026-W51-SA-LED-MOD	199	PROD	production_receipt	PR-WO-2026-W51-SA-LED-MOD
PR-WO-2026-W52-FG-HIGHBAY-150	2026-12-21	FG-HIGHBAY-150	FG	LOT-WO-2026-W52-FG-HIGHBAY-150	15	PROD	production_receipt	PR-WO-2026-W52-FG-HIGHBAY-150
PR-WO-2026-W52-FG-PANEL-40	2026-12-21	FG-PANEL-40	FG	LOT-WO-2026-W52-FG-PANEL-40	169	PROD	production_receipt	PR-WO-2026-W52-FG-PANEL-40
MI-WO-2026-W52-FG-PANEL-40-SA-LED-MOD	2026-12-14	SA-LED-MOD	RM	FIFO	-169.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W51-FG-PANEL-40-SA-LED-MOD	2026-12-07	SA-LED-MOD	RM	FIFO	-94.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W50-FG-PANEL-40-SA-LED-MOD	2026-11-30	SA-LED-MOD	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W49-FG-PANEL-40-SA-LED-MOD	2026-11-23	SA-LED-MOD	RM	FIFO	-54.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W48-FG-PANEL-40-SA-LED-MOD	2026-11-16	SA-LED-MOD	RM	FIFO	-130.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W47-FG-PANEL-40-SA-LED-MOD	2026-11-09	SA-LED-MOD	RM	FIFO	-135.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W46-FG-PANEL-40-SA-LED-MOD	2026-11-02	SA-LED-MOD	RM	FIFO	-52.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W43-FG-PANEL-40-SA-LED-MOD	2026-10-12	SA-LED-MOD	RM	FIFO	-125.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W42-FG-PANEL-40-SA-LED-MOD	2026-10-05	SA-LED-MOD	RM	FIFO	-131.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W41-FG-PANEL-40-SA-LED-MOD	2026-09-28	SA-LED-MOD	RM	FIFO	-69.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W40-FG-PANEL-40-SA-LED-MOD	2026-09-28	SA-LED-MOD	RM	FIFO	-47.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W52-FG-PANEL-40-SA-DRV	2026-12-14	SA-DRV	RM	FIFO	-169.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-PANEL-40-SA-DRV
MI-WO-2026-W51-FG-PANEL-40-SA-DRV	2026-12-07	SA-DRV	RM	FIFO	-94.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-PANEL-40-SA-DRV
MI-WO-2026-W50-FG-PANEL-40-SA-DRV	2026-11-30	SA-DRV	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-PANEL-40-SA-DRV
MI-WO-2026-W49-FG-PANEL-40-SA-DRV	2026-11-23	SA-DRV	RM	FIFO	-54.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-PANEL-40-SA-DRV
MI-WO-2026-W48-FG-PANEL-40-SA-DRV	2026-11-16	SA-DRV	RM	FIFO	-130.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-PANEL-40-SA-DRV
MI-WO-2026-W47-FG-PANEL-40-SA-DRV	2026-11-09	SA-DRV	RM	FIFO	-135.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-PANEL-40-SA-DRV
MI-WO-2026-W46-FG-PANEL-40-SA-DRV	2026-11-02	SA-DRV	RM	FIFO	-52.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-PANEL-40-SA-DRV
MI-WO-2026-W43-FG-PANEL-40-SA-DRV	2026-10-12	SA-DRV	RM	FIFO	-125.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-PANEL-40-SA-DRV
MI-WO-2026-W42-FG-PANEL-40-SA-DRV	2026-10-05	SA-DRV	RM	FIFO	-131.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-PANEL-40-SA-DRV
MI-WO-2026-W41-FG-PANEL-40-SA-DRV	2026-09-28	SA-DRV	RM	FIFO	-69.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-PANEL-40-SA-DRV
MI-WO-2026-W40-FG-PANEL-40-SA-DRV	2026-09-28	SA-DRV	RM	FIFO	-47.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-PANEL-40-SA-DRV
MI-WO-2026-W52-FG-PANEL-40-RM-FRAME	2026-12-14	RM-FRAME	RM	FIFO	-169.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-FRAME
MI-WO-2026-W51-FG-PANEL-40-RM-FRAME	2026-12-07	RM-FRAME	RM	FIFO	-94.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-FRAME
MI-WO-2026-W50-FG-PANEL-40-RM-FRAME	2026-11-30	RM-FRAME	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-FRAME
MI-WO-2026-W49-FG-PANEL-40-RM-FRAME	2026-11-23	RM-FRAME	RM	FIFO	-54.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-FRAME
MI-WO-2026-W48-FG-PANEL-40-RM-FRAME	2026-11-16	RM-FRAME	RM	FIFO	-130.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-FRAME
MI-WO-2026-W47-FG-PANEL-40-RM-FRAME	2026-11-09	RM-FRAME	RM	FIFO	-135.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-FRAME
MI-WO-2026-W46-FG-PANEL-40-RM-FRAME	2026-11-02	RM-FRAME	RM	FIFO	-52.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-FRAME
MI-WO-2026-W43-FG-PANEL-40-RM-FRAME	2026-10-12	RM-FRAME	RM	FIFO	-125.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-FRAME
MI-WO-2026-W42-FG-PANEL-40-RM-FRAME	2026-10-05	RM-FRAME	RM	FIFO	-131.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-FRAME
MI-WO-2026-W41-FG-PANEL-40-RM-FRAME	2026-09-28	RM-FRAME	RM	FIFO	-69.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-FRAME
MI-WO-2026-W40-FG-PANEL-40-RM-FRAME	2026-09-28	RM-FRAME	RM	FIFO	-47.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-FRAME
MI-WO-2026-W52-FG-PANEL-40-RM-DIFF	2026-12-14	RM-DIFF	RM	FIFO	-172.3800	ISSUE	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-DIFF
MI-WO-2026-W51-FG-PANEL-40-RM-DIFF	2026-12-07	RM-DIFF	RM	FIFO	-95.8800	ISSUE	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-DIFF
MI-WO-2026-W50-FG-PANEL-40-RM-DIFF	2026-11-30	RM-DIFF	RM	FIFO	-102.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-DIFF
MI-WO-2026-W49-FG-PANEL-40-RM-DIFF	2026-11-23	RM-DIFF	RM	FIFO	-55.0800	ISSUE	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-DIFF
MI-WO-2026-W48-FG-PANEL-40-RM-DIFF	2026-11-16	RM-DIFF	RM	FIFO	-132.6000	ISSUE	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-DIFF
MI-WO-2026-W47-FG-PANEL-40-RM-DIFF	2026-11-09	RM-DIFF	RM	FIFO	-137.7000	ISSUE	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-DIFF
MI-WO-2026-W46-FG-PANEL-40-RM-DIFF	2026-11-02	RM-DIFF	RM	FIFO	-53.0400	ISSUE	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-DIFF
MI-WO-2026-W43-FG-PANEL-40-RM-DIFF	2026-10-12	RM-DIFF	RM	FIFO	-127.5000	ISSUE	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-DIFF
MI-WO-2026-W42-FG-PANEL-40-RM-DIFF	2026-10-05	RM-DIFF	RM	FIFO	-133.6200	ISSUE	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-DIFF
MI-WO-2026-W41-FG-PANEL-40-RM-DIFF	2026-09-28	RM-DIFF	RM	FIFO	-70.3800	ISSUE	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-DIFF
MI-WO-2026-W40-FG-PANEL-40-RM-DIFF	2026-09-28	RM-DIFF	RM	FIFO	-47.9400	ISSUE	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-DIFF
MI-WO-2026-W52-FG-PANEL-40-RM-SCREW	2026-12-14	RM-SCREW	RM	FIFO	-169.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-SCREW
MI-WO-2026-W51-FG-PANEL-40-RM-SCREW	2026-12-07	RM-SCREW	RM	FIFO	-94.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-SCREW
MI-WO-2026-W50-FG-PANEL-40-RM-SCREW	2026-11-30	RM-SCREW	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-SCREW
MI-WO-2026-W49-FG-PANEL-40-RM-SCREW	2026-11-23	RM-SCREW	RM	FIFO	-54.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-SCREW
MI-WO-2026-W48-FG-PANEL-40-RM-SCREW	2026-11-16	RM-SCREW	RM	FIFO	-130.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-SCREW
MI-WO-2026-W47-FG-PANEL-40-RM-SCREW	2026-11-09	RM-SCREW	RM	FIFO	-135.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-SCREW
MI-WO-2026-W46-FG-PANEL-40-RM-SCREW	2026-11-02	RM-SCREW	RM	FIFO	-52.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-SCREW
MI-WO-2026-W43-FG-PANEL-40-RM-SCREW	2026-10-12	RM-SCREW	RM	FIFO	-125.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-SCREW
MI-WO-2026-W42-FG-PANEL-40-RM-SCREW	2026-10-05	RM-SCREW	RM	FIFO	-131.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-SCREW
MI-WO-2026-W41-FG-PANEL-40-RM-SCREW	2026-09-28	RM-SCREW	RM	FIFO	-69.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-SCREW
MI-WO-2026-W40-FG-PANEL-40-RM-SCREW	2026-09-28	RM-SCREW	RM	FIFO	-47.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-SCREW
MI-WO-2026-W52-FG-PANEL-40-RM-BOX	2026-12-14	RM-BOX	RM	FIFO	-169.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-PANEL-40-RM-BOX
MI-WO-2026-W51-FG-PANEL-40-RM-BOX	2026-12-07	RM-BOX	RM	FIFO	-94.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-PANEL-40-RM-BOX
MI-WO-2026-W50-FG-PANEL-40-RM-BOX	2026-11-30	RM-BOX	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-PANEL-40-RM-BOX
MI-WO-2026-W49-FG-PANEL-40-RM-BOX	2026-11-23	RM-BOX	RM	FIFO	-54.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-PANEL-40-RM-BOX
MI-WO-2026-W48-FG-PANEL-40-RM-BOX	2026-11-16	RM-BOX	RM	FIFO	-130.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-PANEL-40-RM-BOX
MI-WO-2026-W47-FG-PANEL-40-RM-BOX	2026-11-09	RM-BOX	RM	FIFO	-135.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-PANEL-40-RM-BOX
MI-WO-2026-W46-FG-PANEL-40-RM-BOX	2026-11-02	RM-BOX	RM	FIFO	-52.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-PANEL-40-RM-BOX
MI-WO-2026-W43-FG-PANEL-40-RM-BOX	2026-10-12	RM-BOX	RM	FIFO	-125.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-PANEL-40-RM-BOX
MI-WO-2026-W42-FG-PANEL-40-RM-BOX	2026-10-05	RM-BOX	RM	FIFO	-131.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-PANEL-40-RM-BOX
MI-WO-2026-W41-FG-PANEL-40-RM-BOX	2026-09-28	RM-BOX	RM	FIFO	-69.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-PANEL-40-RM-BOX
MI-WO-2026-W40-FG-PANEL-40-RM-BOX	2026-09-28	RM-BOX	RM	FIFO	-47.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-PANEL-40-RM-BOX
MI-WO-2026-W52-FG-HIGHBAY-150-SA-LED-MOD	2026-12-14	SA-LED-MOD	RM	FIFO	-30.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W51-FG-HIGHBAY-150-SA-LED-MOD	2026-12-07	SA-LED-MOD	RM	FIFO	-42.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W50-FG-HIGHBAY-150-SA-LED-MOD	2026-11-30	SA-LED-MOD	RM	FIFO	-24.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W49-FG-HIGHBAY-150-SA-LED-MOD	2026-11-23	SA-LED-MOD	RM	FIFO	-38.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W48-FG-HIGHBAY-150-SA-LED-MOD	2026-11-16	SA-LED-MOD	RM	FIFO	-48.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W47-FG-HIGHBAY-150-SA-LED-MOD	2026-11-09	SA-LED-MOD	RM	FIFO	-58.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W46-FG-HIGHBAY-150-SA-LED-MOD	2026-11-02	SA-LED-MOD	RM	FIFO	-30.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W44-FG-HIGHBAY-150-SA-LED-MOD	2026-10-19	SA-LED-MOD	RM	FIFO	-72.0000	ISSUE	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W43-FG-HIGHBAY-150-SA-LED-MOD	2026-10-12	SA-LED-MOD	RM	FIFO	-28.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W42-FG-HIGHBAY-150-SA-LED-MOD	2026-10-05	SA-LED-MOD	RM	FIFO	-24.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W41-FG-HIGHBAY-150-SA-LED-MOD	2026-09-28	SA-LED-MOD	RM	FIFO	-14.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W40-FG-HIGHBAY-150-SA-LED-MOD	2026-09-28	SA-LED-MOD	RM	FIFO	-10.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W52-FG-HIGHBAY-150-SA-DRV	2026-12-14	SA-DRV	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W51-FG-HIGHBAY-150-SA-DRV	2026-12-07	SA-DRV	RM	FIFO	-21.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W50-FG-HIGHBAY-150-SA-DRV	2026-11-30	SA-DRV	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W49-FG-HIGHBAY-150-SA-DRV	2026-11-23	SA-DRV	RM	FIFO	-19.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W48-FG-HIGHBAY-150-SA-DRV	2026-11-16	SA-DRV	RM	FIFO	-24.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W47-FG-HIGHBAY-150-SA-DRV	2026-11-09	SA-DRV	RM	FIFO	-29.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W46-FG-HIGHBAY-150-SA-DRV	2026-11-02	SA-DRV	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W44-FG-HIGHBAY-150-SA-DRV	2026-10-19	SA-DRV	RM	FIFO	-36.0000	ISSUE	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W43-FG-HIGHBAY-150-SA-DRV	2026-10-12	SA-DRV	RM	FIFO	-14.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W42-FG-HIGHBAY-150-SA-DRV	2026-10-05	SA-DRV	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W41-FG-HIGHBAY-150-SA-DRV	2026-09-28	SA-DRV	RM	FIFO	-7.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W40-FG-HIGHBAY-150-SA-DRV	2026-09-28	SA-DRV	RM	FIFO	-5.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W52-FG-HIGHBAY-150-RM-HOUSING	2026-12-14	RM-HOUSING	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W51-FG-HIGHBAY-150-RM-HOUSING	2026-12-07	RM-HOUSING	RM	FIFO	-21.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W50-FG-HIGHBAY-150-RM-HOUSING	2026-11-30	RM-HOUSING	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W49-FG-HIGHBAY-150-RM-HOUSING	2026-11-23	RM-HOUSING	RM	FIFO	-19.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W48-FG-HIGHBAY-150-RM-HOUSING	2026-11-16	RM-HOUSING	RM	FIFO	-24.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W47-FG-HIGHBAY-150-RM-HOUSING	2026-11-09	RM-HOUSING	RM	FIFO	-29.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W46-FG-HIGHBAY-150-RM-HOUSING	2026-11-02	RM-HOUSING	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W44-FG-HIGHBAY-150-RM-HOUSING	2026-10-19	RM-HOUSING	RM	FIFO	-36.0000	ISSUE	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W43-FG-HIGHBAY-150-RM-HOUSING	2026-10-12	RM-HOUSING	RM	FIFO	-14.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W42-FG-HIGHBAY-150-RM-HOUSING	2026-10-05	RM-HOUSING	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W41-FG-HIGHBAY-150-RM-HOUSING	2026-09-28	RM-HOUSING	RM	FIFO	-7.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W40-FG-HIGHBAY-150-RM-HOUSING	2026-09-28	RM-HOUSING	RM	FIFO	-5.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W52-FG-HIGHBAY-150-RM-LENS	2026-12-14	RM-LENS	RM	FIFO	-16.0590	ISSUE	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W51-FG-HIGHBAY-150-RM-LENS	2026-12-07	RM-LENS	RM	FIFO	-22.4826	ISSUE	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W50-FG-HIGHBAY-150-RM-LENS	2026-11-30	RM-LENS	RM	FIFO	-12.8472	ISSUE	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W49-FG-HIGHBAY-150-RM-LENS	2026-11-23	RM-LENS	RM	FIFO	-20.3414	ISSUE	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W48-FG-HIGHBAY-150-RM-LENS	2026-11-16	RM-LENS	RM	FIFO	-25.6944	ISSUE	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W47-FG-HIGHBAY-150-RM-LENS	2026-11-09	RM-LENS	RM	FIFO	-31.0474	ISSUE	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W46-FG-HIGHBAY-150-RM-LENS	2026-11-02	RM-LENS	RM	FIFO	-16.0590	ISSUE	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W44-FG-HIGHBAY-150-RM-LENS	2026-10-19	RM-LENS	RM	FIFO	-38.5416	ISSUE	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W43-FG-HIGHBAY-150-RM-LENS	2026-10-12	RM-LENS	RM	FIFO	-14.9884	ISSUE	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W42-FG-HIGHBAY-150-RM-LENS	2026-10-05	RM-LENS	RM	FIFO	-12.8472	ISSUE	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W41-FG-HIGHBAY-150-RM-LENS	2026-09-28	RM-LENS	RM	FIFO	-7.4942	ISSUE	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W40-FG-HIGHBAY-150-RM-LENS	2026-09-28	RM-LENS	RM	FIFO	-5.3530	ISSUE	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W52-FG-HIGHBAY-150-RM-SCREW	2026-12-14	RM-SCREW	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W51-FG-HIGHBAY-150-RM-SCREW	2026-12-07	RM-SCREW	RM	FIFO	-21.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W50-FG-HIGHBAY-150-RM-SCREW	2026-11-30	RM-SCREW	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W49-FG-HIGHBAY-150-RM-SCREW	2026-11-23	RM-SCREW	RM	FIFO	-19.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W48-FG-HIGHBAY-150-RM-SCREW	2026-11-16	RM-SCREW	RM	FIFO	-24.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W47-FG-HIGHBAY-150-RM-SCREW	2026-11-09	RM-SCREW	RM	FIFO	-29.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W46-FG-HIGHBAY-150-RM-SCREW	2026-11-02	RM-SCREW	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W44-FG-HIGHBAY-150-RM-SCREW	2026-10-19	RM-SCREW	RM	FIFO	-36.0000	ISSUE	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W43-FG-HIGHBAY-150-RM-SCREW	2026-10-12	RM-SCREW	RM	FIFO	-14.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W42-FG-HIGHBAY-150-RM-SCREW	2026-10-05	RM-SCREW	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W41-FG-HIGHBAY-150-RM-SCREW	2026-09-28	RM-SCREW	RM	FIFO	-7.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W40-FG-HIGHBAY-150-RM-SCREW	2026-09-28	RM-SCREW	RM	FIFO	-5.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W52-FG-HIGHBAY-150-RM-BOX	2026-12-14	RM-BOX	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W52-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W51-FG-HIGHBAY-150-RM-BOX	2026-12-07	RM-BOX	RM	FIFO	-21.0000	ISSUE	material_issue	MI-WO-2026-W51-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W50-FG-HIGHBAY-150-RM-BOX	2026-11-30	RM-BOX	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W50-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W49-FG-HIGHBAY-150-RM-BOX	2026-11-23	RM-BOX	RM	FIFO	-19.0000	ISSUE	material_issue	MI-WO-2026-W49-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W48-FG-HIGHBAY-150-RM-BOX	2026-11-16	RM-BOX	RM	FIFO	-24.0000	ISSUE	material_issue	MI-WO-2026-W48-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W47-FG-HIGHBAY-150-RM-BOX	2026-11-09	RM-BOX	RM	FIFO	-29.0000	ISSUE	material_issue	MI-WO-2026-W47-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W46-FG-HIGHBAY-150-RM-BOX	2026-11-02	RM-BOX	RM	FIFO	-15.0000	ISSUE	material_issue	MI-WO-2026-W46-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W44-FG-HIGHBAY-150-RM-BOX	2026-10-19	RM-BOX	RM	FIFO	-36.0000	ISSUE	material_issue	MI-WO-2026-W44-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W43-FG-HIGHBAY-150-RM-BOX	2026-10-12	RM-BOX	RM	FIFO	-14.0000	ISSUE	material_issue	MI-WO-2026-W43-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W42-FG-HIGHBAY-150-RM-BOX	2026-10-05	RM-BOX	RM	FIFO	-12.0000	ISSUE	material_issue	MI-WO-2026-W42-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W41-FG-HIGHBAY-150-RM-BOX	2026-09-28	RM-BOX	RM	FIFO	-7.0000	ISSUE	material_issue	MI-WO-2026-W41-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W40-FG-HIGHBAY-150-RM-BOX	2026-09-28	RM-BOX	RM	FIFO	-5.0000	ISSUE	material_issue	MI-WO-2026-W40-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W51-SA-LED-MOD-RM-LED	2026-12-07	RM-LED	RM	FIFO	-6149.1000	ISSUE	material_issue	MI-WO-2026-W51-SA-LED-MOD-RM-LED
MI-WO-2026-W50-SA-LED-MOD-RM-LED	2026-11-30	RM-LED	RM	FIFO	-4202.4000	ISSUE	material_issue	MI-WO-2026-W50-SA-LED-MOD-RM-LED
MI-WO-2026-W49-SA-LED-MOD-RM-LED	2026-11-23	RM-LED	RM	FIFO	-3831.6000	ISSUE	material_issue	MI-WO-2026-W49-SA-LED-MOD-RM-LED
MI-WO-2026-W48-SA-LED-MOD-RM-LED	2026-11-16	RM-LED	RM	FIFO	-2842.8000	ISSUE	material_issue	MI-WO-2026-W48-SA-LED-MOD-RM-LED
MI-WO-2026-W47-SA-LED-MOD-RM-LED	2026-11-09	RM-LED	RM	FIFO	-5500.2000	ISSUE	material_issue	MI-WO-2026-W47-SA-LED-MOD-RM-LED
MI-WO-2026-W46-SA-LED-MOD-RM-LED	2026-11-02	RM-LED	RM	FIFO	-5871.0000	ISSUE	material_issue	MI-WO-2026-W46-SA-LED-MOD-RM-LED
MI-WO-2026-W44-SA-LED-MOD-RM-LED	2026-10-19	RM-LED	RM	FIFO	-4109.7000	ISSUE	material_issue	MI-WO-2026-W44-SA-LED-MOD-RM-LED
MI-WO-2026-W43-SA-LED-MOD-RM-LED	2026-10-12	RM-LED	RM	FIFO	-2224.8000	ISSUE	material_issue	MI-WO-2026-W43-SA-LED-MOD-RM-LED
MI-WO-2026-W42-SA-LED-MOD-RM-LED	2026-10-05	RM-LED	RM	FIFO	-4727.7000	ISSUE	material_issue	MI-WO-2026-W42-SA-LED-MOD-RM-LED
MI-WO-2026-W41-SA-LED-MOD-RM-LED	2026-09-28	RM-LED	RM	FIFO	-4789.5000	ISSUE	material_issue	MI-WO-2026-W41-SA-LED-MOD-RM-LED
MI-WO-2026-W40-SA-LED-MOD-RM-LED	2026-09-28	RM-LED	RM	FIFO	-2163.0000	ISSUE	material_issue	MI-WO-2026-W40-SA-LED-MOD-RM-LED
MI-WO-2026-W51-SA-LED-MOD-RM-PCB	2026-12-07	RM-PCB	RM	FIFO	-199.0000	ISSUE	material_issue	MI-WO-2026-W51-SA-LED-MOD-RM-PCB
MI-WO-2026-W50-SA-LED-MOD-RM-PCB	2026-11-30	RM-PCB	RM	FIFO	-136.0000	ISSUE	material_issue	MI-WO-2026-W50-SA-LED-MOD-RM-PCB
MI-WO-2026-W49-SA-LED-MOD-RM-PCB	2026-11-23	RM-PCB	RM	FIFO	-124.0000	ISSUE	material_issue	MI-WO-2026-W49-SA-LED-MOD-RM-PCB
MI-WO-2026-W48-SA-LED-MOD-RM-PCB	2026-11-16	RM-PCB	RM	FIFO	-92.0000	ISSUE	material_issue	MI-WO-2026-W48-SA-LED-MOD-RM-PCB
MI-WO-2026-W47-SA-LED-MOD-RM-PCB	2026-11-09	RM-PCB	RM	FIFO	-178.0000	ISSUE	material_issue	MI-WO-2026-W47-SA-LED-MOD-RM-PCB
MI-WO-2026-W46-SA-LED-MOD-RM-PCB	2026-11-02	RM-PCB	RM	FIFO	-190.0000	ISSUE	material_issue	MI-WO-2026-W46-SA-LED-MOD-RM-PCB
MI-WO-2026-W44-SA-LED-MOD-RM-PCB	2026-10-19	RM-PCB	RM	FIFO	-133.0000	ISSUE	material_issue	MI-WO-2026-W44-SA-LED-MOD-RM-PCB
MI-WO-2026-W43-SA-LED-MOD-RM-PCB	2026-10-12	RM-PCB	RM	FIFO	-72.0000	ISSUE	material_issue	MI-WO-2026-W43-SA-LED-MOD-RM-PCB
MI-WO-2026-W42-SA-LED-MOD-RM-PCB	2026-10-05	RM-PCB	RM	FIFO	-153.0000	ISSUE	material_issue	MI-WO-2026-W42-SA-LED-MOD-RM-PCB
MI-WO-2026-W41-SA-LED-MOD-RM-PCB	2026-09-28	RM-PCB	RM	FIFO	-155.0000	ISSUE	material_issue	MI-WO-2026-W41-SA-LED-MOD-RM-PCB
MI-WO-2026-W40-SA-LED-MOD-RM-PCB	2026-09-28	RM-PCB	RM	FIFO	-70.0000	ISSUE	material_issue	MI-WO-2026-W40-SA-LED-MOD-RM-PCB
MI-WO-2026-W51-SA-LED-MOD-RM-PASTE	2026-12-07	RM-PASTE	RM	FIFO	-1.9900	ISSUE	material_issue	MI-WO-2026-W51-SA-LED-MOD-RM-PASTE
MI-WO-2026-W50-SA-LED-MOD-RM-PASTE	2026-11-30	RM-PASTE	RM	FIFO	-1.3600	ISSUE	material_issue	MI-WO-2026-W50-SA-LED-MOD-RM-PASTE
MI-WO-2026-W49-SA-LED-MOD-RM-PASTE	2026-11-23	RM-PASTE	RM	FIFO	-1.2400	ISSUE	material_issue	MI-WO-2026-W49-SA-LED-MOD-RM-PASTE
MI-WO-2026-W48-SA-LED-MOD-RM-PASTE	2026-11-16	RM-PASTE	RM	FIFO	-0.9200	ISSUE	material_issue	MI-WO-2026-W48-SA-LED-MOD-RM-PASTE
MI-WO-2026-W47-SA-LED-MOD-RM-PASTE	2026-11-09	RM-PASTE	RM	FIFO	-1.7800	ISSUE	material_issue	MI-WO-2026-W47-SA-LED-MOD-RM-PASTE
MI-WO-2026-W46-SA-LED-MOD-RM-PASTE	2026-11-02	RM-PASTE	RM	FIFO	-1.9000	ISSUE	material_issue	MI-WO-2026-W46-SA-LED-MOD-RM-PASTE
MI-WO-2026-W44-SA-LED-MOD-RM-PASTE	2026-10-19	RM-PASTE	RM	FIFO	-1.3300	ISSUE	material_issue	MI-WO-2026-W44-SA-LED-MOD-RM-PASTE
MI-WO-2026-W43-SA-LED-MOD-RM-PASTE	2026-10-12	RM-PASTE	RM	FIFO	-0.7200	ISSUE	material_issue	MI-WO-2026-W43-SA-LED-MOD-RM-PASTE
MI-WO-2026-W42-SA-LED-MOD-RM-PASTE	2026-10-05	RM-PASTE	RM	FIFO	-1.5300	ISSUE	material_issue	MI-WO-2026-W42-SA-LED-MOD-RM-PASTE
MI-WO-2026-W41-SA-LED-MOD-RM-PASTE	2026-09-28	RM-PASTE	RM	FIFO	-1.5500	ISSUE	material_issue	MI-WO-2026-W41-SA-LED-MOD-RM-PASTE
MI-WO-2026-W40-SA-LED-MOD-RM-PASTE	2026-09-28	RM-PASTE	RM	FIFO	-0.7000	ISSUE	material_issue	MI-WO-2026-W40-SA-LED-MOD-RM-PASTE
MI-WO-2026-W51-SA-DRV-RM-IC	2026-12-07	RM-IC	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W51-SA-DRV-RM-IC
MI-WO-2026-W50-SA-DRV-RM-IC	2026-11-30	RM-IC	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-SA-DRV-RM-IC
MI-WO-2026-W49-SA-DRV-RM-IC	2026-11-23	RM-IC	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W49-SA-DRV-RM-IC
MI-WO-2026-W48-SA-DRV-RM-IC	2026-11-16	RM-IC	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W48-SA-DRV-RM-IC
MI-WO-2026-W47-SA-DRV-RM-IC	2026-11-09	RM-IC	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W47-SA-DRV-RM-IC
MI-WO-2026-W46-SA-DRV-RM-IC	2026-11-02	RM-IC	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W46-SA-DRV-RM-IC
MI-WO-2026-W44-SA-DRV-RM-IC	2026-10-19	RM-IC	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W44-SA-DRV-RM-IC
MI-WO-2026-W42-SA-DRV-RM-IC	2026-10-05	RM-IC	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W42-SA-DRV-RM-IC
MI-WO-2026-W41-SA-DRV-RM-IC	2026-09-28	RM-IC	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W41-SA-DRV-RM-IC
MI-WO-2026-W40-SA-DRV-RM-IC	2026-09-28	RM-IC	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W40-SA-DRV-RM-IC
MI-WO-2026-W51-SA-DRV-RM-CAP	2026-12-07	RM-CAP	RM	FIFO	-816.0000	ISSUE	material_issue	MI-WO-2026-W51-SA-DRV-RM-CAP
MI-WO-2026-W50-SA-DRV-RM-CAP	2026-11-30	RM-CAP	RM	FIFO	-408.0000	ISSUE	material_issue	MI-WO-2026-W50-SA-DRV-RM-CAP
MI-WO-2026-W49-SA-DRV-RM-CAP	2026-11-23	RM-CAP	RM	FIFO	-408.0000	ISSUE	material_issue	MI-WO-2026-W49-SA-DRV-RM-CAP
MI-WO-2026-W48-SA-DRV-RM-CAP	2026-11-16	RM-CAP	RM	FIFO	-408.0000	ISSUE	material_issue	MI-WO-2026-W48-SA-DRV-RM-CAP
MI-WO-2026-W47-SA-DRV-RM-CAP	2026-11-09	RM-CAP	RM	FIFO	-408.0000	ISSUE	material_issue	MI-WO-2026-W47-SA-DRV-RM-CAP
MI-WO-2026-W46-SA-DRV-RM-CAP	2026-11-02	RM-CAP	RM	FIFO	-816.0000	ISSUE	material_issue	MI-WO-2026-W46-SA-DRV-RM-CAP
MI-WO-2026-W44-SA-DRV-RM-CAP	2026-10-19	RM-CAP	RM	FIFO	-816.0000	ISSUE	material_issue	MI-WO-2026-W44-SA-DRV-RM-CAP
MI-WO-2026-W42-SA-DRV-RM-CAP	2026-10-05	RM-CAP	RM	FIFO	-408.0000	ISSUE	material_issue	MI-WO-2026-W42-SA-DRV-RM-CAP
MI-WO-2026-W41-SA-DRV-RM-CAP	2026-09-28	RM-CAP	RM	FIFO	-816.0000	ISSUE	material_issue	MI-WO-2026-W41-SA-DRV-RM-CAP
MI-WO-2026-W40-SA-DRV-RM-CAP	2026-09-28	RM-CAP	RM	FIFO	-408.0000	ISSUE	material_issue	MI-WO-2026-W40-SA-DRV-RM-CAP
MI-WO-2026-W51-SA-DRV-RM-PCB-D	2026-12-07	RM-PCB-D	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W51-SA-DRV-RM-PCB-D
MI-WO-2026-W50-SA-DRV-RM-PCB-D	2026-11-30	RM-PCB-D	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W50-SA-DRV-RM-PCB-D
MI-WO-2026-W49-SA-DRV-RM-PCB-D	2026-11-23	RM-PCB-D	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W49-SA-DRV-RM-PCB-D
MI-WO-2026-W48-SA-DRV-RM-PCB-D	2026-11-16	RM-PCB-D	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W48-SA-DRV-RM-PCB-D
MI-WO-2026-W47-SA-DRV-RM-PCB-D	2026-11-09	RM-PCB-D	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W47-SA-DRV-RM-PCB-D
MI-WO-2026-W46-SA-DRV-RM-PCB-D	2026-11-02	RM-PCB-D	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W46-SA-DRV-RM-PCB-D
MI-WO-2026-W44-SA-DRV-RM-PCB-D	2026-10-19	RM-PCB-D	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W44-SA-DRV-RM-PCB-D
MI-WO-2026-W42-SA-DRV-RM-PCB-D	2026-10-05	RM-PCB-D	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W42-SA-DRV-RM-PCB-D
MI-WO-2026-W41-SA-DRV-RM-PCB-D	2026-09-28	RM-PCB-D	RM	FIFO	-200.0000	ISSUE	material_issue	MI-WO-2026-W41-SA-DRV-RM-PCB-D
MI-WO-2026-W40-SA-DRV-RM-PCB-D	2026-09-28	RM-PCB-D	RM	FIFO	-100.0000	ISSUE	material_issue	MI-WO-2026-W40-SA-DRV-RM-PCB-D
SH-SO-0001-1	2026-10-02	FG-PANEL-40	FG	FIFO	-27	SHIP	shipment	SH-SO-0001
SH-SO-0002-1	2026-10-02	FG-HIGHBAY-150	FG	FIFO	-13	SHIP	shipment	SH-SO-0002
SH-SO-0003-1	2026-10-02	FG-PANEL-40	FG	FIFO	-21	SHIP	shipment	SH-SO-0003
SH-SO-0004-1	2026-10-02	FG-PANEL-40	FG	FIFO	-39	SHIP	shipment	SH-SO-0004
SH-SO-0008-1	2026-10-16	FG-PANEL-40	FG	FIFO	-39	SHIP	shipment	SH-SO-0008
SH-SO-0009-1	2026-10-16	FG-PANEL-40	FG	FIFO	-40	SHIP	shipment	SH-SO-0009
SH-SO-0010-1	2026-10-16	FG-PANEL-40	FG	FIFO	-36	SHIP	shipment	SH-SO-0010
SH-SO-0011-1	2026-10-16	FG-PANEL-40	FG	FIFO	-16	SHIP	shipment	SH-SO-0011
SH-SO-0012-1	2026-10-16	FG-HIGHBAY-150	FG	FIFO	-6	SHIP	shipment	SH-SO-0012
SH-SO-0013-1	2026-10-23	FG-PANEL-40	FG	FIFO	-37	SHIP	shipment	SH-SO-0013
SH-SO-0014-1	2026-10-23	FG-PANEL-40	FG	FIFO	-40	SHIP	shipment	SH-SO-0014
SH-SO-0015-1	2026-10-23	FG-PANEL-40	FG	FIFO	-31	SHIP	shipment	SH-SO-0015
SH-SO-0016-1	2026-10-23	FG-PANEL-40	FG	FIFO	-17	SHIP	shipment	SH-SO-0016
SH-SO-0017-1	2026-10-30	FG-HIGHBAY-150	FG	FIFO	-10	SHIP	shipment	SH-SO-0017
SH-SO-0005-1	2026-10-08	FG-PANEL-40	FG	FIFO	-35	SHIP	shipment	SH-SO-0005
SH-SO-0018-1	2026-10-30	FG-HIGHBAY-150	FG	FIFO	-13	SHIP	shipment	SH-SO-0018
SH-SO-0019-1	2026-10-30	FG-HIGHBAY-150	FG	FIFO	-13	SHIP	shipment	SH-SO-0019
SH-SO-0020-1	2026-11-06	FG-PANEL-40	FG	FIFO	-40	SHIP	shipment	SH-SO-0020
SH-SO-0021-1	2026-11-06	FG-PANEL-40	FG	FIFO	-33	SHIP	shipment	SH-SO-0021
SH-SO-0022-1	2026-11-06	FG-PANEL-40	FG	FIFO	-28	SHIP	shipment	SH-SO-0022
SH-SO-0023-1	2026-11-06	FG-HIGHBAY-150	FG	FIFO	-7	SHIP	shipment	SH-SO-0023
SH-SO-0024-1	2026-11-13	FG-HIGHBAY-150	FG	FIFO	-10	SHIP	shipment	SH-SO-0024
SH-SO-0025-1	2026-11-13	FG-PANEL-40	FG	FIFO	-32	SHIP	shipment	SH-SO-0025
SH-SO-0026-1	2026-11-20	FG-PANEL-40	FG	FIFO	-24	SHIP	shipment	SH-SO-0026
SH-SO-0027-1	2026-11-20	FG-PANEL-40	FG	FIFO	-18	SHIP	shipment	SH-SO-0027
SH-SO-0028-1	2026-11-20	FG-HIGHBAY-150	FG	FIFO	-15	SHIP	shipment	SH-SO-0028
SH-SO-0029-1	2026-11-20	FG-PANEL-40	FG	FIFO	-22	SHIP	shipment	SH-SO-0029
SH-SO-0030-1	2026-11-20	FG-PANEL-40	FG	FIFO	-28	SHIP	shipment	SH-SO-0030
SH-SO-0031-1	2026-11-20	FG-PANEL-40	FG	FIFO	-40	SHIP	shipment	SH-SO-0031
SH-SO-0032-1	2026-11-27	FG-PANEL-40	FG	FIFO	-34	SHIP	shipment	SH-SO-0032
SH-SO-0033-1	2026-11-27	FG-HIGHBAY-150	FG	FIFO	-12	SHIP	shipment	SH-SO-0033
SH-SO-0034-1	2026-11-27	FG-PANEL-40	FG	FIFO	-34	SHIP	shipment	SH-SO-0034
SH-SO-0035-1	2026-11-27	FG-PANEL-40	FG	FIFO	-29	SHIP	shipment	SH-SO-0035
SH-SO-0036-1	2026-11-27	FG-PANEL-40	FG	FIFO	-33	SHIP	shipment	SH-SO-0036
SH-SO-0037-1	2026-12-04	FG-PANEL-40	FG	FIFO	-21	SHIP	shipment	SH-SO-0037
SH-SO-0038-1	2026-12-04	FG-HIGHBAY-150	FG	FIFO	-9	SHIP	shipment	SH-SO-0038
SH-SO-0039-1	2026-12-04	FG-PANEL-40	FG	FIFO	-18	SHIP	shipment	SH-SO-0039
SH-SO-0040-1	2026-12-04	FG-PANEL-40	FG	FIFO	-15	SHIP	shipment	SH-SO-0040
SH-SO-0041-1	2026-12-11	FG-PANEL-40	FG	FIFO	-37	SHIP	shipment	SH-SO-0041
SH-SO-0042-1	2026-12-11	FG-PANEL-40	FG	FIFO	-38	SHIP	shipment	SH-SO-0042
SH-SO-0043-1	2026-12-11	FG-PANEL-40	FG	FIFO	-25	SHIP	shipment	SH-SO-0043
SH-SO-0044-1	2026-12-11	FG-HIGHBAY-150	FG	FIFO	-12	SHIP	shipment	SH-SO-0044
SH-SO-0045-1	2026-12-18	FG-HIGHBAY-150	FG	FIFO	-7	SHIP	shipment	SH-SO-0045
SH-SO-0046-1	2026-12-18	FG-PANEL-40	FG	FIFO	-34	SHIP	shipment	SH-SO-0046
SH-SO-0047-1	2026-12-18	FG-HIGHBAY-150	FG	FIFO	-14	SHIP	shipment	SH-SO-0047
SH-SO-0048-1	2026-12-18	FG-PANEL-40	FG	FIFO	-29	SHIP	shipment	SH-SO-0048
SH-SO-0049-1	2026-12-18	FG-PANEL-40	FG	FIFO	-31	SHIP	shipment	SH-SO-0049
SH-SO-0050-1	2026-12-25	FG-PANEL-40	FG	FIFO	-33	SHIP	shipment	SH-SO-0050
SH-SO-0051-1	2026-12-25	FG-PANEL-40	FG	FIFO	-39	SHIP	shipment	SH-SO-0051
SH-SO-0052-1	2026-12-25	FG-PANEL-40	FG	FIFO	-21	SHIP	shipment	SH-SO-0052
SH-SO-0053-1	2026-12-25	FG-PANEL-40	FG	FIFO	-39	SHIP	shipment	SH-SO-0053
SH-SO-0054-1	2026-12-25	FG-PANEL-40	FG	FIFO	-25	SHIP	shipment	SH-SO-0054
SH-SO-0055-1	2026-12-25	FG-HIGHBAY-150	FG	FIFO	-9	SHIP	shipment	SH-SO-0055
SH-SO-0001-2	2026-10-02	FG-HIGHBAY-150	FG	FIFO	-7	SHIP	shipment	SH-SO-0001
SH-SO-0009-2	2026-10-16	FG-HIGHBAY-150	FG	FIFO	-6	SHIP	shipment	SH-SO-0009
SH-SO-0015-2	2026-10-23	FG-HIGHBAY-150	FG	FIFO	-5	SHIP	shipment	SH-SO-0015
SH-SO-0016-2	2026-10-23	FG-HIGHBAY-150	FG	FIFO	-9	SHIP	shipment	SH-SO-0016
SH-SO-0020-2	2026-11-06	FG-HIGHBAY-150	FG	FIFO	-9	SHIP	shipment	SH-SO-0020
SH-SO-0024-2	2026-11-13	FG-PANEL-40	FG	FIFO	-20	SHIP	shipment	SH-SO-0024
SH-SO-0025-2	2026-11-13	FG-HIGHBAY-150	FG	FIFO	-5	SHIP	shipment	SH-SO-0025
SH-SO-0027-2	2026-11-20	FG-HIGHBAY-150	FG	FIFO	-5	SHIP	shipment	SH-SO-0027
SH-SO-0030-2	2026-11-20	FG-HIGHBAY-150	FG	FIFO	-9	SHIP	shipment	SH-SO-0030
SH-SO-0032-2	2026-11-27	FG-HIGHBAY-150	FG	FIFO	-6	SHIP	shipment	SH-SO-0032
SH-SO-0034-2	2026-11-27	FG-HIGHBAY-150	FG	FIFO	-6	SHIP	shipment	SH-SO-0034
SH-SO-0039-2	2026-12-04	FG-HIGHBAY-150	FG	FIFO	-5	SHIP	shipment	SH-SO-0039
SH-SO-0040-2	2026-12-04	FG-HIGHBAY-150	FG	FIFO	-5	SHIP	shipment	SH-SO-0040
SH-SO-0052-2	2026-12-25	FG-HIGHBAY-150	FG	FIFO	-6	SHIP	shipment	SH-SO-0052
SH-SO-0055-2	2026-12-25	FG-PANEL-40	FG	FIFO	-12	SHIP	shipment	SH-SO-0055
GR-PO-2026-W42-S03-1	2026-10-27	RM-HOUSING	RM	LOT-PO-2026-W42-S03-1	16	GR	goods_receipt	GR-PO-2026-W42-S03-1
GR-PO-2026-W43-S04-1	2026-10-27	RM-DIFF	RM	LOT-PO-2026-W43-S04-1	103.02	GR	goods_receipt	GR-PO-2026-W43-S04-1
GR-PO-2026-W43-S03-1	2026-10-27	RM-FRAME	RM	LOT-PO-2026-W43-S03-1	101	GR	goods_receipt	GR-PO-2026-W43-S03-1
GR-PO-2026-W43-S01-1	2026-10-27	RM-LED	RM	LOT-PO-2026-W43-S01-1	5000	GR	goods_receipt	GR-PO-2026-W43-S01-1
GR-PO-2026-W43-S04-2	2026-10-27	RM-LENS	RM	LOT-PO-2026-W43-S04-2	16.16	GR	goods_receipt	GR-PO-2026-W43-S04-2
GR-PO-2026-W43-S01-2	2026-10-27	RM-PCB	RM	LOT-PO-2026-W43-S01-2	82	GR	goods_receipt	GR-PO-2026-W43-S01-2
PR-WO-2026-W44-FG-HIGHBAY-150	2026-10-27	FG-HIGHBAY-150	FG	LOT-WO-2026-W44-FG-HIGHBAY-150	36	PROD	production_receipt	PR-WO-2026-W44-FG-HIGHBAY-150
PR-WO-2026-W44-SA-DRV	2026-10-27	SA-DRV	RM	LOT-WO-2026-W44-SA-DRV	200	PROD	production_receipt	PR-WO-2026-W44-SA-DRV
PR-WO-2026-W44-SA-LED-MOD	2026-10-27	SA-LED-MOD	RM	LOT-WO-2026-W44-SA-LED-MOD	133	PROD	production_receipt	PR-WO-2026-W44-SA-LED-MOD
MI-WO-2026-W45-FG-PANEL-40-SA-LED-MOD	2026-10-27	SA-LED-MOD	RM	FIFO	-101.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-PANEL-40-SA-LED-MOD
MI-WO-2026-W45-FG-PANEL-40-SA-DRV	2026-10-27	SA-DRV	RM	FIFO	-101.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-PANEL-40-SA-DRV
MI-WO-2026-W45-FG-PANEL-40-RM-FRAME	2026-10-27	RM-FRAME	RM	FIFO	-101.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-FRAME
MI-WO-2026-W45-FG-PANEL-40-RM-DIFF	2026-10-27	RM-DIFF	RM	FIFO	-103.0200	ISSUE	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-DIFF
MI-WO-2026-W45-FG-PANEL-40-RM-SCREW	2026-10-27	RM-SCREW	RM	FIFO	-101.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-SCREW
MI-WO-2026-W45-FG-PANEL-40-RM-BOX	2026-10-27	RM-BOX	RM	FIFO	-101.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-PANEL-40-RM-BOX
MI-WO-2026-W45-FG-HIGHBAY-150-SA-LED-MOD	2026-10-27	SA-LED-MOD	RM	FIFO	-32.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-SA-LED-MOD
MI-WO-2026-W45-FG-HIGHBAY-150-SA-DRV	2026-10-27	SA-DRV	RM	FIFO	-16.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-SA-DRV
MI-WO-2026-W45-FG-HIGHBAY-150-RM-HOUSING	2026-10-27	RM-HOUSING	RM	FIFO	-16.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-HOUSING
MI-WO-2026-W45-FG-HIGHBAY-150-RM-LENS	2026-10-27	RM-LENS	RM	FIFO	-17.1296	ISSUE	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-LENS
MI-WO-2026-W45-FG-HIGHBAY-150-RM-SCREW	2026-10-27	RM-SCREW	RM	FIFO	-16.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-SCREW
MI-WO-2026-W45-FG-HIGHBAY-150-RM-BOX	2026-10-27	RM-BOX	RM	FIFO	-16.0000	ISSUE	material_issue	MI-WO-2026-W45-FG-HIGHBAY-150-RM-BOX
MI-WO-2026-W45-SA-LED-MOD-RM-LED	2026-10-27	RM-LED	RM	FIFO	-2533.8000	ISSUE	material_issue	MI-WO-2026-W45-SA-LED-MOD-RM-LED
MI-WO-2026-W45-SA-LED-MOD-RM-PCB	2026-10-27	RM-PCB	RM	FIFO	-82.0000	ISSUE	material_issue	MI-WO-2026-W45-SA-LED-MOD-RM-PCB
MI-WO-2026-W45-SA-LED-MOD-RM-PASTE	2026-10-27	RM-PASTE	RM	FIFO	-0.8200	ISSUE	material_issue	MI-WO-2026-W45-SA-LED-MOD-RM-PASTE
SH-SO-0006-1	2026-10-08	FG-PANEL-40	FG	FIFO	-19	SHIP	shipment	SH-SO-0006
SH-SO-0007-1	2026-10-08	FG-PANEL-40	FG	FIFO	-15	SHIP	shipment	SH-SO-0007
SH-SO-0007-2	2026-10-08	FG-HIGHBAY-150	FG	FIFO	-7	SHIP	shipment	SH-SO-0007
\.


--
-- Data for Name: supplier_invoice; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.supplier_invoice (ap_inv_id, supplier_id, gr_id, invoice_no, invoice_date, amount, due_date) FROM stdin;
AP-PO-2026-W40-S01-1	S01	GR-PO-2026-W40-S01-1	S01-0928-01	2026-09-28	34000.00	2026-10-28
AP-PO-2026-W40-S01-2	S01	GR-PO-2026-W40-S01-2	S01-0928-02	2026-09-28	800.00	2026-10-28
AP-PO-2026-W40-S01-3	S01	GR-PO-2026-W40-S01-3	S01-1005-03	2026-10-05	34000.00	2026-11-04
AP-PO-2026-W40-S01-4	S01	GR-PO-2026-W40-S01-4	S01-1005-04	2026-10-05	4896.00	2026-11-04
AP-PO-2026-W41-S01-1	S01	GR-PO-2026-W41-S01-1	S01-1012-05	2026-10-12	2304.00	2026-11-11
AP-PO-2026-W42-S01-1	S01	GR-PO-2026-W42-S01-1	S01-1019-06	2026-10-19	34000.00	2026-11-18
AP-PO-2026-W42-S01-2	S01	GR-PO-2026-W42-S01-2	S01-1019-07	2026-10-19	4256.00	2026-11-18
AP-PO-2026-W44-S01-1	S01	GR-PO-2026-W44-S01-1	S01-1102-10	2026-11-02	34000.00	2026-12-02
AP-PO-2026-W44-S01-2	S01	GR-PO-2026-W44-S01-2	S01-1102-11	2026-11-02	6080.00	2026-12-02
AP-PO-2026-W45-S01-1	S01	GR-PO-2026-W45-S01-1	S01-1109-12	2026-11-09	34000.00	2026-12-09
AP-PO-2026-W45-S01-2	S01	GR-PO-2026-W45-S01-2	S01-1109-13	2026-11-09	5696.00	2026-12-09
AP-PO-2026-W46-S01-1	S01	GR-PO-2026-W46-S01-1	S01-1116-14	2026-11-16	34000.00	2026-12-16
AP-PO-2026-W46-S01-2	S01	GR-PO-2026-W46-S01-2	S01-1116-15	2026-11-16	2944.00	2026-12-16
AP-PO-2026-W47-S01-1	S01	GR-PO-2026-W47-S01-1	S01-1123-16	2026-11-23	3968.00	2026-12-23
AP-PO-2026-W48-S01-1	S01	GR-PO-2026-W48-S01-1	S01-1130-17	2026-11-30	34000.00	2026-12-30
AP-PO-2026-W48-S01-2	S01	GR-PO-2026-W48-S01-2	S01-1130-18	2026-11-30	4352.00	2026-12-30
AP-PO-2026-W49-S01-1	S01	GR-PO-2026-W49-S01-1	S01-1207-19	2026-12-07	34000.00	2027-01-06
AP-PO-2026-W49-S01-2	S01	GR-PO-2026-W49-S01-2	S01-1207-20	2026-12-07	6368.00	2027-01-06
AP-PO-2026-W40-S02-1	S02	GR-PO-2026-W40-S02-1	S02-0928-01	2026-09-28	2200.00	2026-10-28
AP-PO-2026-W40-S02-2	S02	GR-PO-2026-W40-S02-2	S02-0928-02	2026-09-28	5700.00	2026-10-28
AP-PO-2026-W40-S02-3	S02	GR-PO-2026-W40-S02-3	S02-0928-03	2026-09-28	3600.00	2026-10-28
AP-PO-2026-W40-S02-4	S02	GR-PO-2026-W40-S02-4	S02-1005-04	2026-10-05	3800.00	2026-11-04
AP-PO-2026-W40-S02-5	S02	GR-PO-2026-W40-S02-5	S02-1005-05	2026-10-05	2400.00	2026-11-04
AP-PO-2026-W40-S02-6	S02	GR-PO-2026-W40-S02-6	S02-1012-06	2026-10-12	12000.00	2026-11-11
AP-PO-2026-W41-S02-1	S02	GR-PO-2026-W41-S02-1	S02-1019-07	2026-10-19	7600.00	2026-11-18
AP-PO-2026-W42-S02-1	S02	GR-PO-2026-W42-S02-1	S02-1019-08	2026-10-19	2200.00	2026-11-18
AP-PO-2026-W42-S02-2	S02	GR-PO-2026-W42-S02-2	S02-1019-09	2026-10-19	4800.00	2026-11-18
AP-PO-2026-W43-S02-1	S02	GR-PO-2026-W43-S02-1	S02-1102-10	2026-11-02	7600.00	2026-12-02
AP-PO-2026-W44-S02-1	S02	GR-PO-2026-W44-S02-1	S02-1102-11	2026-11-02	2200.00	2026-12-02
AP-PO-2026-W44-S02-2	S02	GR-PO-2026-W44-S02-2	S02-1102-12	2026-11-02	4800.00	2026-12-02
AP-PO-2026-W44-S02-3	S02	GR-PO-2026-W44-S02-3	S02-1109-13	2026-11-09	3800.00	2026-12-09
AP-PO-2026-W45-S02-1	S02	GR-PO-2026-W45-S02-1	S02-1109-14	2026-11-09	2400.00	2026-12-09
AP-PO-2026-W45-S02-2	S02	GR-PO-2026-W45-S02-2	S02-1116-15	2026-11-16	3800.00	2026-12-16
AP-PO-2026-W46-S02-1	S02	GR-PO-2026-W46-S02-1	S02-1116-16	2026-11-16	2200.00	2026-12-16
AP-PO-2026-W46-S02-2	S02	GR-PO-2026-W46-S02-2	S02-1116-17	2026-11-16	2400.00	2026-12-16
AP-PO-2026-W46-S02-3	S02	GR-PO-2026-W46-S02-3	S02-1123-18	2026-11-23	3800.00	2026-12-23
AP-PO-2026-W47-S02-1	S02	GR-PO-2026-W47-S02-1	S02-1123-19	2026-11-23	2400.00	2026-12-23
AP-PO-2026-W47-S02-2	S02	GR-PO-2026-W47-S02-2	S02-1130-20	2026-11-30	3800.00	2026-12-30
AP-PO-2026-W48-S02-1	S02	GR-PO-2026-W48-S02-1	S02-1130-21	2026-11-30	2400.00	2026-12-30
AP-PO-2026-W48-S02-2	S02	GR-PO-2026-W48-S02-2	S02-1207-22	2026-12-07	7600.00	2027-01-06
AP-PO-2026-W48-S02-3	S02	GR-PO-2026-W48-S02-3	S02-1207-23	2026-12-07	12000.00	2027-01-06
AP-PO-2026-W49-S02-1	S02	GR-PO-2026-W49-S02-1	S02-1207-24	2026-12-07	2200.00	2027-01-06
AP-PO-2026-W49-S02-2	S02	GR-PO-2026-W49-S02-2	S02-1207-25	2026-12-07	4800.00	2027-01-06
AP-PO-2026-W40-S03-1	S03	GR-PO-2026-W40-S03-1	S03-0928-01	2026-09-28	3060.00	2026-11-12
AP-PO-2026-W40-S03-2	S03	GR-PO-2026-W40-S03-2	S03-1005-02	2026-10-05	11135.00	2026-11-19
AP-PO-2026-W41-S03-1	S03	GR-PO-2026-W41-S03-1	S03-1012-03	2026-10-12	10625.00	2026-11-26
AP-PO-2026-W41-S03-2	S03	GR-PO-2026-W41-S03-2	S03-1019-04	2026-10-19	8840.00	2026-12-03
AP-PO-2026-W43-S03-2	S03	GR-PO-2026-W43-S03-2	S03-1102-07	2026-11-02	3900.00	2026-12-17
AP-PO-2026-W44-S03-1	S03	GR-PO-2026-W44-S03-1	S03-1102-08	2026-11-02	4420.00	2026-12-17
AP-PO-2026-W44-S03-2	S03	GR-PO-2026-W44-S03-2	S03-1109-09	2026-11-09	7540.00	2026-12-24
AP-PO-2026-W45-S03-1	S03	GR-PO-2026-W45-S03-1	S03-1109-10	2026-11-09	11220.00	2026-12-24
AP-PO-2026-W45-S03-2	S03	GR-PO-2026-W45-S03-2	S03-1116-11	2026-11-16	6240.00	2026-12-31
AP-PO-2026-W46-S03-1	S03	GR-PO-2026-W46-S03-1	S03-1116-12	2026-11-16	11050.00	2026-12-31
AP-PO-2026-W46-S03-2	S03	GR-PO-2026-W46-S03-2	S03-1123-13	2026-11-23	4940.00	2027-01-07
AP-PO-2026-W47-S03-1	S03	GR-PO-2026-W47-S03-1	S03-1123-14	2026-11-23	4590.00	2027-01-07
AP-PO-2026-W47-S03-2	S03	GR-PO-2026-W47-S03-2	S03-1130-15	2026-11-30	3120.00	2027-01-14
AP-PO-2026-W48-S03-1	S03	GR-PO-2026-W48-S03-1	S03-1130-16	2026-11-30	8500.00	2027-01-14
AP-PO-2026-W48-S03-2	S03	GR-PO-2026-W48-S03-2	S03-1207-17	2026-12-07	5460.00	2027-01-21
AP-PO-2026-W49-S03-1	S03	GR-PO-2026-W49-S03-1	S03-1207-18	2026-12-07	7990.00	2027-01-21
AP-PO-2026-W49-S03-2	S03	GR-PO-2026-W49-S03-2	S03-1214-19	2026-12-14	3900.00	2027-01-28
AP-PO-2026-W50-S03-1	S03	GR-PO-2026-W50-S03-1	S03-1214-20	2026-12-14	14365.00	2027-01-28
AP-PO-2026-W40-S04-1	S04	GR-PO-2026-W40-S04-1	S04-0928-01	2026-09-28	2682.72	2026-10-28
AP-PO-2026-W40-S04-2	S04	GR-PO-2026-W40-S04-2	S04-1005-02	2026-10-05	6146.52	2026-11-04
AP-PO-2026-W40-S04-3	S04	GR-PO-2026-W40-S04-3	S04-1005-03	2026-10-05	402.80	2026-11-04
AP-PO-2026-W41-S04-1	S04	GR-PO-2026-W41-S04-1	S04-1012-04	2026-10-12	5865.00	2026-11-11
AP-PO-2026-W41-S04-2	S04	GR-PO-2026-W41-S04-2	S04-1012-05	2026-10-12	1343.30	2026-11-11
AP-PO-2026-W42-S04-1	S04	GR-PO-2026-W42-S04-1	S04-1019-06	2026-10-19	3454.20	2026-11-18
AP-PO-2026-W44-S04-1	S04	GR-PO-2026-W44-S04-1	S04-1102-09	2026-11-02	2439.84	2026-12-02
AP-PO-2026-W44-S04-2	S04	GR-PO-2026-W44-S04-2	S04-1102-10	2026-11-02	1439.25	2026-12-02
AP-PO-2026-W45-S04-1	S04	GR-PO-2026-W45-S04-1	S04-1109-11	2026-11-09	6193.44	2026-12-09
AP-PO-2026-W45-S04-2	S04	GR-PO-2026-W45-S04-2	S04-1109-12	2026-11-09	2782.55	2026-12-09
AP-PO-2026-W46-S04-1	S04	GR-PO-2026-W46-S04-1	S04-1116-13	2026-11-16	6099.60	2026-12-16
AP-PO-2026-W46-S04-2	S04	GR-PO-2026-W46-S04-2	S04-1116-14	2026-11-16	2302.80	2026-12-16
AP-PO-2026-W47-S04-1	S04	GR-PO-2026-W47-S04-1	S04-1123-15	2026-11-23	2533.68	2026-12-23
AP-PO-2026-W47-S04-2	S04	GR-PO-2026-W47-S04-2	S04-1123-16	2026-11-23	1823.05	2026-12-23
AP-PO-2026-W48-S04-1	S04	GR-PO-2026-W48-S04-1	S04-1130-17	2026-11-30	4692.00	2026-12-30
AP-PO-2026-W48-S04-2	S04	GR-PO-2026-W48-S04-2	S04-1130-18	2026-11-30	1151.40	2026-12-30
AP-PO-2026-W49-S04-1	S04	GR-PO-2026-W49-S04-1	S04-1207-19	2026-12-07	4410.48	2027-01-06
AP-PO-2026-W49-S04-2	S04	GR-PO-2026-W49-S04-2	S04-1207-20	2026-12-07	2014.95	2027-01-06
AP-PO-2026-W50-S04-1	S04	GR-PO-2026-W50-S04-1	S04-1214-21	2026-12-14	7929.48	2027-01-13
AP-PO-2026-W50-S04-2	S04	GR-PO-2026-W50-S04-2	S04-1214-22	2026-12-14	1439.25	2027-01-13
AP-PO-2026-W44-S05-1	S05	GR-PO-2026-W44-S05-1	S05-1102-01	2026-11-02	1500.00	2026-12-02
AP-PO-2026-W48-S05-1	S05	GR-PO-2026-W48-S05-1	S05-1130-02	2026-11-30	1500.00	2026-12-30
AP-PO-2026-W40-S06-1	S06	GR-PO-2026-W40-S06-1	S06-1005-01	2026-10-05	2800.00	2026-11-04
AP-PO-2026-W41-S06-1	S06	GR-PO-2026-W41-S06-1	S06-1012-02	2026-10-12	2800.00	2026-11-11
AP-PO-2026-W44-S06-1	S06	GR-PO-2026-W44-S06-1	S06-1102-03	2026-11-02	2800.00	2026-12-02
AP-PO-2026-W46-S06-1	S06	GR-PO-2026-W46-S06-1	S06-1116-04	2026-11-16	2800.00	2026-12-16
AP-PO-2026-W47-S06-1	S06	GR-PO-2026-W47-S06-1	S06-1123-05	2026-11-23	2800.00	2026-12-23
AP-PO-2026-W49-S06-1	S06	GR-PO-2026-W49-S06-1	S06-1207-06	2026-12-07	2800.00	2027-01-06
AP-PO-2026-W50-S06-1	S06	GR-PO-2026-W50-S06-1	S06-1214-07	2026-12-14	2800.00	2027-01-13
AP-PO-2026-W43-S01-1	S01	GR-PO-2026-W43-S01-1	S01-1026-08	2026-10-27	34000.00	2026-11-26
AP-PO-2026-W43-S01-2	S01	GR-PO-2026-W43-S01-2	S01-1026-09	2026-10-27	2624.00	2026-11-26
AP-PO-2026-W42-S03-1	S03	GR-PO-2026-W42-S03-1	S03-1026-05	2026-10-27	4160.00	2026-12-11
AP-PO-2026-W43-S03-1	S03	GR-PO-2026-W43-S03-1	S03-1026-06	2026-10-27	8585.00	2026-12-11
AP-PO-2026-W43-S04-1	S04	GR-PO-2026-W43-S04-1	S04-1026-07	2026-10-27	4738.92	2026-11-26
AP-PO-2026-W43-S04-2	S04	GR-PO-2026-W43-S04-2	S04-1026-08	2026-10-27	1535.20	2026-11-26
\.


--
-- Data for Name: work_order; Type: TABLE DATA; Schema: demo_txn; Owner: -
--

COPY demo_txn.work_order (wo_id, item_id, release_date, finish_date, planned_qty, good_qty, scrap_qty, planned_run_id, planned_seq) FROM stdin;
WO-2026-W40-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-09-28	2026-09-28	5	5	0	1	1
WO-2026-W40-FG-PANEL-40	FG-PANEL-40	2026-09-28	2026-09-28	47	47	0	1	2
WO-2026-W40-SA-DRV	SA-DRV	2026-09-28	2026-09-28	100	100	0	1	10
WO-2026-W40-SA-LED-MOD	SA-LED-MOD	2026-09-28	2026-09-28	70	70	0	1	11
WO-2026-W41-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-09-28	2026-10-05	7	7	0	1	12
WO-2026-W41-FG-PANEL-40	FG-PANEL-40	2026-09-28	2026-10-05	69	69	0	1	13
WO-2026-W41-SA-DRV	SA-DRV	2026-09-28	2026-10-05	200	200	0	1	22
WO-2026-W41-SA-LED-MOD	SA-LED-MOD	2026-09-28	2026-10-05	155	155	0	1	23
WO-2026-W42-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-05	2026-10-12	12	12	0	1	25
WO-2026-W42-FG-PANEL-40	FG-PANEL-40	2026-10-05	2026-10-12	131	131	0	1	26
WO-2026-W42-SA-DRV	SA-DRV	2026-10-05	2026-10-12	100	100	0	1	32
WO-2026-W42-SA-LED-MOD	SA-LED-MOD	2026-10-05	2026-10-12	153	153	0	1	33
WO-2026-W43-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-12	2026-10-19	14	14	0	1	36
WO-2026-W43-FG-PANEL-40	FG-PANEL-40	2026-10-12	2026-10-19	125	125	0	1	37
WO-2026-W43-SA-LED-MOD	SA-LED-MOD	2026-10-12	2026-10-19	72	72	0	1	43
WO-2026-W46-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-02	2026-11-09	15	15	0	1	69
WO-2026-W46-FG-PANEL-40	FG-PANEL-40	2026-11-02	2026-11-09	52	52	0	1	70
WO-2026-W46-SA-DRV	SA-DRV	2026-11-02	2026-11-09	200	200	0	1	77
WO-2026-W46-SA-LED-MOD	SA-LED-MOD	2026-11-02	2026-11-09	190	190	0	1	78
WO-2026-W47-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-09	2026-11-16	29	29	0	1	81
WO-2026-W47-FG-PANEL-40	FG-PANEL-40	2026-11-09	2026-11-16	132	132	3	1	82
WO-2026-W47-SA-DRV	SA-DRV	2026-11-09	2026-11-16	100	100	0	1	91
WO-2026-W47-SA-LED-MOD	SA-LED-MOD	2026-11-09	2026-11-16	178	178	0	1	92
WO-2026-W48-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-16	2026-11-23	24	24	0	1	95
WO-2026-W48-FG-PANEL-40	FG-PANEL-40	2026-11-16	2026-11-23	130	130	0	1	96
WO-2026-W48-SA-DRV	SA-DRV	2026-11-16	2026-11-23	100	100	0	1	103
WO-2026-W48-SA-LED-MOD	SA-LED-MOD	2026-11-16	2026-11-23	92	92	0	1	104
WO-2026-W49-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-23	2026-11-30	19	19	0	1	107
WO-2026-W49-FG-PANEL-40	FG-PANEL-40	2026-11-23	2026-11-30	54	54	0	1	108
WO-2026-W49-SA-DRV	SA-DRV	2026-11-23	2026-11-30	100	100	0	1	116
WO-2026-W49-SA-LED-MOD	SA-LED-MOD	2026-11-23	2026-11-30	124	124	0	1	117
WO-2026-W50-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-11-30	2026-12-07	12	12	0	1	121
WO-2026-W50-FG-PANEL-40	FG-PANEL-40	2026-11-30	2026-12-07	100	100	0	1	122
WO-2026-W50-SA-DRV	SA-DRV	2026-11-30	2026-12-07	100	100	0	1	131
WO-2026-W50-SA-LED-MOD	SA-LED-MOD	2026-11-30	2026-12-07	136	136	0	1	132
WO-2026-W51-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-12-07	2026-12-14	21	21	0	1	134
WO-2026-W51-FG-PANEL-40	FG-PANEL-40	2026-12-07	2026-12-14	94	94	0	1	135
WO-2026-W51-SA-DRV	SA-DRV	2026-12-07	2026-12-14	200	200	0	1	140
WO-2026-W51-SA-LED-MOD	SA-LED-MOD	2026-12-07	2026-12-14	199	199	0	1	141
WO-2026-W52-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-12-14	2026-12-21	15	15	0	1	142
WO-2026-W52-FG-PANEL-40	FG-PANEL-40	2026-12-14	2026-12-21	169	169	0	1	143
WO-2026-W45-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-27	2026-11-02	16	16	0	1	55
WO-2026-W45-FG-PANEL-40	FG-PANEL-40	2026-10-27	2026-11-02	101	101	0	1	56
WO-2026-W45-SA-LED-MOD	SA-LED-MOD	2026-10-27	2026-11-02	82	82	0	1	66
WO-2026-W44-FG-HIGHBAY-150	FG-HIGHBAY-150	2026-10-19	2026-10-27	36	36	0	1	45
WO-2026-W44-SA-DRV	SA-DRV	2026-10-19	2026-10-27	200	200	0	1	51
WO-2026-W44-SA-LED-MOD	SA-LED-MOD	2026-10-19	2026-10-27	133	133	0	1	52
\.


--
-- Name: account account_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.account
    ADD CONSTRAINT account_pkey PRIMARY KEY (acct_code);


--
-- Name: allowed_journal_pair allowed_journal_pair_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.allowed_journal_pair
    ADD CONSTRAINT allowed_journal_pair_pkey PRIMARY KEY (debit_acct, credit_acct);


--
-- Name: bom_edge bom_edge_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.bom_edge
    ADD CONSTRAINT bom_edge_pkey PRIMARY KEY (parent_item, child_item, eff_from);


--
-- Name: calendar_day calendar_day_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.calendar_day
    ADD CONSTRAINT calendar_day_pkey PRIMARY KEY (day);


--
-- Name: company company_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.company
    ADD CONSTRAINT company_pkey PRIMARY KEY (company_id);


--
-- Name: customer customer_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.customer
    ADD CONSTRAINT customer_pkey PRIMARY KEY (customer_id);


--
-- Name: employee employee_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.employee
    ADD CONSTRAINT employee_pkey PRIMARY KEY (employee_id);


--
-- Name: item_kind item_kind_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.item_kind
    ADD CONSTRAINT item_kind_pkey PRIMARY KEY (kind_code);


--
-- Name: item item_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.item
    ADD CONSTRAINT item_pkey PRIMARY KEY (item_id);


--
-- Name: opening_gl opening_gl_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.opening_gl
    ADD CONSTRAINT opening_gl_pkey PRIMARY KEY (acct_code);


--
-- Name: opening_stock opening_stock_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.opening_stock
    ADD CONSTRAINT opening_stock_pkey PRIMARY KEY (lot_id);


--
-- Name: param param_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.param
    ADD CONSTRAINT param_pkey PRIMARY KEY (param_name);


--
-- Name: period_week period_week_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.period_week
    ADD CONSTRAINT period_week_pkey PRIMARY KEY (week_code);


--
-- Name: period_week period_week_seq_key; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.period_week
    ADD CONSTRAINT period_week_seq_key UNIQUE (seq);


--
-- Name: routing_op routing_op_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.routing_op
    ADD CONSTRAINT routing_op_pkey PRIMARY KEY (item_id, work_center);


--
-- Name: sales_order_line sales_order_line_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.sales_order_line
    ADD CONSTRAINT sales_order_line_pkey PRIMARY KEY (so_id, line_no);


--
-- Name: sales_order sales_order_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.sales_order
    ADD CONSTRAINT sales_order_pkey PRIMARY KEY (so_id);


--
-- Name: stock_move_kind stock_move_kind_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.stock_move_kind
    ADD CONSTRAINT stock_move_kind_pkey PRIMARY KEY (kind_code);


--
-- Name: supplier supplier_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.supplier
    ADD CONSTRAINT supplier_pkey PRIMARY KEY (supplier_id);


--
-- Name: warehouse warehouse_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.warehouse
    ADD CONSTRAINT warehouse_pkey PRIMARY KEY (warehouse_id);


--
-- Name: work_center_calendar work_center_calendar_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.work_center_calendar
    ADD CONSTRAINT work_center_calendar_pkey PRIMARY KEY (work_center, week_code);


--
-- Name: work_center work_center_pkey; Type: CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.work_center
    ADD CONSTRAINT work_center_pkey PRIMARY KEY (work_center);


--
-- Name: anomaly_truth anomaly_truth_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.anomaly_truth
    ADD CONSTRAINT anomaly_truth_pkey PRIMARY KEY (case_id);


--
-- Name: cash_move cash_move_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.cash_move
    ADD CONSTRAINT cash_move_pkey PRIMARY KEY (cash_id);


--
-- Name: customer_invoice customer_invoice_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.customer_invoice
    ADD CONSTRAINT customer_invoice_pkey PRIMARY KEY (ar_inv_id);


--
-- Name: ext_result ext_result_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.ext_result
    ADD CONSTRAINT ext_result_pkey PRIMARY KEY (result_name);


--
-- Name: goods_receipt goods_receipt_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.goods_receipt
    ADD CONSTRAINT goods_receipt_pkey PRIMARY KEY (gr_id);


--
-- Name: journal_entry journal_entry_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.journal_entry
    ADD CONSTRAINT journal_entry_pkey PRIMARY KEY (entry_id);


--
-- Name: material_issue material_issue_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.material_issue
    ADD CONSTRAINT material_issue_pkey PRIMARY KEY (issue_id);


--
-- Name: payment_allocation payment_allocation_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.payment_allocation
    ADD CONSTRAINT payment_allocation_pkey PRIMARY KEY (payment_id, ap_inv_id);


--
-- Name: payment payment_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.payment
    ADD CONSTRAINT payment_pkey PRIMARY KEY (payment_id);


--
-- Name: plan_run plan_run_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.plan_run
    ADD CONSTRAINT plan_run_pkey PRIMARY KEY (run_id);


--
-- Name: planned_order planned_order_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.planned_order
    ADD CONSTRAINT planned_order_pkey PRIMARY KEY (run_id, seq);


--
-- Name: production_receipt production_receipt_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.production_receipt
    ADD CONSTRAINT production_receipt_pkey PRIMARY KEY (pr_id);


--
-- Name: purchase_order_line purchase_order_line_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.purchase_order_line
    ADD CONSTRAINT purchase_order_line_pkey PRIMARY KEY (po_id, line_no);


--
-- Name: purchase_order purchase_order_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.purchase_order
    ADD CONSTRAINT purchase_order_pkey PRIMARY KEY (po_id);


--
-- Name: receipt_allocation receipt_allocation_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.receipt_allocation
    ADD CONSTRAINT receipt_allocation_pkey PRIMARY KEY (receipt_id, ar_inv_id);


--
-- Name: receipt receipt_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.receipt
    ADD CONSTRAINT receipt_pkey PRIMARY KEY (receipt_id);


--
-- Name: shipment_line shipment_line_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.shipment_line
    ADD CONSTRAINT shipment_line_pkey PRIMARY KEY (ship_id, line_no);


--
-- Name: shipment shipment_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.shipment
    ADD CONSTRAINT shipment_pkey PRIMARY KEY (ship_id);


--
-- Name: std_cost std_cost_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.std_cost
    ADD CONSTRAINT std_cost_pkey PRIMARY KEY (item_id);


--
-- Name: stock_move stock_move_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.stock_move
    ADD CONSTRAINT stock_move_pkey PRIMARY KEY (move_id);


--
-- Name: supplier_invoice supplier_invoice_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.supplier_invoice
    ADD CONSTRAINT supplier_invoice_pkey PRIMARY KEY (ap_inv_id);


--
-- Name: work_order work_order_pkey; Type: CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.work_order
    ADD CONSTRAINT work_order_pkey PRIMARY KEY (wo_id);


--
-- Name: allowed_journal_pair allowed_journal_pair_credit_acct_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.allowed_journal_pair
    ADD CONSTRAINT allowed_journal_pair_credit_acct_fkey FOREIGN KEY (credit_acct) REFERENCES demo_src.account(acct_code);


--
-- Name: allowed_journal_pair allowed_journal_pair_debit_acct_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.allowed_journal_pair
    ADD CONSTRAINT allowed_journal_pair_debit_acct_fkey FOREIGN KEY (debit_acct) REFERENCES demo_src.account(acct_code);


--
-- Name: bom_edge bom_edge_child_item_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.bom_edge
    ADD CONSTRAINT bom_edge_child_item_fkey FOREIGN KEY (child_item) REFERENCES demo_src.item(item_id);


--
-- Name: bom_edge bom_edge_parent_item_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.bom_edge
    ADD CONSTRAINT bom_edge_parent_item_fkey FOREIGN KEY (parent_item) REFERENCES demo_src.item(item_id);


--
-- Name: calendar_day calendar_day_week_code_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.calendar_day
    ADD CONSTRAINT calendar_day_week_code_fkey FOREIGN KEY (week_code) REFERENCES demo_src.period_week(week_code);


--
-- Name: item item_kind_code_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.item
    ADD CONSTRAINT item_kind_code_fkey FOREIGN KEY (kind_code) REFERENCES demo_src.item_kind(kind_code);


--
-- Name: opening_gl opening_gl_acct_code_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.opening_gl
    ADD CONSTRAINT opening_gl_acct_code_fkey FOREIGN KEY (acct_code) REFERENCES demo_src.account(acct_code);


--
-- Name: opening_stock opening_stock_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.opening_stock
    ADD CONSTRAINT opening_stock_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: opening_stock opening_stock_warehouse_id_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.opening_stock
    ADD CONSTRAINT opening_stock_warehouse_id_fkey FOREIGN KEY (warehouse_id) REFERENCES demo_src.warehouse(warehouse_id);


--
-- Name: routing_op routing_op_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.routing_op
    ADD CONSTRAINT routing_op_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: routing_op routing_op_work_center_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.routing_op
    ADD CONSTRAINT routing_op_work_center_fkey FOREIGN KEY (work_center) REFERENCES demo_src.work_center(work_center);


--
-- Name: sales_order sales_order_customer_id_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.sales_order
    ADD CONSTRAINT sales_order_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES demo_src.customer(customer_id);


--
-- Name: sales_order_line sales_order_line_due_week_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.sales_order_line
    ADD CONSTRAINT sales_order_line_due_week_fkey FOREIGN KEY (due_week) REFERENCES demo_src.period_week(week_code);


--
-- Name: sales_order_line sales_order_line_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.sales_order_line
    ADD CONSTRAINT sales_order_line_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: sales_order_line sales_order_line_so_id_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.sales_order_line
    ADD CONSTRAINT sales_order_line_so_id_fkey FOREIGN KEY (so_id) REFERENCES demo_src.sales_order(so_id);


--
-- Name: work_center_calendar work_center_calendar_week_code_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.work_center_calendar
    ADD CONSTRAINT work_center_calendar_week_code_fkey FOREIGN KEY (week_code) REFERENCES demo_src.period_week(week_code);


--
-- Name: work_center_calendar work_center_calendar_work_center_fkey; Type: FK CONSTRAINT; Schema: demo_src; Owner: -
--

ALTER TABLE ONLY demo_src.work_center_calendar
    ADD CONSTRAINT work_center_calendar_work_center_fkey FOREIGN KEY (work_center) REFERENCES demo_src.work_center(work_center);


--
-- Name: customer_invoice customer_invoice_customer_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.customer_invoice
    ADD CONSTRAINT customer_invoice_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES demo_src.customer(customer_id);


--
-- Name: customer_invoice customer_invoice_ship_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.customer_invoice
    ADD CONSTRAINT customer_invoice_ship_id_fkey FOREIGN KEY (ship_id) REFERENCES demo_txn.shipment(ship_id);


--
-- Name: goods_receipt goods_receipt_po_id_line_no_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.goods_receipt
    ADD CONSTRAINT goods_receipt_po_id_line_no_fkey FOREIGN KEY (po_id, line_no) REFERENCES demo_txn.purchase_order_line(po_id, line_no);


--
-- Name: journal_entry journal_entry_credit_acct_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.journal_entry
    ADD CONSTRAINT journal_entry_credit_acct_fkey FOREIGN KEY (credit_acct) REFERENCES demo_src.account(acct_code);


--
-- Name: journal_entry journal_entry_debit_acct_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.journal_entry
    ADD CONSTRAINT journal_entry_debit_acct_fkey FOREIGN KEY (debit_acct) REFERENCES demo_src.account(acct_code);


--
-- Name: material_issue material_issue_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.material_issue
    ADD CONSTRAINT material_issue_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: material_issue material_issue_wo_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.material_issue
    ADD CONSTRAINT material_issue_wo_id_fkey FOREIGN KEY (wo_id) REFERENCES demo_txn.work_order(wo_id);


--
-- Name: payment_allocation payment_allocation_ap_inv_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.payment_allocation
    ADD CONSTRAINT payment_allocation_ap_inv_id_fkey FOREIGN KEY (ap_inv_id) REFERENCES demo_txn.supplier_invoice(ap_inv_id);


--
-- Name: payment_allocation payment_allocation_payment_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.payment_allocation
    ADD CONSTRAINT payment_allocation_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES demo_txn.payment(payment_id);


--
-- Name: payment payment_supplier_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.payment
    ADD CONSTRAINT payment_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES demo_src.supplier(supplier_id);


--
-- Name: planned_order planned_order_run_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.planned_order
    ADD CONSTRAINT planned_order_run_id_fkey FOREIGN KEY (run_id) REFERENCES demo_txn.plan_run(run_id);


--
-- Name: production_receipt production_receipt_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.production_receipt
    ADD CONSTRAINT production_receipt_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: production_receipt production_receipt_wo_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.production_receipt
    ADD CONSTRAINT production_receipt_wo_id_fkey FOREIGN KEY (wo_id) REFERENCES demo_txn.work_order(wo_id);


--
-- Name: purchase_order_line purchase_order_line_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.purchase_order_line
    ADD CONSTRAINT purchase_order_line_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: purchase_order_line purchase_order_line_planned_run_id_planned_seq_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.purchase_order_line
    ADD CONSTRAINT purchase_order_line_planned_run_id_planned_seq_fkey FOREIGN KEY (planned_run_id, planned_seq) REFERENCES demo_txn.planned_order(run_id, seq);


--
-- Name: purchase_order_line purchase_order_line_po_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.purchase_order_line
    ADD CONSTRAINT purchase_order_line_po_id_fkey FOREIGN KEY (po_id) REFERENCES demo_txn.purchase_order(po_id);


--
-- Name: purchase_order purchase_order_supplier_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.purchase_order
    ADD CONSTRAINT purchase_order_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES demo_src.supplier(supplier_id);


--
-- Name: receipt_allocation receipt_allocation_ar_inv_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.receipt_allocation
    ADD CONSTRAINT receipt_allocation_ar_inv_id_fkey FOREIGN KEY (ar_inv_id) REFERENCES demo_txn.customer_invoice(ar_inv_id);


--
-- Name: receipt_allocation receipt_allocation_receipt_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.receipt_allocation
    ADD CONSTRAINT receipt_allocation_receipt_id_fkey FOREIGN KEY (receipt_id) REFERENCES demo_txn.receipt(receipt_id);


--
-- Name: receipt receipt_customer_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.receipt
    ADD CONSTRAINT receipt_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES demo_src.customer(customer_id);


--
-- Name: shipment_line shipment_line_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.shipment_line
    ADD CONSTRAINT shipment_line_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: shipment_line shipment_line_ship_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.shipment_line
    ADD CONSTRAINT shipment_line_ship_id_fkey FOREIGN KEY (ship_id) REFERENCES demo_txn.shipment(ship_id);


--
-- Name: shipment shipment_so_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.shipment
    ADD CONSTRAINT shipment_so_id_fkey FOREIGN KEY (so_id) REFERENCES demo_src.sales_order(so_id);


--
-- Name: stock_move stock_move_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.stock_move
    ADD CONSTRAINT stock_move_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: stock_move stock_move_kind_code_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.stock_move
    ADD CONSTRAINT stock_move_kind_code_fkey FOREIGN KEY (kind_code) REFERENCES demo_src.stock_move_kind(kind_code);


--
-- Name: stock_move stock_move_warehouse_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.stock_move
    ADD CONSTRAINT stock_move_warehouse_id_fkey FOREIGN KEY (warehouse_id) REFERENCES demo_src.warehouse(warehouse_id);


--
-- Name: supplier_invoice supplier_invoice_gr_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.supplier_invoice
    ADD CONSTRAINT supplier_invoice_gr_id_fkey FOREIGN KEY (gr_id) REFERENCES demo_txn.goods_receipt(gr_id);


--
-- Name: supplier_invoice supplier_invoice_supplier_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.supplier_invoice
    ADD CONSTRAINT supplier_invoice_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES demo_src.supplier(supplier_id);


--
-- Name: work_order work_order_item_id_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.work_order
    ADD CONSTRAINT work_order_item_id_fkey FOREIGN KEY (item_id) REFERENCES demo_src.item(item_id);


--
-- Name: work_order work_order_planned_run_id_planned_seq_fkey; Type: FK CONSTRAINT; Schema: demo_txn; Owner: -
--

ALTER TABLE ONLY demo_txn.work_order
    ADD CONSTRAINT work_order_planned_run_id_planned_seq_fkey FOREIGN KEY (planned_run_id, planned_seq) REFERENCES demo_txn.planned_order(run_id, seq);


--
-- PostgreSQL database dump complete
--

\unrestrict Dkiy8ceJfRcfbm0LavqGZ1GvdVjP2FuSCKbsaHErIkfcFUnnyo3XXekTyn9XAdk

