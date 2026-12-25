---
slice: P2-LT3a
kind: product
class: risky
estimate: 680
factor: 1.42
at: 7b344038f231a12487c548c07223f71e85623820
---

# P2-LT3a — The model call: the capture and the port

The first of LT3's four PRs (`docs/specs/phase-2-plan.md`, LT3). It follows plan `Claude outputs/next/lt3-plan.md` revision 2, with the owner's decisions on revision 1 (`Claude outputs/next/lt3-decisions.md`). It is Core, the store and one line of the app's store setup. Nothing here reaches a network or a key: the adapter is LT3b, the key and the eval LT3c, Settings LT3d.

- **`Capture`** in both stores (`CaptureStore`, a port beside `Store`, so the test fakes of `Store` are unchanged). Stored first on every Read; deleted only by the `LogEntries` command that confirms its reading, in that command's transaction, or by Discard. A corrected text replaces its capture in one transaction. One read and not confirmed is purged after 7 days, when the app opens the store; one never read stays. The open list gives the newest 20 and the count of all.
- **Deleted text leaves the files.** A byte test showed the text staying in the store's file, its WAL and the backup copy after a delete. The writer connection, the only one that deletes, now runs with `secure_delete`, a capture delete is followed by a `TRUNCATE` checkpoint (behind a barrier since round 1), and a backup copy is emptied of captures before it is placed.
- **The kept reply** (the owner's decisions on LT4's design, 2026-12-24, § C): one nullable column of `capture`, written when a capture becomes `interpreted`, holds the reply's text with the keys and names sent (`KeptReply`), and `openCaptures` gives it back. The same rules as the text; the byte tests cover it. A reply that cannot be kept (not UTF-8, or over the reply limit) leaves the capture unread.
- **The `AIProvider` port and `AIFailure`**, provider-neutral.
- **Log by text's request and Read.** Nothing is sent without consent, nor when the mapping, the lines or the left-out list do not read, nor when a left-out key is stale; the provider is made only after the capture is stored; one call at a time. What was sent travels with the reading (`TextReading.sent`), and a candidate counts only among the keys sent.
- **The schema for the 5.5-class models** (question 39): every property required, `""` and `0` for no value, a kind read whatever its ASCII case, a day as its span only; 8 unions, 0 optional, pinned by a test.
- **Spec and ADRs.** LT3 split into LT3a–LT3d; § Rules amended (a time is a span; a line or a name may be a choice from a list code sent); the alias file out of LT3; question 7 amended, 39 answered, 40 decided; ADR-0013 and ADR-0002 amendments of 2026-12-24.

**Size.** The factor at `7b34403`, as `node scripts/method/slices.mjs` prints it, is 1.42: the median of P2-LT1b 1.71, P2-LT2c-2 1.40, U-9 0.96, P2-LT1a 1.93 and P2-LT2c-1 1.42. The plan was ~680 raw (revision 2, with the critic's findings and without the CI checks, which moved to LT3b) × 1.42 ≈ 965.

**Class: risky**: it changes what is stored and deleted, and the assistant. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 691 | 740   | 49      |
| round-1           | 728 | 785   | 57      |
| round-1 decisions | 748 | 816   | 68      |

The first head, the one that goes to review, against `main`: 691 net, 1.02 × the raw estimate of 680, under ~740 raw (the risky limit ÷ 1.42) and the factored ~965. Before review it grew twice: the PR opened at 604 net (+653 −49, `b570f2c`), `8cd7550` changed tests and this file only, and the kept reply added +87; the reply was not in the estimate.

- Core 465 net, `MoonShineFixtures` included: `Ports/AIProvider.swift` 113, `Domain/Capture.swift` 92, `Services/LogByTextRequest.swift` 87, `Services/LogByTextFlow.swift` 78, `Ports/Ports.swift` +19 (`CaptureStore`), `TextExtraction.swift` +37 −31 (the schema and the decode), the reading's sent keys and capture +30 −13, `CommandBus.swift` and `Command.swift` +12 −3, `InMemoryStore.swift` +45 −1.
- SQLiteStore 135 net: `CaptureRecords.swift` 102, `Schema.swift` +14 (`v6`), `SQLiteStore.swift` +14 (`secure_delete` on the writer, the checkpoint, the backup), `CommandRecords.swift` +6 −1.
- The app: `LiveEnvironment.swift` +4 (the purge when the store opens).
- The bullets above count the PR as it opened; the kept reply's +87: `Capture.swift` +44 (`KeptReply` and its rules), `CaptureRecords.swift` +37 (the column as JSON, read field by field), `Schema.swift` +1, `LogByTextFlow.swift` +4, `Ports.swift` +1, `InMemoryStore.swift` 0 net.
- Not counted: tests (four new files and changes to four) and documents. No String Catalog change.
- Round 1's fixes, `e70033e` to the round-1 head: +90 −53 production (+37 net), 728 net against `main`, still under ~740 raw.
- The owner's decisions on round 1 and the architect's finding, the round-1 head to `ec81eeb`: +34 −14 production (+20 net); 748 net against `main` after `main` was merged in (#124, not part of this PR's change). That is 8 over ~740 raw, within the ~1100 stop; review fixes may take a PR over the limit (Pull requests, "Sizing a slice").

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 9      | 17  | 3     |

Round 1 (headless, `deep`, at `e70033e`): 37 found across eight lenses, 27 after merging; 12 High or Medium to verifiers, 11 confirmed (2 lowered to Low), 1 refuted. Confirmed author Mediums, all fixed: the checkpoint after a capture delete was busy under a read in flight and dropped its error, so the text stayed in the WAL (reproduced); a left-out line whose key is also a category's was proposed; an empty span refused a whole paid reply; a store error after the call threw the reading away; no test for the one-call guard's reset, for the `interpretedAt` half of the state rule, for "the same id and text writes nothing" after a reading, or for `isBeforeCall` (removed: no caller). Owner findings: rule 4's exception, `CaptureStore` named in no ADR, and system backups of a live capture (`Claude outputs/next/pr123-owner-findings.md`). No High, so no round 2 by the rounds table.

The owner's decisions (`Claude outputs/next/pr123-round1.md`, 2026-12-25): rule 4's exception kept; `CaptureStore` kept as its own protocol and named in ARCHITECTURE.md and ADR-0013; the system's backups accepted and Time Machine and APFS local snapshots named in ADR-0013, ADR-0002 and `docs/setup/backup.md`. The architect's own finding, fixed before the merge: an empty name, boundary word, day or candidate still refused the whole paid reply. Now an empty name blocks its row (`nameNotStorable`), an empty word blocks its row (`boundaryWordUnread`), neither is located in the text, an empty day is none and an empty candidate is left out; whitespace alone and control characters stay refused; the system text says a name and a word are always the text's. No round 2; the architect reads `pr123-fix-2.diff`, then the owner merges.

## Method log

| Column          | Value                                                                                                                 |
| --------------- | --------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-24                                                                                                            |
| Agent           | Claude Code (Opus 5.5); subagents: plan-critic (199,232 tokens), web-fetch (44,864 tokens)                            |
| Prompts         | 3: "Next: LT3 … Plan first"; "the decisions on your plan are in … then start LT3a"; LT4's design decisions (§ C, § E) |
| Δ lines         | +740 −49 production (691 net); tests and documents beside them                                                        |
| Accepted as-is  | n/a                                                                                                                   |
| Review findings | n/a                                                                                                                   |
| Owner time      | n/a                                                                                                                   |
| Wall time       | n/a                                                                                                                   |
| Tokens / cost   | subagents 244,096 tokens; session n/a                                                                                 |
| Notes           | See below.                                                                                                            |

Notes:

- **The planning session** (2026-12-24, this session): the plan's revision 1 went to plan-critic once (verdict "needs the owner": 5 owner findings, 10 author findings; the cut and the arithmetic verified). The owner's decisions took the critic's (b) on the date, the capture's lifetime, the first live call and `contentsOf:`, and kept the stored known name for question 40. Revision 2 took in all ten author findings. With them LT3 is four PRs, not three (rule 2): the plan's § 1 asks the owner before LT3b.
- **The provider's data pages** were read on 2026-12-24 by a web-fetch subagent for LT3d's consent text: the privacy centre says API inputs and outputs are deleted within 30 days, the developer docs say content is not kept by default except for Covered Models. The plan's § 2.1 records both, with their dates.
- **Red first, partly.** The byte test of deleted text was written before its fix and was red on 5 assertions (the store's file, its WAL and the backup copy all held the marker); the fix made it green. The capture contract tests and the flow's tests were written with the code, not before it: rule 4 is broken for them, and this is recorded as it happened. The schema change turned 4 existing extraction tests red, which were rewritten for the new rules.
- **Each new rule broken once** (rule 4 as P-CL left it, 2026-12-24, before the review). The owner decides whether this stands. 27 rules were broken in the sources in four batches, and three of them again alone (the two guards and the stale-key check), the sources restored with `git checkout` after each; every one failed at least one test:
  - _Flow and request_: no consent guard → `nothingIsSentWithoutConsentOrWithInputsTheReadingWouldBlockOn`; no one-call-at-a-time guard → `aSecondReadWhileOneRunsDoesNothing`; no mapping guard → the same consent test; an unreadable left-out list read as empty → `theLeftOutListFailsClosed`; no stale-key check (alone) → `theLeftOutListFailsClosed`; every line sent → `aLineLeftOutIsNotInTheRequestBytes`; names not cut → `namesAreSentInTheirOrderAndCutAtTheLimit`; no output bound → `theOutputLimitIsBounded`; the capture not marked → `aReplyIsReadWithWhatWasSentAndMarksTheCapture`; the capture stored only after a reply → `aFailedCallKeepsTheCapture`, `aProviderThatCannotBeMadeKeepsTheCapture` and four more.
  - _Reading_: a candidate counted though not sent → `aCandidateTheModelWasNotSentIsUnknown`; the capture not passed to the command → `theCommandCarriesTheCapture`; a kind's case not folded → `aKindIsReadWhateverItsAsciiCase`; an empty clock read as a value → `anEmptyClockAndZeroMinutesAreNoValue`; a day's model value refused instead of ignored → `aDaysModelValueIsNotRead`.
  - _Both stores_ (in-memory and SQLite, each broken separately): a replaced capture kept → `aCorrectedTextReplacesItsCapture`; another text under one id accepted → `theSameIdWithAnotherTextIsRefusedAndWritesNothing`; the purge ignoring state or date → `thePurgeRemovesOnlyCapturesReadBeforeTheDate`; a done command keeping its capture → `aDoneCommandDeletesItsCaptureInItsTransaction`; the open list not held to 20 → `theOpenListIsNewestFirstHeldToItsLimitAndCountsAll`; in memory, the capture deleted before a refused command → `aRefusedCommandKeepsItsCapture`, and a deleted id marked as an error → `markingInterpretedKeepsTheTextAndADeletedIdIsNoError`. In SQLite a refused command keeps its capture by the transaction's rollback, which no source line can break apart; the byte tests failed with the SQLite mutations too.
  - The first run found one gap: without the one-call-at-a-time guard the busy test waited forever instead of failing, since the second Read waited on the held provider. The test now gives the second Read its own provider that answers at once and releases the first before it checks, so a missing guard fails it.
  - The architect saw both guards missing on 2026-12-24 at about 15:05 Riga time (`lt4-design-decisions.md` § E): that was batch 1 in the working tree. Both are back, and each, removed alone, fails its test.
- **The kept reply, red first** (2026-12-24, the owner's § C). The tests came first: `CaptureTests` (the reply matches the state, and its bounds), the flow's test (the capture keeps the reply and what was sent), the contract (both stores keep it) and the SQLite tests (a damaged or mismatched `reply` column is unreadable by name; the byte tests with the reply's text, a sent key and a sent name as markers). Against stubs that had the API and no rule they failed on 12 issues in Core and 11 in the store, on assertions; the code made them green. Two SQLite tests then expected the column's bare name where the store names it `capture.reply`; the tests were corrected.
- **Choices the plan did not spell out:** the capture methods are a port of their own (`CaptureStore`), so the eleven test fakes of `Store` are unchanged; `TextReading` carries `sent` and `capture` instead of a separate `SentReading` type; a replay of a done command (`alreadyDone`) deleted the capture it named, which was wrong: a replay naming another open capture deleted it (round 1), and since then a replay deletes none; the system text names no `known` field until LT3d.
- **Round 1's fixes, red first.** Their tests came before the code. Against the code as reviewed (with only `SentToModel`'s fields split, the old union kept) they failed on 5 issues in Core (the empty span, the store error after the call, the names `build` must leave out, the left-out line with a category's key) and 7 in the store (the replay, the live check's copy, and the delete during a read in flight: the marker stayed in the WAL). The tests that pin behaviour the code already had were each shown failing with their rule broken in the sources (by a script in the session scratchpad, restored with `git checkout`): the guard's reset removed → `theOneCallGuardIsClearedAfterEveryRead`; the `interpretedAt` half removed → `anInterpretedCaptureHasItsReplyAndANewOneHasNone` and, in SQLite, `aColumnThatDoesNotReadIsNamed`; a Unicode `lowercased()` for the kind → `aKindIsReadWhateverItsAsciiCase` (the Kelvin sign); the in-memory store overwriting a matching text → `theSameIdAndTextAgainWritesNothing`; the UTF-8 check removed → `aKeptReplyIsBounded` and `anUnkeepableReplyIsReadAndLeavesTheCaptureUnread`; a key limit off by one → `aKeptReplyIsBounded` (accepted at the limit); the duplicate category key check removed → `aReplyThatDoesNotReadIsUnreadable`.
- **The architect's finding, red first** (2026-12-25). Four tests came before the code: the decode of an empty name, word, day and candidate (one expectation each, so each failed on its own with `spanInvalid`), the reading of an empty name and word (4 issues: `spanNotInText` where `nameNotStorable` and `boundaryWordUnread` belong, and the empty texts located), and blank or control names still refused (green before and after: the rule they pin is unchanged). Two cases of `aReplyOfAnotherShapeIsRefused` pinned the old rule (an empty name or word refused); they became a blank word, still refused.
- **Green** after the decisions, on the merged head: Core 1022 tests in 78 suites; Adapters' SQLiteStore suites 151 tests and every other suite. Lint, the Core import check, the vault-write check, the reference check and Prettier are clean.
- **Green** after round 1: Core 1007 tests in 78 suites; Adapters' SQLiteStore suites 151 tests and every other suite. At the first head: Core 986 tests in 77 suites; SQLiteStore 144 tests. Lint, the Core import check, the vault-write check, the reference check and Prettier are clean. `secure_delete` is set on the writer connection rather than in a configuration, so the store's two opening calls stay the texts `scripts/check-vault-writes.mjs` allows.
