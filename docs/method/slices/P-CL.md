---
slice: P-CL
kind: process
class: risky
estimate: n/a
factor: 1.40
at: e582c49ebd7f26c3b46b222e1e922e4ace51f148
---

# P-CL — CLAUDE.md, the rules gathered in December

The architect's brief of 2026-12-23 (`Claude outputs/next/p-cl-start.md`), after #118: six rules that December's PRs followed or needed and `CLAUDE.md` did not hold, each put where its rule already lives, with no new section. The plan (`Claude outputs/next/p-cl-plan.md`) was approved with one change and two additions (`Claude outputs/next/p-cl-decisions.md`, 2026-12-23):

- rule 5 names the owner's new real data (aTimeLogger exports, the hours workbook, the mapping files, backups and CSV exports, what he types into Add time or gives Log by text), test code never opens his copies, a session that finds one in a checkout outside `fixtures/` does not read it, and no test, spec or PR copies an example from a brief or a message (addition);
- rule 4: a slice that wrote tests and code together says so and shows each new rule's test failing once with the rule broken (addition);
- Rounds opens with a two-row table: round 2 on a risky PR only after a confirmed High;
- after a review with owner findings, the author writes `pr<n>-owner-findings.md` before asking;
- for a risky PR whose fixes touch a parser, stored data, the guard or concurrency, the author writes `pr<n>-fix.diff` and gives its sha256;
- a red CI is read before it runs again, and a flaky test is reproduced and fixed;
- a plain slice's imports are checked against `plain-rules.mjs` before its first push.

None of them existed in `CLAUDE.md`; the fix diff was practice only (`P2-X3.md`, `U-5.md`, `U-8.md`, `P-PNG.md`).

The estimate is `n/a` (the brief: no estimate factor). The factor at the branch point, as `node scripts/method/slices.mjs` prints it, is 1.40: P2-LT2c-2 1.40, U-9 0.96, P2-LT1a 1.93, P2-LT2c-1 1.42, U-8 0.72. A process slice: excluded from the median.

## Heads

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 8   | 14    | 6       |

Counted on `CLAUDE.md`, as P-SP did; there is no production code. Not counted: this file.

## Method log

| Column          | Value                                                                                                                                                 |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-23                                                                                                                                            |
| Agent           | Claude Code (Opus 5.5); no subagent                                                                                                                   |
| Prompts         | 2 to the first head (the brief; the plan decisions)                                                                                                   |
| Δ lines         | 8 net (+14 −6) in `CLAUDE.md`; no production code, no tests                                                                                           |
| Accepted as-is  | n/a until the owner's review                                                                                                                          |
| Review findings | n/a (the owner reviews by hand, `/review-pr <n> deep`)                                                                                                |
| Owner time      | n/a                                                                                                                                                   |
| Wall time       | n/a                                                                                                                                                   |
| Tokens / cost   | n/a                                                                                                                                                   |
| Notes           | 2026-12-23. No plan-critic (docs only). The plan was also shown as a private page. The owner reviews and merges; the headless wrapper is not started. |
