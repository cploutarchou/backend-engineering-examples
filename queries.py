"""Count SELECT statements and check returned rows, not timing."""
import sqlite3

db = sqlite3.connect(":memory:")
db.executescript("""
CREATE TABLE accounts(id INTEGER PRIMARY KEY, label TEXT);
CREATE TABLE trades(id INTEGER PRIMARY KEY, account_id INTEGER);
INSERT INTO accounts VALUES (1, 'A'), (2, 'B');
""")
db.executemany("INSERT INTO trades VALUES (?, ?)", [(i, i % 3) for i in range(1, 51)])
statements = []
db.set_trace_callback(statements.append)


def repeated():
    result = []
    for trade, account in db.execute("SELECT id, account_id FROM trades ORDER BY id"):
        row = db.execute("SELECT label FROM accounts WHERE id = ?", (account,)).fetchone()
        result.append((trade, row[0] if row else None))
    return result


def joined():
    return db.execute("""
        SELECT t.id, a.label
        FROM trades AS t
        LEFT JOIN accounts AS a ON a.id = t.account_id
        ORDER BY t.id
    """).fetchall()


def run(query):
    statements.clear()
    rows = query()
    return rows, sum(s.lstrip().upper().startswith("SELECT") for s in statements)


before, first = run(repeated)
after, second = run(joined)
assert before == after and len(after) == 50
assert (first, second) == (51, 1)
assert sum(label is None for _, label in after) == 16
print("SELECT statements:", first, "then", second)
print("Same 50 rows, including 16 without a matching account")
db.close()
