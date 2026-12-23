"""One fixed provider, merchant, completed capture, and currency. No real money."""
import sqlite3

db = sqlite3.connect(":memory:")
db.execute("CREATE TABLE credits (capture TEXT PRIMARY KEY NOT NULL, cents INTEGER NOT NULL)")


def record(capture, cents, *, fail=False):
    # This function receives an already verified, matched, final capture.
    if not capture or type(cents) is not int or cents <= 0:
        raise ValueError("Invalid capture")
    with db:
        inserted = db.execute(
            "INSERT INTO credits VALUES (?, ?) ON CONFLICT(capture) DO NOTHING",
            (capture, cents),
        ).rowcount
        saved = db.execute(
            "SELECT cents FROM credits WHERE capture = ?", (capture,)
        ).fetchone()[0]
        if saved != cents:
            raise ValueError("Amount changed")
        if fail:
            raise RuntimeError("Simulated interruption before commit")
    return "recorded" if inserted else "already recorded"


def total():
    return db.execute("SELECT COUNT(*), COALESCE(SUM(cents), 0) FROM credits").fetchone()


try:
    record("cap-7", 12500, fail=True)
except RuntimeError:
    assert total() == (0, 0)
print("Before commit:", total())
print("First delivery:", record("cap-7", 12500))
# Simulate a lost acknowledgment after commit.
print("Redelivery:", record("cap-7", 12500))
try:
    record("cap-7", 12600)
except ValueError as exc:
    print("Review:", exc)
else:
    raise AssertionError("Changed amounts must be reviewed")
assert total() == (1, 12500)
print("Rows and cents:", total())
db.close()
