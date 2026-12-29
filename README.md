# 青嵐照明 共用範例資料庫（qinglan-demo-company）

虛構公司「青嵐照明股份有限公司」的範例資料庫，用來示範四個 PostgreSQL 19 擴充如何共用同一套公司資料：寬尾鳳蝶 kuanwei、綠蠵龜 luxigui、飛鼠 feishu、食蟹獴 shixiemeng。

**所有公司、供應商、客戶、員工與交易都是虛構的。**

## English summary

This repository is a fictional sample company database, Qinglan Lighting Co., Ltd. (青嵐照明股份有限公司), an LED lighting manufacturer. It shows four PostgreSQL 19 extensions working on the same data: [kuanwei](https://github.com/bunko666-cloud/kuanwei) (BOM, standard cost, MRP), [luxigui](https://github.com/bunko666-cloud/luxigui) (inventory aging, turnover, reorder point), [feishu](https://github.com/bunko666-cloud/feishu) (13-week cash flow, cash conversion cycle) and [shixiemeng](https://github.com/bunko666-cloud/shixiemeng) (payment and journal audit).

The period is 2026-Q4, ISO weeks 2026-W40 to 2026-W52. Sales demand feeds kuanwei MRP; planned orders become purchase orders and work orders; receipts, production, shipments, payments and journal entries follow. Twenty reconciliation checks tie inventory, AR, AP, cash, the general ledger and the extension results together.

Requirements: PostgreSQL 19 on linux x86_64, and the v0.2.0 release packages of the four extensions. Create an empty database yourself, install the extensions, then run `./build.sh -d <database>` or load `dump/qinglan-demo-company.sql` with `./load_dump.sh`. The scripts never create or drop a database; a build only recreates the four `demo_*` schemas in the database you name. Connection settings come from the usual libpq environment variables or from `-h`, `-p`, `-U` and `-d`.

The planted audit cases are separated in `answers/`, so you can explore the data first. All data is fictional. License: PostgreSQL License.

## 會自己運轉的部分（選用）

`live/` 是選用的運轉部分：靜態版的資料在 2026-12-27 切帳後，由預存程序一天推進一個營業日，月底關帳並稽核。這個部分另外需要台灣藍鵲 [lanque](https://github.com/bunko666-cloud/lanque) 0.2.0；靜態版不需要 lanque。說明見 [live/README.md](live/README.md)。

姊妹範例資料庫：[澄泉居家服務 chengquan-demo-company](https://github.com/bunko666-cloud/chengquan-demo-company)，虛構的到府服務公司。

## 環境

- 建置與驗證環境：PostgreSQL 19.0（Debian 19.0-2.pgdg13+1），linux x86_64。
- 四個擴充都使用各自 GitHub Release 的 v0.2.0 pg19 linux x86_64 套件。
- 發布套件只提供 linux x86_64，其他平台需要自行從原始碼建置擴充。

## 公司設定

- 行業：LED 燈具製造，成品為 FG-PANEL-40 平板燈與 FG-HIGHBAY-150 天井燈，兩層 BOM。
- 幣別：新台幣，金額未稅。存貨採標準成本，標準成本由 `kw_cost_rollup` 算出。
- 期間：2026 年第 4 季，2026-W40 至 2026-W52（2026-09-28 至 2026-12-27），共 13 週。
- 規模：6 家供應商、8 家客戶、8 名員工、3 個工作中心、2 個倉庫。

## 流程

1. 銷售訂單形成需求。
2. 寬尾鳳蝶 `kw_mrp_net` 產生計畫訂單。
3. 計畫採購轉成採購單、收料與供應商發票；計畫生產轉成工單、領料與完工入庫。每張採購明細與工單都記錄來源計畫訂單。
4. 出貨並開立客戶發票。
5. 收付款與現金異動。
6. 產生分錄。
7. 綠蠵龜看庫齡、週轉與補貨點；飛鼠看 13 週現金與現金循環；食蟹獴檢查付款與分錄。

## 使用的擴充與函式

| 擴充 | 版本 | 函式 | 用途 |
|---|---|---|---|
| [kuanwei](https://github.com/bunko666-cloud/kuanwei/releases/tag/v0.2.0) | 0.2.0 | `kw_validate_bom` | 檢查 BOM |
| | | `kw_cost_rollup` | 標準成本 |
| | | `kw_mrp_net` | MRP 計畫訂單 |
| | | `kw_manufacturing_variance` | 製造差異 |
| [luxigui](https://github.com/bunko666-cloud/luxigui/releases/tag/v0.2.0) | 0.2.0 | `lxg_inventory_aging` | 庫齡 |
| | | `lxg_turnover_metrics` | 週轉與存貨天數 |
| | | `lxg_rop_policy` | 補貨點 |
| [feishu](https://github.com/bunko666-cloud/feishu/releases/tag/v0.2.0) | 0.2.0 | `fs_cashflow_13w` | 13 週現金 |
| | | `fs_working_capital_ccc` | 現金循環 |
| [shixiemeng](https://github.com/bunko666-cloud/shixiemeng/releases/tag/v0.2.0) | 0.2.0 | `sxm_duplicate_payment` | 重複付款 |
| | | `sxm_structuring_detect` | 拆單 |
| | | `sxm_vendor_employee_collision` | 供應商與員工資料重疊 |
| | | `sxm_offhours_posting` | 非上班時間過帳 |
| | | `sxm_journal_anomaly` | 分錄異常 |

## Schema

| Schema | 內容 |
|---|---|
| `demo_src` | 主檔、BOM、途程、行事曆、銷售訂單、期初、參數（21 張表） |
| `demo_txn` | 計畫訂單、採購、生產、出貨、收付款、庫存與現金異動、分錄、擴充結果（22 張表） |
| `demo_if` | 給各擴充的輸入 view，以及共用期間指標 `v_period_metrics`（23 個 view） |
| `demo_check` | 餘額、對帳、稽核結果與總覽（7 個 view；載入答案後另有 3 個） |

`demo_if.v_period_metrics` 是期間指標的唯一來源。綠蠵龜的週轉與飛鼠的現金循環都從這裡取平均存貨、銷貨成本、營收、應收與應付，所以同一個指標在兩隻擴充中意義相同。

主要營收定義為總帳銷貨收入 2,341,500。客戶發票合計 2,323,000 另外列在 `revenue_subledger_invoices`，差額 18,500 來自一筆人工調整分錄。

## 安裝

1. 安裝 PostgreSQL 19。
2. 安裝四個擴充。腳本會下載 v0.2.0 套件並核對 sha256，寫入 PostgreSQL 安裝目錄通常需要系統管理員權限，請以系統管理員身分執行：

       ./install_extensions.sh

3. 自己建立一個空資料庫，並在其中安裝擴充：

       createdb qinglan_demo
       psql -d qinglan_demo -c "CREATE EXTENSION kuanwei; CREATE EXTENSION luxigui; CREATE EXTENSION feishu; CREATE EXTENSION shixiemeng;"

4. 擇一載入資料：

       ./build.sh -d qinglan_demo              # 從 SQL 重建
       ./load_dump.sh -d qinglan_demo          # 載入預先產生的 dump

連線可用環境變數 `PGHOST`、`PGPORT`、`PGUSER`、`PGDATABASE`，或參數 `-h`、`-p`、`-U`、`-d`。

腳本不會建立或刪除資料庫。`build.sh` 與 `load_dump.sh` 只會移除並重建所指定資料庫中的 `demo_src`、`demo_txn`、`demo_if`、`demo_check` 四個 schema。

## 答案

資料中放了一些可供稽核查覺的情況。答案與比對放在 `answers/`，預設建置與 dump 不含答案，方便先自行探索。探索完再執行：

    ./build.sh -d qinglan_demo --answers

這會載入答案，並顯示每個案件是否被對應的稽核函式找到，以及有沒有預期之外的發現。

## 範例查詢與實際輸出

完整輸出在 `examples/extension_outputs.txt`，查詢在 `examples/extension_outputs.sql`。

    SELECT result FROM demo_txn.ext_result WHERE result_name = 'lxg_turnover_metrics';

| 查詢 | 實際輸出（節錄） |
|---|---|
| `kw_validate_bom` | `valid: true`，18 條邊，16 個節點 |
| `kw_mrp_net` | RM-LED 共 9 筆計畫採購，合計 45,000 |
| `kw_manufacturing_variance` | FG-PANEL-40 總差異 -2,844.1378；FG-HIGHBAY-150 總差異 72.0988；兩者 `reconciled: true` |
| `lxg_turnover_metrics` | `dio_days: 14.38`，`turnover_ratio: 6.3276`，`avg_inventory: 161425.055` |
| `lxg_inventory_aging` | 180 天以上 1 批，價值 5,400 |
| `fs_cashflow_13w` | 期初 3,000,000，期末 2,352,519.13，第 10 週最低 1,862,882.25，`cash_conserved: true` |
| `fs_working_capital_ccc` | `ccc_days: 42.493945`，`dio_days: 14.381538`，`dso_days: 46.858296`，`dpo_days: 18.745889` |
| `sxm_duplicate_payment` | PAY-S03-1210 與 PAY-S03-1214-DUP，相隔 4 天，`exact_duplicate` |
| `sxm_structuring_detect` | S01 的 PAY-S01-1124-A、PAY-S01-1125-B、PAY-S01-1126-C 合計 36,624 |
| `sxm_vendor_employee_collision` | S06 與 E04 的銀行帳號與地址相同，`CRITICAL` |
| `sxm_offhours_posting` | `flagged_ids: ["JE-M-A4"]` |
| `sxm_journal_anomaly` | JE-M-A5A `UNUSUAL_ACCOUNT_PAIR`，JE-M-A5B `MANUAL_EMPTY_DESC` |

總覽：

    SELECT * FROM demo_check.v_company_overview;

營收 2,341,500.00，客戶發票合計 2,323,000.00，期末存貨 97,874.86，應收 1,205,700.00，應付 210,412.56，供應商溢付款 12,745.00，期末現金 2,352,519.13。

## 檢查

`demo_check.v_reconcile` 有 20 項對帳，包括庫存數量、採購收料、應收、應付、現金、總帳平衡、標準成本、計畫訂單與執行單據的對應、綠蠵龜與飛鼠的存貨天數一致，以及共用指標接口。結果在 `examples/checks.txt`。

- R11 的差額 -0.02 來自逐筆分錄四捨五入到分，容許範圍 0.05。
- R16 比較兩隻擴充的存貨天數，比較到小數 2 位，因為綠蠵龜的輸出四捨五入到 2 位。

## 使用時要注意的地方

- **製造差異要用最底層原料。** `kw_manufacturing_variance` 以成品的葉節點原料比較。如果把成品領用的半成品直接當成投入，半成品會被當成標準成本 0 的項目，差異數字會失真。本資料庫先把領用的半成品，按半成品工單的實際領料比例換算成原料，見 `demo_if.v_kw_variance_input`。
- **非上班時間過帳也會標出假日的自動分錄。** `sxm_offhours_posting` 對週末與下班時間只標人工分錄，但假日的分錄即使是自動產生也會列入 `flagged_ids`。本資料庫設定假日不作業，落在補假日的單據順延到工作日。
- **MRP 前置時間的鍵名是 `lead_time_periods`。** 0.2.0 遇到不認得的鍵名（例如寫成 `lead_time`）會直接報錯。
- 食蟹獴的金額單位是分。

## 授權

本資料庫與 SQL 採用 PostgreSQL License，見 `LICENSE`。四個擴充各有自己的授權。
