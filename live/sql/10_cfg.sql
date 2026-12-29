SET client_min_messages = warning;
-- 10_cfg.sql 會自己運轉的青嵐照明：規則與參數（live_cfg）
-- 前提：demo_* 已由已發布版 dump 載入；這裡不改 demo_* 的任何物件。
DROP SCHEMA IF EXISTS live_app CASCADE;
DROP SCHEMA IF EXISTS live_check CASCADE;
DROP SCHEMA IF EXISTS live_if CASCADE;
DROP SCHEMA IF EXISTS live CASCADE;
DROP SCHEMA IF EXISTS live_txn CASCADE;
DROP SCHEMA IF EXISTS live_cfg CASCADE;
CREATE SCHEMA live_cfg;
CREATE SCHEMA live_txn;
CREATE SCHEMA live;
CREATE SCHEMA live_if;
CREATE SCHEMA live_check;
CREATE SCHEMA live_app;

-- ---------- 參數 ----------
CREATE TABLE live_cfg.param (param_name text PRIMARY KEY, num_value numeric, text_value text, note text NOT NULL);
INSERT INTO live_cfg.param VALUES
 ('seed', 20261229, NULL, '運轉用固定種子（雜湊）'),
 ('cutover_date', NULL, '2026-12-27', '切帳日：已發布版 13 週資料的最後一天'),
 ('order_prob_pct', 12, NULL, '每個營業日每個客戶下單機率（%）；8 客戶 × 5 日 × 12% ≈ 每週 4.8 張，與原資料相同'),
 ('backlog_bd', 10, NULL, '切帳前幾個營業日的訂單當作期初未交訂單'),
 ('so_lead_bd', 10, NULL, '訂單交期 = 下單日 + 營業日數'),
 ('bd_per_lead_period', 5, NULL, '品項前置期（週）換成營業日的倍數'),
 ('mrp_horizon_bd', 30, NULL, 'MRP 計畫期間（營業日數）'),
 ('pay_dow', 4, NULL, '每週付款日（ISO 星期，4 = 週四；遇非營業日改前一營業日）'),
 ('pay_ahead_days', 7, NULL, '付款批次付清幾天內到期的應付'),
 ('price_jitter_bp', 200, NULL, '採購實際單價相對價目表的確定性浮動上限（萬分比）'),
 ('approval_threshold', 20000, NULL, '付款簽核門檻（元），沿用原參數'),
 ('dup_window_days', 5, NULL, '重複付款比對天數，沿用原參數'),
 ('struct_window_days', 3, NULL, '拆單偵測視窗天數，沿用原參數'),
 ('struct_min_split', 3, NULL, '拆單最少筆數，沿用原參數'),
 ('late_reversal_days', 30, NULL, '遲延迴轉天數，沿用原參數'),
 ('min_cash_buffer', 1500000, NULL, '最低現金水位，沿用原參數'),
 ('service_level', 0.95, NULL, '補貨服務水準，沿用原參數'),
 ('fail_on_day', NULL, NULL, '測試用：設成某日期字串時，處理到該日最後會 RAISE，用來驗證整天回復');

-- ---------- 營業日曆：lanque 產生，再套修正 ----------
CREATE TABLE live_cfg.holiday_correction (
  day date PRIMARY KEY, action text NOT NULL CHECK (action IN ('ADD', 'REMOVE')), holiday_name text NOT NULL, source text NOT NULL);
INSERT INTO live_cfg.holiday_correction VALUES
 (DATE '2027-02-04', 'ADD', '小年夜', '行政院核定 116 年政府行政機關辦公日曆表（2026-05 公告）；lanque 0.2.0 缺'),
 (DATE '2027-02-10', 'ADD', '春節補假（初二逢週日）', '同上；lanque 0.2.0 缺'),
 (DATE '2027-04-06', 'ADD', '兒童節補假', '同上；lanque 0.2.0 缺'),
 (DATE '2027-04-30', 'ADD', '勞動節補假', '同上；lanque 0.2.0 缺'),
 (DATE '2027-12-24', 'ADD', '行憲紀念日補假', '同上；lanque 0.2.0 缺'),
 (DATE '2027-12-31', 'ADD', '開國紀念日補假（117-01-01 逢週六）', '同上；lanque 0.2.0 缺');

CREATE TABLE live_cfg.makeup_workday (day date PRIMARY KEY, note text NOT NULL);  -- 補班日（2027 年沒有）

CREATE TABLE live_cfg.calendar_day (
  day date PRIMARY KEY, is_weekend boolean NOT NULL, is_holiday boolean NOT NULL, is_business boolean NOT NULL, holiday_source text);

WITH lq AS (
  SELECT unnest(lanque_tw_holidays(y)) AS day FROM generate_series(2026, 2027) y
), hol AS (
  SELECT day, 'lanque' AS src FROM lq WHERE day NOT IN (SELECT day FROM live_cfg.holiday_correction WHERE action = 'REMOVE')
  UNION
  SELECT day, 'correction' FROM live_cfg.holiday_correction WHERE action = 'ADD'
), arr AS (
  SELECT array_agg(day ORDER BY day) AS h FROM hol
)
INSERT INTO live_cfg.calendar_day
SELECT d::date, extract(isodow FROM d) >= 6, hol.day IS NOT NULL,
       lanque_is_business_day(d::date, arr.h, coalesce((SELECT array_agg(day) FROM live_cfg.makeup_workday), '{}')),
       hol.src
FROM generate_series(DATE '2026-09-28', DATE '2027-12-31', INTERVAL '1 day') d
CROSS JOIN arr
LEFT JOIN hol ON hol.day = d::date;

-- ---------- 會計科目與允許借貸組合 ----------
CREATE TABLE live_cfg.account (acct_code text PRIMARY KEY, acct_name text NOT NULL);
INSERT INTO live_cfg.account SELECT acct_code, acct_name FROM demo_src.account;
INSERT INTO live_cfg.account VALUES ('6121', '租金及水電費');

CREATE TABLE live_cfg.allowed_pair (
  debit_acct text REFERENCES live_cfg.account, credit_acct text REFERENCES live_cfg.account, meaning text NOT NULL,
  PRIMARY KEY (debit_acct, credit_acct));
INSERT INTO live_cfg.allowed_pair SELECT debit_acct, credit_acct, meaning FROM demo_src.allowed_journal_pair;
INSERT INTO live_cfg.allowed_pair VALUES
 ('2111', '5121', '收料價差有利：應付帳款少於標準成本'),
 ('6121', '1101', '支付租金及水電費'),
 ('2141', '6111', '月結：已吸收加工成本沖轉薪資費用');

-- 品項種類對應的存貨科目
CREATE TABLE live_cfg.item_kind_account (kind_code text PRIMARY KEY, acct_code text NOT NULL REFERENCES live_cfg.account);
INSERT INTO live_cfg.item_kind_account VALUES ('RM', '1211'), ('SA', '1211'), ('FG', '1213');

-- ---------- 會計事件與過帳規則：一種事件一組借貸 ----------
CREATE TABLE live_cfg.posting_rule (
  event_kind text PRIMARY KEY, debit_acct text NOT NULL, credit_acct text NOT NULL, post_time time NOT NULL, description text NOT NULL,
  FOREIGN KEY (debit_acct, credit_acct) REFERENCES live_cfg.allowed_pair);
INSERT INTO live_cfg.posting_rule VALUES
 ('GR',          '1211', '2111', '10:00', '採購入庫'),
 ('PPV_UNFAV',   '5121', '2111', '10:00', '進料價格差異（不利）'),
 ('PPV_FAV',     '2111', '5121', '10:00', '進料價格差異（有利）'),
 ('ISSUE',       '1212', '1211', '09:00', '生產領料'),
 ('CONV',        '1212', '2141', '09:30', '工單加工成本'),
 ('PROD_SA',     '1211', '1212', '17:00', '半成品完工入庫'),
 ('PROD_FG',     '1213', '1212', '17:00', '成品完工入庫'),
 ('SCRAP',       '5141', '1212', '17:10', '工單報廢'),
 ('USAGE_UNFAV', '5131', '1212', '17:20', '結轉用量差異（不利）'),
 ('USAGE_FAV',   '1212', '5131', '17:20', '結轉用量差異（有利）'),
 ('SALE',        '1141', '4101', '16:00', '銷貨'),
 ('COGS',        '5111', '1213', '16:10', '結轉銷貨成本'),
 ('RECEIPT',     '1101', '1141', '11:00', '收到貨款'),
 ('PAY',         '2111', '1101', '14:00', '支付貨款'),
 ('PAY_DUP',     '1191', '1101', '14:00', '付款無對應發票，列供應商溢付款'),
 ('PAYROLL',     '6111', '1101', '15:00', '支付薪資'),
 ('RENT',        '6121', '1101', '15:00', '支付租金及水電費'),
 ('ABSORB_CLEAR','2141', '6111', '17:40', '月結沖轉已吸收加工成本');

-- 完工入庫事件依品項種類
CREATE TABLE live_cfg.prod_event_by_kind (kind_code text PRIMARY KEY, event_kind text NOT NULL REFERENCES live_cfg.posting_rule);
INSERT INTO live_cfg.prod_event_by_kind VALUES ('SA', 'PROD_SA'), ('FG', 'PROD_FG');

-- 計畫政策：運轉時的安全庫存（覆寫已發布版的品項安全庫存）。
-- 原值是 13 週固定計畫用的；每天滾動、只看已接訂單時，累計前置期（原料 5–10、半成品 5、成品 5 營業日）比客戶交期 10 營業日長，
-- 需要較高的安全庫存當緩衝。沒有列在這裡的品項沿用原值。
CREATE TABLE live_cfg.planning_policy (item_id text PRIMARY KEY REFERENCES demo_src.item, safety_stock numeric NOT NULL CHECK (safety_stock >= 0), note text NOT NULL);
INSERT INTO live_cfg.planning_policy VALUES
 ('FG-PANEL-40', 100, '日均需求約 19 台 × 5 營業日'),
 ('FG-HIGHBAY-150', 25, '日均需求約 3.7 台 × 5 營業日 + 緩衝'),
 ('SA-LED-MOD', 150, '日均用量約 27 片 × 5 營業日 + 緩衝'),
 ('SA-DRV', 120, '日均用量約 23 個 × 5 營業日'),
 ('RM-LED', 6000, '日均約 830 顆 × 7 營業日'),
 ('RM-PCB', 200, '日均約 27 片 × 7 營業日'),
 ('RM-PASTE', 3, '前置 10 營業日'),
 ('RM-IC', 250, '日均約 23 個 × 前置 10 營業日'),
 ('RM-CAP', 1500, '日均約 94 個 × 前置 5 營業日 × 3'),
 ('RM-PCB-D', 150, '日均約 23 片 × 7 營業日'),
 ('RM-FRAME', 120, '日均約 19 個 × 6 營業日'),
 ('RM-DIFF', 120, '日均約 19 片 × 6 營業日'),
 ('RM-HOUSING', 60, '日均約 3.7 個 × 前置 10 營業日 + 緩衝'),
 ('RM-LENS', 30, '日均約 4 片 × 7 營業日'),
 ('RM-SCREW', 300, '日均約 23 包 × 13 營業日'),
 ('RM-BOX', 200, '日均約 23 個 × 9 營業日');

-- 報廢規則：該種類的工單約每 one_in 張報廢 scrap_qty（以工單號雜湊決定）
CREATE TABLE live_cfg.scrap_rule (kind_code text PRIMARY KEY, one_in int NOT NULL CHECK (one_in > 0), scrap_qty numeric NOT NULL);
INSERT INTO live_cfg.scrap_rule VALUES ('FG', 25, 1);

-- 循環付款（遇非營業日提前到前一營業日）
CREATE TABLE live_cfg.recurring_payment (
  code text PRIMARY KEY, day_of_month int NOT NULL, amount numeric NOT NULL CHECK (amount > 0),
  event_kind text NOT NULL REFERENCES live_cfg.posting_rule, description text NOT NULL);
INSERT INTO live_cfg.recurring_payment VALUES
 ('SAL',  5, (SELECT num_value FROM demo_src.param WHERE param_name = 'monthly_payroll'), 'PAYROLL', '每月 5 日發薪，金額沿用原參數'),
 ('RENT', 25, 60000, 'RENT', '每月 25 日付廠房租金及水電');

-- 採購價目表：沿用原資料實際單價（LED 晶片 6.8）
CREATE TABLE live_cfg.price_list (item_id text PRIMARY KEY, unit_price numeric NOT NULL);
INSERT INTO live_cfg.price_list
SELECT item_id, CASE WHEN item_id = 'RM-LED' THEN 6.8 ELSE purchase_price END FROM demo_src.item WHERE order_type = 'PO';

-- 客戶付款行為（到期後延遲天數）
CREATE TABLE live_cfg.customer_behavior (customer_id text PRIMARY KEY, pay_delay_days int NOT NULL DEFAULT 0);
INSERT INTO live_cfg.customer_behavior SELECT customer_id, 0 FROM demo_src.customer;

-- 工作中心每營業日可用工時（原資料每週 80／120 小時 ÷ 5）
CREATE TABLE live_cfg.work_center_hours (work_center text PRIMARY KEY, hours_per_bd numeric NOT NULL);
INSERT INTO live_cfg.work_center_hours VALUES ('WC-SMT', 16), ('WC-ASSY', 24), ('WC-PACK', 24);

-- ---------- 單據狀態與轉換 ----------
CREATE TABLE live_cfg.doc_status (doc_type text, status text, is_initial boolean NOT NULL, is_final boolean NOT NULL, PRIMARY KEY (doc_type, status));
INSERT INTO live_cfg.doc_status VALUES
 ('so_line', 'OPEN', true, false), ('so_line', 'SHIPPED', false, true),
 ('po_line', 'OPEN', true, false), ('po_line', 'RECEIVED', false, true),
 ('work_order', 'RELEASED', true, false), ('work_order', 'COMPLETED', false, true),
 ('ar_invoice', 'OPEN', true, false), ('ar_invoice', 'PAID', false, true),
 ('ap_invoice', 'OPEN', true, false), ('ap_invoice', 'PAID', false, true),
 ('payment', 'SCHEDULED', true, false), ('payment', 'PAID', false, true),
 ('period', 'OPEN', true, false), ('period', 'CLOSED', false, true);

CREATE TABLE live_cfg.status_transition (
  doc_type text, from_status text, to_status text, event text NOT NULL,
  PRIMARY KEY (doc_type, from_status, to_status),
  FOREIGN KEY (doc_type, from_status) REFERENCES live_cfg.doc_status,
  FOREIGN KEY (doc_type, to_status) REFERENCES live_cfg.doc_status);
INSERT INTO live_cfg.status_transition VALUES
 ('so_line', 'OPEN', 'SHIPPED', '出貨'),
 ('po_line', 'OPEN', 'RECEIVED', '收料'),
 ('work_order', 'RELEASED', 'COMPLETED', '完工入庫'),
 ('ar_invoice', 'OPEN', 'PAID', '收款沖帳完畢'),
 ('ap_invoice', 'OPEN', 'PAID', '付款沖帳完畢'),
 ('payment', 'SCHEDULED', 'PAID', '付款執行'),
 ('period', 'OPEN', 'CLOSED', '月結完成');

-- ---------- 對帳規則與已知差異 ----------
CREATE TABLE live_cfg.recon_rule (check_code text PRIMARY KEY, description text NOT NULL, tolerance numeric NOT NULL DEFAULT 0);
INSERT INTO live_cfg.recon_rule VALUES
 ('C01', '試算平衡：全部科目借貸合計為 0', 0),
 ('C02', '現金：總帳 1101 = 切帳現金 + 現金異動', 0),
 ('C03', '應收：總帳 1141 = 應收明細帳', 0),
 ('C04', '應付：總帳 2111 = 應付明細帳（已執行付款）', 0),
 ('C05', '原料與半成品：總帳 1211 = 批次標準成本金額', 0),
 ('C06', '成品：總帳 1213 = 批次標準成本金額', 0),
 ('C07', '在製品：總帳 1212 = 未完工工單投入', 0),
 ('C08', '供應商溢付款：總帳 1191 = 切帳餘額 + 無發票付款', 0),
 ('C09', '每筆營運事件都有分錄（缺漏筆數）', 0),
 ('C10', '自動分錄都在允許借貸組合（例外筆數）', 0),
 ('C11', '庫存異動合計 = 批次餘額（不一致批次數）', 0),
 ('C12', '本系統出貨金額 = 應收發票金額', 0),
 ('C13', '本系統收料金額 = 應付發票金額', 0),
 ('C14', '綠蠵龜與飛鼠存貨天數一致（小數 2 位）', 0),
 ('C15', 'kw_manufacturing_variance 恆等式 reconciled', 0),
 ('C16', 'fs_cashflow_13w cash_conserved', 0),
 ('C17', '沒有負庫存批次（筆數）', 0);

CREATE TABLE live_cfg.known_difference (check_code text REFERENCES live_cfg.recon_rule, amount numeric NOT NULL, reason text NOT NULL, PRIMARY KEY (check_code, reason));
INSERT INTO live_cfg.known_difference VALUES
 ('C05', 0.01, '已發布版逐筆分錄四捨五入到分，切帳時總帳 1211 比批次金額多 0.01（原資料 R11 已說明）');

-- ---------- 稽核規則 ----------
CREATE TABLE live_cfg.audit_rule (
  detector text PRIMARY KEY, source text NOT NULL, threshold numeric, severity text NOT NULL, enabled boolean NOT NULL DEFAULT true, description text NOT NULL);
INSERT INTO live_cfg.audit_rule VALUES
 ('DUP_PAY', 'shixiemeng.sxm_duplicate_payment', NULL, 'HIGH', true, '重複付款（後一筆）'),
 ('STRUCTURING', 'shixiemeng.sxm_structuring_detect', NULL, 'HIGH', true, '拆單付款（以供應商為鍵）'),
 ('VENDOR_EMPLOYEE', 'shixiemeng.sxm_vendor_employee_collision', NULL, 'CRITICAL', true, '供應商與員工資料重疊'),
 ('OFFHOURS', 'shixiemeng.sxm_offhours_posting', NULL, 'MEDIUM', true, '非上班時間過帳'),
 ('JOURNAL_ANOMALY', 'shixiemeng.sxm_journal_anomaly', NULL, 'MEDIUM', true, '分錄異常（借貸組合、空白摘要、遲延迴轉）'),
 ('USAGE_VARIANCE', 'kuanwei.kw_manufacturing_variance', 3, 'MEDIUM', true, '元件用量差異超過標準用量金額的門檻 %'),
 ('SLOW_MOVING', 'luxigui.lxg_inventory_aging', NULL, 'LOW', true, '庫齡 180 天以上的批次'),
 ('CASH_BUFFER', 'feishu.fs_cashflow_13w', NULL, 'HIGH', true, '13 週預測有週低於最低現金水位'),
 ('AR_OVERDUE', 'sql', 15, 'MEDIUM', true, '月底仍未收、逾期超過門檻天數的應收（以客戶為鍵）');

-- ---------- 可開關的異常情境 ----------
CREATE TABLE live_cfg.scenario (
  code text PRIMARY KEY, kind text NOT NULL CHECK (kind IN ('DUP_PAY', 'SPLIT_PAY', 'MANUAL_JE', 'LATE_CUSTOMER', 'ISSUE_FACTOR')),
  enabled boolean NOT NULL DEFAULT true, on_day date NOT NULL, params jsonb NOT NULL, description text NOT NULL);
INSERT INTO live_cfg.scenario VALUES
 ('DUP_PAY', 'DUP_PAY', true, DATE '2027-01-18', '{"supplier":"S03","orig_day":"2027-01-14"}', '1/14 付款批次的付款檔重送，1/18 同額再付 S03 一次'),
 ('SPLIT_PAY', 'SPLIT_PAY', true, DATE '2027-02-23', '{"supplier":"S01","parts":3,"ahead_days":21}', '非例行付款日把 S01 的應付拆成三筆、連三個營業日付出，每筆低於簽核門檻'),
 ('OFFHOURS_MANUAL', 'MANUAL_JE', true, DATE '2027-01-23',
   '{"entry_id":"JE-M-L3","posted_at":"2027-01-23 22:45","debit":"6111","credit":"2141","amount":4800,"description":"補登加班費"}', '週六深夜人工補登加班費'),
 ('ODD_PAIR', 'MANUAL_JE', true, DATE '2027-02-19',
   '{"entry_id":"JE-M-L4","posted_at":"2027-02-19 15:10","debit":"1213","credit":"4101","amount":12000,"description":"調整"}', '人工分錄借製成品、貸銷貨收入'),
 ('EMPTY_DESC', 'MANUAL_JE', true, DATE '2027-03-16',
   '{"entry_id":"JE-M-L5","posted_at":"2027-03-16 16:20","debit":"6111","credit":"2141","amount":2600,"description":null}', '摘要空白的人工分錄'),
 ('LATE_CUSTOMER', 'LATE_CUSTOMER', true, DATE '2027-01-01', '{"customer":"C05","delay_days":35}', '新光照明材料行 2027 年起的發票晚 35 天付款'),
 ('LENS_OVERISSUE', 'ISSUE_FACTOR', true, DATE '2026-12-28', '{"parent":"FG-HIGHBAY-150","child":"RM-LENS","factor":1.06}', '天井燈透鏡持續超領 6%（延續原資料）');

-- 預期發現：scenario_code 為 NULL 的是原資料案件；period 為 NULL 表示每次月結都應找到
CREATE TABLE live_cfg.expected_finding (
  case_id text PRIMARY KEY, scenario_code text REFERENCES live_cfg.scenario, detector text NOT NULL REFERENCES live_cfg.audit_rule,
  target_key text NOT NULL, period text, note text NOT NULL);
INSERT INTO live_cfg.expected_finding VALUES
 ('A1', NULL, 'DUP_PAY', 'PAY-S03-1214-DUP', '2026-12', '原資料 A1 重複付款'),
 ('A3', NULL, 'VENDOR_EMPLOYEE', 'S06:E04', NULL, '原資料 A3 供應商 S06 與員工 E04 銀行帳號地址相同'),
 ('A5A', NULL, 'JOURNAL_ANOMALY', 'JE-M-A5A', '2026-12', '原資料 A5 不允許的借貸組合'),
 ('A5B', NULL, 'JOURNAL_ANOMALY', 'JE-M-A5B', '2026-12', '原資料 A5 摘要空白人工分錄'),
 ('A6', NULL, 'SLOW_MOVING', 'LOT-OP-DRVOLD', NULL, '原資料 A6 舊款驅動器呆滯'),
 ('L1', 'DUP_PAY', 'DUP_PAY', 'PAY-S03-20270118-DUP', '2027-01', '情境：付款檔重送'),
 ('L2', 'SPLIT_PAY', 'STRUCTURING', 'S01', '2027-02', '情境：拆單付款'),
 ('L3', 'OFFHOURS_MANUAL', 'OFFHOURS', 'JE-M-L3', '2027-01', '情境：週六深夜人工分錄'),
 ('L4', 'ODD_PAIR', 'JOURNAL_ANOMALY', 'JE-M-L4', '2027-02', '情境：不允許的借貸組合'),
 ('L5', 'EMPTY_DESC', 'JOURNAL_ANOMALY', 'JE-M-L5', '2027-03', '情境：摘要空白人工分錄'),
 ('L6', 'LATE_CUSTOMER', 'AR_OVERDUE', 'C05', '2027-02', '情境：客戶晚付（2 月底起逾期超過 15 天）'),
 ('L6b', 'LATE_CUSTOMER', 'AR_OVERDUE', 'C05', '2027-03', '情境：客戶晚付（3 月底仍逾期）'),
 ('L7a', 'LENS_OVERISSUE', 'USAGE_VARIANCE', 'FG-HIGHBAY-150:RM-LENS', '2027-01', '情境：透鏡超領（12 月只有 4 天，沒有天井燈完工，從 1 月起）'),
 ('L7b', 'LENS_OVERISSUE', 'USAGE_VARIANCE', 'FG-HIGHBAY-150:RM-LENS', '2027-02', '情境：透鏡超領'),
 ('L7c', 'LENS_OVERISSUE', 'USAGE_VARIANCE', 'FG-HIGHBAY-150:RM-LENS', '2027-03', '情境：透鏡超領');
