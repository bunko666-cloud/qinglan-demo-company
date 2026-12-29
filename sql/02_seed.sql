-- 02_seed.sql 青嵐照明 第一期：固定主檔、參數、期初與銷售訂單（全部手寫或由固定規則產生，不用 random()）
INSERT INTO demo_src.company VALUES ('QL', '青嵐照明股份有限公司', 'TWD', DATE '2026-09-28', DATE '2026-12-27', DATE '2026-01-01');

INSERT INTO demo_src.period_week
SELECT to_char(d, 'IYYY-"W"IW'), row_number() OVER (ORDER BY d), d::date, (d::date + 6)
FROM generate_series(DATE '2026-09-28', DATE '2026-12-21', INTERVAL '7 day') d;

INSERT INTO demo_src.calendar_day
SELECT d::date, w.week_code, extract(isodow FROM d) >= 6,
       d::date IN (DATE '2026-10-09', DATE '2026-10-26'),
       CASE d::date WHEN DATE '2026-10-09' THEN '國慶日補假' WHEN DATE '2026-10-26' THEN '光復節補假' END
FROM generate_series(DATE '2026-09-28', DATE '2026-12-27', INTERVAL '1 day') d
JOIN demo_src.period_week w ON d::date BETWEEN w.week_start AND w.week_end;

INSERT INTO demo_src.item_kind VALUES ('FG','成品'), ('SA','半成品'), ('RM','原料');
INSERT INTO demo_src.warehouse VALUES ('RM','原料倉'), ('FG','成品倉');

INSERT INTO demo_src.supplier VALUES
 ('S01','晶耀光電有限公司',30,'012-345-678901','台中市西屯區工業區一路12號','0423511001','24567891'),
 ('S02','宏基電子股份有限公司',30,'023-456-789012','新北市中和區建一路88號','0222461002','53219876'),
 ('S03','大昌鋁業有限公司',45,'034-567-890123','彰化縣鹿港鎮彰濱工業區','0478121003','86123457'),
 ('S04','永光光學有限公司',30,'045-678-901234','台南市安南區工業二路5號','0626511004','27894561'),
 ('S05','合興五金有限公司',30,'056-789-012345','台中市太平區永豐路210號','0422751005','28456712'),
 ('S06','順發包裝材料有限公司',30,'101-111-000004','台中市北區進化路300號','0423381006','54781236');

-- item: 前置時間以週計；原料採購 PO，半成品與成品生產 WO
INSERT INTO demo_src.item (item_id,item_name,kind_code,uom,lead_time_periods,order_type,lot_policy,fixed_qty,min_qty,multiple,safety_stock,std_material_cost,purchase_price,list_price,supplier_id,warehouse_id) VALUES
 ('FG-PANEL-40','LED 平板燈 40W','FG','台',1,'WO','L4L',NULL,NULL,NULL,20,0,NULL,1250,NULL,'FG'),
 ('FG-HIGHBAY-150','LED 天井燈 150W','FG','台',1,'WO','L4L',NULL,NULL,NULL,10,0,NULL,3200,NULL,'FG'),
 ('SA-LED-MOD','LED 光源模組','SA','片',1,'WO','L4L',NULL,NULL,NULL,50,0,NULL,NULL,NULL,'RM'),
 ('SA-DRV','LED 驅動器','SA','個',1,'WO','FOQ',100,NULL,NULL,30,0,NULL,NULL,NULL,'RM'),
 ('RM-LED','LED 晶片 2835','RM','顆',1,'PO','MOQ',NULL,5000,1000,2000,6.5,6.5,NULL,'S01','RM'),
 ('RM-PCB','鋁基板','RM','片',1,'PO','L4L',NULL,NULL,NULL,100,32,32,NULL,'S01','RM'),
 ('RM-PASTE','錫膏','RM','公斤',2,'PO','FOQ',10,NULL,NULL,2,1200,1200,NULL,'S02','RM'),
 ('RM-IC','驅動 IC','RM','個',2,'PO','L4L',NULL,NULL,NULL,100,38,38,NULL,'S02','RM'),
 ('RM-CAP','電解電容','RM','個',1,'PO','MOQ',NULL,1000,500,500,2.2,2.2,NULL,'S02','RM'),
 ('RM-PCB-D','驅動電路板','RM','片',1,'PO','L4L',NULL,NULL,NULL,50,24,24,NULL,'S02','RM'),
 ('RM-FRAME','平板燈鋁框','RM','個',1,'PO','L4L',NULL,NULL,NULL,40,85,85,NULL,'S03','RM'),
 ('RM-DIFF','擴散板','RM','片',1,'PO','L4L',NULL,NULL,NULL,40,46,46,NULL,'S04','RM'),
 ('RM-HOUSING','天井燈外殼','RM','個',2,'PO','L4L',NULL,NULL,NULL,20,260,260,NULL,'S03','RM'),
 ('RM-LENS','天井燈透鏡','RM','片',1,'PO','L4L',NULL,NULL,NULL,20,95,95,NULL,'S04','RM'),
 ('RM-SCREW','螺絲包','RM','包',1,'PO','FOQ',500,NULL,NULL,200,3,3,NULL,'S05','RM'),
 ('RM-BOX','包裝紙箱','RM','個',1,'PO','MOQ',NULL,200,50,100,14,14,NULL,'S06','RM');

INSERT INTO demo_src.bom_edge (parent_item, child_item, qty, scrap_rate, seq) VALUES
 ('FG-PANEL-40','SA-LED-MOD',1,0,10),
 ('FG-PANEL-40','SA-DRV',1,0,20),
 ('FG-PANEL-40','RM-FRAME',1,0,30),
 ('FG-PANEL-40','RM-DIFF',1,0.02,40),
 ('FG-PANEL-40','RM-SCREW',1,0,50),
 ('FG-PANEL-40','RM-BOX',1,0,60),
 ('FG-HIGHBAY-150','SA-LED-MOD',2,0,10),
 ('FG-HIGHBAY-150','SA-DRV',1,0,20),
 ('FG-HIGHBAY-150','RM-HOUSING',1,0,30),
 ('FG-HIGHBAY-150','RM-LENS',1,0.01,40),
 ('FG-HIGHBAY-150','RM-SCREW',1,0,50),
 ('FG-HIGHBAY-150','RM-BOX',1,0,60),
 ('SA-LED-MOD','RM-LED',30,0.03,10),
 ('SA-LED-MOD','RM-PCB',1,0,20),
 ('SA-LED-MOD','RM-PASTE',0.01,0,30),
 ('SA-DRV','RM-IC',1,0,10),
 ('SA-DRV','RM-CAP',4,0.02,20),
 ('SA-DRV','RM-PCB-D',1,0,30);

INSERT INTO demo_src.work_center VALUES ('WC-SMT','SMT 貼片線'), ('WC-ASSY','組裝線'), ('WC-PACK','包裝線');
INSERT INTO demo_src.routing_op VALUES
 ('SA-LED-MOD','WC-SMT',0.5,0.05,320,180),
 ('SA-DRV','WC-SMT',0.5,0.04,320,180),
 ('FG-PANEL-40','WC-ASSY',0.5,0.20,280,160),
 ('FG-HIGHBAY-150','WC-ASSY',0.5,0.35,280,160);
INSERT INTO demo_src.work_center_calendar
SELECT wc.work_center, w.week_code, CASE wc.work_center WHEN 'WC-SMT' THEN 80 ELSE 120 END
FROM demo_src.work_center wc CROSS JOIN demo_src.period_week w;

INSERT INTO demo_src.customer VALUES
 ('C01','北辰電機行',30), ('C02','家亮燈飾有限公司',30), ('C03','大買家居通路',60), ('C04','東陽工程股份有限公司',45),
 ('C05','新光照明材料行',30), ('C06','富城水電工程行',30), ('C07','南方建材量販',60), ('C08','和順機電有限公司',45);

INSERT INTO demo_src.employee VALUES
 ('E01','林志明','採購','101-111-000001','台中市北屯區崇德路二段100號','0422410001'),
 ('E02','陳美玲','採購','101-111-000002','台中市西區美村路一段50號','0422410002'),
 ('E03','黃俊傑','財務','101-111-000003','台中市南屯區文心路一段20號','0422410003'),
 ('E04','張淑芬','財務','101-111-000004','台中市北區進化路300號','0422410004'),
 ('E05','李建宏','倉管','101-111-000005','台中市大里區中興路二段8號','0422410005'),
 ('E06','王雅婷','生管','101-111-000006','台中市西屯區河南路二段66號','0422410006'),
 ('E07','吳宗翰','業務','101-111-000007','彰化縣彰化市中正路一段15號','0472410007'),
 ('E08','蔡宜蓁','會計','101-111-000008','台中市東區復興路四段120號','0422410008');

INSERT INTO demo_src.account VALUES
 ('1101','銀行存款'), ('1141','應收帳款'), ('1191','其他應收款－供應商'),
 ('1211','原物料'), ('1212','在製品'), ('1213','製成品'),
 ('2111','應付帳款'), ('2141','應付費用'),
 ('4101','銷貨收入'), ('5111','銷貨成本'), ('5121','進料價格差異'), ('5131','物料用量差異'), ('5141','生產報廢損失'),
 ('6111','薪資費用');

INSERT INTO demo_src.allowed_journal_pair VALUES
 ('1211','2111','收料：原物料／應付帳款'),
 ('5121','2111','收料價差不利'),
 ('1211','5121','收料價差有利'),
 ('2111','1101','支付供應商貨款'),
 ('1212','1211','領料：在製品／原物料'),
 ('1211','1212','半成品完工入庫'),
 ('1213','1212','成品完工入庫'),
 ('5131','1212','結轉不利用量差異'),
 ('1212','5131','結轉有利用量差異'),
 ('5141','1212','結轉報廢損失'),
 ('1141','4101','出貨開立發票'),
 ('5111','1213','出貨結轉銷貨成本'),
 ('1101','1141','收到客戶貨款'),
 ('1191','1101','重複付款形成對供應商的其他應收款'),
 ('6111','1101','支付薪資'),
 ('2111','1191','以供應商退款以外的方式沖轉溢付（備用）'),
 ('1212','2141','工單吸收加工成本'),
 ('6111','2141','補登應付薪資');

INSERT INTO demo_src.stock_move_kind VALUES
 ('OPEN','期初',1), ('GR','採購入庫',1), ('ISSUE','生產領料',-1), ('PROD','完工入庫',1), ('SHIP','銷售出貨',-1);

INSERT INTO demo_src.param VALUES
 ('seed', 20261001, NULL, '產生用固定種子'),
 ('approval_threshold', 20000, NULL, '付款簽核門檻（元）'),
 ('dup_window_days', 5, NULL, '重複付款比對天數'),
 ('dup_amount_tol', 0, NULL, '重複付款金額容許差（元）'),
 ('struct_window_days', 3, NULL, '拆單偵測視窗天數'),
 ('struct_min_split', 3, NULL, '拆單最少筆數'),
 ('late_reversal_days', 30, NULL, '遲延迴轉天數'),
 ('min_cash_buffer', 1500000, NULL, '最低現金水位'),
 ('service_level', 0.95, NULL, '補貨服務水準'),
 ('monthly_payroll', 420000, NULL, '每月薪資（元）'),
 ('scrap_wo_item', NULL, 'FG-PANEL-40', '刻意報廢的工單成品'),
 ('panel_scrap_qty', 3, NULL, '該工單報廢數量'),
 ('lens_overissue', 0.06, NULL, '天井燈透鏡超領比例');

-- 期初庫存（2026-09-28 前）
INSERT INTO demo_src.opening_stock VALUES
 ('LOT-OP-PANEL','FG-PANEL-40','FG',60,DATE '2026-09-10'),
 ('LOT-OP-HB','FG-HIGHBAY-150','FG',25,DATE '2026-09-12'),
 ('LOT-OP-MOD','SA-LED-MOD','RM',120,DATE '2026-09-15'),
 ('LOT-OP-DRV','SA-DRV','RM',90,DATE '2026-09-15'),
 ('LOT-OP-LED','RM-LED','RM',6000,DATE '2026-09-01'),
 ('LOT-OP-PCB','RM-PCB','RM',300,DATE '2026-09-01'),
 ('LOT-OP-PASTE','RM-PASTE','RM',6,DATE '2026-08-20'),
 ('LOT-OP-IC','RM-IC','RM',250,DATE '2026-09-05'),
 ('LOT-OP-CAP','RM-CAP','RM',1500,DATE '2026-09-05'),
 ('LOT-OP-PCBD','RM-PCB-D','RM',200,DATE '2026-09-05'),
 ('LOT-OP-FRAME','RM-FRAME','RM',120,DATE '2026-09-08'),
 ('LOT-OP-DIFF','RM-DIFF','RM',100,DATE '2026-09-08'),
 ('LOT-OP-HOUSE','RM-HOUSING','RM',60,DATE '2026-09-08'),
 ('LOT-OP-LENS','RM-LENS','RM',40,DATE '2026-03-16'),
 ('LOT-OP-SCREW','RM-SCREW','RM',800,DATE '2026-09-03'),
 ('LOT-OP-BOX','RM-BOX','RM',300,DATE '2026-09-03');

-- 銷售訂單：每週每個客戶一張，品項與數量由固定雜湊決定
WITH g AS (
  SELECT w.week_code, w.seq, w.week_start, c.customer_id, c.payment_terms_days,
         row_number() OVER (ORDER BY w.seq, c.customer_id) AS n,
         abs(hashtextextended(w.week_code || c.customer_id, (SELECT num_value::bigint FROM demo_src.param WHERE param_name='seed'))) AS h
  FROM demo_src.period_week w CROSS JOIN demo_src.customer c
), pick AS (
  SELECT *, (h % 10) < 6 AS has_order FROM g
), so AS (
  SELECT *, 'SO-' || lpad(row_number() OVER (ORDER BY seq, customer_id)::text, 4, '0') AS so_id
  FROM pick WHERE has_order
)
INSERT INTO demo_src.sales_order (so_id, customer_id, order_date)
SELECT so_id, customer_id, week_start - 14 FROM so;

WITH g AS (
  SELECT w.week_code, w.seq, c.customer_id,
         abs(hashtextextended(w.week_code || c.customer_id, (SELECT num_value::bigint FROM demo_src.param WHERE param_name='seed'))) AS h
  FROM demo_src.period_week w CROSS JOIN demo_src.customer c
), so AS (
  SELECT g.*, o.so_id FROM g JOIN demo_src.sales_order o ON o.customer_id = g.customer_id AND o.order_date = (SELECT week_start FROM demo_src.period_week p WHERE p.week_code = g.week_code) - 14
  WHERE (h % 10) < 6
)
INSERT INTO demo_src.sales_order_line (so_id, line_no, item_id, qty, unit_price, due_week)
SELECT so_id, 1,
       CASE WHEN (h / 10) % 3 = 0 THEN 'FG-HIGHBAY-150' ELSE 'FG-PANEL-40' END,
       CASE WHEN (h / 10) % 3 = 0 THEN 6 + (h / 100) % 10 ELSE 15 + (h / 100) % 26 END,
       CASE WHEN (h / 10) % 3 = 0 THEN 3200 ELSE 1250 END,
       week_code
FROM so;

-- 部分訂單加第二行另一個成品
INSERT INTO demo_src.sales_order_line (so_id, line_no, item_id, qty, unit_price, due_week)
SELECT l.so_id, 2,
       CASE WHEN l.item_id = 'FG-PANEL-40' THEN 'FG-HIGHBAY-150' ELSE 'FG-PANEL-40' END,
       CASE WHEN l.item_id = 'FG-PANEL-40' THEN 5 + (abs(hashtextextended(l.so_id, 7)) % 6) ELSE 10 + (abs(hashtextextended(l.so_id, 7)) % 11) END,
       CASE WHEN l.item_id = 'FG-PANEL-40' THEN 3200 ELSE 1250 END,
       l.due_week
FROM demo_src.sales_order_line l
WHERE l.line_no = 1 AND abs(hashtextextended(l.so_id, 11)) % 3 = 0;

-- A6 呆滯庫存：舊款驅動器已不在任何 BOM 內，2026-03-16 入庫後未再異動
INSERT INTO demo_src.item (item_id,item_name,kind_code,uom,lead_time_periods,order_type,lot_policy,safety_stock,std_material_cost,purchase_price,supplier_id,warehouse_id)
VALUES ('RM-DRV-OLD','舊款驅動器（已停用）','RM','個',1,'PO','L4L',0,150,150,'S02','RM');
INSERT INTO demo_src.opening_stock VALUES ('LOT-OP-DRVOLD','RM-DRV-OLD','RM',36,DATE '2026-03-16');
