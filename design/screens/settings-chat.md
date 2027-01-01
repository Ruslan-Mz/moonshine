---
title: Settings → Assistant, the chat
status: draft-2 (accepted; the owner's answers of 2026-12-31 applied)
date: 2026-12-31
slice: "the read-only MCP server with `private:`, after Log by text; the switch for agreements with C4; the text of notes in a slice of its own (§ In this order)"
changes: "[[settings-assistant]] § Layout, § Later; `docs/adr/0005-…` (what a chat may read)"
artboards:
  [
    mockups/SettingsAssistant-Chat.dc.html,
    mockups/SettingsAssistant-Chat-RU.dc.html,
    mockups/SettingsAssistant-Connect.dc.html,
    mockups/SettingsAssistant-Connect-RU.dc.html,
    mockups/SettingsAssistant-Notes.dc.html,
    "+ -Dark variants",
  ]
related: ["[[settings-assistant]]", "[[private-mode]]", "[[coach]]"]
---

# Settings → Assistant, the chat (draft-2)

**What a chat can read stands in one line at the top of its card,** and the switches are the facts themselves: each row under `What goes` is a sentence and its switch. Turn one, and the sentence above it changes. There is no second list that could say something else.

**One button connects it.** `Connect Claude…` opens MoonShine's extension in the Claude app; there he presses `Install`. No terminal, no file to edit.

**Nothing is held back in silence.** What is off reaches the chat as a number, `6 lines hidden`, and the log says so too.

Every name and number on the artboards is invented (`demo-data.md` § A chat, and private mode). The facts about the provider are real and dated.

## The four problems

| Problem                                      | Answer                                                                                                                                                                                      |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The card: facts and switches, in ten seconds | One line in semibold: `Claude can read 16 lines, their hours, and names`. Under it the same five facts as in the provider's card; `What goes` is four rows with their switches (§ The card) |
| Connecting without a terminal                | One button, one press in the chat app, and the row says `Claude is connected` when its first request has come (§ Connecting)                                                                |
| The list of notes                            | Folders and notes he adds; what stays out stands first, with its reason (§ The notes)                                                                                                       |
| The log                                      | When, what was looked up, what was held back; never the question or the answer (§ The log)                                                                                                  |

## Where it stands

In the Assistant tab, under the provider's card: another recipient, another card, as `settings-assistant.md` § Later foresaw. The tab now has two jobs, so a card he doesn't need is one line, with its triangle: `Log by text  Ready · claude-sonnet-5-6 at Low`. The card that needs a look, or that he was sent to, is open; else the one used last.

## The card

`SettingsAssistant-Chat`: nothing connected; connected with two switches on; the log.

**The first line is the answer,** made from the switches and from private mode: `Nothing goes to a chat` · `Claude can read 16 lines and their hours` · `Claude can read 16 lines, their hours, and names` · `Claude can read 22 lines, their hours, names, and the text of 58 notes` · `Claude can read 16 lines and names, no hours` while private mode is on. The switch at its end is access itself. Under it `Connected since 12 February 2027`.

| Fact            | What it says                                                                                                            |
| --------------- | ----------------------------------------------------------------------------------------------------------------------- |
| When            | `When you ask in the chat and it looks something up. This Mac must be on and the Claude app open; MoonShine needn’t be` |
| What goes       | four rows, below                                                                                                        |
| What never goes | `Keys, file paths, notes that say moonshine_ai: false`                                                                  |
| Kept there      | the terms of the app he connected, with `their page`                                                                    |
| Training        | the same                                                                                                                |

| Row under `What goes`                                   | Switch             | At first | Off means                                                          |
| ------------------------------------------------------- | ------------------ | -------- | ------------------------------------------------------------------ |
| `16 lines by name: state, budget, hours, last activity` | the one at the top | off      | nothing goes: the chat is told that reading is off                 |
| `Names of tasks, events, milestones and goals`          | its own            | off      | counts and times without names: `4 tasks, 2 events`                |
| `6 lines marked private`                                | its own            | off      | `6 lines hidden`, and their hours are in no sum                    |
| `Text of notes · Choose…`                               | its own            | off      | notes are known by nothing; with the switch on, `Text of 58 notes` |

- **A chat reaches this Mac through the Claude app,** one on the phone too. So the app has to be open here, and MoonShine needn't be. For another app its name stands there.
- **The first row names the lines:** their names go with access itself. The second switch is for what stands inside a line. A line whose name is nobody's business is marked private.
- **The switches are independent.** Turning access off dims the others and keeps them as they are.
- **Numbers follow at once:** a line marked private in the budget note moves from the first row to the third.
- **`May write` stands apart,** under a hairline, since it is another kind of permission: `Agreements for the day`, `At once, marked “from the chat”. ⌘Z takes it back`. Off at first. It comes with C4 (`coach.md`); until then the row isn't there.
- With the coach one row more under `What goes`: `Reasons you gave the coach`, off at first (`coach.md` § What it needs from Core).
- **The terms belong to the app.** For the Claude app the two facts are its privacy page's, dated under the card. For any other app both say `MoonShine doesn’t know this app’s terms. Read them before you turn this on`. When the terms MoonShine states change, access turns off and the changed fact is marked, as for the provider.

**Compared: the facts and then the switches, or the switches as the facts.** The first is the provider's card word for word, and there it is right: one consent, one switch. Here four switches under five facts would say every thing twice, and he would have to match the two lists. Taken: one list.

## Connecting

`SettingsAssistant-Connect`.

1. **`Connect Claude…`** writes a small bundle and opens it in the Claude app. In it: MoonShine's name, what the server can be asked, the way to the server inside MoonShine.app, and a key made for this connection. The app shows it with an `Install` button ([Desktop Extensions](https://www.anthropic.com/engineering/desktop-extensions)). The press is his consent to the first row, which stands in front of him; names, private lines and notes stay off until he turns them on.
2. **`Waiting for Claude`** · `Press Install in the Claude app. Nothing goes before that.` · `Cancel`.
3. **`Claude is connected`** as soon as a first request has come with that key. It is a fact and no guess: a file that was opened proves nothing. Under it a question to try, with `Copy`: `What is on today in MoonShine?`
4. **Taking it back, two ways.** The switch: at once nothing goes, the connection stays. `Disconnect…`: the key is void. MoonShine can't remove itself from another app's list, so the question says where that is done.

- The Claude app isn't there: `The Claude app isn’t on this Mac`, `Get Claude`, `Another App…`. Without the app open here a chat with Claude can't reach this Mac, wherever it is held.
- **`Another App…`** copies the few lines an app that takes MCP servers asks for, with a key of its own. Each connected app has its row and its `Disconnect…`; the switches are for all of them.
- MoonShine was moved or deleted: the bundle finds no server, and the app says that in its own words. `Connect Claude…` again mends it.

## The notes

`SettingsAssistant-Notes`, a sheet from `Choose…`.

- **Nothing until he adds it:** `Add a Folder…`, `Add a Note…`. A folder counts with its subfolders.
- **An open folder shows what stays out first,** with the reason: `moonshine_ai: false`, which can be changed in the note alone, or `left out here` with `Put Back`. Then the notes that go, each with a check; a click leaves one out.
- A closed folder is one row: `41 go`, `16 of 19 go`. `×` takes it off the list.
- `58 notes go · 3 stay out`. `A note added to one of these folders later goes too.` That sentence is always there: it is what one forgets.
- The switch for notes can't be on with an empty list: pressed then, it opens the sheet.
- **Private lines in the text of a note** (owner, 2027-01-01). While the switch for private lines is off, MoonShine looks in the title and the text of every note on the list for the key, the name and the other name of every private line, the same but for case. Where one stands the note stays out, with its reason: `names a private line`.
- **What is said in other words it can't see,** and the sheet says so: `MoonShine finds a private line by its name. What a note says about it in other words goes.`
- **The budget note never goes as text,** whatever the switches say: `your budget note`. Its lines go by the first row.
- **In private mode no note's text goes.**

## The log

`Show…`, a sheet. One row for what was asked within a minute: the time, what was looked up in the words of the screens, what was held back. No name, no number of the answer, no line's name.

| What was asked for   | Row                                     | RU                                             |
| -------------------- | --------------------------------------- | ---------------------------------------------- |
| lines                | `lines`                                 | `линии`                                        |
| hours beside budgets | `hours, eight weeks`                    | `часы, восемь недель`                          |
| the day, the week    | `the day` · `the week`                  | `день` · `неделя`                              |
| a period's goals     | `goals of Q1 2027`                      | `цели Q1 2027`                                 |
| one line             | `one line`                              | `одна линия`                                   |
| notes                | `text of 2 notes`                       | `текст 2 заметок`                              |
| an agreement (C4)    | `agreed on a time` · `moved` · `closed` | `договорился о времени` · `перенёс` · `закрыл` |

| Held back by  | Row                                 |
| ------------- | ----------------------------------- |
| private lines | `6 lines hidden`                    |
| names         | `names hidden`                      |
| private mode  | `hours hidden: private mode was on` |
| access        | `nothing` · `the switch was off`    |

The number is that of the lines this answer would have had something of. It is there for the moment he wonders why the chat said it doesn't know. Kept for 30 days on this Mac; `Clear` empties it. On the card: `4 today, the last at 14:32`.

## What the chat is told

Every answer begins with the moment of the data, what could not be read, and what is hidden, as numbers: `6 lines are hidden by the owner’s settings; their hours are in no sum.` `Names are off.` `Private mode is on: no hours.` So its sums can differ from the screen, and it can say why. MoonShine counts, with the functions that draw the screens.

**Private mode is stronger than every switch** (`private-mode.md`): a chat gets what the screen shows and no more.

## Keys

None of its own. Tab and Space, ↩ for the accent button, Esc closes a sheet, ⌫ takes a chosen row off the list of notes.

## States

- **Nothing was asked for 30 days:** `Connected since 12 February 2027 · nothing asked in 30 days`. A connection that sleeps is worth taking back.
- **The lines couldn't be read:** the numbers leave the rows: `Lines by name: state, budget, hours, last activity` · «Линии с названиями: состояние, бюджет, часы, последняя активность».
- **Demo:** `Demo never sends anything.` The card with an invented state; the button is off.
- **Two apps:** two rows with their `Disconnect…`; the first line says `Claude and one more app can read …`.

## Copy

English and Russian: `copy.md` § Settings → Assistant: a chat reads MoonShine.

## SwiftUI

- The card is a `Section` of the tab's `Form(.grouped)`; a closed card a `DisclosureGroup` with the state as its label. The facts are the `Grid` of the provider's card; the rows under `What goes` are `Toggle(.switch)` inside its second column.
- The first line is one Core function over the switches, private mode and the counts; a test goes through all combinations.
- Connecting: the bundle is a file in a temporary folder, opened with `NSWorkspace.open(_:withApplicationAt:configuration:)`; the app is found by its bundle identifier. It is a zip with a `manifest.json` ([MCPB](https://claude.com/docs/connectors/building/mcpb)); its command starts the server inside MoonShine.app, so an update of MoonShine is an update of the server.
- The key of a connection is in the bundle and, as a hash, in the store. It is no secret against someone who uses this Mac; it tells one connection from another and can be made void.
- **`Connected` hangs on a request, not on a handshake.** Since revision 2026-07-28 the protocol has none: every request carries its version and who asks. Older apps still begin with `initialize`. The server answers both ([Versioning and Compatibility](https://modelcontextprotocol.io/specification/draft/basic/lifecycle)), and in both the key is what counts, not the name an app gives itself.
- The switches, private mode, the list of notes and the log live in the store, not in the app's defaults: the server reads them while the app is closed.

## To be looked at on a Mac

1. What the Claude app shows between opening the bundle and `Install`, and whether it comes forward by itself.
2. Whose name macOS puts into its question when the server opens a note in a guarded folder (Documents, iCloud Drive). A program started by the Claude app may ask in that app's name. If so the text of notes comes through MoonShine's store and not from the file.

## In this order

- **1:** the server and the card with its first three rows, the connection, the log. It comes after LT4b and before phase 4 (owner, 2027-01-01). This slice reads `private:` from the budget note: a line he has marked goes to no chat from the first day on, and the third row, its switch and `6 lines hidden` are there with it.
- **With private mode** (`private-mode.md`), which comes after: the chat gets what the screen shows. Until then the caption under the card is its first sentence alone.
- **2:** the text of notes and its sheet.
- **C4:** `May write`.

## Acceptance

- [ ] A new user: nothing is connected, every switch is off, no server answers.
- [ ] The first line, the rows and an answer of the server agree for every combination of the switches, private mode on and off (one test over the function that builds the answer).
- [ ] `Connected` stands there after a request with this connection's key, and never before.
- [ ] After the switch, after `Disconnect…` and after ⇧⌘H the next request gets the new answer; no restart of either app.
- [ ] An answer names what is hidden as numbers, and holds no name of a hidden line, no path and no key.
- [ ] From the first slice on: a line with `private:`, with a name of its own or with a value that can't be read too, is in no answer while its switch is off, and `6 lines are hidden` says so.
- [ ] While the switch for private lines is off, a note whose title or text holds the key, the name or the other name of a private line, in any case, is in no answer, and the sheet gives the reason. With the switch on it goes.
- [ ] The budget note is never given as text. In private mode no note is.
- [ ] A note with `moonshine_ai: false` is never read, whatever folder it lies in and however it was added.
- [ ] The log holds no name, no line, no number of an answer.
- [ ] Both links open the page the facts were read from; the date is the day it was read.
- [ ] Russian, dark, VoiceOver; no red, no amber.

## Sources

The facts about the chat on 31 December 2026: a deleted chat leaves their storage within 30 days, a flagged one is kept up to 2 years and its scores up to 7, and with model improvement allowed up to 5 years ([Anthropic Privacy Center](https://privacy.claude.com/en/articles/10023548-how-long-do-you-store-my-data), page of 1 July 2026). They are for a personal account; a company's account has its own terms, and the page is read again when the slice ships.
