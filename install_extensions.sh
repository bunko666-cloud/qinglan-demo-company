#!/usr/bin/env bash
# 下載四個擴充的 v0.1.0 發布套件（PostgreSQL 19、linux x86_64），核對 sha256，
# 並安裝到 pg_config 所指的 PostgreSQL 目錄。
#
# 用法：./install_extensions.sh [pg_config 路徑]
# 寫入 PostgreSQL 安裝目錄通常需要系統管理員權限，例如：
#   sudo ./install_extensions.sh
# 本腳本只安裝擴充檔案，不會建立資料庫，也不會執行 CREATE EXTENSION。
set -euo pipefail

PG_CONFIG="${1:-${PG_CONFIG:-pg_config}}"
LIBDIR="$("$PG_CONFIG" --pkglibdir)"
EXTDIR="$("$PG_CONFIG" --sharedir)/extension"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

for ext in kuanwei luxigui feishu shixiemeng; do
  base="https://github.com/bunko666-cloud/$ext/releases/download/v0.1.0"
  pkg="$ext-v0.1.0-pg19-linux-x86_64.tar.gz"
  curl -fsSL -o "$WORK/$pkg" "$base/$pkg"
  curl -fsSL -o "$WORK/$pkg.sha256" "$base/$pkg.sha256"
  (cd "$WORK" && sha256sum -c "$pkg.sha256")
  mkdir -p "$WORK/$ext"
  tar -xzf "$WORK/$pkg" -C "$WORK/$ext"
  so="$(find "$WORK/$ext" -name "$ext.so" | head -1)"
  ctl="$(find "$WORK/$ext" -name "$ext.control" | head -1)"
  install -m 755 "$so" "$LIBDIR/$ext.so"
  install -m 644 "$ctl" "$EXTDIR/$ext.control"
  for f in "$(dirname "$ctl")"/$ext--*.sql; do
    install -m 644 "$f" "$EXTDIR/$(basename "$f")"
  done
  echo "已安裝 $ext"
done

echo "接著在目標資料庫執行：CREATE EXTENSION kuanwei; CREATE EXTENSION luxigui; CREATE EXTENSION feishu; CREATE EXTENSION shixiemeng;"
