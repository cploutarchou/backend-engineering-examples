# Backend engineering examples

A set of small experiments from [my engineering blog](https://christosploutarchou.com/blog). Start with a question, run one file, and compare the result. All data is made up. Use an empty test database for the SQL files.

[Download the examples as a ZIP](https://github.com/cploutarchou/backend-engineering-examples/archive/refs/heads/master.zip)

## Try the PostgreSQL tests

I used PostgreSQL 18.7 and 310,000 made-up trades. Each file sets up its own data. You can run either one first.

- [Three trading reports](trades-index-test.sql) — I added an index for a daily report. It also changed how PostgreSQL found the latest 100 trades for one account. Look for `Rows Removed by Filter` in the last plan for that account.
- [An account with five trades](quiet-account.sql) — I kept the same five trades on January 14 and changed how often the account traded on other days. When the account was busy on other days, PostgreSQL checked all 10,000 trades for January 14 and skipped 9,995. When it had only five trades all month, PostgreSQL used the account and time index to find them in order.

[Read the full test and see the plans](https://christosploutarchou.com/blog/sql-indexing-strategy-fintech). Your database may choose a different plan.

From this folder, use a new local database that you can throw away. Change `test_db` if you already have a database with that name.

```sh
createdb test_db
psql -X -v ON_ERROR_STOP=1 -d test_db -f trades-index-test.sql
psql -X -v ON_ERROR_STOP=1 -d test_db -f quiet-account.sql
```

Leave autocommit on so `VACUUM` can run. The first file leaves the `trade_index_demo` schema in place so you can look around. Run it only once per fresh database. The second file rolls back each case.

## Try the Python and Go examples

Use Python 3.11 or newer with SQLite 3.24+ and the default transaction settings, or Go 1.24+. No external packages are required. Run the commands from this directory. Keep Python assertions enabled.

| Question | Run or open | What to check |
| --- | --- | --- |
| What if a payment confirmation arrives twice? | [`python3 payment.py`](payment.py) | A failure before commit leaves zero rows. A retry after commit leaves one credit for 12,500 cents. A changed amount raises a review. |
| Why does a report need 51 queries? | [`python3 queries.py`](queries.py) | Both versions return the same 50 rows, including 16 missing account matches. The join runs one SELECT. |
| Can two $80 requests spend the same $100? | [`python3 balance.py`](balance.py) | Two connections compete in each of 20 rounds. One update succeeds and $20 remains. |
| How much data does an assistant need? | [`python3 report.py`](report.py) | The blue team gets one count. The function rejects three unexpected requests. |
| What if a Go worker loses its reader? | [`go run worker.go`](worker.go) | Look for `delivered`, then `canceled`. Try `go run -race worker.go` with a supported Go toolchain. |
| Who checks the day boundary? | [Open the review exercise](review.md) | Compare both days by trade ID and total. |

## How to read the results

The Python examples use in-memory SQLite except for the two-connection test, which creates and cleans up a temporary database. SQLite serializes writes. Repeat the concurrency test on your own database engine before relying on its behavior. Fewer queries alone do not prove an API got faster.

These are teaching examples. Payment verification, authorization, reconciliation, and durable audit records belong in the surrounding application. A canceled worker needs a caller that actually signals cancellation.

## More examples

- [Retrying a Python ETL import](https://christosploutarchou.com/blog/building-data-pipelines-python)
- [PostgreSQL indexes for three trading reports](https://christosploutarchou.com/blog/sql-indexing-strategy-fintech)
- [GoPulse](https://github.com/cploutarchou/gopulse) for inspecting instrumented goroutines and channels
