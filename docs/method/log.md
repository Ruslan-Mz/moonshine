# Method log

**Frozen on 2026-12-01 (P-ML, owner):** the month files below are history and get no new rows. From P-ML on, each pull request adds its own file in [`slices/`](slices/), named in its body (`Slice: <id>`), and edits no other ("Slice files", below). `node scripts/method/slices.mjs --log` prints the rows as one table, on demand; nothing generated is committed.

One row per PR / agent session. Honest numbers only; `n/a` when unknown. The log feeds `METHOD.md` (written after phase 4 from real data only — small sample stated explicitly).

**For an outside reader**

- A row is one pull request (or one agent session without a PR): what was built, by which agents, how big it was, what review found and what it cost. Since P-ML the row is the PR's slice file, added by the PR and completed during its review rounds (its Heads, Review and method-log cells); once the PR has merged, its file is not rewritten, and a later correction goes into a later PR's file. Before P-ML a row was appended to a month's table, which Prettier re-padded, so a diff of a month file can show more lines than changed.
- **Plain** and **risky** are the two classes of slice. A risky slice reads data from outside the repository, changes what is stored, adds a command, starts a process, or touches concurrency, permissions or the assistant; it has a lower size limit and always waits for the owner's OK on its plan. The rule and the limits are in [`CLAUDE.md`](../../CLAUDE.md), rule 2.
- **Size factor:** plans estimate production lines; the estimate is multiplied by the measured ratio of actual to estimated lines over recent product-code slices (guard and process slices excluded) before it is checked against the limit. How it is measured is in [`forecast.md`](forecast.md); its current value is what `node scripts/method/slices.mjs` prints (since P-ML). Each slice file's `## Review` section records the confirmed findings per round, and `--forecast` prints them per 100 production lines.
- **Review rounds:** every PR gets a full review in a fresh session; another round runs only after a confirmed High finding, or on a plain PR after a round that counted an owner finding (P-AM2), at most three rounds (`CLAUDE.md` → "Pull requests").
- **Guard tests that need `ps`** (owner, 2026-11-23): an author session runs the script tests only inside the sandbox, never outside it, where `ps` is denied and the tests that read start times and process trees skip themselves. CI runs them on Linux, where `ps` works (`.github/workflows/ci.yml`, job `docs`, the guard step). The row reports, from that step's log on the PR's head, how many of those tests ran and that none was skipped; the expected number is what the sandbox run skips. If CI skips any of them, the row says so and CI is fixed.
- `n/a` means the number was not measured. Real data never appears here: only counts, timings and shapes.

**Columns**

- **Slice** — phase + slice id (P0, P1-S1, P1-S2…)
- **Agent** — model / tool (e.g. Claude Code + model name, subagent type)
- **Prompts** — number of owner prompts in the session
- **Δ lines** — changed lines excluding fixtures
- **Accepted as-is** — yes / partly / no
- **Review findings** — classes of issues caught by the owner (e.g. `privacy`, `wrong-API`, `over-abstraction`, `tone`, `test-gap`, `hallucinated-property`)
- **Owner time** — minutes spent directing + reviewing
- **Wall time** — minutes from first prompt to merge
- **Tokens / cost** — if available from `/cost` or usage

**Review rules** (owner)

- One review rule for every PR, docs-only included: see `CLAUDE.md` → "Pull requests" (2026-10-03, PR #8).

**Months**

One file per month, one table each, until P-ML (frozen):

- [September 2026](log/2026-09.md)
- [October 2026](log/2026-10.md)
- [November 2026](log/2026-11.md)

**Slice files** (P-ML, owner 2026-12-01)

One file per pull request, `docs/method/slices/<slice id>.md`. The id is a file name: capital letter first, then letters and digits in parts joined by `-`, with `+` joining two adjacent slices (`P1-S4-4c-3+4e`). `node scripts/method/slices.mjs --check` checks every file, and CI's job `method` checks that a pull request adds exactly its own, new file, the one its body names, and changes no other.

- **Front matter**, one `key: value` per line:
  - `slice`: the id, the file's name without `.md`;
  - `kind`: `product`, `process` or `docs`, which must agree with the id (the rule of `forecast.md`, "Product-code slices only": `P-`, `H` and a digit, `PUB`, `AM`, `CHORE-` and `SMALL-PR-`, with or without a phase prefix such as `P1-`, are process; `DOCS-` is docs; everything else is product);
  - `class`: `plain` or `risky`;
  - `estimate`: the plan's production lines, a whole number from 1 to 100000, or `n/a` for a docs slice and for a process slice whose review was its plan;
  - `factor`: the factor the script printed at the branch point, with two places, or `n/a` for a docs slice;
  - `at`: the branch point's commit, 40 hex digits, so the factor can be derived again (`node scripts/method/slices.mjs --at <commit>`);
  - `measure`: optional, `net` (the default) or `added`. `added` needs `measure_by: owner YYYY-MM-DD`: the owner decides it per slice, for a slice that mostly replaces code (S4-3b-3), never the author alone. A product slice measured net must have Net above 0.
- **`## Heads`**, for product and process slices: one table `| Head | Net | Added | Removed |`, one row per counted head, oldest first, the first being the head that went to review (`first`, `round-1`, `round-1 decisions`, `final`). Net is Added − Removed. The last row is the actual: the ratio is its Net (or Added) over the estimate, to two places. What each head's lines were goes in prose under the table.
- **`## Review`**, for every pull request that had a review: one table `| Round | Mode | High | Medium | Low | Owner |`, one row per round from 1, with the confirmed findings. Confirmed findings per 100 production lines are round 1's over the first head.
- **`## Method log`**: one table `| Column | Value |` with the columns above, in their order, from Agent to Notes, with Date first (`YYYY-MM-DD`); the slice is the file.
