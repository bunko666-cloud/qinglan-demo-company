# 會自己運轉的青嵐照明（選用部分）

這是 [青嵐照明共用範例資料庫](../README.md) 的選用部分。靜態版的 13 週資料在 2026-12-27 切帳，之後由 PostgreSQL 預存程序一天推進一個營業日：接單、MRP 採購、生產、收貨出貨、收付款、過帳，月底關帳並稽核。業務邏輯全部在資料庫裡，計算交給動物擴充。

**所有公司、供應商、客戶、員工與交易都是虛構的。**

靜態版不需要這個部分，也不需要台灣藍鵲 lanque。

## 環境

- PostgreSQL 19，linux x86_64。
- 擴充：kuanwei、luxigui、feishu、shixiemeng 0.2.0，以及 lanque 0.2.0。
- 起點資料：上層的 `dump/qinglan-demo-company.sql`。

## 安裝

1. 先照上層 README 安裝四個擴充。
2. 安裝 lanque。lanque 的 Release 沒有附套件，腳本會從版本標籤 v0.2.0 下載原始碼，用 cargo-pgrx 0.19.5 建置。需要 Rust 工具鏈：

       cargo install cargo-pgrx --version 0.19.5 --locked
       ./live/install_lanque.sh

   寫入 PostgreSQL 安裝目錄通常需要系統管理員權限，請以系統管理員身分執行。
3. 自己建立一個空資料庫，並安裝五個擴充：

       createdb qinglan_demo
       psql -d qinglan_demo -c "CREATE EXTENSION kuanwei; CREATE EXTENSION luxigui; CREATE EXTENSION feishu; CREATE EXTENSION shixiemeng; CREATE EXTENSION lanque;"

## 用法

在 repo 根目錄或 `live/` 都可以執行，下面以 `live/` 為例：

    cd live
    ./build_live.sh -d qinglan_demo                      # 重建 demo_* 與 live*，推進到 2027-03-31
    ./build_live.sh -d qinglan_demo --until 2027-01-29   # 重建並推進到指定日期
    ./build_live.sh -d qinglan_demo --no-run             # 只重建到切帳日
    ./run_days.sh -d qinglan_demo --days 5               # 從目前進度再推進 5 個營業日
    ./run_days.sh -d qinglan_demo --until 2027-06-30     # 推進到指定日期（日曆表到 2027-12-31）
    psql -d qinglan_demo -f verify_live.sql              # 12 項功能檢查（全部在子交易裡做完就回復）
    psql -d qinglan_demo -f fingerprint.sql              # 9 張表的筆數與內容指紋

連線可用環境變數 `PGHOST`、`PGPORT`、`PGUSER`、`PGDATABASE`，或參數 `-h`、`-p`、`-U`、`-d`。腳本不會建立或刪除資料庫，只會移除並重建所指定資料庫中的 `demo_*` 與 `live*` schema。

也可以直接在 psql 裡推進一天：

    CALL live.advance_day();   -- 下一個營業日
    COMMIT;                    -- 啟動設定關閉 AUTOCOMMIT 時要 COMMIT

psql 照常讀取啟動設定；推進腳本明確設定 `AUTOCOMMIT off` 並逐日 `COMMIT`。

## Schema

| Schema | 內容 |
|---|---|
| demo_* | 靜態版的資料，唯讀 |
| live_cfg | 規則與參數（參數、營業日曆與假日修正、安全庫存政策、價格、客戶付款行為、工作中心時數、過帳規則、允許借貸組合、報廢規則、循環付款、單據狀態與轉換、對帳規則、已知差異、稽核規則、異常情境、預期發現） |
| live_txn | 事實（營業日紀錄、期間、訂單、MRP 執行、採購、收料、工單、領料、批次、庫存異動、出貨、發票、收付款、會計事件、分錄、擴充結果、稽核發現、對帳結果、每日快照） |
| live_if | 給擴充的輸入、與靜態版連續的全期 view、共用月指標 |
| live_check | 對帳、稽核候選、預期與實際發現比對 |
| live_app | 給外部程式使用的唯讀 view |
| live | 預存程序與函式 |

## 每日流程

`live.advance_day(p_day date DEFAULT NULL)`：鎖住 day_log，取最後處理日之後的下一個營業日，依序呼叫：

1. `live.step_receive_po`：到期的採購明細收料，產生批次、應付發票、收貨與價差事件
2. `live.step_complete_wo`：到期工單完工入庫，報廢與用量差異事件
3. `live.step_order_intake`：固定種子雜湊決定各客戶當天是否下單，交期 = 當天 + 10 營業日
4. `live.step_ship`：到期訂單行依優先序配貨、先進先出扣批次、開立應收發票、銷貨與銷貨成本事件
5. `live.step_plan`：kw_mrp_net（營業日期別、lead_time_periods、時間柵欄）、kw_capacity_load；今天要下的計畫採購轉成採購單（同一供應商一張、每行各自到期日）；計畫工單依優先序部分開工並領料
6. `live.step_settle`：客戶依付款行為付款、週四付款批次、薪資與租金、異常情境
7. `live.step_post`：當天會計事件對應過帳規則，產生借貸分錄
8. 若是月底營業日（lanque_month_end_business_day）就 `live.month_close`：沖轉已吸收加工成本、呼叫擴充、萃取稽核發現、對帳；任一項不過就整天回復，全過才把期間改為 CLOSED
9. 寫 day_log（主鍵是日期，同一天不能處理兩次）與每日快照（`live.snapshot`）

整天是一個交易；任何一步出錯整天回復。`live_cfg.param` 的 fail_on_day 可以指定某天故意失敗，用來測試回復。

## 各擴充的角色

| 擴充 | 用在哪裡 | 函式 |
|---|---|---|
| lanque（台灣藍鵲） | 營業日曆、加營業日、月底營業日、MRP 期別 | lanque_tw_holidays、lanque_is_business_day、lanque_add_business_days、lanque_business_days_series、lanque_month_end_business_day |
| kuanwei（寬尾鳳蝶） | 每天的 MRP 淨需求、產能負荷；月結的製造差異 | kw_mrp_net、kw_capacity_load、kw_manufacturing_variance |
| luxigui（綠蠵龜） | 月結的庫齡、週轉、補貨點 | lxg_inventory_aging、lxg_turnover_metrics、lxg_rop_policy |
| feishu（台灣飛鼠） | 月結的 13 週現金預測、現金循環 | fs_cashflow_13w、fs_working_capital_ccc |
| shixiemeng（台灣食蟹獴） | 月結的付款與分錄稽核 | sxm_duplicate_payment、sxm_structuring_detect、sxm_vendor_employee_collision、sxm_offhours_posting、sxm_journal_anomaly |

擴充的原始結果存在 live_txn.ext_result，萃取後的發現在 live_txn.audit_finding。

## live_app（唯讀 view）

| View | 欄位 |
|---|---|
| v_daily_metrics | day, is_month_close, orders, order_value, ship_lines, revenue, cogs, gross_margin, receipts, payments, other_cash_out, cash, ar, ap, inv_rm_sa, inv_fg, wip, inventory_total, open_so_lines, late_so_lines, po_lines_released, wo_released, wo_completed, wo_blocked, mrp_planned_orders, max_wc_util_pct, bottlenecks |
| v_material_status | item_id, item_name, kind_code, order_type, supplier_id, lead_time_bd, safety_stock, std_unit_cost, on_hand, on_hand_value, on_order_po, next_po_due, in_production, next_wo_due, open_sales_demand, lxg_reorder_point, lxg_order_triggered |
| v_inventory_lots | lot_id, item_id, kind_code, received_date, qty_in, qty_out, qty_on_hand, value_std, age_days, source_kind, source_id |
| v_cash_daily | day, inflow, outflow, closing_cash, ar, ap |
| v_cash_forecast | forecast_period, week, opening_cash, inflow, outflow, closing_cash, below_buffer |
| v_audit_findings | period, detector, detector_name, source, target_key, severity, matched_case, detail |
| v_month_close | period, status, closed_on, checks_passed, checks_total, findings, revenue, revenue_subledger, cogs, avg_inventory, ar, ap, dio_days, turnover_ratio, dso_days, dpo_days, ccc_days |
| v_recon_latest | as_of, check_code, gl_value, sub_value, reconciling, diff, passed, note |

存貨類欄位是明細帳（批次按標準成本）；總帳與明細帳的差額是人工分錄，在 v_recon_latest 的 reconciling 欄。

## 標準運轉結果（2026-12-28 到 2027-03-31，61 個營業日）

| 月 | 對帳 | 發現 | 營收 | 銷貨成本 | 平均存貨 | 應收 | 應付 | 存貨天數 | 收款天數 | 付款天數 | 現金循環 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2026-12 | 17/17 | 5 | 779,750 | 336,082 | 97,353 | 1,089,600 | 55,504 | 8.98 | 43.3 | 5.1 | 47.2 |
| 2027-01 | 17/17 | 5 | 997,600 | 433,082 | 122,632 | 1,313,250 | 422,048 | 8.78 | 40.8 | 30.2 | 19.4 |
| 2027-02 | 17/17 | 6 | 916,250 | 389,560 | 217,505 | 1,561,300 | 268,860 | 15.63 | 47.7 | 19.3 | 44.0 |
| 2027-03 | 17/17 | 5 | 834,350 | 358,742 | 231,905 | 1,374,450 | 336,135 | 20.04 | 51.1 | 29.0 | 42.1 |

（12 月營收含切帳前靜態版的部分；2 月有春節假期。）

- 四次月結共 68 項對帳，全部通過。
- 預期發現 21 項全部找到，沒有預期之外的發現。
- `verify_live.sql` 的 12 項功能檢查全部通過。

## 異常情境（live_cfg.scenario，enabled 可開關）

| 代碼 | 發生 | 誰找到 |
|---|---|---|
| DUP_PAY | 2027-01-18 重付 S03 1/14 的款 13,450 | sxm_duplicate_payment |
| SPLIT_PAY | 2027-02-23 至 25 把 S01 應付 41,630.75 拆成三筆 | sxm_structuring_detect |
| OFFHOURS_MANUAL | 2027-01-23（週六）22:45 人工分錄 | sxm_offhours_posting |
| ODD_PAIR | 2027-02-19 人工分錄借製成品貸銷貨收入 12,000 | sxm_journal_anomaly |
| EMPTY_DESC | 2027-03-16 摘要空白的人工分錄 | sxm_journal_anomaly |
| LATE_CUSTOMER | C05 從 2027-01-01 起晚 35 天付款 | 應收逾期規則（2、3 月） |
| LENS_OVERISSUE | 天井燈透鏡超領 6% | kw_manufacturing_variance 與用量差異門檻 |

LATE_CUSTOMER 與 LENS_OVERISSUE 沒有結束日，live_cfg.expected_finding 只列到 2027-03；推進到 4 月以後，這兩項會出現在 live_check.v_unexpected_findings，要繼續當成預期案件就在 expected_finding 補列。

## 已知限制

1. 接單只看已接訂單，沒有預測。累計前置期比客戶交期長，要靠安全庫存當緩衝；剛接手的 1 月準時出貨率較低。
2. kw_mrp_net 是無限產能，kw_capacity_load 只回報負荷，沒有排程平準化。
3. 時間柵欄是在輸入端處理，不是擴充本身的功能，也沒有提前、延後或取消在途量的建議。
4. 靜態版的有利價差分錄借貸方向與運轉部分不同；靜態版的舊分錄不改。
5. 靜態版的營業日曆少了 9/28、12/25 兩個假日，切帳前的分錄沿用靜態版自己的日曆判斷。
6. 2027 年假日由 live_cfg.holiday_correction 補 6 天；日曆表到 2027-12-31。
7. 期初應付有 0.01 的尾差，列在 live_cfg.known_difference。
8. 只做功能驗證，沒有做效能、壓力或長時間測試。

## 授權

與上層相同，採用 PostgreSQL License，見 [LICENSE](../LICENSE)。各擴充各有自己的授權。
