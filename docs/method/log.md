# Method log

**Frozen on 2026-12-01 (P-ML, owner):** the month files below are history and get no new rows. From P-ML on, each pull request adds its own file in [`slices/`](slices/), named in its body (`Slice: <id>`), and edits no other except through a correction ("Slice files", below). `node scripts/method/slices.mjs --log` prints the rows as one table, on demand; nothing generated is committed.

One row per PR. Honest numbers only; `n/a` when unknown. The log feeds `METHOD.md` (written after phase 4 from real data only — small sample stated explicitly).

**For an outside reader**

- A row is one pull request: what was built, by which agents, how big it was, what review found and what it cost. Since P-ML the row is the PR's slice file, added by the PR and completed during its review rounds (its Heads, Review and method-log cells); once the PR has merged, its file changes only through a correction (below). An agent session without a PR has no row of its own: its notes go into the Notes cell of the next PR's slice file, with the session's date (owner, 2026-12-01, PR #86 round 1); the month files stay frozen. Before P-ML a row was appended to a month's table, which Prettier re-padded, so a diff of a month file can show more lines than changed.
- **Plain** and **risky** are the two classes of slice. A risky slice reads data from outside the repository, changes what is stored, adds a command, starts a process, or touches concurrency, permissions or the assistant; it has a lower size limit and always waits for the owner's OK on its plan. The rule and the limits are in [`CLAUDE.md`](../../CLAUDE.md), rule 2.
- **Size factor:** plans estimate production lines; the estimate is multiplied by the measured ratio of actual to estimated lines over recent product-code slices (guard and process slices excluded) before it is checked against the limit. How it is measured is in [`forecast.md`](forecast.md); its current value is what `node scripts/method/slices.mjs` prints (since P-ML). Each slice file's `## Review` section records the confirmed findings per round, and `--forecast` prints them per 100 production lines.
- **Review rounds:** every PR gets a full review in a fresh session; another round runs only after a confirmed High finding, or on a plain PR after a round that counted an owner finding (P-AM2), at most three rounds (`CLAUDE.md` → "Pull requests").
- **Guard tests that need `ps`** (owner, 2026-11-23): an author session runs the script tests only inside the sandbox, never outside it, where `ps` is denied and the tests that read start times and process trees skip themselves. CI runs them on Linux, where `ps` works (`.github/workflows/ci.yml`, job `docs`, the guard step). The row reports, from that step's log on the PR's head, how many of those tests ran and that none was skipped; the expected number is what the sandbox run skips. If CI skips any of them, the row says so and CI is fixed. When the log is too large to read in a session, the row says "not measured (the log is too large to read in a session)": `gh` is never run with a redirect or a pipe (`CLAUDE.md` → Commands; owner, 2026-12-01).
- `n/a` means the number was not measured. Real data never appears here: only counts, timings and shapes.

**Columns**

- **Date** — the day the row was written, `YYYY-MM-DD`
- **Slice** — phase + slice id (P0, P1-S1, P1-S2…); in a slice file, the file itself
- **Agent** — model / tool (e.g. Claude Code + model name, subagent type)
- **Prompts** — number of owner prompts in the session
- **Δ lines** — changed lines excluding fixtures
- **Accepted as-is** — yes / partly / no
- **Review findings** — classes of issues caught by the owner (e.g. `privacy`, `wrong-API`, `over-abstraction`, `tone`, `test-gap`, `hallucinated-property`)
- **Owner time** — minutes spent directing + reviewing
- **Wall time** — minutes from first prompt to merge
- **Tokens / cost** — if available from `/cost` or usage
- **Notes** — what the other columns do not hold: the plan, its critic, red and green, the measures

**Review rules** (owner)

- One review rule for every PR, docs-only included: see `CLAUDE.md` → "Pull requests" (2026-10-03, PR #8).

**Months**

One file per month, one table each, until P-ML (frozen):

- [September 2026](log/2026-09.md)
- [October 2026](log/2026-10.md)
- [November 2026](log/2026-11.md)

**Slice files** (P-ML, owner 2026-12-01)

One file per pull request, `docs/method/slices/<slice id>.md`, at most 64 KiB. The id is a file name: capital letter first, then letters and digits in parts joined by `-`, with `+` joining two adjacent slices (`P1-S4-4c-3+4e`); `CLAUDE`, `AGENTS`, `README` and `INDEX`, in any letter case, are not ids (PR #86 round 1). `node scripts/method/slices.mjs --check` checks every file, and CI's job `method` checks that a pull request adds exactly its own, new file, the one its body names, and changes no other.

- **A correction** (owner, 2026-12-01, PR #86 round 1): a PR body may carry one line `Corrects: <id>[, <id>…]`. Then the job `method` allows edits, never deletions or renames, to the named merged slice files, and to them only. A corrected file keeps the commit that added it, so its place in the window does not move. A PR that changes a slice file it did not add is risky (`scripts/guard/plain-rules.mjs`), so the owner sees and merges every correction. A format migration is a process PR whose `Corrects:` line names every file.
- **What `gh-post merge` checks** (owner, 2026-12-01, PR #86 round 1): for a plain PR, the slice file its body names, at the head, parses, has one `## Review` row for each review round posted with this repository's marker, and a `## Heads` row for the last reviewed head or a later one (round 1 reviews `first`, round n reviews `round-<n-1>` or its `decisions` head); otherwise it refuses, naming the kind of problem only. A risky PR is the owner's to merge, and the architect checks these two parts when he reads its fix diff.

- **Front matter**, one `key: value` per line:
  - `slice`: the id, the file's name without `.md`;
  - `kind`: `product`, `process` or `docs`, which must agree with the id (the rule of `forecast.md`, "Product-code slices only": `P-`, `H` and a digit, `PUB`, `AM`, `CHORE-` and `SMALL-PR-`, each with or without a phase prefix such as `P1-` (`P1-H1d`, `P1-P-ML`), are process; `DOCS-` is docs; everything else is product);
  - `class`: `plain` or `risky`;
  - `estimate`: the plan's production lines, a whole number from 1 to 100000, or `n/a` for a docs slice and for a process slice whose review was its plan;
  - `factor`: the factor the script printed at the branch point, with two places; `n/a` for a docs slice, and only there;
  - `at`: the branch point's commit, 40 hex digits, so the factor can be derived again (`node scripts/method/slices.mjs --at <commit>`). The script checks that it is a commit on the history before the file's add, and the job `method` that it is on the PR's history; the factor itself is not compared (owner, 2026-12-01);
  - `measure`: optional, `net` (the default) or `added`. `added` needs `measure_by: owner YYYY-MM-DD`: the owner decides it per slice, for a slice that mostly replaces code (S4-3b-3), never the author alone. A product slice measured net must have Net above 0.
- **`## Heads`**, for product and process slices: one table `| Head | Net | Added | Removed |`, four cells a row, one row per counted head, in order: `first` (the head that went to review), `round-<n>` (the head after round n's fixes), `round-<n> decisions` (after the owner's decisions of round n) and `final`. Net is Added − Removed. The last row is the actual: the ratio is its Net (or Added) over the estimate, to two places. What each head's lines were goes in prose under the table. Only a section's first table counts.
- **`## Review`**, for every pull request that had a review: one table `| Round | Mode | High | Medium | Low | Owner |`, six cells a row, one row per round from 1, with the confirmed findings. High, Medium and Low count every confirmed finding by its severity; Owner counts those of them whose decision was the owner's, so it is never more than their sum. Confirmed findings per 100 production lines are round 1's High + Medium + Low over the first head.
- **`## Method log`**: one table `| Column | Value |` with the ten columns above other than Slice, in their order: Date (`YYYY-MM-DD`), Agent, Prompts, Δ lines, Accepted as-is, Review findings, Owner time, Wall time, Tokens / cost, Notes; the slice is the file.
