-- verify_live.sql 功能驗證：每項在子交易裡做，做完都回復，不改變資料庫狀態
\set ON_ERROR_STOP 1
CREATE TEMP TABLE vr (test text, result text, detail text);
DO $v$
DECLARE d0 date; msg text; n0 text; n1 text;
BEGIN
  SELECT max(day) INTO d0 FROM live_txn.day_log;

  BEGIN CALL live.advance_day(d0); RAISE EXCEPTION 'NO_ERROR';
  EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT;
    INSERT INTO vr VALUES ('V1 同一天重複處理被拒', CASE WHEN msg LIKE '%不是下一個待處理營業日%' THEN 'PASS' ELSE 'FAIL' END, msg); END;

  SELECT (SELECT count(*) FROM live_txn.day_log) || '/' || (SELECT count(*) FROM live_txn.journal_entry) || '/' || (SELECT count(*) FROM live_txn.stock_move)
         || '/' || (SELECT count(*) FROM live_txn.sales_order) || '/' || (SELECT count(*) FROM live_txn.mrp_run) INTO n0;
  BEGIN
    UPDATE live_cfg.param SET text_value = live.next_bd(d0)::text WHERE param_name = 'fail_on_day';
    CALL live.advance_day(); RAISE EXCEPTION 'NO_ERROR';
  EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT; END;
  SELECT (SELECT count(*) FROM live_txn.day_log) || '/' || (SELECT count(*) FROM live_txn.journal_entry) || '/' || (SELECT count(*) FROM live_txn.stock_move)
         || '/' || (SELECT count(*) FROM live_txn.sales_order) || '/' || (SELECT count(*) FROM live_txn.mrp_run) INTO n1;
  INSERT INTO vr VALUES ('V2 失敗注入後整天回復',
    CASE WHEN msg LIKE '測試：fail_on_day%' AND n0 = n1 AND (SELECT text_value FROM live_cfg.param WHERE param_name = 'fail_on_day') IS NULL THEN 'PASS' ELSE 'FAIL' END,
    msg || '；筆數（day_log/分錄/庫存異動/訂單/MRP）前 ' || n0 || ' 後 ' || n1);

  BEGIN CALL live.advance_day(); RAISE EXCEPTION 'ROLLBACK_OK';
  EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT;
    INSERT INTO vr VALUES ('V3 下一營業日可正常推進（試跑後回復）', CASE WHEN msg = 'ROLLBACK_OK' THEN 'PASS' ELSE 'FAIL' END, live.next_bd(d0) || ' ' || msg); END;

  BEGIN
    INSERT INTO live_txn.journal_entry (entry_id, post_date, posted_at, debit_acct, credit_acct, amount, is_manual, description, source_kind, source_id)
    VALUES ('JE-TEST', DATE '2027-02-15', TIMESTAMP '2027-02-15 10:00', '6111', '2141', 1, true, '測試', 'manual', 'JE-TEST');
    RAISE EXCEPTION 'NO_ERROR';
  EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT;
    INSERT INTO vr VALUES ('V4 已關帳期間不能過帳', CASE WHEN msg LIKE '期間已關帳%' THEN 'PASS' ELSE 'FAIL' END, msg); END;

  BEGIN
    UPDATE live_txn.sales_order_line SET status = 'OPEN' WHERE (so_id, line_no) = (SELECT so_id, line_no FROM live_txn.sales_order_line WHERE status = 'SHIPPED' ORDER BY so_id LIMIT 1);
    RAISE EXCEPTION 'NO_ERROR';
  EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT;
    INSERT INTO vr VALUES ('V5 狀態只能照轉換表走', CASE WHEN msg LIKE '%不允許的狀態轉換%' THEN 'PASS' ELSE 'FAIL' END, msg); END;

  BEGIN
    UPDATE live_txn.stock_lot SET qty_out = qty_in + 1 WHERE lot_id = (SELECT lot_id FROM live_txn.stock_lot ORDER BY lot_id LIMIT 1);
    RAISE EXCEPTION 'NO_ERROR';
  EXCEPTION WHEN check_violation THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT;
    INSERT INTO vr VALUES ('V6 庫存不可為負（CHECK）', 'PASS', msg);
  WHEN OTHERS THEN GET STACKED DIAGNOSTICS msg = MESSAGE_TEXT; INSERT INTO vr VALUES ('V6 庫存不可為負（CHECK）', 'FAIL', msg); END;
END $v$;

INSERT INTO vr
SELECT 'V7 採購每行到期日 = 下單日 + 該料前置營業日',
       CASE WHEN count(*) FILTER (WHERE l.due_date <> live.add_bd(o.order_date, l.lead_time_bd)) = 0 THEN 'PASS' ELSE 'FAIL' END,
       count(*) || ' 行；不符 ' || count(*) FILTER (WHERE l.due_date <> live.add_bd(o.order_date, l.lead_time_bd)) || '；同一張採購單內有不同到期日的單 '
       || (SELECT count(*) FROM (SELECT po_id FROM live_txn.purchase_order_line GROUP BY po_id HAVING count(DISTINCT due_date) > 1) x) || ' 張'
FROM live_txn.purchase_order_line l JOIN live_txn.purchase_order o USING (po_id);

INSERT INTO vr
SELECT 'V8 kuanwei 確實讀到 lead_time_periods',
       CASE WHEN count(*) FILTER (WHERE (p->>'lead_time_periods')::int <> i.lead_time_bd) = 0 AND count(*) > 0 THEN 'PASS' ELSE 'FAIL' END,
       '最後一次 MRP 的 ' || count(*) || ' 個品項計畫，前置期不符 ' || count(*) FILTER (WHERE (p->>'lead_time_periods')::int <> i.lead_time_bd)
       || '；最小 ' || min((p->>'lead_time_periods')::int) || ' 最大 ' || max((p->>'lead_time_periods')::int)
FROM live_txn.mrp_run m CROSS JOIN LATERAL jsonb_array_elements(m.result->'item_plans') p JOIN live_if.v_item i ON i.item_id = p->>'item'
WHERE m.run_day = (SELECT max(run_day) FROM live_txn.mrp_run);

INSERT INTO vr
SELECT 'V9 只在營業日運轉，2027 假日正確',
       CASE WHEN (SELECT count(*) FROM live_txn.day_log d JOIN live_cfg.calendar_day c USING (day) WHERE NOT c.is_business) = 0
             AND NOT EXISTS (SELECT 1 FROM live_txn.day_log WHERE day IN (DATE '2027-01-01', DATE '2027-02-04', DATE '2027-02-05', DATE '2027-02-08', DATE '2027-02-09', DATE '2027-02-10', DATE '2027-03-01'))
            THEN 'PASS' ELSE 'FAIL' END,
       '運轉期間非週末假日：' || (SELECT string_agg(to_char(day, 'MM-DD') || coalesce('(' || holiday_source || ')', ''), ' ' ORDER BY day) FROM live_cfg.calendar_day
                                WHERE is_holiday AND NOT is_weekend AND day BETWEEN DATE '2026-12-28' AND (SELECT max(day) FROM live_txn.day_log));

INSERT INTO vr
SELECT 'V10 四次月結對帳全過', CASE WHEN count(*) FILTER (WHERE NOT passed) = 0 AND count(DISTINCT period) >= 2 THEN 'PASS' ELSE 'FAIL' END,
       count(DISTINCT period) || ' 次月結、' || count(*) || ' 項、不過 ' || count(*) FILTER (WHERE NOT passed)
FROM live_txn.close_check_result;

INSERT INTO vr
SELECT 'V11 預期案件全部找到、沒有預期外發現',
       CASE WHEN (SELECT count(*) FROM live_check.v_expected_vs_found WHERE NOT found) = 0 AND (SELECT count(*) FROM live_check.v_unexpected_findings) = 0 THEN 'PASS' ELSE 'FAIL' END,
       '預期 ' || (SELECT count(*) FROM live_check.v_expected_vs_found) || '、找到 ' || (SELECT count(*) FROM live_check.v_expected_vs_found WHERE found)
       || '、預期外 ' || (SELECT count(*) FROM live_check.v_unexpected_findings);

INSERT INTO vr
SELECT 'V12 最新一天帳簿類對帳', CASE WHEN bool_and(passed) THEN 'PASS' ELSE 'FAIL' END,
       (SELECT max(as_of)::text FROM live_check.v_recon_latest) || ' 共 ' || count(*) || ' 項' FROM live_check.v_recon_latest;

SELECT * FROM vr;
