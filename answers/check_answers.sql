-- 埋設案件答案比對
\pset footer off
\echo '== 埋設案件比對 v_anomaly_match'
SELECT * FROM demo_check.v_anomaly_match ORDER BY case_id;
\echo '== 答案'
SELECT case_id, case_name, detector, target_id, note FROM demo_txn.anomaly_truth ORDER BY case_id;
\echo '== 答案比對彙總 v_answer_summary'
SELECT * FROM demo_check.v_answer_summary;
