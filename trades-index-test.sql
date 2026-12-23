-- PostgreSQL 18.7. Run once in a new disposable database with psql -X -v ON_ERROR_STOP=1 -f trades-index-test.sql
-- Leave autocommit on for VACUUM. This creates a separate schema and keeps it for inspection.
-- Artificial data only. The plans and visibility counts can differ on your system.
CREATE SCHEMA trade_index_demo;
SET search_path = trade_index_demo, pg_catalog;
SET timezone='UTC';
CREATE TABLE trades (
  trade_id   BIGSERIAL,
  account_id BIGINT,
  symbol     TEXT,
  quantity   NUMERIC,
  price      NUMERIC,
  ts         TIMESTAMPTZ NOT NULL
) PARTITION BY RANGE (ts);

CREATE TABLE trades_2025_01 PARTITION OF trades
  FOR VALUES FROM ('2025-01-01 00:00+00') TO ('2025-02-01 00:00+00');

-- Avoid a background vacuum between the two measurements on this test partition.
ALTER TABLE trades_2025_01 SET (autovacuum_enabled = false);

-- 31 days, 10,000 rows per day, 50 accounts. All quantities are positive units.
INSERT INTO trades(account_id,symbol,quantity,price,ts)
SELECT 1+(i%50), 'SYM'||(i%13), 1+i%100, 25.50+i%27, timestamptz '2025-01-01 00:00+00'+i*interval '8.64 seconds' FROM generate_series(0,309999) i;
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
PREPARE q2 AS
-- Q2: daily notional by symbol
SELECT symbol, SUM(quantity * price) AS notional
FROM trades
WHERE ts >= $1 AND ts < $2
GROUP BY symbol
ORDER BY notional DESC;
PREPARE q3 AS
-- Q3: top accounts by gross notional in the supplied week
SELECT account_id, SUM(quantity * price) AS gross_notional
FROM trades
WHERE ts >= $1 AND ts < $2
GROUP BY account_id
ORDER BY gross_notional DESC, account_id
LIMIT 50;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
CREATE INDEX trades_account_ts_idx ON trades (account_id, ts DESC);

-- Q1 with the account index alone.
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');

-- Q1 with both indexes. Inspect the chosen index and Rows Removed by Filter.
CREATE INDEX trades_ts_symbol_qty_price_idx
ON trades (ts)
INCLUDE (symbol, quantity, price);

EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q2('2025-01-14','2025-01-15');
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q3('2025-01-13','2025-01-20');
-- Compare Heap Fetches for Q2 before and after this vacuum on an otherwise idle partition.
VACUUM (ANALYZE) trades_2025_01;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q2('2025-01-14','2025-01-15');
-- Compare the weekly report to a full month. The planner can pick a different scan.
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q3('2025-01-01','2025-02-01');
ALTER TABLE trades_2025_01 RESET (autovacuum_enabled);
DEALLOCATE q1;
DEALLOCATE q2;
DEALLOCATE q3;
RESET search_path;
RESET timezone;


