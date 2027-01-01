---
slice: DOCS-design-five-rounds
kind: docs
class: risky
estimate: n/a
factor: n/a
at: 6b786d55d0a75d77073edf647b89801a35a4ae8f
---

# DOCS-design-five-rounds — the chat and private mode, the coach, the timer's panel, first steps, Every day

Five design rounds accepted by the owner, moved from `Claude outputs/` into `design/` with the owner's decisions applied. Documents only; no app code.

| Round | Folder in `Claude outputs/` | New notes                                             | Artboards                                                                      |
| ----- | --------------------------- | ----------------------------------------------------- | ------------------------------------------------------------------------------ |
| 10    | `design-access-privacy/`    | `screens/settings-chat.md`, `screens/private-mode.md` | `SettingsAssistant-Chat`, `-Connect`, `-Notes`, `Private*`, `SettingsPrivate*` |
| 9     | `design-coach/`             | `screens/coach.md`, `screens/checkpoints.md`          | `Coach-*`, `Checkpoints-Today`                                                 |
| 11    | `design-timer-overlay/`     | `screens/overlay.md`, `screens/focus.md`              | `Overlay*`, `MenuBarTimer2`, `TimerStates2`, `Today-Running`, `TimeDay2*`      |
| 12    | `design-first-setup/`       | `screens/first-setup.md`                              | `Setup-*`, `SetupStates*`                                                      |
| 13    | `design-every-day/`         | none: it extends `screens/add-time.md`                | `AddTime-EveryDay*`                                                            |

148 artboards, byte for byte as the rounds left them (compared with `cmp`). The passages of the five `additions.md` went in by the table's order.

## Where two rounds met, and what won

- **⌘L in Add time:** the owner's decisions (2026-12-24, 2027-01-01) win over round 13's boards and passages. Once Log by text is set up, ⌘L starts in the text, then the table, then the rows, and round; without it, in the table, then the rows. The boards' key line `⌘L the text, then the rows` is void, and `add-time.md` says so.
- **Settings → Time:** round 9's row, with round 11's `The timer` in place of `Activity palette`.
- **Two components named `PlaceRow`:** round 9's, Today's three places, is now `TopPlaceRow`. Round 11's keeps the name, since round 12 uses it.
- **When the coach shows its question:** round 11's two rows "In front" stand before round 9's "another app".
- **Which lines are work** is asked in Time's Day (round 11), no longer on the timer's first open.
- **Time's Day:** round 11's drawing replaces the proportional lanes, the clusters, the zoom and the marks lane. **Today's Tracked lane** goes; `Today so far` comes with the phone's records.
- **The strip in Add time** has no legend and no tail (round 13), for everybody.
- **Waking in Russian** is «пробуждение», getting up «подъём» (round 13), in Log by text too. Time's built string with «подъёма» is left until its file is next touched.
- **The order after LT2c-5** (owner): U-19a the day's list, U-19b `Every day`, then LT2c-4 the strip.

Changed beyond the rounds' text: the strings tables of the new notes moved to `copy.md`, with pointers left behind; `Settings → Time` in `copy.md` lost the strings round 11 made obsolete; the coach's ADR is named without an ADR reference, because it is not written (number 0025 is kept for it); the notes' references to their own `additions.md` were rewritten.

One line outside `design/`, by the owner's decision of 2027-01-01: in `docs/specs/phase-2-plan.md` the paid eval run with the names on moves after WD, still before LT4b offers the switch.

## Left for their slices

None of these passages is in the contracts, ADRs or specs yet. Sections are those of the round's `additions.md` unless a design note is named. Where the source names no slice, the last column says "not named".

| For                          | Passage                                                                                                                                                                                                                        | Source                                                     | Comes with                                 |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------- | ------------------------------------------ |
| vault contract               | `private` on a `lines:` item: how each value reads, nested lines, the number N                                                                                                                                                 | round 10, § 14.1                                           | the first slice of the chat's server       |
| vault contract               | `numbers:` in a month's note, `gate:` in a horizon's note; read, never written                                                                                                                                                 | round 9, § 12, last paragraph                              | the coach's month, after the coach's ADR   |
| vault contract               | any folder, `tasks:` beside `omnifocus:`, `block` optional                                                                                                                                                                     | round 12, § 10.1                                           | FS-1                                       |
| vault contract               | the check in place of the banner; six new kinds (`fileNotRead`, `nameNotInTasks`, `keyNotKnown`, `typeNotKnown`, `blockEndsEarly`, `quotesInName`); `noteNotRecognised` for a new note; reasons for it and for `malformedYAML` | round 12, § 10.1                                           | FS-2b                                      |
| `atimelogger-contract.md`    | `background` on an activity; an older app calls a file with it invalid as a whole                                                                                                                                              | round 11, § 12.2                                           | Time's Day                                 |
| `atimelogger-contract.md`    | MoonShine adds rules at the end of `activities:`; `leaks` never without his answer                                                                                                                                             | round 12, § 10.2                                           | FS-5                                       |
| ADR-0005                     | `private:` before private mode; what is off is told as a number; the connection's key; both protocol generations; the 30-day log                                                                                               | round 10, § 14.2                                           | the first slice of the chat's server       |
| ADR-0016                     | two devices, one timer; the background session; `activity` on a session; the check after sleep                                                                                                                                 | round 11, § 12.1                                           | TM1                                        |
| ADR-0016                     | a typed wake or bed; typed and dictated entries changed and deleted before TM5; an overlap shown, both count; getting up is no boundary                                                                                        | round 13, § 8                                              | U-19a (changing), U-19b (wake and bed)     |
| ADR-0022                     | the mode, the quiet hour, `top3Open`, the limits 4 and 8, and the rest of that table                                                                                                                                           | `design/screens/checkpoints.md` § What changes in ADR-0022 | the coach's ADR, or an amendment before DC |
| ADR-0022, ADR-0023, the spec | `DayBoundaries.resolve`: "then the one he said himself, typed or dictated, confirmed most recently"                                                                                                                            | round 13, § 8                                              | U-19b                                      |
| ADR-0004, ADR-0015           | "the vault" is a folder of text notes; `CreateNote` for `Lines.md`; the data folder's writer on the allowlist of `scripts/check-vault-writes.mjs`                                                                              | round 12, § 10.3                                           | the FS slices that need them: not named    |
| the coach's ADR (0025)       | to be written: agreements, the coach mode, boxes of the listed notes as an exception to the vault contract                                                                                                                     | `design/screens/coach.md`                                  | before C1a                                 |
| `phase-2-plan.md`            | Time's Day before the timer; TM3 in two; TM4 without `Today so far` and the Tracked lane until 3b; DC without floors and `not started`                                                                                         | round 11, § 12.3                                           | Time's Day, TM and DC                      |
| `phase-2-plan.md`            | § Pending design rounds, "Before DC": done; its place in Settings is the Time tab's first card                                                                                                                                 | round 9, § 12                                              | DC                                         |
| `phase-2-plan.md`            | LT2c types a wake and a bed with the table; LT2c-4 is the low strip alone                                                                                                                                                      | round 13, § 8                                              | U-19b, LT2c-4                              |
| `ROADMAP.md`                 | the First steps row                                                                                                                                                                                                            | round 12, § 10.4                                           | the first FS slice                         |
| the tests                    | the five `rules.py` stay outside the repository; their invented days become the first tests                                                                                                                                    | each round's folder                                        | the slice that builds each rule            |

The keys of rounds 9, 10 and 12 share the contract's next number: whoever comes first takes v0.11 (round 12, § 10.1). Whether ADR-0023's anchors and the rows of `Every day` are one list or two is P2-R2's question (round 13, § 8).

## Checks on the text

- **Names, numbers and dates:** a scratchpad script listed the words, dates and links of the five rounds that stand in no file of `design/`, `docs/`, `fixtures/` or the String Catalog, and the session looked through that list. It found nothing that reads as a real person, address or path; the links are public pages. This is a look by eye: a session has no copy of the owner's data to compare with, so it can't prove that everything is invented. The guard's scan at the push is a second check.
- **Against the sources:** a script compared the added lines of `design/`'s Markdown with the rounds' own Markdown. Of 2,635 lines, 134 are in neither the rounds nor the old text; the session went through those, most of them cut at 260 characters. Another script listed the quoted passages that stand nowhere in `design/`: those in the table above, and ones joined into an existing sentence or adapted as the decisions ask. The lines moved word for word were compared by script, not all read.

Risky: `.dc.html` artboards are no plain path of `scripts/guard/plain-rules.mjs`, so the owner merges.

## Method log

| Column          | Value                                                                                                                                                                                                                                                                                                                                   |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2027-01-01                                                                                                                                                                                                                                                                                                                              |
| Agent           | Claude Design (the five rounds); Claude Code (Opus 5.6) for the decisions, the passages and the PR; no subagent                                                                                                                                                                                                                         |
| Prompts         | 2 (the owner's messages announcing and starting this PR)                                                                                                                                                                                                                                                                                |
| Δ lines         | 0 production; design: seven notes, 148 artboards, 19 changed files; one line of a spec                                                                                                                                                                                                                                                  |
| Accepted as-is  | n/a                                                                                                                                                                                                                                                                                                                                     |
| Review findings | n/a                                                                                                                                                                                                                                                                                                                                     |
| Owner time      | n/a                                                                                                                                                                                                                                                                                                                                     |
| Wall time       | n/a                                                                                                                                                                                                                                                                                                                                     |
| Tokens / cost   | n/a                                                                                                                                                                                                                                                                                                                                     |
| Notes           | 2027-01-01. **How the files were written:** artboards and new notes were copied with `cp`; the passages and the corrections after them were written by scripts in the session scratchpad (`place.py`, `tidy.py`, `fix2.py`), not through the Edit tool, because of their number and length; the scripts stop when an anchor is missing. |
