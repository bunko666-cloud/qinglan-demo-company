#!/usr/bin/env bash
# 會自己運轉的青嵐照明：在指定資料庫中載入靜態版 dump，建立 live* schema，並推進到指定日期。
#
# 用法：
#   ./build_live.sh [連線選項]                       重建並推進到 2027-03-31
#   ./build_live.sh [連線選項] --until 2027-01-29    重建並推進到指定日期
#   ./build_live.sh [連線選項] --no-run              只重建到切帳日，不推進
#
# 連線使用 libpq 的環境變數（PGHOST、PGPORT、PGUSER、PGDATABASE…），或用 -d 指定資料庫名稱。
# 資料庫必須已存在，並已安裝 kuanwei、luxigui、feishu、shixiemeng 0.2.0 與 lanque 0.2.0。
# 本腳本不建立、不刪除資料庫，只重建該資料庫裡的 demo_* 與 live* schema。
# psql 照常讀取啟動設定；推進時明確關閉 AUTOCOMMIT 並逐日 COMMIT。
set -euo pipefail
cd "$(dirname "$0")"

CONN=()
UNTIL=2027-03-31
RUN=1
while [[ $# -gt 0 ]]; do
  case "$1" in
    -d|--dbname) CONN+=(-d "$2"); shift 2 ;;
    -h|--host) CONN+=(-h "$2"); shift 2 ;;
    -p|--port) CONN+=(-p "$2"); shift 2 ;;
    -U|--username) CONN+=(-U "$2"); shift 2 ;;
    --until) UNTIL="$2"; shift 2 ;;
    --no-run) RUN=0; shift ;;
    --help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "不認得的參數：$1" >&2; exit 2 ;;
  esac
done
DUMP=../dump/qinglan-demo-company.sql
PSQL=(psql -v ON_ERROR_STOP=1 -q "${CONN[@]}")

for ext in kuanwei luxigui feishu shixiemeng lanque; do
  if ! "${PSQL[@]}" -Atc "select 1 from pg_extension where extname='$ext'" | grep -q 1; then
    echo "這個資料庫尚未安裝擴充 $ext" >&2
    echo "請先安裝 kuanwei、luxigui、feishu、shixiemeng 0.2.0（../install_extensions.sh）與 lanque 0.2.0（./install_lanque.sh），然後 CREATE EXTENSION。" >&2
    exit 1
  fi
done

# 1. 靜態版（dump 會改 search_path，所以單獨一個連線）
"${PSQL[@]}" -1 -c "SET client_min_messages = warning; DROP SCHEMA IF EXISTS live_app, live_check, live_if, live, live_txn, live_cfg CASCADE;
  DROP SCHEMA IF EXISTS demo_check, demo_if, demo_txn, demo_src CASCADE;" -f "$DUMP"

# 2. 運轉部分
"${PSQL[@]}" -1 -f sql/10_cfg.sql -f sql/20_txn.sql -f sql/30_func.sql -f sql/40_proc.sql -f sql/45_close.sql \
  -f sql/50_views.sql -f sql/60_opening.sql
echo "建置完成，切帳日 2026-12-27"

if [[ $RUN == 1 ]]; then
  ./run_days.sh "${CONN[@]}" --until "$UNTIL"
fi
