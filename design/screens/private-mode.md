---
title: Private mode
status: draft-2 (accepted; the owner's answers of 2026-12-31 applied)
date: 2026-12-31
slice: "three steps of its own, after the first slice of the chat's server, which reads `private:` already (`settings-chat.md` § In this order); `Mask` is the rule for every screen built from now on"
changes: "every screen (§ Where a name or a number can leak); [[settings]] § Tabs (General); [[horizons]] § Other room; [[weekly-review]] § The place for private lines; `docs/discovery/vault-contract.md` (`private`)"
artboards:
  [
    mockups/Private-Today.dc.html,
    mockups/Private-Today-All.dc.html,
    mockups/Private-Today-1100-RU.dc.html,
    mockups/Private-Lines2.dc.html,
    mockups/Private-Horizons.dc.html,
    mockups/PrivateMoments.dc.html,
    mockups/PrivateMoments-RU.dc.html,
    mockups/PrivateNames.dc.html,
    mockups/SettingsPrivate.dc.html,
    mockups/SettingsPrivate-RU.dc.html,
    "+ -Dark variants",
  ]
related:
  [
    "[[settings-chat]]",
    "[[today-wide]]",
    "[[lines-2]]",
    "[[horizons]]",
    "[[weekly-review]]",
    "[[coach]]",
  ]
---

# Private mode (draft-2)

**His real plan, without what is nobody's business.** The page stays the page: same rows, same order, same words of MoonShine's. A number of time is `•••`, a private line is `Line 1`, and both step back in grey, so the eye goes to what is there.

**On in one press, off in two.** ⇧⌘H hides at once in every window. The same key later asks `Show numbers and names?`, and nothing is seen before ↩. What has been seen can't be unseen, so the two ways are not alike.

**It hides on the screen itself.** macOS has no way to keep a window out of a shared screen: Apple calls `NSWindow.SharingType.none` a legacy constant and says not to use it for that ([documentation](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none)). So everybody who looks, he included, sees the same page.

Every name and number on the artboards is invented (`demo-data.md` § A chat, and private mode). Six of the 22 lines are private, which is the hard case.

## The three problems

| Problem                                                                | Answer                                                                                                                                                                                                            |
| ---------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| How the hidden looks on dense screens, and `Line 1` when there are six | Hidden things are grey and say little; a drawing made of hours leaves or keeps its rhythm; a name of his own, worth giving from the third private line on (§ What stands instead, § Six private lines)            |
| Not forgetting it                                                      | The word `Hide` beside the eye five minutes before a meeting and during it, or while the display is mirrored. `Private` in the status bar while it is on, and the same words at every `•••` (§ Not forgetting it) |
| Turning it off in front of others                                      | It asks once. In a meeting ↩ keeps it hidden (§ On and off)                                                                                                                                                       |

## What stands instead

| Hidden                                                                                  | Instead                                                                                                          | Why                                                              |
| --------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| a number of time in a cell or at the end of a row                                       | `•••`, `tertiary`; the column keeps its width                                                                    | an empty cell already says something: no budget, no estimate     |
| a number of time inside a sentence                                                      | the part leaves: `3 open · ≈ 35 min est.` is `3 open`                                                            | a sentence with a hole asks for its word                         |
| a drawing made of hours: bars, a ruler, a segment                                       | its rhythm, one size for every week with hours in it; without a rhythm nothing                                   | heights are numbers                                              |
| a block that holds nothing but hours: the week's account, `Outside the lines`           | it leaves, and the table takes the place                                                                         | twelve rows of `•••` are the first thing everybody would look at |
| a private line                                                                          | a grey dot of 8 and `Line 1`, regular, `secondary`                                                               | an ordinary word is passed over; a black bar is stared at        |
| what belongs to it: a task, a goal, a milestone, an agreement, an event of its calendar | the line's name, once: several tasks of one line are one row, `Line 3 · 3 open`; its goals are counted, `1 goal` | rows that can't be told apart are one row                        |
| its reason, its project, its next step, its note                                        | nothing                                                                                                          | the place is empty for many lines anyway                         |
| everything (the third layer)                                                            | bars of 9 in `veil`, their widths by the row and never by the text; every emoji a dot                            | when all is covered no row stands out                            |

**What stays:** the time of day, dates, counts of tasks and sessions, `quiet for 16 days`, states, stars, deadlines in amber. `10:15` says when, not how much. A day's timeline keeps its heights, as every calendar does.

**`Private-Lines2` is the test:** there almost everything is an hour. What remains is a page about rhythm: which lines live, in which weeks, and how often.

A title that names a private thing in its own words stays as he wrote it. MoonShine reads no meaning into titles; Settings says so in its help, and the third layer is there for that.

## Six private lines

`PrivateNames`: five ways on the same thirteen rows.

|                                   | He can tell them apart | What others ask                                                                       |                                                             |
| --------------------------------- | ---------------------- | ------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| **`Line 1` to `Line 6`**          | yes                    | with two nothing, with six: what are the gaps?                                        | taken, it comes by itself                                   |
| **A name of his own, `Evenings`** | yes                    | nothing: it is a name like the others                                                 | taken, for any private line; worth giving from the third on |
| `Private` for all                 | no                     | what is private, six times                                                            | not taken                                                   |
| One row, `6 private lines`        | no                     | little; but tiers and weeks don't add up, and a line that isn't there can't be opened | not taken                                                   |
| Covered                           | no                     | everybody looks at the black bars                                                     | for the third layer alone                                   |

- **The key is one:** `private: true` gives a number, `private: Evenings` that name. The name is his, true and general; it is regular `text`, not grey.
- **A value that can't be read hides.** A slip in the note must not show a name: the line is private, and the note's row in Data says what is wrong.
- **What lies inside a private line is private:** a practice line under it, its folders, projects and tags.
- **A number stays with its line.** It is given in the note's order the first time and kept, so `Line 3` is the same tomorrow and after a new private line above it.
- The name is not a secret name: whoever knows it, finds the line by it.

## On and off

`PrivateMoments`.

- **On:** ⇧⌘H, the eye with a slash in the toolbar, View ▸ `Private Mode`. All windows, the menu bar and the overlay change in one frame, without an animation: a letter that turns into another letter tells both.
- **The eye** has one glyph. Off it is a button like the others, on it is pressed: `control` with the glyph in accent.
- **Off:** the same key, the eye, or a click on any `•••` opens the question under the eye: `Show numbers and names?` · `Show ↩` · Esc. Nothing is seen before the answer.
- **In a meeting, or while the display is mirrored,** the question adds the fact, `A meeting runs until 15:00`, and ↩ is `Keep Hidden`.
- **It survives a relaunch.** The first frame after a launch is drawn hidden; the flag is read before the data.

## Not forgetting it

MoonShine can't see that a screen is shared: there is no public way for an app to ask. It can see two things that come before it.

- **A meeting:** an event with other people, in a calendar he shows. From five minutes before it to its end the eye carries a word: `Hide ⇧⌘H`. The tooltip says why: `A meeting begins at 14:00`. EventKit has one yes-or-no for that, [`hasAttendees`](https://developer.apple.com/documentation/eventkit/ekcalendaritem/hasattendees); no name of anybody is read.
- **A mirrored display,** as in a meeting room ([`CGDisplayIsInMirrorSet`](https://developer.apple.com/documentation/coregraphics/quartz-display-services)).

It is a word on a button, no message: he looks at MoonShine before he shows it, and there it stands. Others see `Hide`, which tells them nothing.

**By itself, if he wants:** two ticks in Settings, both off at first: `when an event with other people begins`, `while the display is mirrored`. It never turns off by itself.

**That it is on** stands in three places: `Private` first in the status bar, the pressed eye, and at every hidden thing the tooltip `Hidden in private mode · ⇧⌘H`. A search that finds nothing says `Nothing found · private mode is on`, whether the thing exists or not.

A link with macOS Focus comes later: a Focus filter would turn it on the same way.

## Settings

`SettingsPrivate`: the first card of the tab **General**, which comes with it (`settings.md` § Tabs has the place). What it hides, three ticks with what each looks like; when it turns on by itself; the private lines with what is shown for them, and the way into the budget note, where they are marked.

- `Everything` ticks the two above it.
- While the mode is on the list shows the names it shows elsewhere, and nothing else.
- Compared: a menu at the eye. It is nearer, but it would open in front of others. Not taken.

## Where a name or a number can leak

The rule is one: **a hidden name or number never leaves Core.** The screens, the menus, the search, the copy, the banners, VoiceOver and the chat's server all read the same masked snapshot (§ SwiftUI). The table is the list to test.

| Place                                                                        | Instead                                                                                                                                                                                                                                        |
| ---------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Rows, headings, the timeline, the inspector, popovers                        | § What stands instead                                                                                                                                                                                                                          |
| The window's title, the Window menu, the Dock's menu, Mission Control        | `Line 1`                                                                                                                                                                                                                                       |
| Tooltips                                                                     | the tooltip of the masked thing; at a hidden one `Hidden in private mode · ⇧⌘H`                                                                                                                                                                |
| Menus with names in them (`Open “…” in OmniFocus`, `Undo Add “…”`)           | the command without the name                                                                                                                                                                                                                   |
| Opening a hidden thing in OmniFocus or Obsidian                              | off, with the reason in its tooltip: the other app would show it                                                                                                                                                                               |
| Search, ⌘K, the lists of names in Add time, Log by text and the coach's line | found by the name it shows, never by its real one                                                                                                                                                                                              |
| Sorting                                                                      | by a hidden number: off. The order on the page is the note's, not the hours'                                                                                                                                                                   |
| Copied text, drag, share, print, an exported picture                         | as on the screen; the status bar says `Copied as the screen shows it`                                                                                                                                                                          |
| The weekly review's copied text                                              | `2 private lines, only in the sums` with the numbers on (`weekly-review.md`); with the numbers off the sums leave too                                                                                                                          |
| The menu bar and the overlay                                                 | `Line 1` and `•••` in place of the running time                                                                                                                                                                                                |
| Banners and Notification Center, the coach's window                          | `Line 1`; a banner sent before the mode came on is replaced. macOS can also hold all banners while the display is mirrored or shared ([Notifications settings](https://support.apple.com/guide/mac-help/mchl205da693/mac)); that is his to set |
| VoiceOver                                                                    | what is drawn: `Line 1, private`; `hidden` for `•••`                                                                                                                                                                                           |
| Status bar, error messages, Settings                                         | a file or a note by its kind: `A note can’t be read`                                                                                                                                                                                           |
| Settings → private lines, lines left out, notes a chat may read              | the shown names; notes as `3 notes`                                                                                                                                                                                                            |
| What was typed: Add time, Log by text, memos                                 | the field keeps what he types; suggestions follow the search                                                                                                                                                                                   |
| Emoji and a calendar's colour of a private line                              | the grey dot; its events in grey                                                                                                                                                                                                               |
| The place in the list                                                        | stays: that there is a line is not hidden                                                                                                                                                                                                      |
| The picture macOS keeps of a window for the next launch                      | none is kept while the mode is on                                                                                                                                                                                                              |
| The chat                                                                     | what the screen shows and no more (`settings-chat.md`)                                                                                                                                                                                         |
| Logs, the backup                                                             | no names in logs, always; a copy is whole, as its caption says                                                                                                                                                                                 |

Not covered, and said in Settings' help: a photo of the screen taken before; other apps; what a title says in its own words.

## Keys

| Key     | Does                                    |
| ------- | --------------------------------------- |
| ⇧⌘H     | hides at once; pressed again, asks      |
| ↩ · Esc | answers the question · leaves it hidden |

⇧⌘H is H for hide, chosen by its letter. ⌘H and ⌥⌘H stay macOS's.

## States

- **No private line:** the second layer is on and does nothing; in Settings `None. Mark one in the budget note: private: true`.
- **All three layers off:** ⇧⌘H opens Settings at the card: a mode that hides nothing would be a trap.
- **A line becomes private while the mode is on:** with the next import it is hidden.
- **Demo:** works as everywhere; Demo has two private lines (§ Acceptance).
- **The coach is on:** its questions come with `Line 1`; `•••` in the month's numbers.
- **`Private` and `Demo data`** may stand beside each other in the status bar.

## Copy

English and Russian: `copy.md` § Private mode.

## SwiftUI

- **`Mask`, a pure function in Core:** a snapshot, the layers, the numbers of the lines → the same snapshot with other names. It is applied once, before any screen model is built. No view holds a real name, so no view can forget to hide it. `.privacySensitive()` marks views one by one, and the one that is forgotten is the leak; it isn't used.
- **Durations** are a type, and one formatter turns them into text; the mode is the formatter's. A test finds every place that formats minutes without it.
- **Drawings** take a `rhythm` in place of `hours`: a view of its own, not a clip of the first.
- The flag, the layers and the numbers given to lines live in the store, since the chat's server reads them.
- The eye is a `Toggle(.button)`; the question a `popover` anchored to it, its default button by `.keyboardShortcut(.defaultAction)`.
- `EKEventStoreChanged` and `NSApplication.didChangeScreenParametersNotification` move the word at the eye; a timer for the five minutes.
- To be looked at: what keeps macOS from saving a picture of the window for the next launch (`disableSnapshotRestoration()` on the window).

## Acceptance

- [ ] Demo with two private lines, all screens, menus, tooltips and VoiceOver labels written out as text in each layer: none holds a real name, a project, a goal or a note of theirs, and none holds a duration. The same check as the deny-list's, for the screen.
- [ ] ⇧⌘H in one frame everywhere, from any window; no frame of a launch shows what is hidden.
- [ ] Turning it off shows nothing before ↩; in a meeting and on a mirrored display ↩ keeps it hidden.
- [ ] A hidden line can't be found, opened elsewhere, copied or dragged by its real name.
- [ ] `Hide` stands at the eye from five minutes before an event with other people until it ends, and while a display is mirrored; nothing else reminds.
- [ ] Bars of the third layer have widths that don't change when the titles do.
- [ ] `Line 3` is the same line after a relaunch and after a new private line.
- [ ] Greyscale and blur: on `Private-Today` and `Private-Lines2` what is hidden is lighter than what is not.
- [ ] A new screen comes with its masked form and its rows in the table above.
- [ ] Russian at 1100 × 700, dark, VoiceOver.

## In this order

`private:` is there before the mode: the first slice of the chat's server reads it from the budget note, and a marked line goes to no chat from then on. Then, after that slice:

1. `Mask` for names, the formatter, ⇧⌘H, the eye, the status bar, the question. Useful alone.
2. The card in General, the names of his own, the third layer.
3. The word at the eye and the two ticks.

`Mask` in Core, applied once before any screen model, is the rule for every screen built from now on, whether the mode is there or not.

## Decisions (owner, 2026-12-31)

For both notes of the round.

1. A private line can have a name of his own, `private: Evenings`, and a name he wrote is always shown. From the third private line on it is worth giving one; before that `Line 1` and `Line 2` do (advice, no rule: owner, 2027-01-01).
2. What is drawn from hours leaves, instead of standing there as `•••`. The columns of numbers keep their width.
3. Turning it off asks once, and in a meeting ↩ keeps it hidden.
4. `Hide` stands at the eye before an event with other people. The two ticks for turning on by itself are off at first.
5. While private mode is on a chat gets no hours either.
6. `When` in the chat's card says that the Claude app has to be open on this Mac, and the first row that names of lines go.
7. `private:` is read by the first slice of the chat's server.
8. The provider's facts, the bundle's format and the protocol's version are read again on the day of the plan.
