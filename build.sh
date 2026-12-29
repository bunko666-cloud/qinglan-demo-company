#!/usr/bin/env bash
# 青嵐照明 共用範例資料庫：在指定的資料庫中重建 demo_src、demo_txn、demo_if、demo_check
#
# 用法：
#   ./build.sh [連線選項]            重建並顯示對帳結果
#   ./build.sh [連線選項] --answers  重建、載入埋設案件答案，並顯示答案比對
#
# 連線使用 libpq 的環境變數（PGHOST、PGPORT、PGUSER、PGDATABASE、PGPASSWORD…），
# 或用 -d 指定資料庫名稱。資料庫必須已經存在；本腳本不會建立或刪除資料庫。
# 重建只會移除並重建上述四個 schema，不動同一個資料庫裡的其他物件。
set -euo pipefail
cd "$(dirname "$0")"

CONN=()
ANSWERS=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    -d|--dbname) CONN+=(-d "$2"); shift 2 ;;
    -h|--host) CONN+=(-h "$2"); shift 2 ;;
    -p|--port) CONN+=(-p "$2"); shift 2 ;;
    -U|--username) CONN+=(-U "$2"); shift 2 ;;
    --answers) ANSWERS=1; shift ;;
    --help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "不認得的參數：$1" >&2; exit 2 ;;
  esac
done

PSQL=(psql -X -v ON_ERROR_STOP=1 -q "${CONN[@]}")

if ! "${PSQL[@]}" -d postgres -Atc "select 1" >/dev/null 2>&1 && ! "${PSQL[@]}" -Atc "select 1" >/dev/null 2>&1; then
  echo "無法連線。請確認資料庫已建立，並設定 PGHOST、PGPORT、PGUSER、PGDATABASE 或使用 -d。" >&2
  exit 1
fi

missing=()
for ext in kuanwei luxigui feishu shixiemeng; do
  if ! "${PSQL[@]}" -Atc "select 1 from pg_extension where extname='$ext'" | grep -q 1; then
    missing+=("$ext")
  fi
done
if [[ ${#missing[@]} -gt 0 ]]; then
  echo "這個資料庫尚未安裝擴充：${missing[*]}" >&2
  echo "請先安裝四個擴充的 v0.1.0，例如：./install_extensions.sh，然後 CREATE EXTENSION。" >&2
  exit 1
fi

FILES=(-f sql/01_schema.sql -f sql/02_seed.sql -f sql/03_if_input.sql -f sql/04_plan_execute.sql
       -f sql/05_settle.sql -f sql/06_journal.sql -f sql/07_views.sql -f sql/08_results_checks.sql)
if [[ $ANSWERS == 1 ]]; then
  FILES+=(-f answers/answer_key.sql -f answers/answer_views.sql)
fi
"${PSQL[@]}" -1 "${FILES[@]}"

"${PSQL[@]}" -f sql/09_report.sql
if [[ $ANSWERS == 1 ]]; then
  "${PSQL[@]}" -f answers/check_answers.sql
fi
