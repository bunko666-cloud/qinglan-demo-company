-- 答案比對 view。只在 ./build.sh --answers 時建立。
-- 埋設答案對應到稽核結果的目標編號
CREATE VIEW demo_check.v_anomaly_expected AS
SELECT case_id, detector,
       CASE case_id WHEN 'A1' THEN 'PAY-S03-1214-DUP' WHEN 'A2' THEN 'S01' WHEN 'A3' THEN 'S06'
                    WHEN 'A4' THEN 'JE-M-A4' WHEN 'A5A' THEN 'JE-M-A5A' WHEN 'A5B' THEN 'JE-M-A5B'
                    WHEN 'A6' THEN 'LOT-OP-DRVOLD' END AS target_id
FROM demo_txn.anomaly_truth;

CREATE VIEW demo_check.v_anomaly_match AS
SELECT e.case_id, e.detector, e.target_id,
       EXISTS (SELECT 1 FROM demo_check.v_audit_finding f WHERE f.detector = e.detector AND f.target_id = e.target_id) AS found
FROM demo_check.v_anomaly_expected e
UNION ALL
SELECT '誤報', f.detector, f.target_id, false
FROM demo_check.v_audit_finding f
WHERE NOT EXISTS (SELECT 1 FROM demo_check.v_anomaly_expected e WHERE e.detector = f.detector AND e.target_id = f.target_id);

-- 答案比對的彙總（需要先載入 answers/answer_key.sql）
CREATE VIEW demo_check.v_answer_summary AS
SELECT (SELECT count(*) FROM demo_check.v_anomaly_match WHERE case_id <> '誤報' AND found) AS planted_found,
       (SELECT count(*) FROM demo_check.v_anomaly_match WHERE case_id <> '誤報') AS planted_total,
       (SELECT count(*) FROM demo_check.v_anomaly_match WHERE case_id = '誤報') AS unexpected_findings;
