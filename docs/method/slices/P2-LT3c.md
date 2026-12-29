---
slice: P2-LT3c
kind: product
class: risky
estimate: 630
factor: 1.03
at: 1f06c403898905b2a57bbc80e3f930c673e199ce
---

# P2-LT3c — The Keychain and the eval

The third of LT3's four PRs (`docs/specs/phase-2-plan.md`, LT3c). It follows plan `Claude outputs/next/p2-lt3c-plan.md` revision 2, with the owner's decisions (`Claude outputs/next/lt3c-decisions.md`, 2026-12-27), and the decisions on the live runs (`lt3c-run1.md`, `lt3c-run2.md`, `lt3c-run3.md`, `lt3c-choice.md`, the same day).

- **`AssistantKeychain`**, a new target in `Adapters`: the provider's key as one generic-password item (service `MoonShine assistant`, account the provider), never synchronizable; read as found, none or a failure kind (denied, not text, other), saved by update and added only when there is none. Core imports no `Security` (`scripts/check-core-imports.sh`).
- **The scorer in Core** (`DictationEval`): the invented set decoded and every field validated; the app's own request and reading per case; a case passes only when every row matches in kind, day, time, subject and blocks; a provider failure and a reading problem are failed cases. `DictationSummary` prints counts, kinds and case ids; `DictationEval.details` writes a failed case's rows (kinds, days, times, keys, block names), never a text.
- **`moonshine-import eval-dictation --provider claude --model <id>`**: the estimate in tokens (and dollars when the price is known) before anything; `--run` needs the owner's terminal and a typed `yes` before the key is read; `--runs 1-10`; `--details`, refused unless the set read is the repository's own file. `ClaudeProvider.isValidModel` stands alone, and `ClaudePrices` knows `claude-sonnet-5-6` (owner, 2026-12-27).
- **The set** (`fixtures/eval/dictations.json`, invented): 8 lines, 21 cases (10 Russian, 9 English, 2 mixed), 19 scored and 2 left for LT3d; one long text; an ideal reply per scored case (`ideal-replies.json`), so that a test shows every scored case can pass.
- **Two corrections of the request** (`LogByTextRequest.system`), both decided by the owner on the live runs' details: candidates are asked for every activity, the best first, none when nothing fits, with no condition ("only when no name in the text says the line" gave none where a line's name sat inside a phrase); and `wake` (waking or getting up) and `bed` (going to sleep) are named (a getting-up read as a bed). No example from the set stands in the text, in either language, and a test keeps it so.

**Size.** The factor at `1f06c40`, as `node scripts/method/slices.mjs` printed it, is 1.03: the median of P2-LT3b 1.03, BH 1.03, P2-LT2c-5 1.11, P2-LT3a 1.10 and U-10 1.00. The plan was ~630 raw, ~650 factored, under the risky limit of ~1050. At `4693d17`, after `main` was brought in, the factor is still 1.03.

**Class: risky**: a secret (the Keychain), paid calls, the assistant. Reviewed `deep`; the owner merges.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 947 | 966   | 19      |
| round-1           | 959 | 978   | 19      |
| round-1 decisions | 959 | 978   | 19      |

The first head against `main` (`4693d17`): 947 net, 1.50 × the estimate of 630. The round-1 head: 959 net (`EvalDictation.swift` +7 for the running totals, `AssistantKeychain.swift` +2 for the empty key, the help text +1, the import check's comment +2). The `round-1 decisions` head changes documents only.

- `MoonShineCore/Sources/MoonShineCore/Services/DictationEval.swift` 464; `LogByTextRequest.swift` +11 −6.
- `Adapters/Sources/moonshine-import/EvalDictation.swift` 316 and `MoonShineImport.swift` +24; `Adapters/Sources/AssistantKeychain/AssistantKeychain.swift` 126; `Adapters/Sources/AIAdapter/ClaudeProvider.swift` +13 −8; `Adapters/Package.swift` +9 −2; `scripts/check-core-imports.sh` +3 −3.
- Not counted: the tests (`AssistantKeychainTests`, `DictationEvalTests`, `EvalDictationTests`, additions to `ClaudeProviderTests` and `LogByTextTests`, `check-core-imports.test.mjs`), the two fixture files and documents.

Where it grew: before any live run the build was 773 net, and 817 after the second critic's findings. The scorer validates every field of the set with its own decoder, and the summary prints every count the critic asked for. The live runs added about 130: `--details` with its rows in Core and the own-set check, the estimate from measured figures, the validator's ambiguous row, and the system text's two corrections.

## Tests first

Every part ran first against a stub that compiles and that no test expects; a test green on the stub was shown failing once with its rule broken by hand, then restored.

- **The build** (before any live run): `check-core-imports.test.mjs` 1 failed, then 4 of 4. `AssistantKeychainTests` 8 failed (16 issues); `noItemIsAbsent` and `noPrintedFormHoldsTheKey` were green on the stub and failed with their rule broken. `theModelCheckStandsAlone` red (5 issues). `DictationEvalTests` all failed (26 issues); the `notJSON` argument case was green on the stub and failed broken. `EvalDictationTests` 12 of 13 failed (48 issues), and after the second critic's findings 8 failed (22 issues); `noTextOfACaseIsPrinted` was green on the stub and failed broken; `theCostIsPerMillionTokens` was green at once and failed with the formula broken (`/1000`).
- **Sonnet 5.6's price**: 2 issues red, then green.
- **After run 1** (`7b7b3eb`): Core 5 failed (12 issues), `aPassedCaseHasNoDetails` green on the stub and failed broken; the command 6 failed (11 issues), `withoutDetailsNoRowIsPrinted` and `--details` given twice green on the stub and failed broken.
- **After run 2** (`a5b4ec4`): 4 failed (11 issues); `theSystemTextHoldsNoExampleFromTheSet` and an activity with no subject, both green on the old code, failed with their rule broken (a Russian example in the text; the validator letting a missing subject pass).
- **The measured estimate for `high`**: 2 failed (4 issues), then green.

## The live runs

All from the owner's own terminal, on `claude-*` models at `low` unless named, the key in a login-keychain item that trusts no program. The calls cost $2.20 in all: the sum of the eight commands' "cost of calls with a reply", which ran sixteen runs (three single runs, four of three runs each, one at `high`). Run 3 below is not one of the comparison's three runs of Opus 5.5. A median, of an even count, is the upper of the two middle calls.

| Run            | Commit    | Model    | Passed  | Cost  | Median, slowest ordinary | Long text |
| -------------- | --------- | -------- | ------- | ----- | ------------------------ | --------- |
| 1              | `dfd06fb` | opus-5-5 | 11 / 18 | $0.18 | 3.4 s, 13.8 s            | 6.3 s     |
| 2, `--details` | `7b7b3eb` | opus-5-5 | 11 / 18 | $0.18 | 3.3 s, 7.9 s             | 6.1 s     |
| 3, `--details` | `a5b4ec4` | opus-5-5 | 19 / 19 | $0.19 | 3.2 s, 5.2 s             | 6.0 s     |

Runs 1 and 2 failed on our request, not the models: the candidates rule (`ru-01`, `ru-03`, `en-01`, three rows of `en-07`) and `bed` (`ru-06`); three cases expected Not mapped where a key fairly fit (`ru-06`, `ru-08`, `en-06`), and `en-07` named a weekday, which code does not read. Each was corrected before the comparison (`lt3c-run1.md`, `lt3c-run2.md`).

**The comparison** (`lt3c-run3.md`, `lt3c-choice.md`): three runs of each model at `low`, 57 scored calls, all on `a5b4ec4`.

| Model          | Passed of 57 | What failed                                                 | Cost of 57 | Median, slowest ordinary |
| -------------- | ------------ | ----------------------------------------------------------- | ---------- | ------------------------ |
| opus-5-5       | 55           | `ru-08` once (cooking or food), `ru-05` once (`dayUnread`)  | $0.57      | 3.1 s, 3.8 s             |
| opus-5-6       | 55           | `en-07` twice                                               | $0.59      | 2.3 s, 4.1 s             |
| **sonnet-5-6** | **54**       | `en-07` three times                                         | **$0.33**  | **1.8 s, 3.2 s**         |
| haiku-5-5      | 52           | `ru-08` twice, `en-07` twice, `en-05` once; two `dayUnread` | $0.02      | 3.5 s, 4.6 s             |

**The default is `claude-sonnet-5-6` at `low`**: the first three are within two of the most passed (55), so the cheapest of them wins; Haiku is three behind. Its weakness, named to the owner before the choice: on `en-07` it gives two rows without a time for things the text mentions in passing, blocked with `noTime`, every time; its six counted rows were right. One run at `high`, for the time only: 18 of 19, the same `en-07`, $0.14, median 2.6 s, slowest ordinary 3.6 s, the long text 8.5 s. So `low` stays the default, and the 120 s limit holds at both.

**The set was used to correct the request, so the score says that a model can follow it, not how it does on the owner's own evenings**; those are judged in LT4b's live check.

After the comparison, as decided: `en-07` lost the two things mentioned in passing (and its opening, which named work), since it is there to time a long text; the table stays as measured, on `a5b4ec4`. A part of the day given as the day (`dayUnread` in `ru-05` and `en-05`) goes to the slice that reads weekdays.

## A flaky test outside the slice

#133 also carries a test fix outside LT3c's scope (owner, 2026-12-27; `Claude outputs/next/pr133-ci-flake.md`). CI's `swift` job failed once on `8d6ada9`, in `RefreshCoordinatorTests.aResignActiveRequestOutranksEveryOtherAndOtherwiseTheFirstIsRecorded` (2 issues). The cause was the test helper `eventually`: it yielded 10,000 times and then returned silently, and on a loaded runner the second import took longer, so the test read the store one import early.

- Reproduced: a temporary 200 ms sleep in `GatedTaskProvider.snapshot` on its second call, not committed. The test failed at the same line as CI on all 8 rows whose expected trigger is not the launch, and `aFailedImportReportsItsKind`, which waits the same way, failed too.
- The fix is in `eventually` only (`ImportTestSupport.swift`, +9 −1): after its yields it waits on the wall clock up to 10 s, which only a broken run reaches; the caller's own check then fails. All 36 uses wait for something that should happen.
- With the fix, both runs passed 1,133 of 1,133 Core tests: with the sleep still in, and without it.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 6      | 11  | 2     |

Round 1 (headless, `deep`, at `c8be9b9`): 25 found, 17 after merging; the six Medium all confirmed by verifiers, one Medium lowered to Low; the other ten Low unverified. No High, so no round 2. The author findings, fixed in the round-1 head, the tests shown failing once with their rule broken by hand (the code was right, so each was green at once):

- **Tests** (the six Medium): each field compared on its own (7 rows; 4 issues with the kind, day, `at` and minutes checks cut); a missing row counted and named (3 issues with `missing = 0`); the refusals the table lacked, a clock the zone skips when summer time starts, a blank line key and name, a category outside the defaults or without a name, an unknown language, 1441 minutes (7 issues with the checks weakened), and the accepted edges (1440 minutes, a summer-time `now`); `--runs 3 --run` (7 issues with the loop cut to one run, 1 with the skipped count not multiplied); the median of an odd and an even count (2 issues with the fastest call as the median).
- `save()` refuses an empty key as `notText` and writes nothing (red first, 2 issues). With several runs, the command prints what was spent so far after each run (red first, 3 issues).
- The no-example test also refuses a run of three words of any case's text in the system text (1 issue with a case's phrase put in).
- Documents: the import check, ADR-0001 and `ARCHITECTURE.md` say the check bans the import, not the calls, which Foundation exposes on Darwin, and ADR-0001 names `Security`; the help text and the spec name the account `claude`, and the dollars only when the price is known; the spec and ADR-0005 say what `--details` prints; the median's convention; this file's comparison table has its slowest calls, and its cost line its runs.

The two owner findings (`Claude outputs/next/pr133-owner-findings.md`), decided in `Claude outputs/next/pr133-round1.md` (2026-12-29), applied in the decisions head, in the spec only:

- `save()` and an item another program made first: `keep`. The risk stands in the spec beside saved by update, and LT3d closes it before Settings saves a key (delete, then add with the app's own access, or the data-protection keychain if the app is signed by then); LT3d's plan says which.
- The rule for choosing the model: `fix`. Every model within two of the most passed is in, and of those the cheapest wins. That is how it was applied; Sonnet 5.6 stays.

The architect read `pr133-fix.diff` (6fc99bbe): clean. `Security` in `CLAUDE.md` rule 3 goes with the next PR on the guard. No round 2.

## Method log

| Column          | Value                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-27                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| Agent           | Claude Code (Opus 5.5); plan-critic twice; one subagent read the provider's pages for Sonnet 5.6                                                                                                                                                                                                                                                                                                                                                                                                            |
| Prompts         | 11 (the plan's request; the plan's approval; then nine during the live runs)                                                                                                                                                                                                                                                                                                                                                                                                                                |
| Δ lines         | +966 −19 production (947 net)                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| Accepted as-is  | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| Review findings | round 1 deep: 0 High, 6 Medium, 11 Low (2 owner: 1 keep, 1 fix)                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| Owner time      | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| Wall time       | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| Tokens / cost   | the plan's critic 189,195 and 184,635 (the second, past ~700 net); the pages' subagent 127,218; the live calls $2.20; the session's cost n/a                                                                                                                                                                                                                                                                                                                                                                |
| Notes           | 2026-12-27. The estimate's figures are measured: about 1,740 tokens in a call, out 160 at `low` (Opus 5.5) and 400 at `high` (Sonnet 5.6); `medium` had no run and takes `high`'s. The models differ at `low`: out per call about 160 (Opus 5.5 and 5.6), 230 (Sonnet 5.6) and 510 (Haiku 5.5), so "about" is a model's guess, the worst case the bound. Before run 1 the owner's firewall blocked the connection; once allowed, every call replied. `main` (#131, then #129) was merged in twice, cleanly. |
