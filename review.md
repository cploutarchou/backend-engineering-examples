# Reviewing a report change

**Example.** A daily report that runs in UTC counts a trade at midnight twice. Two reports use an inclusive end time. Use synthetic data for this review.

## Before the change

- [ ] Name the person responsible for the report and the reviewer.
- [ ] Write the rule in one sentence. A trade at midnight belongs to the new day.
- [ ] Agree on the clock, time zone, currency, and the set of trade IDs in scope.
- [ ] Check the export, dashboard, and any scheduled jobs that reuse the filter.

## Example to review together

| Trade | Timestamp (UTC) | Amount | Expected day |
| --- | --- | ---: | --- |
| A | Jan 8, 23:59:59 | $40 | Jan 8 |
| B | Jan 9, 00:00:00 | $60 | Jan 9 |
| C | Jan 9, 00:00:01 | $25 | Jan 9 |

Use `ts >= start AND ts < end`. The two days should show $40 and $85. Check the IDs too. Each must appear once across the two reports. The sum alone can hide a missing row if another trade has the same value.

## Release decision

- [ ] Compare both days side by side with the source records.
- [ ] Record who can stop the rollout, what counts as a mismatch, and how to restore the previous version.
- [ ] Decide separately how to correct any reports that people already received.
- [ ] Save the test with the change and have another engineer explain the expected outcome.
