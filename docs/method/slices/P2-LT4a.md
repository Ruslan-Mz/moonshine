---
slice: P2-LT4a
kind: product
class: risky
estimate: 297
factor: 1.10
at: 7e168f83367f85e17823afbfe690df780d95996e
---

# P2-LT4a — What the Log by text window needs from Core

The first of LT4's two PRs (`docs/specs/phase-2-plan.md`, LT4): the five needs of `design/screens/log-by-text.md` § What the window needs from Core that ask Core for something, by plan `Claude outputs/next/p2-lt4a-plan.md` revision 2 with the decisions in `Claude outputs/next/lt4a-decisions.md` (2026-12-26). Core only: no view, no string catalogue, no store change, no network.

- **A gap before a bedtime.** A bed right after an activity with clock times tells the gap between them (`.gap(minutes:)`), as rows between activities do.
- **Both values of a disagreement.** `valuesDisagree(field:code:model:)`, with `TextValueField` and `TextValueChoice`. Code's open clock is offered as its half nearest the model's, the later on a tie. `TextReading.settle` takes one of the two; any other value changes nothing, and an edited time wins.
- **Overlaps with the stored entries.** Add time's rule moved to `AddTimeOverlap.largest`, which both windows call. `TextReadingContext.stored` (no default) holds the day reads; every activity and Sleep row with clock times gets `.overlapsStored`, a row waiting for its line too, never the same entry until it has one. `TextReadingCheck.days` names the days the rows touch, `unchecked` those whose stored time was not given or did not read in full.
- **A bedtime-or-waking answer.** `TextReading.answer` settles a word outside the table or one that reads as the other kind; the row takes the kind answered, through the pre-pass, D, the chain, Sleep and the nights. The word must still be in the text; an empty word answered is accepted.
- **A kept reading opened again.** `TextReading(kept:)` from the stored reply and what was sent then, with no call; nil for a capture never read; a reply that no longer decodes is the reading's extraction problem, and the text stays.
- **New ids after ⌘Z.** `TextReading.renewIDs()`: a new command, new row, entry and boundary ids, no capture; every correction (deleted, pinned, times, picked, settled, answered) moves to its row's new id.
- **Spec.** LT4 split into LT4a and LT4b, with the owner's decisions of 2026-12-26; LT4b is risky, its entry carries D1's Confirm rule, D6's one-opening rule and D5 (the `also` words not in the first version).

**Size.** The factor at `7e168f8`, as `node scripts/method/slices.mjs` prints it, is 1.10: the median of BH 1.03, P2-LT2c-5 1.11, P2-LT3a 1.10, U-10 1.00 and P2-LT2c-3 1.27. The plan was ~297 raw (revision 2, with the decisions) × 1.10 ≈ 327.

**Class: risky**: it changes the assistant's reading. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 163 | 208   | 45      |
| round-1           | 166 | 213   | 47      |
| round-1 decisions | 174 | 224   | 50      |

The first head against `main`: 163 net, 0.55 × the raw estimate of 297. `TextReadingChain.swift` +93 −19, `TextReading.swift` +76 −10, `AddTimeDraft.swift` +23 −14 (the rule moved, not copied), `TextReadingChecks.swift` +16 −2. The estimate counted each need's parts apart; in the code they share the existing passes (the choice and the answer are a few lines inside `values`, the days one expression). Not counted: tests (one new file, two changed) and the spec. No String Catalog change. The head that went to review was `fea5bac`, which merges `origin/main` (#127's design rounds; one conflict in the spec, resolved by keeping `main`'s file and re-applying this PR's LT4 entry); its production lines are the first row's.

- Round 1's author fixes, `fea5bac` to the round-1 head: +9 −6 production (+3 net), 166 net against `main`: a part of the day settles code's offered half (`TextReadingChain.swift` +5 −3), and three doc comments.
- The owner's decision of round 1, the round-1 head `cfea70a` to the decisions head: +11 −3 production (+8 net), 174 net against `main`: a gap is measured from the row just above (`TextReadingChain.swift`, `gapFrom`).

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 5      | 5   | 1     |

Round 1 (headless, `deep`, at `fea5bac`): 14 found across eight lenses, 10 after merging; the 5 Medium went to verifiers and all 5 were confirmed; the 5 Low were kept unverified. Author Mediums, all fixed: code's offered clock ignored the item's part of the day, so code's own reading was neither offered nor accepted (fixed, `aPartOfTheDaySettlesCodesOfferedHalf`); no test failed with the pin's move in `renewIDs` removed (`aPinnedDayStaysAfterRenewedIDs`), with any length accepted for a duration (`aChosenValueSettlesItsField`), or with the midnight wrap of the nearest half removed (`disagreeingValuesCarryBothReadings`). The Lows, all fixed: the `also` line of `docs/discovery/atimelogger-contract.md`, the design note's answer row and its list of needs, two doc comments, and a test of a wake answered with an empty word before a «встал». The owner finding: an activity after a bed still measures its gap from the activity before the bed, so one hole is told twice (`Claude outputs/next/pr131-owner-findings.md`). No High, so no round 2 by the rounds table.

The owner's decision (`Claude outputs/next/pr131-round1.md`, 2026-12-27): (a), a gap is measured from the row just above, for every row; after a bed, from the later of the bed and the end of the activity before it. Only the gap changes: the chain, the row-above overlap and what is stored keep their rules. The spec's LT4a line says it. No round 2; the architect reads `pr131-fix.diff` (every fix since `fea5bac`), then the owner merges.

## Method log

| Column          | Value                                                                                                     |
| --------------- | --------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-26                                                                                                |
| Agent           | Claude Code (Opus 5.5); subagent: plan-critic (199,199 tokens)                                            |
| Prompts         | 2: "Next is LT4a … plan first, plan-critic once, then show me the plan and stop"; "The plan is approved…" |
| Δ lines         | +208 −45 production (163 net); tests and the spec beside them                                             |
| Accepted as-is  | n/a                                                                                                       |
| Review findings | n/a                                                                                                       |
| Owner time      | n/a                                                                                                       |
| Wall time       | n/a                                                                                                       |
| Tokens / cost   | subagents 199,199 tokens; session n/a                                                                     |
| Notes           | See below.                                                                                                |

Notes:

- **The plan.** Revision 1 went to plan-critic once: verdict "needs the owner", 4 owner findings (unread stored days, storing again after ⌘Z, the mismatched word, the split and LT4b's class) and 9 author findings, the factor and the code claims verified. The decisions (2026-12-26) took (a) on the first two, yes on the third, the split with LT4b risky, and the `also` words out of the first version; revision 2 took in all nine author findings. No second critic: the size stayed under ~450 net.
- **Red first.** Stubs with the API and no rule (a placeholder payload, `settle`, `answer` and `renewIDs` storing nothing, `init?(kept:)` nil, `days` and `unchecked` empty) came first; the new suite and the two changed expectations then failed on 49 issues, on assertions, with no compile failure (47 in `TextReadingWindowTests`, 2 in `TextReadingTests`). `AddTimeDraftTests` stayed green across the moved rule. Two of the renewal tests (a pick; an edited time and a deletion) passed against the no-op stub, since the ids did not change; they are shown failing below. One case came after the code: a row that ends at midnight touches its own day only, added when the rule-breaking pass found nothing tested the one-second step back.
- **Each new rule broken once** (rule 4), by a script in the session scratchpad, in five batches whose tests do not overlap, the sources restored with `git checkout` after each. 22 rules, each failing at least its own test:
  - _Gap and days_: no gap before a bed → `aGapBeforeABedtimeIsAFactOfTheBed`; a partly read day counted as read → `theSleepIsComparedOnBothDaysAndUnreadDaysAreNamed`; the end's minute not stepped back → the same test (midnight).
  - _Disagreement_: the tie taking the earlier half → `disagreeingValuesCarryBothReadings`; the payload's field fixed → the same; any choice honoured → `aChosenValueSettlesItsField`; no `.edited` on a choice → the same and `aWakesTimeIsCorrectedByOneClockTime`; the model's minutes not accepted → `aChosenValueSettlesItsField`.
  - _Stored overlaps_: no `overlapsStored` → `storedEntriesOverlapByAddTimesRule`, `theSleepIsCompared…`, `aKeptReadingOpensWithNoCall`, `theNewValuesPrintTheirTypeOnly`; a row with no line skipped → `storedEntriesOverlapByAddTimesRule`.
  - _Answer_: the answer not stored → `aBoundaryWordAnsweredIsCheckedAgain`, `aRiseAfterAnAnsweredWakeIsNoSecondBoundary`; the kind not taken → `aBoundaryWordAnsweredIsCheckedAgain`; the word's place not checked → the same; no `.edited` → the same; the pre-pass reading the table → `aRiseAfterAnAnsweredWakeIsNoSecondBoundary`.
  - _Kept reading_: `init?(kept:)` nil → `aKeptReadingOpensWithNoCall`.
  - _Renewal_: the capture kept → `renewedIDsAreNewAndNameNoCapture`; picks, settled values, answers, edited times and deletions each dropped → `aPickStaysAfterRenewedIDs`, `aSettledValueStaysAfterRenewedIDs`, `anAnswerStaysAfterRenewedIDs`, `anEditedTimeAndADeletionStayAfterRenewedIDs` (times and deletions each alone).
- **The plan's test 6 said `unknownLine`** for a line sent then and gone now. The code gives `proposalUnknown` and Not mapped: a candidate is looked up among the lines of now, and a key with no line is unknown (`TextReadingSubjects.swift:74-81`); `unknownLine` is for a subject already chosen whose line is gone. The test pins what the code does.
- **Round 1's fixes, red first.** The part-of-day test came before its fix and failed on 3 issues (code's offered half, the settle of it, the span). The three tests that pin behaviour the code already had, and the empty-word Low, were each shown failing with their rule broken in the sources (a sixth batch of the same script, restored with `git checkout`): the pin not moved → `aPinnedDayStaysAfterRenewedIDs`; any length accepted → `aChosenValueSettlesItsField`; no midnight wrap → `disagreeingValuesCarryBothReadings`; the empty answered word not counted before a «встал» → `aRiseAfterAnAnsweredWakeIsNoSecondBoundary`.
- **The owner's decision, red first** (2026-12-27). `anActivityAfterABedMeasuresItsGapFromTheBed` came before the code, with invented values: an activity after a bed with a hole on both sides, one that starts at the bed, and one after a bed said before the activity's end (`bedBeforeEnd`, where the later moment is that end), and the activity's times compared with the same text without the bed. It failed on 2 issues (the activity's gap measured from the activity before the bed); the code made it green.
- **Green** after the decision: Core 1079 tests in 81 suites. After round 1: Core 1078 tests in 81 suites. At the first head: Core 1076 tests in 81 suites; Adapters every suite. Lint, formatting of the touched files, the Core import check, the vault-write check, the reference check and Prettier are clean.
