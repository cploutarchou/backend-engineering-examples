"""Two distinct requests, one SQL condition, two independent connections."""
import sqlite3
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Barrier

with TemporaryDirectory() as tmp:
    path = Path(tmp) / "sample.db"
    db = sqlite3.connect(path)
    db.execute("CREATE TABLE wallets(id INTEGER PRIMARY KEY, cents INTEGER CHECK(cents >= 0))")
    db.execute("INSERT INTO wallets VALUES (1, 10000)")
    db.commit()

    def attempt(amount):
        assert type(amount) is int and amount > 0
        connection = sqlite3.connect(path, timeout=5)
        try:
            gate.wait(timeout=5)
            with connection:
                changed = connection.execute(
                    "UPDATE wallets SET cents = cents - ? WHERE id = ? AND cents >= ?",
                    (amount, 1, amount),
                ).rowcount
            return changed
        finally:
            connection.close()

    with ThreadPoolExecutor(max_workers=2) as pool:
        for i in range(20):
            db.execute("UPDATE wallets SET cents = 10000 WHERE id = 1")
            db.commit()
            gate = Barrier(2)
            result = sorted(pool.map(attempt, [8000, 8000]))
            remaining = db.execute("SELECT cents FROM wallets WHERE id = 1").fetchone()[0]
            assert result == [0, 1] and remaining == 2000
    print("20 rounds. Each time, one update succeeded and 2000 cents remained.")
    db.close()
