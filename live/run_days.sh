#!/usr/bin/env bash
# 從目前處理到的那一天往後推進，每個營業日一個交易：CALL live.advance_day(); COMMIT;
# 用法：./run_days.sh [連線選項] (--until YYYY-MM-DD | --days N)
# 連線方式與 build_live.sh 相同。
set -euo pipefail
cd "$(dirname "$0")"
CONN=()
UNTIL=""
DAYS=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -d|--dbname) CONN+=(-d "$2"); shift 2 ;;
    -h|--host) CONN+=(-h "$2"); shift 2 ;;
    -p|--port) CONN+=(-p "$2"); shift 2 ;;
    -U|--username) CONN+=(-U "$2"); shift 2 ;;
    --until) UNTIL="$2"; shift 2 ;;
    --days) DAYS="$2"; shift 2 ;;
    *) echo "不認得的參數：$1" >&2; exit 2 ;;
  esac
done
if [[ -z "$DAYS" ]]; then
  [[ -n "$UNTIL" ]] || { echo "請指定 --until 或 --days" >&2; exit 2; }
  DAYS=$(psql -v ON_ERROR_STOP=1 -Atq "${CONN[@]}" -c "SELECT count(*) FROM live_cfg.calendar_day
    WHERE is_business AND day > (SELECT coalesce(max(day), live.cutover()) FROM live_txn.day_log) AND day <= DATE '$UNTIL'")
fi
echo "推進 $DAYS 個營業日"
{
  echo '\set AUTOCOMMIT off'
  for ((i = 0; i < DAYS; i++)); do
    echo 'CALL live.advance_day();'
    echo 'COMMIT;'
  done
} | psql -v ON_ERROR_STOP=1 -q "${CONN[@]}"
psql -v ON_ERROR_STOP=1 -Atq "${CONN[@]}" -c "SELECT '已處理到 ' || max(day) || '，共 ' || count(*) || ' 個營業日' FROM live_txn.day_log"
