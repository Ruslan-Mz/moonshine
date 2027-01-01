---
slice: P2-LT3d-2
kind: product
class: risky
estimate: 805
factor: 1.01
at: ea03cf2f29953b6d363b548bc03054b692eaab2e
---

# P2-LT3d-2 — Settings → Assistant: what goes with a text

The second of LT3d's two PRs (`docs/specs/phase-2-plan.md`, LT3d-2). It follows § 6 of plan `Claude outputs/next/p2-lt3d-plan.md` revision 2, with the owner's decisions (`Claude outputs/next/lt3d-decisions.md`); no second plan and no critic run (`Claude outputs/next/pr138-round1.md`). Nothing is sent: the flow has no caller in the app until LT4b.

- **The names that go** (`NamesThatGo`, Core): chosen from the mapping and the hours the app holds, or none. One line left out, or gone, keeps a name here.
- **The name the model chose** (`known`): in the reply only when names are sent; checked against what was sent; tried after the owner's own word.
- **The eval's names**: six invented ones with their lines, so `ru-10` and `en-08` are scored.
- **The lines left out** (`AssistantSettings`, `AssistantModel`): a list that does not read is never "none"; a line that has gone stops everything until it is settled.
- **The tab** (`WhatGoesWithAText`, `LeftOutSheet`): `What it needs`, the third card, the sheet, the two problems.
- **Demo's state** (`DemoAssistant`): its own model, in memory.

**Size.** The factor at `ea03cf2`, as `node scripts/method/slices.mjs` printed it, is 1.01: the median of P2-LT3d-1 1.49, U-16 0.87, U-15 1.94, P2-HZ1 1.01 and U-13 0.82. 805 raw, ≈ 813 factored. Under 1100 lines, so it is not one of the three PRs that measure the new limit.

**Class: risky**: the assistant, what is sent, stored settings. Reviewed `deep`; the owner merges.

**Decided while building**, for the review to look at:

- A name the reading's own lookup gives no line for does not go either: the reply could only be dropped.
- When the owner keeps their own word, the line stays and the row says `proposed` and `edited`. When they pick another line, the entry stores their own words: the chosen name there would move its later entries.
- Demo has a model of its own, beside Live's. The tab is made anew when the source changes, so a half-typed model id is not committed to the other source.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 812 | 906   | 94      |
| round-1           | 828 | 924   | 96      |
| round-1 decisions | 829 | 925   | 96      |

Against the branch point `ea03cf2`. The round-1 decisions head changes comments and documents only. From the reviewed head to the round-1 head, +36 −20 in five production files. Not counted: the tests (two new files, changes in five others), the documents, the eval's fixtures, and the String Catalog: 39 new keys in EN and RU, +1166 −2. A scratchpad script placed the keys, after checking that the file round-trips byte for byte; another made the documents' replacements, each of a text that occurs once.

## Red and green

- **Core, tests first** against stubs that compile: 14 of 1,222 tests failed, 38 issues, all on assertions; then green. The pin of the request without names passed from the start, as it should: it holds what LT3c measured.
- **Some Core tests could not fail against an empty stub**, since they expect no name. Seven rules were broken by hand in one build, and each made its own test fail (9 tests, 21 issues in all): a name without a line, a name on a line that is gone, an ignored name, a list that does not read, the request without names, the owner's own word first, and the owner's words on a line they picked.
- **The app's code was written before its tests.** Ten rules were broken by hand in one build (12 tests, 29 issues). Nine made their own test fail:
  - `Done` keeps a line that has gone;
  - an unreadable list is changed only by `Done`;
  - a line that has gone stops the Read;
  - nothing is called gone while the lines are unread;
  - the names counted are the request's;
  - a list with a key twice does not read;
  - a switch stored as something else is off;
  - names go only from hours read in full;
  - Demo has its own model.
- **The tenth was not caught**: hours that have not been read yet, hidden by a fallback for having no feed. It got a test of its own, which failed with that rule broken once more (1 issue).
- All files were restored byte for byte.
- **A test found a defect**: with one group the sheet left its first column empty. On a tie the left column is now the longer one.
- **Green:** Core 1,222 and the fixtures package's 20; the adapters 739; the app 624 of 624.

**What stays open:** an inflected form of a left-out line's name inside an activity name still goes (accepted, owner, 2026-12-30). The names are chosen from the hours the app holds: at least the last 365 days, and all of last year; an older entry on a line left out is not seen (accepted, owner, 2027-01-01). A line ticked while macOS's key dialog waits does not change the Read already pressed. How well the model uses the names is not known until the owner's one paid run, after the merge and before LT4b. The sheet, the popover and VoiceOver are seen only in the live check.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 7      | 7   | 1     |

Round 1 (headless, `deep`, at `92f70ce`; the reviewers read a copy of the head and could not build the app). No High, so no round 2. The 13 author findings, fixed in the round-1 head:

- **Medium, code:**
  - a name spelled another way, in case, accents, width or spaces, than one that stays here went; now it stays too (test first: 6 issues, then green);
  - a left-out line that came back while the sheet was open fell off the list at `Done`; the sheet now keeps the lines it opened with, and what it did not show stays on the list;
  - the menu of a line that has gone takes the keyboard on landing also while macOS's keyboard navigation is off.
- **Medium, tests:** the names go away when their line is left out while the switch is on, and exact names pass from the store to the tab (one Live test for both); a space at the end of aTimeLogger's name. The Demo test compared two empty lists; it now says that no name goes there, and so does the design.
- **Low, tests:** a mapping rule on a category that is not sent; a chosen name on a Life ops category.
- **Low, documents:** which names go, the order in which the chosen one is tried, what stops a Read, the Assistant's row in `settings.md`, and the comment on `maxReplyBytes`.

Four of the rules with new tests were broken by hand in one build; each made its test fail (5 tests, 6 issues), and the files were restored byte for byte. Not shown failing: the keyboard landing, which has no test and is in the live check, and the space at the end alone, since the comparison of spellings now covers it as well. Green on the round-1 head: Core 1,223 and the fixtures package's 20, the app 626 of 626; the adapters are unchanged.

The owner finding (Medium, `SourceFeed.swift:74`: the names are chosen from the days the app holds, while the spec said all stored hours) was decided on 2027-01-01, in `Claude outputs/next/pr142-round1.md`: the window is accepted, and the spec, the design and the comments now say it. The logic is unchanged.

## Method log

| Column          | Value                                                                                                                                 |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-31                                                                                                                            |
| Agent           | Claude Code (Opus 5.6)                                                                                                                |
| Prompts         | 1 (go on to LT3d-2)                                                                                                                   |
| Δ lines         | first head: production +906 −94 (net 812); round-1 head: +924 −96 (net 828); String Catalog +1166 −2                                  |
| Accepted as-is  | n/a                                                                                                                                   |
| Review findings | round 1 deep: 0 High, 7 Medium, 7 Low (1 owner); the 13 author findings fixed in the round-1 head, the owner one in round-1 decisions |
| Owner time      | n/a                                                                                                                                   |
| Wall time       | n/a                                                                                                                                   |
| Tokens / cost   | n/a                                                                                                                                   |
| Notes           | 2026-12-31. No live model call and no real Keychain call in the slice.                                                                |
