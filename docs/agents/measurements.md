# Measurements

A reader who doubts a number must be able to find its runs and repeat them. The standard is [How small can a heartbeat be?](https://oops.weship.work/blog/how-small-can-a-heartbeat-be).

1. Write the question and the expected answer before the run.
2. Prove first that both drivers did the same work: the test app's log is equal.
3. Keep every run in a CSV file, also the failed and slow ones.
4. Mix the order of the two drivers at random in each round.
5. Measure on a quiet machine and record the load at the start and the end. A run while agents build is a quick look, and its number stays out of every document.
6. Record the machine, the system, the exact versions, the commit and the command.
7. Show the count, the median, the 95th percentile and the 95% interval of the median. Name a winner only when the intervals do not overlap.
8. Give a result that Cua Driver wins the same room as one that it loses.

Each question has one folder, `docs/measurements/<date>-<name>/`, with `README.md`, `runs.csv` and `setup.json`. The script stays with the tests. Numbers from Cua Driver before 0.85 are void.

A commit hash in a document or in a `result.json` under `tests/vm/` that this repository does not hold names a commit from before the repository became public. That history is not published.
