#!/usr/bin/env bash
# 把預先產生的資料 dump 載入指定資料庫。
# 用法：./load_dump.sh [連線選項]，連線方式與 build.sh 相同。
# 目標資料庫必須已存在，且已安裝四個擴充。若資料庫裡已有 demo_* schema，會先移除它們。
set -euo pipefail
cd "$(dirname "$0")"
CONN=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    -d|--dbname) CONN+=(-d "$2"); shift 2 ;;
    -h|--host) CONN+=(-h "$2"); shift 2 ;;
    -p|--port) CONN+=(-p "$2"); shift 2 ;;
    -U|--username) CONN+=(-U "$2"); shift 2 ;;
    *) echo "不認得的參數：$1" >&2; exit 2 ;;
  esac
done
PSQL=(psql -X -v ON_ERROR_STOP=1 -q "${CONN[@]}")
for ext in kuanwei luxigui feishu shixiemeng; do
  if ! "${PSQL[@]}" -Atc "select 1 from pg_extension where extname='$ext'" | grep -q 1; then
    echo "這個資料庫尚未安裝擴充 $ext" >&2
    exit 1
  fi
done
"${PSQL[@]}" -1 -c "DROP SCHEMA IF EXISTS demo_check CASCADE; DROP SCHEMA IF EXISTS demo_if CASCADE; DROP SCHEMA IF EXISTS demo_txn CASCADE; DROP SCHEMA IF EXISTS demo_src CASCADE;" -f dump/qinglan-demo-company.sql
"${PSQL[@]}" -f sql/09_report.sql
