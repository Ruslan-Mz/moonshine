---
slice: WD
kind: product
class: risky
estimate: 54
factor: 1.49
at: 788fb782db54a2460ee5b38fa605f528a4a0ee3a
---

# WD — weekdays in a text, and a part of the day that is no day

The architect's brief of 2026-12-31 (`Claude outputs/next/wd-start.md`), decided on 2026-12-27 in LT3c, for Log by text's reader in Core. It follows plan `Claude outputs/next/wd-plan.md` revision 2, with the decisions of 2027-01-01 (`Claude outputs/next/wd-decisions.md`).

- **A weekday is read by code**, RU and EN, in its nominative, accusative and short forms, alone or beside a preposition or a part of the day (`DayRef.weekday`, `SpokenReaders.day`). It is the latest such day not after today, in the workspace's zone. It is counted on the labels from a Monday, 2024-01-01, with a remainder that is never negative, and it is nil outside 0…6.
  - A weekday beside any other word stays unread and blocks: `last`, «прошлый», `this`, `next`, a number, a date.
  - So does a range or a habit («со вторника», «по четвергам», `Fridays`).
- **A part of the day given as the day** (`SpokenReaders.partOnly`: «утром», `at night`, with no other word but `in`, `the` or `at`; not `tonight`) is no day. There is no `dayUnread`, and D comes from the first clock time.
- **The text's part** (a part alone, or beside a day as in «вчера утром») goes to the first kept item that says a clock, when that item is an activity and the day span stands before its clock in the text.
  - There it is the row's part when its own does not read (`TextReading.Walk.textPart`, `values(…, textPart:)`). So it settles the open half, and it sets the half offered when code and the model disagree.
  - A wake's and a bed's clock take none (decisions 1).
  - Reading the part never adds a problem, so the owner's day still clears an unread day.
- **A text on two days:** a weekday is "a day the text names", so the rule stands; `aWeekdayEveningAndItsMorning` shows it.
- **The eval set** gains two invented cases: `ru-11` (a weekday) and `en-10` (a part given as the day, with the part settling the first clock). It now has 23 cases, all scored, since #142 (LT3d-2) turned `ru-10` and `en-08` on. `noScoredTextNamesAWeekday` became `aScoredTextNamesAWeekday`. Nothing here calls a model: running the eval is the owner's.

**One change from the plan.** Revision 2 read the first clock's row again with the text's part, after `first` was found. It is built as one pass instead: the part goes to the first item that says a clock, found from the items (a wake's or bed's time the owner corrected counts as said), and `values()` takes it on that pass.

- **Why:** read again, the owner's pick from the offer the part made (07:00 against the model's 20:00) would not match on the first read, which offers 19:00. The row's start would then be unread, and `first` could move to a later row.
- **What it changes:** the rule the owner approved is unchanged. What differs is only how the clock is found: by what the item says, not by what read.

**Class: risky**: the assistant's reading (CLAUDE.md rule 2). Reviewed `deep`; the owner merges.

**Size.** The factor at `788fb78`, as `node scripts/method/slices.mjs` printed it, is 1.49: the median of P2-HZ2 1.49, P2-LT3d-1 1.49, U-16 0.87, U-15 1.94 and P2-HZ1 1.01. The plan was ~54 raw, ≈ 80 factored, far under the risky limit.

## Heads

| Head    | Net | Added | Removed |
| ------- | --- | ----- | ------- |
| first   | 66  | 77    | 11      |
| round-1 | 71  | 85    | 14      |

`first`: 66 net, 1.22 × the estimate of 54.

- `SpokenReaders.swift` +40 −4: the case and its day, the weekday table, the branch in `day`, `partOnly`, `во` among the fillers, and the doc comments.
- `TextReading.swift` +31 −2: `textPart` and its use in `run()`.
- `TextReadingChain.swift` +6 −5: `values()` takes the part.
- Not counted:
  - the tests: `SpokenReadersTests` +60 −3, `TextReadingTests` +171 −2, `DictationEvalTests` +11 −11;
  - the two fixture files, +32;
  - the spec, +8 −2.

`round-1`: 71 net, +5 for round 1's author fixes.

- `TextReadingChain.swift` +7 −3: the text's part goes to the row's first clock only.
- `TextReading.swift` +3 −2: the item that takes it is chosen deleted or not.
- `SpokenReaders.swift` +2 −2: `in` and `at` among the day's fillers.
- Tests +111 −1; the spec +3 −3.

## Tests first

The stubs came first: `DayRef.weekday` gave nil, `partOnly` gave nil, and `day`, `textDay`, `values()` and `run()` were unchanged.

- **The first run** had 1,219 tests. 16 failed, with 52 issues, all on assertions and none on compiling: the weekday, part and reading tests, and `everyScoredCaseOfTheSetPassesWithItsIdealReply` on `ru-11` and `en-10`.
- **Green on the stub:** six tests, or parts of tests, passed against the stub, since what they check was already true: a weekday with another word, a part with another word, `.weekday` out of range, a wake that takes no part, a part after the first clock, and the set naming a weekday.
  - Each was shown failing with its rule broken by hand, then restored from a copy in the session scratchpad. Three runs:
  - **Readers** (`SpokenReadersTests`), 17 issues:
    - a weekday found among other words: `aWeekdayWithAWordThatChangesItIsNotRead` 7, and `aDayOutsideTheTableIsNotRead` and `aDayCodeCannotReadIsUnread` 3;
    - `partOnly` as `part`: `aPartWithAnotherWordIsNotAPartAlone` 5;
    - no range guard: `aWeekdayIsTheLatestNotAfterToday` 2.
  - **Reading and the set** (`TextReadingTests`, `DictationEvalTests`), 7 issues:
    - a wake taking the part: `aWakeFirstTakesNoPart` 2;
    - every activity taking it: `theTextsPartSettlesTheFirstRowOnly` 1;
    - the day read under the owner's day: `theOwnersDayClearsAnUnreadDayWithAPart` 2;
    - `ru-11` naming no weekday: `aScoredTextNamesAWeekday` 1 and `everyScoredCase…` 1.
  - **The place** (`TextReadingTests`): the span's place not checked, `aPartAfterTheFirstClockSettlesNothing` 2 issues.
- **Then green:** 1,219 of 1,219 Core tests. `swift format lint --strict` is clean, and the six Swift files are the formatter's output.
- **After `main` was brought in:** 1,240 of 1,240.

## Main brought in

`178350a` merges origin/main (#142, P2-LT3d-2), not part of this PR's change. The first `review` refused before it started, since the PR was behind `main`.

- Two conflicts, resolved by keeping both sides:
  - `fixtures/eval/ideal-replies.json`: `main`'s `ru-10` reply, then this PR's `ru-11`;
  - `DictationEvalTests`: 23 cases, all scored (`main` had 21 of 21), with `main`'s comment.
- `TextReading.swift` and `TextReadingChain.swift` merged without a conflict. `main`'s change (the name the model chose, `known`, `keepWords`) does not touch the day, the part or `values()`.
- `known` is optional in the reply, so this PR's two ideal replies decode without it.
- The factor and its branch point stay at `788fb78`.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 1    | 4      | 6   | 2     |

Round 1 was headless and `deep`, at `74f2352`. 17 findings were reported, 11 after merging. 6 went to verifiers, and all 6 were confirmed, one lowered from Medium to Low; the other 5 Low are unverified. The reviewers read and tested a `git archive` export of the head: Core passed 1,240 of 1,240.

**The author's findings, fixed in the `round-1` head.** The tests that fail against the round-1 head's code were shown red there: 8 issues.

- **High:** the text's part settled the row's end clock too, so «Вчера утром с 11 до 4» became a 17-hour row with nothing marked.
  - Now it settles the row's first clock only: the start, else the end.
  - `theTextsPartSettlesTheFirstClockOnly` was red with 3 issues.
- **Medium:** a weekday with `in the morning` or `at night` was not read. `in` and `at` join the day's fillers, which also reads `yesterday in the morning`, an older gap. 3 cases were red.
- **Medium:** the rule that a wake saying the first clock keeps the part from the rows after it had no test. `aWakeFirstKeepsThePartFromTheRowsAfter` was red with 2 issues with wakes not counted.
- **Medium:** the reason for the one pass, that the owner's pick of the offered half holds on a recheck, had no test. `aPickOfThePartsHalfHoldsOnRecheck` was red with 3 issues with the part dropped once a value was settled.
- **Low:** deleting the row that took the part gave the part to the next activity, which could undo a pick made there.
  - The item is now chosen deleted or not.
  - `deletingTheFirstRowGivesThePartToNoOther` was red with 2 issues.
- **Low:** the typed-time rule had no test. `aWakeWithATypedTimeSaysAClock` was red with 2 issues with typed times not counted, on its own run.
- **Low:** a part given as the day that the text does not say had no test. `aPartNotInTheTextBlocks` was red with 1 issue with the check removed.
- **Low, in the spec:** `tonight` stays unread and blocks. LT4a's line now says that a part, the row's own or the text's, sets the offered half first.
- **Core:** 1,246 of 1,246.

**The owner's two findings** (`Claude outputs/next/pr143-owner-findings.md`) wait for the owner's decisions:

- a night beside a named day, with a clock after midnight (Medium);
- the weekday rule holding only inside the model's span (Low).

The file also asks about the review's uncounted note: a row's own part settles its end clock too. That is LT1b's behaviour.

## Method log

| Column          | Value                                                                                                                                            |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Date            | 2027-01-01                                                                                                                                       |
| Agent           | Claude Code (Opus 5.5); plan-critic once                                                                                                         |
| Prompts         | 2 (the message that gave WD and TD; the plan's approval)                                                                                         |
| Δ lines         | +77 −11 production (66 net); tests +242 −16; fixtures +32; docs +8 −2 besides this file                                                          |
| Accepted as-is  | n/a                                                                                                                                              |
| Review findings | n/a                                                                                                                                              |
| Owner time      | n/a                                                                                                                                              |
| Wall time       | n/a                                                                                                                                              |
| Tokens / cost   | the plan's critic 177,631; the session's cost n/a                                                                                                |
| Notes           | 2027-01-01. TD (Time's Day) was not planned: its design comes with the third design PR of the main checkout, not merged yet (`wd-decisions.md`). |
