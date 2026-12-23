-- Quiet account test for PostgreSQL 18.7. Use a disposable database.
-- psql -X -v ON_ERROR_STOP=1 -d test_db -f quiet-account.sql
-- Each case starts fresh. ROLLBACK removes only the objects created in that case.
-- No scan types are disabled. The optimizer chooses between the two indexes.
-- Keep 10,000 rows per UTC day. Only the account assignment changes.
-- Original account 42 has i % 50 = 41. Keep i % 2000 = 41 for five evenly
-- spaced trades on a quiet day and give the rest to accounts 1 through 41.
-- COUNTS shows total trades, accounts, January trades for account 42,
-- all trades on January 14, then trades for account 42 on January 14.
-- Expect 100 rows in the original case. In the three quiet cases, expect
-- these five trade IDs in order: 138042, 136042, 134042, 132042, 130042.
-- The plan can vary. Look for the index name and Rows Removed by Filter.
SELECT version();
SHOW plan_cache_mode;
SHOW default_statistics_target;
SHOW random_page_cost;
SHOW seq_page_cost;
SHOW effective_cache_size;

-- Case original. Expected account 42 count for January = 6200.
BEGIN;
CREATE SCHEMA quiet_account_test;
SET LOCAL search_path = quiet_account_test, pg_catalog;
SET LOCAL timezone = 'UTC';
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


INSERT INTO trades(account_id, symbol, quantity, price, ts)
SELECT CASE WHEN i % 50 = 41 AND (false)
            THEN 1 + ((i / 50) % 41)
            ELSE 1 + (i % 50) END,
       'SYM' || (i % 13), 1 + i % 100, 25.50 + i % 27,
       timestamptz '2025-01-01 00:00+00' + i * interval '8.64 seconds'
FROM generate_series(0, 309999) AS i;
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
CREATE INDEX trades_account_ts_idx ON trades (account_id, ts DESC);
CREATE INDEX trades_ts_symbol_qty_price_idx
ON trades (ts)
INCLUDE (symbol, quantity, price);
SELECT 'CASE original' AS scenario;
SELECT concat_ws(' ', 'COUNTS', count(*), count(DISTINCT account_id),
                 count(*) FILTER (WHERE account_id=42),
                 count(*) FILTER (WHERE ts::date = DATE '2025-01-14'),
                 count(*) FILTER (WHERE account_id=42 AND ts::date = DATE '2025-01-14'))
       AS total_accounts_month42_day_day42
FROM trades;
SELECT 'BOTH INDEXES' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 2' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 3' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 4' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 5' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;
ROLLBACK;

-- Case one_quiet_day. Expected account 42 count for January = 6005.
BEGIN;
CREATE SCHEMA quiet_account_test;
SET LOCAL search_path = quiet_account_test, pg_catalog;
SET LOCAL timezone = 'UTC';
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


INSERT INTO trades(account_id, symbol, quantity, price, ts)
SELECT CASE WHEN i % 50 = 41 AND (i / 10000 = 13 AND i % 2000 <> 41)
            THEN 1 + ((i / 50) % 41)
            ELSE 1 + (i % 50) END,
       'SYM' || (i % 13), 1 + i % 100, 25.50 + i % 27,
       timestamptz '2025-01-01 00:00+00' + i * interval '8.64 seconds'
FROM generate_series(0, 309999) AS i;
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
CREATE INDEX trades_account_ts_idx ON trades (account_id, ts DESC);
CREATE INDEX trades_ts_symbol_qty_price_idx
ON trades (ts)
INCLUDE (symbol, quantity, price);
SELECT 'CASE one_quiet_day' AS scenario;
SELECT concat_ws(' ', 'COUNTS', count(*), count(DISTINCT account_id),
                 count(*) FILTER (WHERE account_id=42),
                 count(*) FILTER (WHERE ts::date = DATE '2025-01-14'),
                 count(*) FILTER (WHERE account_id=42 AND ts::date = DATE '2025-01-14'))
       AS total_accounts_month42_day_day42
FROM trades;
SELECT 'BOTH INDEXES' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 2' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 3' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 4' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 5' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;
ROLLBACK;

-- Case five_every_day. Expected account 42 count for January = 155.
BEGIN;
CREATE SCHEMA quiet_account_test;
SET LOCAL search_path = quiet_account_test, pg_catalog;
SET LOCAL timezone = 'UTC';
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


INSERT INTO trades(account_id, symbol, quantity, price, ts)
SELECT CASE WHEN i % 50 = 41 AND (i % 2000 <> 41)
            THEN 1 + ((i / 50) % 41)
            ELSE 1 + (i % 50) END,
       'SYM' || (i % 13), 1 + i % 100, 25.50 + i % 27,
       timestamptz '2025-01-01 00:00+00' + i * interval '8.64 seconds'
FROM generate_series(0, 309999) AS i;
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
CREATE INDEX trades_account_ts_idx ON trades (account_id, ts DESC);
CREATE INDEX trades_ts_symbol_qty_price_idx
ON trades (ts)
INCLUDE (symbol, quantity, price);
SELECT 'CASE five_every_day' AS scenario;
SELECT concat_ws(' ', 'COUNTS', count(*), count(DISTINCT account_id),
                 count(*) FILTER (WHERE account_id=42),
                 count(*) FILTER (WHERE ts::date = DATE '2025-01-14'),
                 count(*) FILTER (WHERE account_id=42 AND ts::date = DATE '2025-01-14'))
       AS total_accounts_month42_day_day42
FROM trades;
SELECT 'BOTH INDEXES' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 2' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 3' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 4' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 5' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;
ROLLBACK;

-- Case five_in_month. Expected account 42 count for January = 5.
BEGIN;
CREATE SCHEMA quiet_account_test;
SET LOCAL search_path = quiet_account_test, pg_catalog;
SET LOCAL timezone = 'UTC';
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


INSERT INTO trades(account_id, symbol, quantity, price, ts)
SELECT CASE WHEN i % 50 = 41 AND (i / 10000 <> 13 OR i % 2000 <> 41)
            THEN 1 + ((i / 50) % 41)
            ELSE 1 + (i % 50) END,
       'SYM' || (i % 13), 1 + i % 100, 25.50 + i % 27,
       timestamptz '2025-01-01 00:00+00' + i * interval '8.64 seconds'
FROM generate_series(0, 309999) AS i;
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
CREATE INDEX trades_account_ts_idx ON trades (account_id, ts DESC);
CREATE INDEX trades_ts_symbol_qty_price_idx
ON trades (ts)
INCLUDE (symbol, quantity, price);
SELECT 'CASE five_in_month' AS scenario;
SELECT concat_ws(' ', 'COUNTS', count(*), count(DISTINCT account_id),
                 count(*) FILTER (WHERE account_id=42),
                 count(*) FILTER (WHERE ts::date = DATE '2025-01-14'),
                 count(*) FILTER (WHERE account_id=42 AND ts::date = DATE '2025-01-14'))
       AS total_accounts_month42_day_day42
FROM trades;
SELECT 'BOTH INDEXES' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 2' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 3' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 4' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;

-- Fresh sample and prepared statement, so past executions do not affect the choice.
ANALYZE trades;
PREPARE q1 AS
-- Q1: latest 100 trades for an account on the supplied day
SELECT trade_id, symbol, quantity, price, ts
FROM trades
WHERE account_id = $1 AND ts >= $2 AND ts < $3
ORDER BY ts DESC
LIMIT 100;
SELECT 'REPEAT 5' AS stage;
EXPLAIN (ANALYZE, BUFFERS) EXECUTE q1(42,'2025-01-14','2025-01-15');
DEALLOCATE q1;
ROLLBACK;
