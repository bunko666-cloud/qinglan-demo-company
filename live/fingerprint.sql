-- fingerprint.sql 結果指紋（不含處理時間），用來確認固定種子可重現
SELECT 'journal' AS t, count(*) AS n, md5(string_agg(entry_id || '|' || post_date || '|' || posted_at || '|' || debit_acct || '|' || credit_acct || '|' || amount, ',' ORDER BY entry_id)) FROM live_txn.journal_entry
UNION ALL SELECT 'stock_move', count(*), md5(string_agg(move_id || '|' || move_date || '|' || lot_id || '|' || qty_signed || '|' || value_std, ',' ORDER BY move_id)) FROM live_txn.stock_move
UNION ALL SELECT 'sales_order_line', count(*), md5(string_agg(so_id || '|' || line_no || '|' || item_id || '|' || qty || '|' || due_date || '|' || status, ',' ORDER BY so_id, line_no)) FROM live_txn.sales_order_line
UNION ALL SELECT 'purchase_order_line', count(*), md5(string_agg(po_id || '|' || line_no || '|' || qty || '|' || unit_price || '|' || due_date, ',' ORDER BY po_id, line_no)) FROM live_txn.purchase_order_line
UNION ALL SELECT 'payment', count(*), md5(string_agg(payment_id || '|' || pay_date || '|' || amount || '|' || status, ',' ORDER BY payment_id)) FROM live_txn.payment
UNION ALL SELECT 'mrp_run', count(*), md5(string_agg(run_day || '|' || input_md5, ',' ORDER BY run_day)) FROM live_txn.mrp_run
UNION ALL SELECT 'daily_snapshot', count(*), md5(string_agg(s::text, ',' ORDER BY day)) FROM live_txn.daily_snapshot s
UNION ALL SELECT 'audit_finding', count(*), md5(string_agg(period || '|' || detector || '|' || target_key, ',' ORDER BY period, detector, target_key)) FROM live_txn.audit_finding
UNION ALL SELECT 'ext_result', count(*), md5(string_agg(period || '|' || result_name || '|' || result::text, ',' ORDER BY period, result_name)) FROM live_txn.ext_result;
