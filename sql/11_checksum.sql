-- 11_checksum.sql 各表內容雜湊，用來比對兩次重建是否相同
SELECT n.nspname || '.' || c.relname AS tbl,
       (xpath('/row/h/text()', query_to_xml(format('SELECT md5(coalesce(string_agg(t::text, ''|'' ORDER BY t::text), '''')) AS h FROM %I.%I t', n.nspname, c.relname), false, true, '')))[1]::text AS md5
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN ('demo_src', 'demo_txn') AND c.relkind = 'r'
ORDER BY 1;
