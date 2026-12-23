---
slice: P2-LT2c-3
kind: product
class: risky
estimate: 55
factor: 1.40
at: e582c49ebd7f26c3b46b222e1e922e4ace51f148
---

# P2-LT2c-3 — The night in one list

The third of LT2c's PRs (`docs/specs/phase-2-plan.md`, LT2c-3; the architect's brief and the plan's decisions, kept outside the repository with the plans). The evening, the sleep and the first of the morning typed as one list.

- **A Sleep row may end the next day up to 12:00**, its end before its start crossing midnight up to the same bound. Every other row keeps 04:00. The subject decides, never the name.
- **Below a night** (a Sleep row that ends after the chosen day), every row may end up to 12:00. The chain goes on from the sleep's end, and a plain from–to starting before 12:00 is the next morning (owner, 2026-12-23). A nap that ends the same day changes nothing.
- **Refusals:** past 12:00 is `endsAfterNoon(sleep:)`, with the two approved sentences in EN and RU. An end before a next-morning start is `endBeforeStart`.
- **The parser's bound** is a required parameter of `TypedTime.parse`, so a call site missed at the merge with LT1b (#120), which moves the span resolution into `TypedTime`, fails to compile instead of falling back to 04:00.
- **Overlaps** read the next day's stored entries up to 12:00.
- **Documents:** `design/screens/add-time.md` § Fields and § Confirm, undo, refusals, and `design/copy.md`, where Add time's RU column and field names become «Активность» (owner, 2026-12-23; the catalog has had it since #118). The spec's LT2c-3 entry is ticked.

**Size.** The factor at `e582c49`, as `node scripts/method/slices.mjs` prints it, is 1.40: the median of P2-LT2c-2 1.40, U-9 0.96, P2-LT1a 1.93, P2-LT2c-1 1.42 and U-8 0.72. The estimate was ~55 raw × 1.40 ≈ 77 (plan revision 2; revision 1 said ~40 before the critic's findings and the plain-range decision).

**Class: risky**: it changes which rows a command stores, and on which day. Reviewed `deep`; the owner merges.

## Heads

| Head    | Net | Added | Removed |
| ------- | --- | ----- | ------- |
| first   | 40  | 69    | 29      |
| round-1 | 45  | 83    | 38      |

First head, against `e582c49`: 40 net, 0.73 × the raw estimate of 55.

- `Services/AddTimeDraft.swift` +45 −16: the night flag, the bound per row, the next-morning start of a plain range, the refusals.
- `Services/TypedTime.swift` +16 −10, `Services/AddTimeDay.swift` +4 −3, `Week/AddTimeWords.swift` +4.
- **String Catalog**, counted apart (owner, 2026-10-20): `Localizable.xcstrings` +32, two keys, written by a script in the session scratchpad that inserts them at their sorted places and leaves every other key as it was.
- Not counted: tests (`AddTimeDraftTests.swift` +120, seven tests; `TypedTimeTests.swift` +16 −3; `AddTimeDayTests.swift` +7 −4), documents.

The `round-1` head, with round 1's author fixes, is 45 net. Against the reviewed head `8098951`: `AddTimeDraft.swift` +14 −9 (no length for a next-morning range the wrong way round; the chain fact from the ghost's own instant). Tests: `AddTimeDraftTests.swift` +41 −2 (the 12:00 cut, a sleep ending at midnight, both sentences on both paths), `AddTimeModelTests.swift` +7.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 4      | 8   | 3     |

Round 1, headless, on `8098951`: 15 found, 14 after merging one duplicate; 7 Medium sent to verification, 5 confirmed (one down to Low), 2 refuted. 30 kept per 100 production lines at the first head (12 / 40): a small diff, and most of them tests and documents.

- The ones that mattered most: a refused next-morning range the wrong way round kept a 23 h length in the row and the total; the 12:00 cut and the sleep ending at midnight had no test.
- The owner's three: a Sleep row typed as a plain range after midnight starts no night; a minutes-only row below a night stays on the chosen day; the next day's unread rows.

## Method log

| Column          | Value                                                               |
| --------------- | ------------------------------------------------------------------- |
| Date            | 2026-12-23                                                          |
| Agent           | Claude Code (Opus 5.5); plan-critic once (146,648 tokens)           |
| Prompts         | 2: the start, the plan's decisions                                  |
| Δ lines         | +69 −29 production (40 net); catalog, tests and documents beside it |
| Accepted as-is  | n/a                                                                 |
| Review findings | n/a                                                                 |
| Owner time      | n/a                                                                 |
| Wall time       | n/a                                                                 |
| Tokens / cost   | plan-critic 146,648 tokens; the session's cost n/a                  |
| Notes           | See below.                                                          |

Notes:

- **Red first:** with the night forced off in the draft, the six night tests failed on their assertions (20 issues). The test that other rows keep 04:00 passed, as it should. Green with the rule back; all 920 Core tests pass.
- **The critic** ran once, on revision 1. It found that a Sleep `-12:30` would be refused in the parser before the Sleep rule, that the bound leaked to every row below a nap, the silent default on the parser's bound, the brief's example numbers in the tests, the read state for the next day, and stale 04:00 comments. All but the read state are taken in. The brief's numbers were replaced everywhere by the decisions file's invented night.
- **Declined:** counting the next day's unread rows in the read note. The note speaks of the chosen day's count, and the read state feeds the context the check reads, so it can't follow which rows reach the next day. The gap dates from LT2c-1, which already stored the part of a row after midnight; it is noted for LT2c-4, where the strip shows read state.
- **Not changed:** the RU of "no activity" still says «нет занятия» (`add-time.md`, catalog). The plan asked; the decisions left it, so it stays for the owner.
