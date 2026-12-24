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
- **Deleted text leaves the files.** A byte test showed the text staying in the store's file, its WAL and the backup copy after a delete. Every connection now runs with `secure_delete`, a capture delete is followed by a `TRUNCATE` checkpoint, and a backup copy is emptied of captures before it is placed.
- **The `AIProvider` port and `AIFailure`**, provider-neutral.
- **Log by text's request and Read.** Nothing is sent without consent, nor when the mapping, the lines or the left-out list do not read, nor when a left-out key is stale; the provider is made only after the capture is stored; one call at a time. What was sent travels with the reading (`TextReading.sent`), and a candidate counts only among the keys sent.
- **The schema for the 5.5-class models** (question 39): every property required, `""` and `0` for no value, a kind read whatever its ASCII case, a day as its span only; 8 unions, 0 optional, pinned by a test.
- **Spec and ADRs.** LT3 split into LT3a–LT3d; § Rules amended (a time is a span; a line or a name may be a choice from a list code sent); the alias file out of LT3; question 7 amended, 39 answered, 40 decided; ADR-0013 and ADR-0002 amendments of 2026-12-24.

**Size.** The factor at `7b34403`, as `node scripts/method/slices.mjs` prints it, is 1.42: the median of P2-LT1b 1.71, P2-LT2c-2 1.40, U-9 0.96, P2-LT1a 1.93 and P2-LT2c-1 1.42. The plan was ~680 raw (revision 2, with the critic's findings and without the CI checks, which moved to LT3b) × 1.42 ≈ 965.

**Class: risky**: it changes what is stored and deleted, and the assistant. Reviewed `deep`; the owner merges.

## Heads

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 604 | 653   | 49      |

First head, against `main`: 604 net, 0.89 × the raw estimate of 680, under the factored ~965 and the risky limit (~1050).

- Core 465 net, `MoonShineFixtures` included: `Ports/AIProvider.swift` 113, `Domain/Capture.swift` 92, `Services/LogByTextRequest.swift` 87, `Services/LogByTextFlow.swift` 78, `Ports/Ports.swift` +19 (`CaptureStore`), `TextExtraction.swift` +37 −31 (the schema and the decode), the reading's sent keys and capture +30 −13, `CommandBus.swift` and `Command.swift` +12 −3, `InMemoryStore.swift` +45 −1.
- SQLiteStore 135 net: `CaptureRecords.swift` 102, `Schema.swift` +14 (`v6`), `SQLiteStore.swift` +14 (`secure_delete` on the writer, the checkpoint, the backup), `CommandRecords.swift` +6 −1.
- The app: `LiveEnvironment.swift` +4 (the purge when the store opens).
- Not counted: tests (three new files and changes to four) and documents. No String Catalog change.

## Method log

| Column          | Value                                                                                      |
| --------------- | ------------------------------------------------------------------------------------------ |
| Date            | 2026-12-24                                                                                 |
| Agent           | Claude Code (Opus 5.5); subagents: plan-critic (199,232 tokens), web-fetch (44,864 tokens) |
| Prompts         | 2: "Next: LT3 … Plan first"; "the decisions on your plan are in … then start LT3a"         |
| Δ lines         | +653 −49 production (604 net); tests and documents beside them                             |
| Accepted as-is  | n/a                                                                                        |
| Review findings | n/a                                                                                        |
| Owner time      | n/a                                                                                        |
| Wall time       | n/a                                                                                        |
| Tokens / cost   | subagents 244,096 tokens; session n/a                                                      |
| Notes           | See below.                                                                                 |

Notes:

- **The planning session** (2026-12-24, this session): the plan's revision 1 went to plan-critic once (verdict "needs the owner": 5 owner findings, 10 author findings; the cut and the arithmetic verified). The owner's decisions took the critic's (b) on the date, the capture's lifetime, the first live call and `contentsOf:`, and kept the stored known name for question 40. Revision 2 took in all ten author findings. With them LT3 is four PRs, not three (rule 2): the plan's § 1 asks the owner before LT3b.
- **The provider's data pages** were read on 2026-12-24 by a web-fetch subagent for LT3d's consent text: the privacy centre says API inputs and outputs are deleted within 30 days, the developer docs say content is not kept by default except for Covered Models. The plan's § 2.1 records both, with their dates.
- **Red first, partly.** The byte test of deleted text was written before its fix and was red on 5 assertions (the store's file, its WAL and the backup copy all held the marker); the fix made it green. The capture contract tests and the flow's tests were written with the code, not before it: rule 4 is broken for them, and this is recorded as it happened. The schema change turned 4 existing extraction tests red, which were rewritten for the new rules.
- **Each new rule broken once** (rule 4 as P-CL left it, 2026-12-24, before the review). The owner decides whether this stands. 27 rules were broken in the sources in four batches, and three of them again alone (the two guards and the stale-key check), the sources restored with `git checkout` after each; every one failed at least one test:
  - _Flow and request_: no consent guard → `nothingIsSentWithoutConsentOrWithInputsTheReadingWouldBlockOn`; no one-call-at-a-time guard → `aSecondReadWhileOneRunsDoesNothing`; no mapping guard → the same consent test; an unreadable left-out list read as empty → `theLeftOutListFailsClosed`; no stale-key check (alone) → `theLeftOutListFailsClosed`; every line sent → `aLineLeftOutIsNotInTheRequestBytes`; names not cut → `namesAreSentInTheirOrderAndCutAtTheLimit`; no output bound → `theOutputLimitIsBounded`; the capture not marked → `aReplyIsReadWithWhatWasSentAndMarksTheCapture`; the capture stored only after a reply → `aFailedCallKeepsTheCapture`, `aProviderThatCannotBeMadeKeepsTheCapture` and four more.
  - _Reading_: a candidate counted though not sent → `aCandidateTheModelWasNotSentIsUnknown`; the capture not passed to the command → `theCommandCarriesTheCapture`; a kind's case not folded → `aKindIsReadWhateverItsAsciiCase`; an empty clock read as a value → `anEmptyClockAndZeroMinutesAreNoValue`; a day's model value refused instead of ignored → `aDaysModelValueIsNotRead`.
  - _Both stores_ (in-memory and SQLite, each broken separately): a replaced capture kept → `aCorrectedTextReplacesItsCapture`; another text under one id accepted → `theSameIdWithAnotherTextIsRefusedAndWritesNothing`; the purge ignoring state or date → `thePurgeRemovesOnlyCapturesReadBeforeTheDate`; a done command keeping its capture → `aDoneCommandDeletesItsCaptureInItsTransaction`; the open list not held to 20 → `theOpenListIsNewestFirstHeldToItsLimitAndCountsAll`; in memory, the capture deleted before a refused command → `aRefusedCommandKeepsItsCapture`, and a deleted id marked as an error → `markingInterpretedKeepsTheTextAndADeletedIdIsNoError`. In SQLite a refused command keeps its capture by the transaction's rollback, which no source line can break apart; the byte tests failed with the SQLite mutations too.
  - The first run found one gap: without the one-call-at-a-time guard the busy test waited forever instead of failing, since the second Read waited on the held provider. The test now gives the second Read its own provider that answers at once and releases the first before it checks, so a missing guard fails it.
- **Choices the plan did not spell out:** the capture methods are a port of their own (`CaptureStore`), so the eleven test fakes of `Store` are unchanged; `TextReading` carries `sent` and `capture` instead of a separate `SentReading` type; a replay of a done command (`alreadyDone`) deletes its capture too, which can only be a no-op; the system text names no `known` field until LT3d.
- **Green** at the first head: Core 986 tests in 77 suites; Adapters' SQLiteStore suites 144 tests; lint, the Core import check, the vault-write check, the reference check and Prettier are clean. `secure_delete` is set on the writer connection rather than in a configuration, so the store's two opening calls stay the texts `scripts/check-vault-writes.mjs` allows.
