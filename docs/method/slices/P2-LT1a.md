---
slice: P2-LT1a
kind: product
class: risky
estimate: 455
factor: 1.11
at: 3358f43b73db93e2f23c1e9d5f93c4439ca34dc4
---

# P2-LT1a — Log by text: the extraction, spans, readers and wall time

The first of LT1's two PRs (`docs/specs/phase-2-plan.md`, LT1; plan `Claude outputs/next/lt1-plan.md` revision 2; decisions `Claude outputs/next/lt1-decisions.md`). Core only: what the model's reply may say, where each of its spans is in the owner's text, what code reads in each span, and where a spoken clock time falls on the wall clock. Nothing calls it yet: LT1b builds the reading on it, LT3 the model call, LT4 the window.

- **`TextExtraction`**: the reply as data: activities (name, «потом», a part of the day, start, end, length, one to three candidate keys), wakes, beds and a day, each value a span with the model's reading beside it; its JSON schema, which LT3 sends. Only the reply's shape refuses it; a value out of range blocks its own row; no refusal carries a word of the reply.
- **`TextSpans`**: every span located in the owner's text on word boundaries, an item's spans as a set, offsets counting the text as given (decomposed letters included); an item found before the one said before it is out of order.
- **`SpokenReaders`**: code's fixed table, RU and EN: clock times (a marker, an open half for an hour 1–12 said without one), lengths, parts of the day, days (words and written dates; no weekday names); `ReadValue`, which says whether code and the model agree, and never lets the model pick the half of the day.
- **`WallTime`**: a clock time on a day, and the instant nearest a chain's end, inclusive, forward only across a wake.
- **Documents**: the spec's order (LT1 beside LT2c), LT1's entry with the decisions of 2026-12-22, Q23 amended, open question 40 for LT3.

**Size.** The factor at `3358f43`, as `node scripts/method/slices.mjs` prints it, is 1.11: the median of P2-LT2c-1 1.42, U-8 0.72, P2-ATb 1.01, BK 1.23 and P2-LT2b 1.11. LT1 is ~990 raw × 1.11 ≈ 1099, two PRs by the dependency on #115 (decisions): this one ~455 × 1.11 ≈ 505, LT1b ~535 × 1.11 ≈ 594.

**Class: risky**: the assistant, and it parses data from outside the repository (the model's reply). Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 762 | 762   | 0       |
| round-1           | 834 | 834   | 0       |
| round-1 decisions | 878 | 878   | 0       |

First head, against `main`: 762 net, 1.67 × the raw estimate of 455, over the factored ~505 and under the risky limit (~1050).

- `Services/SpokenReaders.swift` 343 (planned 185): the word tables alone are 75 lines (markers, units, number words, phrases, parts, months in both languages and their case forms), and the tokenizer 34.
- `Services/TextExtraction.swift` 265 (planned 125): the JSON schema is 21 lines, and the strict decoding (every object's keys, every string's bounds, a model value out of range kept per row) took twice the estimate.
- `Services/TextSpans.swift` 122 (planned 90), `Services/WallTime.swift` 32 (planned 55).
- Not counted: tests (four new files, 45 test functions), documents. No String Catalog change.

The `round-1` head, with round 1's author fixes, is 834 net, 1.83 × the estimate:

- `TextExtraction.swift` +29: the schema without `maxItems`, its bounds stated beside it; a byte limit; candidates counted before they are read; a length the model gives as no whole number, out of range for its row; a day with a sign refused; `ModelValue` redacted.
- `TextSpans.swift` +21: no word boundary inside a time or a date.
- `WallTime.swift` +14: a skipped time is not the same time a day later.
- `SpokenReaders.swift` +8: a marker after an hour word; «часа два» not read as 62 minutes; the markers' words as parts of the day.

The `round-1 decisions` head, with the owner's three decisions of round 1, is 878 net, 1.93 × the estimate:

- `SpokenReaders.swift` +38: a time only the model read is open whatever its hour (S1); `полночь`, `полдень`, `midnight` and `noon` in code's table, said exactly and never open (S1); the wake and bed words, a fixed RU/EN table (S2).
- `TextExtraction.swift` +6: a wake or bed carries the span of its word, required by the schema and by `decode` (S2).
- S4 changes the spec only; LT1b builds the rule.

Review fixes may take a PR past the limit without a split (CLAUDE.md, Pull requests); this one stays under it.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 9      | 15  | 3     |

Round 1, headless, on `de87f2f`: 31 found, 24 after merging duplicates; the 12 of Medium or higher verified, all confirmed, 3 of them lowered to Low. 3.1 confirmed per 100 production lines at the first head (24 / 762).

- The one that would have cost every request: the schema's `maxItems`, which Anthropic's structured outputs refuse with a 400, checked by the reviewer against the documentation. LT3 would have found it on its first call.
- The owner's three, all `fix` (decisions file of round 1): S1, a time only the model read keeps no half of its own, and midnight and noon join code's table; S4, an open first clock time takes the latest half not after now, or the later half on a day the text gives, marked as assumed (spec only); S2, a wake or bed is checked against its word. S1 and S4 went beyond the author's recommendation: every model-only clock opens, 20:00 included, and the given day is covered too.

## Method log

| Column          | Value                                                                                                          |
| --------------- | -------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-22                                                                                                     |
| Agent           | Claude Code (Opus 5.5); one subagent, `plan-critic`, on the plan                                               |
| Prompts         | 5: the start note, the plan's decisions, "#115 is merged", the owner findings written out, round 1's decisions |
| Δ lines         | +762 −0 production (762 net); tests and documents beside them                                                  |
| Accepted as-is  | n/a                                                                                                            |
| Review findings | n/a                                                                                                            |
| Owner time      | n/a                                                                                                            |
| Wall time       | n/a                                                                                                            |
| Tokens / cost   | plan-critic 179,997 tokens; session n/a                                                                        |
| Notes           | See below.                                                                                                     |

Notes:

- **The plan critic** ran once on revision 1: "needs the owner", four owner items and ten author findings, all ten taken into revision 2 before code. It overturned one of the plan's own proposals: a bed derived from the Sleep row would have been stored as dictated and, as the most recently confirmed, beaten a bed the owner said (spec, LT2b's decisions of 2026-12-21 and `DayBoundaries.resolve`). The owner decided a bed only when said.
- **The owner's decisions** went beyond both options on two questions: a single model candidate is stored with a visible mark rather than blocking or falling to Not mapped, since a night has five or six rows and spoken verbs rarely equal a stored name; and written dates are read by code, since he will paste dated notes of past nights.
- **Red first**, on assertions against stubs: 45 tests in 4 suites, 173 issues. Green after one compile fix (a generic parameter not inferred through a multi-statement closure).
- **Green** at the first head: Core 886 tests in 73 suites; lint, the Core import check, the vault-write check and the reference check clean.
- **Round 1's owner fixes** (2026-12-23): tests and code written together, not red first; 59 LT1a tests green on the first run. The architect had seen only "see my earlier message" for S1, S4 and S2, so the findings were written out word for word (`Claude outputs/next/pr117-owner-findings.md`) before he decided.
- **LT1b** waits for this PR. It moves #115's span resolution into `TypedTime` as a commit of its own, with no change in behaviour, since LT2c-3 in `moonshine-fx` changes the 04:00 bound in the same code (decisions, Additions).
