-- 09_report.sql 檢查結果
\pset footer off
\echo '== 對帳 v_reconcile'
SELECT check_id, check_name, left_value, right_value, difference, CASE WHEN check_id = 'R11' THEN abs(difference) <= 0.05 ELSE difference = 0 END AS pass FROM demo_check.v_reconcile ORDER BY check_id;
\echo '== 總覽 v_company_overview'
\x on
SELECT * FROM demo_check.v_company_overview;
\x off
\echo '== 資料量'
SELECT n.nspname AS schema, c.relkind, count(*) AS objects
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN ('demo_src','demo_txn','demo_if','demo_check') AND c.relkind IN ('r','v')
GROUP BY 1, 2 ORDER BY 1, 2;
