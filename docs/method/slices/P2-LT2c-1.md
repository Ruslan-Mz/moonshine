---
slice: P2-LT2c-1
kind: product
class: risky
estimate: 700
factor: 1.11
at: 1d5ab43c4c90eee82b23938c6e0b933575ed2c4a
---

# P2-LT2c-1 — The add-time window's rules

The first of LT2c's two PRs (`docs/specs/phase-2-plan.md`, LT2c; plan `Claude outputs/next/lt2c-plan.md` revision 2; decisions `Claude outputs/next/lt2c-decisions.md`). Core only: what the evening's typed rows mean, which are refused and why, which line each goes to, what the day's stored time looks like beside them, and the one command they become. Nothing in the app calls it yet: LT2c-2 builds the window on it.

- **`TypedTime`**: the Time field (`40`, `1:20`, `1h20`, `90m`, `21:40–22:20`, `2140 2220`, `-22:14`, `+40`), with an end before the start after midnight only up to 04:00.
- **`AddTimeDraft`**: the rows and their ids, made once; the default day (yesterday before 04:00); every refusal of `design/screens/add-time.md`, plus a name `TimeEntry` does not store and over 200 entries; the facts (chained, Not mapped, the mapping's, overlaps, a split at midnight); the `LogEntries` command, each entry through `TimeEntry.validated`, in the workspace's zone, read against the clock when checked.
- **`ActivityLines`**: aTimeLogger's rule for the name, else the line stored most recently for it, else Not mapped; an `ignore` rule is Not mapped with a fact; the mapping file absent, invalid or read; completion, the phone app's names first.
- **`AddTimeDay`**: the day's entries with clock times on two lanes, the gaps, the tail, the entries without clock times counted, and whether the day read.
- **`AddTimeOutcome`**: every answer of `CommandBus.run` and `undo` as one result each.
- **`TimeWeek.Detail.typed`**: the typed names on MoonShine's side (spec: the Not mapped list shows typed names too). Dropped when `main` came in: AT-b's `nativeItems` (PR #113) already lists them, so only `Item`'s redaction stays, and the test checks `nativeItems`.
- **`Redacted`**: every new type that holds a name or a time prints its type's name only.
- **Documents**: the design commit `cd9788f` first, then the architect's answers and the plan's decisions in `design/screens/add-time.md` and `design/copy.md` (draft-2; `copy.md`'s section after BK's, the cherry-pick's one conflict), `design/README.md`'s row, the spec's LT2c entry.

**Size.** The factor at `1d5ab43`, as `node scripts/method/slices.mjs` prints it, is 1.11: the median of BK 1.23, P2-LT2b 1.11, P2-ATa 1.12, R1-Yd 0.59 and U-7 0.64. LT2c is ~1585 raw × 1.11 ≈ 1759, so two PRs: this one ~700 × 1.11 ≈ 777, LT2c-2 ~885 × 1.11 ≈ 982.

**Class: risky**: it decides which rows a command will store, and how. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 880 | 881   | 1       |
| round-1           | 987 | 989   | 2       |
| round-1 decisions | 993 | 995   | 2       |

First head, against `main`: 880 net, 1.26 × the raw estimate of 700, over the factored ~777 and under the risky limit (~1050).

- `Services/AddTimeDraft.swift` 395 (planned 240): the row check, the overlap pass and the exhaustive mappings of `TimeEntryProblem` and `LogEntriesProblem` took more than planned.
- `Services/TypedTime.swift` 175 (planned 110), `Services/ActivityLines.swift` 145 (115), `Services/AddTimeDay.swift` 92 (140), `Services/AddTimeOutcome.swift` 43 (45), `Derived/TimeWeek.swift` +15 −1 (25), `Domain/Redacted.swift` 13 and `Domain/TimeLogMapping.swift` +3 (redaction 25).
- Not counted: tests (five new files and their support file, 73 test functions, and one in `TimeWeekTests.swift`), documents. No String Catalog change.

The `round-1` head, with round 1's author fixes, is 987 net, 1.41 × the estimate: `AddTimeDraft.swift` +77 (the ghost as an instant, `+N` in elapsed minutes, every end bounded by the next day's 04:00, the time resolved before other refusals, a read of another day ignored, a future day), `AddTimeDay.swift` +19 (the next morning's entries, its zone), `TimeEntry.swift` +7 (one name rule for completion), `TimeWeek.swift` +2 −1 and `TypedTime.swift` +2. Review fixes may take a PR past the limit without a split (CLAUDE.md, Pull requests).

The `round-1 decisions` head is 993 net, 1.42 × the estimate, counted from the branch point `1d5ab43`: `AddTimeDraft.swift` +6, the owner's two decisions of `Claude outputs/next/pr115-round1.md`. The ghost is the latest end so far, and the chain runs on into the next morning, its rows stored on the next day with a fact.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 7      | 13  | 2     |

Round 1, headless, on `8895809`: 29 found, 20 after merging duplicates; 11 sent to verification, all confirmed, 4 of them lowered to Low. 2.3 confirmed per 100 production lines at the first head (20 / 880).

- The two that mattered most: `+40` added minutes on the wall clock, so on a night the clock goes back it stored 100 minutes; and the chain's start was a clock time read back, which in the repeated hour started an hour early. Both fixed by holding the ghost as an instant.
- The owner's two (`Claude outputs/next/pr115-round1.md`, 2026-12-22), both fixed as recommended: after a row typed out of order, the chain starts at the latest end so far; after a row across midnight, it goes on into the next morning, up to 04:00. The new refusal past 04:00 and its Russian are accepted. No round 2: the PR is risky and round 1 had no High.

## Method log

| Column          | Value                                                            |
| --------------- | ---------------------------------------------------------------- |
| Date            | 2026-12-22                                                       |
| Agent           | Claude Code (Opus 5.5); one subagent, `plan-critic`, on the plan |
| Prompts         | 2: the start note, the plan's decisions                          |
| Δ lines         | +881 −1 production (880 net); tests and documents beside them    |
| Accepted as-is  | n/a                                                              |
| Review findings | n/a                                                              |
| Owner time      | n/a                                                              |
| Wall time       | n/a                                                              |
| Tokens / cost   | plan-critic 155,747 tokens; session n/a                          |
| Notes           | See below.                                                       |

Notes:

- **The plan critic** ran once on revision 1: "needs the owner", three owner items and ten author findings, all ten taken into revision 2 before code. The two that would have cost the owner time or data: a draft that kept the clock of its first opening, so an evening row typed later was refused as in the future; and a stale re-read after an import that could hide a stored list until the next import, which LT2c-2 guards.
- **Red first**, on assertions against stubs: 45 failing tests across the six suites; the run then stopped on an index into a stub's empty list. Green on the first full implementation, after one compile fix (typed throws through `map`).
- **Green** at the first head: Core 791 tests in 67 suites and 20 in 4; Adapters 614; the app builds (`xcbuild build`). Lint, the Core import check and the vault-write check clean.
- **CI caught a placement:** the plan put `AddTimeDay` in `Core/Derived/`, which holds only the pure derivations the owner placed there and which no risky Core file may name (`scripts/plain-rules.test.mjs`, P-GQ). `AddTimeDraft` reads it, so it moved to `Services/` before review; the line counts are unchanged.
- **The design commit's cherry-pick** met BK's new `copy.md` section at the file's end; both sections kept, BK's first.
