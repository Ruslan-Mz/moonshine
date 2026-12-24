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

Six were new; the Rounds table restates the round rule already in `CLAUDE.md` (its round-N+1 paragraph). The fix diff was practice only (`P2-X3.md`, `U-5.md`, `U-8.md`, `P-PNG.md`).

Round 1 (hand review, `deep`, 2026-12-24) counted four owner findings, all `fix` (`Claude outputs/next/pr122-round1.md`): rule 4 says writing tests and code together breaks it and the owner decides whether it stands; `.gitignore` ignores the owner's file kinds outside `fixtures/` and the local-sandbox line says not reading a copy is conduct; rule 5's ban covers a page a session publishes and the example rule plans and pages; a P-CL entry in `docs/specs/phase-1-see.md`. The author's: the owner-findings file and the fix diff are named per round, the diff from the last reviewed head; and three Lows.

The estimate is `n/a` (the brief: no estimate factor). The factor at the branch point, as `node scripts/method/slices.mjs` prints it, is 1.40: P2-LT2c-2 1.40, U-9 0.96, P2-LT1a 1.93, P2-LT2c-1 1.42, U-8 0.72. A process slice: excluded from the median.

## Heads

| Head    | Net | Added | Removed |
| ------- | --- | ----- | ------- |
| first   | 8   | 14    | 6       |
| round-1 | 31  | 38    | 7       |

Counted on `CLAUDE.md`, `.gitignore` and the spec entry from round-1 (as P-SP did, on the text that changes); there is no production code. Not counted: this file.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 3      | 1   | 3     |

Round 1 reviewed `d972123` by hand. Confirmed: rule 4's status (Medium, owner, fix), the owner's files neither ignored nor denied (Medium, owner, fix), the owner-findings and fix-diff names per round (Medium, author, fixed), the privacy scope of pages (lowered to Low, owner, fix). Four more Lows were not verified and were fixed as well: the spec entry (owner, fix), the fixtures' names, the Rounds claim and the #83 date (author).

## Method log

| Column          | Value                                                                                                                                                 |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-23                                                                                                                                            |
| Agent           | Claude Code (Opus 5.5); no subagent                                                                                                                   |
| Prompts         | 2 to the first head (the brief; the plan decisions), 1 more for the rule 5 wording, 1 for round 1                                                     |
| Δ lines         | 31 net (+38 −7) at r1: `CLAUDE.md` +15 −7, `.gitignore` +16, the spec +7; no production code, no tests                                                |
| Accepted as-is  | n/a until the owner's review                                                                                                                          |
| Review findings | round 1 (hand, `deep`): 0 High, 3 Medium, 5 Low; 4 owner (all fix), 4 author; see Review                                                              |
| Owner time      | n/a                                                                                                                                                   |
| Wall time       | n/a                                                                                                                                                   |
| Tokens / cost   | n/a                                                                                                                                                   |
| Notes           | 2026-12-23. No plan-critic (docs only). The plan was also shown as a private page. The owner reviews and merges; the headless wrapper is not started. |
