---
title: Settings → Assistant
status: draft-2 (accepted; the owner's answers of 2026-12-24 applied)
date: 2026-12-24
slice: LT3d (`docs/specs/phase-2-plan.md`); the second provider is AP2's
artboards:
  [
    mockups/SettingsAssistant.dc.html,
    mockups/SettingsAssistant-None.dc.html,
    mockups/SettingsAssistant-Check.dc.html,
    mockups/SettingsAssistant-Lines.dc.html,
    mockups/SettingsAssistant-Later.dc.html,
    mockups/SettingsAssistant-None-RU.dc.html,
    "+ -Dark variants",
  ]
related: ["[[settings]]", "[[log-by-text]]"]
---

# Settings → Assistant (draft-2)

One tab that answers three questions in this order: **does it work, to whom does my text go, what goes with it.** Every name and number on the artboards is invented (`demo-data.md` § Settings with the Assistant). The two facts about the provider are real and dated.

**Built in two PRs** (owner, 2026-12-30). LT3d-1 has the tab with the first line, `Model`, `Effort`, the provider's card and the key. LT3d-2 has `What it needs`, the third card (§ 3) with its sheet and its two problems, and Demo's invented state. LT4b, which has the window, adds the landing of § Arriving from Log by text and `⌘W goes back to your text`.

## Layout

The native `Settings` window, 640 wide as every tab (`settings.md` § Tabs). Drawn at full scroll height; the window itself is at most 720 high and scrolls. At that height consent and key are both in view when the tab opens.

With the chat's card (`settings-chat.md`) the tab has two jobs. A card he doesn't need is one line then, with its triangle: its name, and at the end its first line in short (`Ready · claude-sonnet-5-6 at Low`; `Consent on since 5 February 2027 · key saved`). Open is the card with a problem or the one he was sent to, else the last one used.

### 1. One card per feature: `Log by text`

- **First line: the answer.** `Ready · a text is read when you press Read`, `Two things to set up · consent and a key`, or `Nothing is sent now · the key can’t be read, and a line left out has gone`. A key the host refused and a model it does not offer do not stop a Read: alone they say `The last text wasn’t read · the key isn’t accepted`; beside a stop that does, `Nothing is sent now` leads and names them all (owner, 2026-12-31).
- **What it needs**, as small buttons: `Consent` · `Key` · `Model`. A check for what is there, `○` for what is not set up yet, `●` for what was set up and now stops it, always with a word (`off`, `none`, `can’t be read`, `not accepted`, `not offered`). `Lines` joins them only while it stops something. Pressing one goes to its row below.
- **Model**: an editable field with a menu of the ids MoonShine has measured, the default first. Any other id can be typed; it is stored on Return and on leaving the field, trimmed. Text that is no model id is not stored: the field goes back and the row says why. The menu has `claude-sonnet-5-6` (the default), `claude-opus-5-5` and `claude-haiku-5-5`; `claude-opus-5-6` was measured and is not offered (§ What the tab needs from LT3d, 5).
- **Effort**: `Low` · `Medium` · `High`.
- A later feature is one more card like this, with its own model and effort. With two providers the card gains `Provider` above `Model`.

### 2. One card per provider: `Claude`, `api.anthropic.com`

The title carries the host as the endpoint rule names it (`docs/specs/phase-2-plan.md` § Rules). The card holds everything that belongs to that host.

- **The consent is five facts and a switch.** No paragraph:

  | Fact            | What it says                                                                                                                                                                                                                         |
  | --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
  | When            | `Only when you press Read, one text at a time`                                                                                                                                                                                       |
  | What goes       | `The whole text, the names and ids of 9 lines and 9 Life ops categories, and the names of 34 activities`                                                                                                                             |
  | What never goes | `Logged hours, tasks, notes, calendars`                                                                                                                                                                                              |
  | Kept there      | `Up to 30 days. If a text is flagged under their usage policy, up to 2 years, and their safety scores for it up to 7 years; longer if the law requires it` · `their page` (owner, 2026-12-30; the artboards show the older sentence) |
  | Training        | `Not used to train models` · `their page`                                                                                                                                                                                            |

- **The terms belong to the model.** The two facts above are for the offered models. For any other id both say `MoonShine hasn’t checked this model’s terms. Read their page before you turn this on`. Moving to a model with other terms turns the switch off, in both directions, and another typed id does too; only a press turns it on again (owner, 2026-12-30).
- **`What goes` is always true.** Until the lines have been read, and while the list of lines left out stops everything, it has no numbers: `The whole text, the names and ids of your lines and Life ops categories`, with `, and the names of your activities` while their switch is on. Its numbers follow the choices in the third card at once: leave a line out and the 9 becomes 8. So the text he agreed to and what is sent cannot drift apart.
- **The switch names the act:** `Send my texts to api.anthropic.com`. Off: `Off. Nothing goes there until you turn this on`. On: `On since 5 February 2027`. Turned off again: `Off since 9 February 2027. Texts read before that stay there as long as “Kept there” says`.
- Under the card: `“Kept there” and “Training” as their pages said on 30 December 2026.` A year later the sentence shows its own age.
- **Key**, one row; nothing is drawn until the Keychain has answered:

  | State                                | Row                                                                                                                   | Buttons                                  |
  | ------------------------------------ | --------------------------------------------------------------------------------------------------------------------- | ---------------------------------------- |
  | none                                 | secure field `Paste the key`; `It goes into this Mac’s Keychain, and MoonShine never shows it again.` · `Make a key`  | `Save` (↩), off while the field is empty |
  | saved                                | `Saved in the Keychain on 5 February 2027`                                                                            | `Replace…` · `Remove`                    |
  | can’t be read                        | `●` `The key is in the Keychain but can’t be read — press Try Again and allow it when macOS asks, or replace the key` | `Try Again` · `Replace…` · `Remove`      |
  | saved, refused by the host           | `●` `api.anthropic.com did not accept this key on 9 February, 09:20 — replace it`                                     | `Replace…` · `Remove`                    |
  | the Keychain did not answer (LT3d-1) | `●` `The Keychain didn’t answer — try again`                                                                          | `Try Again` · `Replace…` · `Remove`      |

  Under any of them, after a press that did not work: `This can’t be a key: …`, `The old key couldn’t be removed from the Keychain — it is still there` or `The Keychain didn’t take the key — try again` (`copy.md`). No dots, no last four characters: nothing of the key is on screen after Save. `Replace…` turns the row back into the secure field; Esc leaves the old key in place. `Remove` asks once, natively: `Remove the key from the Keychain?` `Remove` · `Cancel`.

### 3. `What goes with a text`

For every provider alike, so a choice is made once.

- **Names of your activities**, a switch, off by default. `So your own word for something finds the name you already use. At most the 200 most used; never one without a line or a Life ops category, or on a line left out.` When on: `34 names go now` and `Show…`, a popover with exactly those names, in the order they are sent. With no name there is no `Show…`. `No name goes: the aTimeLogger mapping file can’t be read` and `No name goes now: the logged hours haven’t been read in full` stand in the count's place: the names are chosen from the mapping and from the hours the app holds, at least the last 365 days, and all of last year (owner, 2027-01-01, PR #142 round 1), or not at all.
  - A name goes when it stands on a line or a Life ops category, and never when it stands on a line left out. A name known under several lines (the mapping, the history) goes only when none of them is left out; when in doubt it does not go (owner, 2026-12-26, PR #127 round 1).
  - A Life ops category that was never renamed goes by its id alone. The consent may say more than is sent, never less, so its text stays.
- **Lines left out** shows only the exceptions: `👨‍👩‍👧 Family ×` `🧘 Core practice ×`, or `None. The names of all 11 lines go`. The short list is what he needs to recognise a year later. `×` puts a line back. While the lines have not been read the row says so and has no button.
- **`Choose Lines…`** (`SettingsAssistant-Lines`) opens a sheet with all lines in their groups, in two columns. A tick means left out. A group's own box ticks the whole group. `3 of 25 left out`, `Cancel`, `Done`. Twenty-five lines in six groups fit without scrolling.
- Under the row, while a line is left out: `9 of 11 line names go. MoonShine still finds the other 2 in a text, on this Mac.` Under the card: `Your text always goes whole, even where it names a line left out.`

## When the list of lines needs a look

`SettingsAssistant-Check`. Nothing is sent while either stands (`AIFailure.leftOutStale`, `.leftOutUnreadable`).

- **A line left out has gone from the budget note.** `“calligraphy” was left out and is no longer in the budget note` / `Nothing is sent until you settle this: under a new name it would go.` The reason is said because the stop is otherwise puzzling. Two ways out, and each is an answer:
  - `It Has a New Name…`: a menu of the lines, in their groups; the one chosen is left out instead. A line already left out is not in it.
  - `Take It Off the List`: the line no longer exists.
  - `Choose Lines…` stays beside them. The sheet shows only the lines there are, so its `Done` keeps the one that has gone on the list until it is settled. Its lines are those it opened with, whatever an import brings meanwhile.
- **The list can’t be read.** `The list of lines left out can’t be read` / `Nothing is sent until you make it again.` One button, `Choose Lines…`: the sheet opens with no ticks and the note `The old list is gone; tick the lines to leave out again`, and only `Done` stores it. `None` is an answer too, once he has pressed Done.

## Arriving from Log by text

`⇧⌘↩` in the window opens this tab on the thing that stopped the reading. The row is scrolled into view, gets the keyboard, and VoiceOver reads it.

| `AIFailure`                     | Lands on                                                                           |
| ------------------------------- | ---------------------------------------------------------------------------------- |
| noConsent                       | the switch                                                                         |
| noKey                           | the secure field                                                                   |
| both                            | the switch; turning it on moves to the key field                                   |
| keyUnreadable                   | `Try Again`                                                                        |
| unauthorized                    | `Replace…`, with the refused row above                                             |
| notConfigured, modelNotFound    | the model field; `modelNotFound` adds `api.anthropic.com doesn’t offer this model` |
| endpointRefused                 | the address field (AP2); until then the tab, on no row (owner, 2027-01-01)         |
| leftOutStale, leftOutUnreadable | the first button of that problem                                                   |

When the last thing is in place the first line turns to `Ready`, and for this visit adds `⌘W goes back to your text`. Nothing is read by itself: Read is still his press.

## Keys

- ⌘, opens Settings on the tab used last; ⌥⌘, on what needs a look (`settings.md` § From the status bar to the row). Tab and ⇧Tab go through the controls, Space presses a switch or a button, ↩ saves the key or presses `Done`, Esc leaves a replacement or the sheet, ⌘W closes.
- No other shortcut, and none on a letter: this window has text fields.

## Later: a second provider (AP2)

`SettingsAssistant-Later`. `Add a Provider…` opens a card with an `Address` field on top; the title takes the host from it as he types.

- **A server on this Mac:** `Where` says the endpoint rule's sentence, `Sent to a server on this Mac (localhost:8127). MoonShine can’t see where that server sends it.` `Kept there` and `Training` say `MoonShine can’t say: it depends on that server`. The key row says `Only if the server asks for one`.
- **Another host:** the two facts say `MoonShine doesn’t know this provider’s terms. Read them before you turn this on`.
- **Consent and key belong to the host, not to the card.** Changing the host in the address turns the switch off and asks for the key again; the saved key is never sent to another host.
- Cards of providers no feature uses are one line: `Consent on since 5 February 2027 · key saved`, opened with their triangle.
- Read access for a chat (MCP, ADR-0005) is another recipient with its own card: `settings-chat.md`. Its facts and its switches are the same rows.

## Demo

The tab opens in Demo with one line on top: `Demo never sends anything.` Under it stands an invented state, kept in memory only: consent on, a key saved, Sonnet 5.6 at `Low`, Demo's own lines (owner, 2026-12-30; this replaces "shows what is stored"). Demo touches neither the Keychain nor the stored settings, and opens no page. Every control works on that state, a pasted key is dropped and only its day kept, no activity name goes until one is typed there, and all of it starts again with the app. A change of source makes the tab anew, so what was typed under one never reaches the other.

## Copy

EN and RU for every string: `copy.md` § Settings: tabs and the Assistant. Rules for this tab:

- **Short and exact beats complete.** A fact is one line, or it is two facts. No "may", no "in order to improve", no reassurance ("safe", "secure", "private").
- **Name the host, not the technology.** `api.anthropic.com`, never "the cloud" or "AI".
- `goes` and `never goes`, `kept there`: the text is the subject. No "we".

## What the tab needs from LT3d

1. **Look at the key without reading it.** An attributes-only Keychain query gives `saved` and its date, and macOS asks nothing. Reading the key itself only to draw a row would raise macOS's dialog each time Settings opens. `can’t be read` is therefore known from the last Read, or from `Try Again`.
2. **Consent is a small record, not a flag:** host, on or off, the day, the version of each fact shown, the terms, and the model id when its terms are unknown (LT3d-1). A version instead of a date: reading the pages again without a change turns nothing off.
3. **The last refusal by the host,** kind and time, kept until the key is replaced or a reading succeeds.
4. **The names that would go,** from the same function that builds the request, for the count and for `Show…`.
5. **Their two pages are read again when this text ships.** On 24 December 2026 the retention page also says that some models ("Covered Models") require retention and review as part of safety work. Which of the offered models do is checked against the provider's page when LT3d's text is written, and `Kept there` says it per model. A model that needs it and whose text does not say so is not offered (owner, 2026-12-24). **Read again on 2026-12-30:** `claude-opus-5-6` is a Covered Model since 21 December, so it is not offered; the other three are not on the list (sources in `docs/specs/phase-2-plan.md`, LT3d-1).

The first of the five matters most: looking at the key must never read it. All five go into LT3d's plan.

## SwiftUI

- `Form { Section … }.formStyle(.grouped)`, `.frame(width: 640)`, in the `TabView(selection:)` of `settings.md` § Tabs. The five facts are a `Grid` of two columns inside the provider's `Section`.
- Model: a `TextField` with a trailing `Menu` of ids, since SwiftUI has no combo box. Effort: `Picker(.segmented)`.
- Key: `SecureField` bound to view state that is emptied on Save, on Esc and when the window closes; it is trimmed of spaces and line breaks. Never in the app's defaults, a log or the store.
- Lines: chips in the shared `FlowLayout`; the sheet is two columns of `Toggle(.checkbox)`; a group's box is `Toggle(sources:isOn:)`, which draws the mixed state.
- Landing: `openSettings()` with a target in the model; `ScrollViewReader`, `@FocusState` and `@AccessibilityFocusState` on the row. Whether `scrollTo` works inside a grouped `Form` is checked live.
- Marks: 8 pt circles with VoiceOver words (`not set up`, `needs you`, `set`), so the shape is never the only carrier.

## Acceptance

- [ ] With nothing set up, ⇧⌘↩ in the window lands on the switch; Space, then the pasted key and ↩, and the first line says `Ready`.
- [ ] With only the key missing it lands on the key field; with an unreadable key, on `Try Again`.
- [ ] Consent is off on a fresh install and for every provider added. Nothing is sent while it is off, a Read pressed before it went off included; only a text already on its way cannot be called back (owner, 2026-12-31).
- [ ] The numbers in `What goes` equal what the request holds, after every change of a line or of the names switch (one test over the request builder).
- [ ] Opening Settings never raises macOS's Keychain dialog.
- [ ] After Save no part of the key is on screen, in the defaults, in a log or in the store.
- [ ] A left-out line that is gone, and a list that can’t be read, each stop every sending, say so in the first line, and have a way out that is one or two presses.
- [ ] Both links open the pages the facts were read from; the date under the card is the day they were read.
- [ ] Twenty-five lines in six groups fit the sheet without scrolling.
- [ ] Demo never builds a provider.
- [ ] Checked in Russian, in dark, and with VoiceOver; no red, no amber.

## The owner's answers (2026-12-24)

1. **Changed provider terms turn the consent off: yes.** The changed fact is marked (`changed since 5 February 2027`), and one press turns it on again.
2. **A line added to the budget note later goes by default: yes,** as drawn; the sheet says so.
3. **No Test button for the key.** The first Read tests it, and brings the owner back to its row if the host does not accept it.
4. **Rules and Backup move out of Data in their own slice, before LT3d:** U-12. Code moves, sentences do not change.
5. **The clickable status notes come in the same slice, with the "next step" buttons** if the size allows; if not, the buttons follow.
