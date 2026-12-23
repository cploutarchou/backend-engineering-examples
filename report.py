"""One report, one server-side account scope. No model or credentials needed."""
import sqlite3

db = sqlite3.connect(":memory:")
db.execute("CREATE TABLE jobs(team TEXT, day TEXT, state TEXT)")
db.executemany("INSERT INTO jobs VALUES (?, ?, ?)", [
    ("blue", "2026-10-01", "failed"),
    ("blue", "2026-10-01", "done"),
    ("red", "2026-10-01", "failed"),
    ("red", "2026-10-01", "failed"),
])


def make_reporter(team):
    # The host application supplies this scope from the signed-in session.
    def report(request):
        if request != {"report": "failed_jobs", "day": "2026-10-01"}:
            raise ValueError("Unsupported request")
        count = db.execute(
            "SELECT COUNT(*) FROM jobs WHERE team = ? AND day = ? AND state = 'failed'",
            (team, request["day"]),
        ).fetchone()[0]
        return {"failed_jobs": count}
    return report


blue = make_reporter("blue")
valid = {"report": "failed_jobs", "day": "2026-10-01"}
assert blue(valid) == {"failed_jobs": 1}
assert make_reporter("red")(valid) == {"failed_jobs": 2}
print(blue(valid))
for other in [dict(valid, team="red"), dict(valid, report="job_details"), {}]:
    try:
        blue(other)
    except ValueError:
        continue
    raise AssertionError("Unexpected input was accepted")
print("3 unsupported requests rejected")
db.close()
