---
slice: P2-LT3d-1
kind: product
class: risky
estimate: 845
factor: 1.13
at: 4ae738bc28ca9b6363c99f0da135858ff247e9c2
---

# P2-LT3d-1 — Settings → Assistant: consent, key, model

The first of LT3d's two PRs (`docs/specs/phase-2-plan.md`, LT3d-1). It follows plan `Claude outputs/next/p2-lt3d-plan.md` revision 2, with the owner's decisions (`Claude outputs/next/lt3d-decisions.md`, 2026-12-30). Nothing is sent: the flow has no caller in the app until LT4b.

- **The key** (`AssistantKeychain`): a look at the item's attributes that never asks for the key; Save deletes the item and adds a new one, never updates it, and says which half did not work. This closes LT3c's risk of an item another program made first.
- **The provider's facts** (`ClaudeFacts`, in the AI adapter): three offered models, the terms of an id, a version per stated fact, the day the pages were read, and a closed list of three page addresses.
- **The stored settings** (`AssistantSettings`): model, effort, the consent record, and the last trouble with the key and with the model, each checked on read. A value of the wrong type is not taken for none.
- **The state** (`AssistantModel`): Keychain calls one at a time off the main actor; consent that a move to other terms writes off; one snapshot of consent, model and effort per Read, which makes the provider.
- **The tab** (`AssistantSettingsView`, `AssistantWords`): the answer line, Model, Effort, five facts, the switch and the key's row. In Demo one sentence, no Keychain call and no page.
- **The opener**: `providerPage`, over that closed list (ADR-0015, amendment of 2026-12-30).

**Size.** The factor at `4ae738b`, as `node scripts/method/slices.mjs` printed it, is 1.13: the median of U-12 1.13, P2-LT3c 1.52, P2-L1 1.82, P2-LT4a 0.59 and P2-LT3b 1.03. The plan was 845 raw, ≈ 955 factored, under the limit then of ~1050. The first build came to 1193 net, past the stop at ~1100, so the work stopped and the owner was asked. On 2026-12-30 the owner raised the limits for risky slices to ~1300 in the plan and ~1500 net while building, and kept this slice as one PR (`Claude outputs/next/size-limits.md`).

**It is the first of the three PRs that measure the new limit** (over 1100 lines at round 1's head). The limit goes back to ~1050 if two of the three show one of: the review ran into its time or money limit; High + Medium under 0.4 per 100 lines; a defect found after the merge that the review should have seen. What this one showed is added after round 1.

**Class: risky**: a secret, consent, stored settings, the assistant. Reviewed `deep`; the owner merges.

## Heads

| Head  | Net  | Added | Removed |
| ----- | ---- | ----- | ------- |
| first | 1193 | 1246  | 53      |

The first head, against the branch point `4ae738b`: 1193 net, 1.41 × the estimate.

| Part                                                    | Planned | Actual |
| ------------------------------------------------------- | ------- | ------ |
| Keychain                                                | 55      | 44     |
| The provider's facts, with `ClaudeProvider.isValidKey`  | 60      | 64     |
| Stored settings                                         | 130     | 114    |
| `AssistantModel.swift`: key, consent, a Read's snapshot | 230     | 408    |
| The tab and its words                                   | 300     | 480    |
| `AppModel`, tab, rows, landing, the opener, packages    | 70      | 83     |

Why it passed 1.4: the plan counted the model's and the view's states, not what each needs around it. The model has the queue, the input a request is counted from, the snapshot, and the rules for late answers about an old key or an old model. The view has a landing per row, four ways of committing the model id, and every state of the key's row with its words.

Not counted: the tests (two new files in the app and one in the adapters, changes in four others), the documents, and the String Catalog: 57 new keys in EN and RU, +1074 −54. A scratchpad script placed the keys, after checking that the file round-trips byte for byte.

## Red and green

- **The adapters, tests first** against stubs that compile: `AssistantKeychainTests` failed on assertions (15 issues in 13 tests), `ClaudeFactsTests` too (9 issues in 5 tests); then green.
- **The app's code was written before its tests.** Core has no new logic here, so rule 4 is not broken, but such tests could be unable to fail. So eight rules were broken by hand in one build, each of which made its own test fail (30 issues in all), and then restored byte for byte:
  - a move to other terms does not write the consent off;
  - the consent ignores the version of "Kept there";
  - a stored model of the wrong type counts as none;
  - a trouble counts for any key, not only the one it was read from;
  - a text that cannot be a key goes on to the Keychain;
  - a key that reads clears the host's refusal;
  - a budget note that was read, with no line, counts as unread;
  - Demo looks at the key.
- **Not shown failing:** the other app tests, among them the queue off the main actor and the snapshot. The first broken by hand could hang the run.
- **Green**, with `main` (#134, #135) merged in: Core 1,179 and the fixtures package's 20; the adapters 739; the app 570 of 570. The merge had one conflict, in `docs/specs/phase-1-see.md`, where both sides wrote next to U-12's live check; the factor at `4cc66d9` is still 1.13.

**From U-12's live check** (owner, 2026-12-30, before this PR was opened): `omnifocus:///` opened OmniFocus with an error, so `OmniFocusLink.app` is `omnifocus:///inbox`, as ADR-0015's amendment of 2026-12-29 foresaw. Its test first, red on the old address (1 issue), then green. Three lines replaced by three, so the net does not change; Added and Removed count them.

One rename on the way: the view's helper `link(_:_:)` read as the C call `link(` in `scripts/check-vault-writes.mjs`. It is now `pageButton(_:_:)`; behaviour is unchanged.

**What stays open:** that looking at the key, and deleting an item another program made, raise no dialog (the owner's live check); that a rebuild with the same certificate is not asked (LT4b's live check). Two keys saved within the date's resolution would share a modification date, so a late answer about the first could be taken for the second's. A key the host refused is not blocked by code: the row says so, and a Read can still try it.

## Method log

| Column          | Value                                                                                                                       |
| --------------- | --------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-30                                                                                                                  |
| Agent           | Claude Code (Opus 5.6); plan-critic once; three subagents read the provider's pages, Apple's documentation and the key page |
| Prompts         | 3 to the first head (the brief; the plan's decisions; the size)                                                             |
| Δ lines         | first head: production +1246 −53 (net 1193); String Catalog +1074 −54                                                       |
| Accepted as-is  | n/a                                                                                                                         |
| Review findings | n/a                                                                                                                         |
| Owner time      | n/a                                                                                                                         |
| Wall time       | n/a                                                                                                                         |
| Tokens / cost   | plan-critic 122,840; the pages 64,776; Apple's documentation 11,090; the key page 26,320; the session's cost n/a            |
| Notes           | 2026-12-30. No live model call and no real Keychain call in the slice.                                                      |
