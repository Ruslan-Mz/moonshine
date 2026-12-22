---
title: Settings and status bar
status: draft-2
date: 2026-10-01
slice: S4
artboards: [mockups/Settings.dc.html, mockups/Settings-Dark.dc.html]
---

# Settings + status bar (draft-2)

## Settings

Recommended implementation: a native `Settings` scene (⌘,) with `Form { }.formStyle(.grouped)`. The canvas draws a sheet (580 wide, attached under the toolbar) only to show it in context.

**Data** group

- Source: `Picker(.segmented)` **Demo | Live**.
- Obsidian vault (S4-4d): the folder's name with a folder symbol, never its path (owner, 2026-11-10), + `Choose…` (Live only) → `.fileImporter(allowedContentTypes: [.folder])` → a security-scoped, read-only bookmark, then an import as ⌘R. A folder without `.obsidian/` is refused with one sentence under the row, `This folder is not an Obsidian vault — choose the folder that holds .obsidian`, and nothing is saved (owner, 2026-10-28). A folder whose bookmark cannot be made keeps the vault chosen before: `Couldn't keep the new folder — the vault is still <name>` (owner, 2026-11-10, PR #53 round 1); with none chosen before, `Couldn't keep this folder — choose it again` (owner, 2026-11-10). Switching to Live with no folder chosen opens the picker; cancelling keeps Live. The row says, in this order: `not read in Demo mode` in Demo (the bookmark is never shown there); `Not chosen`; `Not read yet` (no import since the folder was chosen, or that import had none); `Can't be read — choose it again` (the bookmark does not resolve, or the folder no longer holds `.obsidian/`: nothing is read and nothing stored is removed, owner 2026-11-10); `More than 20,000 notes — not read`; otherwise the name.
- OmniFocus: status text (`not read in Demo mode` / `last full import 14.0 s`, one decimal; S4-4c-1: `last full import` with no number when the duration was not measured, `not read yet`, `Live data could not be opened.` when Today says so, or the words of `design/copy.md` § Live source when OmniFocus is not running or the last import did not commit).
- Tag groups (S4-4c-2): `groups found: n of m`, the names of `mapping.yaml` (Demo: its own invented set) that a top-level tag of the workspace shown has, whatever groups it was imported under; `not counted yet` while no workspace is shown (before the first import, or when the store cannot be read); with no file, `no mapping file — …` and the next step; with an invalid one, the OmniFocus line's sentence, `The mapping file cannot be read — fix it, then quit MoonShine (⌘Q) and open it again`; when the source's data could not be set up at all (no data folder, store or bridge script), `Live data could not be opened.` in Live and `Demo data could not be loaded.` in Demo (`design/copy.md` § Live source).
- Hours workbook (X4b; owner, 2026-12-05): the file's name with a table symbol, never its path, + `Choose…` (Live only) → `.fileImporter(allowedContentTypes:)` with the `.xlsx` type by its extension → a security-scoped, read-only bookmark (`workbookBookmark` in the app's defaults, as `vaultBookmark`), then an import as ⌘R. The bookmark is resolved for each import without UI or mounting, and made again when stale (a stale one that cannot be made again still reads the file and keeps the stored bookmark); it is not expected to lift macOS's folder privacy for an unsandboxed app, so a guarded folder would show as not allowed (not seen live yet). The mapping file is `excel-mapping.yaml` in the data folder, a fixed name, read before the workbook. A file whose bookmark cannot be made saves nothing: `Couldn't keep this file — choose it again` (owner, 2026-12-07, PR #89 round 1). The row says, in this order: `not read in Demo mode` in Demo; `Not chosen`; `Not read yet` (no import since the file was chosen, or no workbook step since); the status bar's reason with its next step (the table below); otherwise the name. The workbook is read only after a task import commits (X4a), so while OmniFocus is not running the row keeps the last step's words.

  | Kind                                               | Status bar                               | Settings row adds                                                                                                                                       |
  | -------------------------------------------------- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
  | file missing (or a bookmark that does not resolve) | `Workbook not found`                     | `— choose it again`                                                                                                                                     |
  | permission denied                                  | `Workbook not allowed`                   | `— allow MoonShine in System Settings → Privacy & Security → Files and Folders`                                                                         |
  | not downloaded                                     | `Workbook only in the cloud`             | `— download it in Finder`                                                                                                                               |
  | too large                                          | `Workbook too large to read`             | —                                                                                                                                                       |
  | unreadable, not a workbook                         | `Workbook can't be read`                 | —                                                                                                                                                       |
  | mapping file missing                               | `Workbook mapping file not found`        | `— add excel-mapping.yaml to the data folder`                                                                                                           |
  | mapping file invalid                               | `Workbook mapping file can't be read`    | `— fix excel-mapping.yaml`                                                                                                                              |
  | not stored                                         | `Workbook hours not saved`               | `— ⌘R tries again; if it repeats, a stored entry may be damaged` (owner, 2026-12-07: it holds when a damaged stored entry's key is refused on every ⌘R) |
  | months left alone (X4a; owner, 2026-12-07)         | `Some workbook months kept as they were` | `— one of their stored entries can't be read`                                                                                                           |

- aTimeLogger exports (AT-b; owner, 2026-12-20 and 2026-12-21): the folder's name with a folder symbol, never its path, + `Choose…` (Live only) → `.fileImporter` with `[.folder]` → a security-scoped, read-only bookmark (`timeLogBookmark` in the app's defaults), then an import as ⌘R, as the workbook's row. The mapping file is `atimelogger-mapping.yaml` in the data folder (`docs/discovery/atimelogger-contract.md`). A folder whose bookmark cannot be made saves nothing: `Couldn't keep this folder — choose it again`. The row says, in this order: `not read in Demo mode` in Demo (Demo has no folder); `Not chosen`; `Not read yet`; the first reason that applies, with its next step (`design/copy.md` § Live source: the folder not found, not allowed or unreadable; the mapping file missing or invalid; hours not saved; no export in the folder; an export not read, so stored days are kept; days kept as they were; an activity's line not in the budget note; entries not imported); otherwise the name, and under it `Entries removed by the last import: N` when the last import removed some (D3). The step runs after the workbook's, inside a committed import, so while OmniFocus is not running the row keeps the last step's words. The status bar says the short reason after the workbook's.

- Backup folder (BK; owner, 2026-12-21; ADR-0002, amendment of that day): the folder's name with a folder symbol, never its path, + `Choose…` (`.fileImporter`, `[.folder]`) and `Back Up Now`, both Live only → a writable security-scoped bookmark (`backupBookmark` in the app's defaults). Choosing looks at the folder at once and copies when its newest copy is older than 6 hours; copies in the folder chosen before stay there. A refused folder saves nothing, the one before stays, and one sentence under the row says why (the sentences of the table; a bookmark that cannot be made: `Couldn't keep this folder — choose it again`). The caption under the row is always shown (`design/copy.md` § Backup and export). `Back Up Now` is disabled without a folder and while a copy is made. A problem says `Backup didn't finish — see Settings` last in the status bar, in Live only; copies go on while Demo is shown, if Live was opened in this run.

  | Situation                                                                                                                                      | Row                                                                                                | Status bar |
  | ---------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- | ---------- |
  | Demo                                                                                                                                           | `Live data only`                                                                                   | —          |
  | Live could not be opened                                                                                                                       | `Live data could not be opened.`                                                                   | —          |
  | no folder                                                                                                                                      | `Not chosen`                                                                                       | —          |
  | copying                                                                                                                                        | the name · `Copying…`                                                                              | —          |
  | no copy in the folder yet                                                                                                                      | the name · `No copy yet`                                                                           | —          |
  | a copy                                                                                                                                         | the name · `last copy today 09:15` / `last copy 3 February`                                        | —          |
  | a copy with under half the live entries of the newest earlier one, or of an old one that would go; again after each new copy while one is held | the same, and `Far fewer time entries than in an earlier copy — no older copy was deleted`         | —          |
  | an expired copy that cannot be read or deleted                                                                                                 | the same, and `An older copy couldn't be removed`                                                  | —          |
  | folder gone, in the Trash, or its bookmark does not resolve                                                                                    | `Folder not found — choose it again`                                                               | the note   |
  | no permission                                                                                                                                  | `Folder not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders` | the note   |
  | in a vault                                                                                                                                     | `This folder is inside an Obsidian vault — choose another`                                         | the note   |
  | in a git checkout                                                                                                                              | `This folder is inside a git repository — choose another`                                          | the note   |
  | in the data folder                                                                                                                             | `This is MoonShine's own data folder — choose another`                                             | the note   |
  | cannot tell                                                                                                                                    | `Can't check whether this folder is inside a vault — choose another`                               | the note   |
  | disk full                                                                                                                                      | `Not enough space for a copy`                                                                      | the note   |
  | the copy or the store does not pass SQLite's check                                                                                             | `MoonShine's data may be damaged — older copies are kept, see docs/setup/backup.md`                | the note   |
  | anything else                                                                                                                                  | `The copy didn't finish — MoonShine tries again in an hour`                                        | the note   |

- Caption: "Demo shows bundled sample data — nothing is read from OmniFocus or your vault." and, since S4-4d, "MoonShine only reads the vault; the folder is remembered as a bookmark" (owner, 2026-11-10, PR #53 round 1: the app is not sandboxed, so read-only is the code's rule, ADR-0004).

**General** group (draft-2). **Not in phase 1** (owner, 2026-11-25; timebox decision, option A): the language spike, the picker and the restart move to the usage period; until then the app follows macOS' language and its per-app setting.

- Language: `Picker(.menu)` **System** + every shipped language in its own name (phase 1: English, Русский) (see `i18n.md`, ADR-0009). Changing it shows a confirmation `MoonShine will restart to switch the language.` with Restart / Cancel, unless the S4 spike proves a live switch. **Not in phase 1** (owner, 2026-11-25).
- Content languages: an ordered list of the languages the owner writes in (default from macOS preferred languages; e.g. RU, EN, LV, IT, DE) — hints for content-language detection only. Changing it applies immediately (re-detection runs at the next import); no restart. **Not in phase 1** (owner, 2026-10-30, Q3.2; recorded 2026-11-24, S4-3c-1): nothing reads it until a `LanguageDetector` exists, so it would store a setting nobody reads.
- Caption: "Line names, tasks and notes are shown as they are in OmniFocus and Obsidian." **Not in phase 1**, with the picker (owner, 2026-11-25).

**Refresh** group. **Not in phase 1** (owner, 2026-11-25, S4-3c-2 Q1): it moves to the usage period; until then the coordinator's timer runs at 15 minutes and the toolbar's Refresh button and ⌘R import at once (§ Toolbar).

Refresh follows ADR-0011: imports are always full and start when OmniFocus resigns active, on launch, on ⌘R and on a timer.

- Timer: `Picker(.menu)` 15 / 30 minutes, default **15 min**. It runs only while OmniFocus is running and not frontmost.
- Last import: `3 min ago · 4.0 s` + "Refresh now ⌘R".
- Caption: "Imports run in the background; the window always renders from the local store."

**Deadlines** group (owner decision 2026-10-02)

- Which due dates are deadlines: `Picker(.radioGroup)` **All due dates** (default) | **Due date + tag**.
- Tag (only with "Due date + tag"): text field, default the app language's name (`deadline` in English, `срок` in Russian; U-5, below), matched by leaf name like `anchor`. The value is trimmed; an empty value means that name; the leaf name is compared case-insensitively (`Deadline` matches `deadline`). The tag counts when it is on the task or on **any of its ancestors** (action group or project), so an inherited due date follows the same rule.
- Caption: "Only deadlines get the amber due badge. Other due dates are shown as plain text."
- The rule is a Core value (`DeadlineRule`) that the Overview service uses for urgency on Today (its list and the Day rail), Week and Line detail; the view only displays the result.
- Built in S4-3c-2 (owner, 2026-11-25): a `Section` of the one Settings form, after Data (no tabs until Calendars, S4-3d; since S4-3d-2 the form is the Data tab, beside Calendars); the picker's label hidden, the section header naming it. The tag field starts with the stored tag and commits on Return, on focus loss, when any window resigns key (a click into the main window keeps the field's focus) and when Settings closes, never per keystroke (a cleared field would revert to the default while typing); an unchanged tag writes nothing; after a commit it shows the stored tag (PR #72 round 1). Stored in the app's defaults as two strings, `deadlineMode` (`allDueDates` | `dueDateAndTag`) and `deadlineTag`, never in the store; an unknown mode reads as all due dates.
- When no tag of the workspace shown has the tag's leaf name, a quiet caption under the field says so: `No tag is named “Deadlne” — check the name; no due date is amber now` (owner, 2026-11-25, S4-3c-2 Q2; like the Tag groups line). None while nothing is shown, or with all due dates.
- **The default follows the app's language** (U-5, owner 2026-12-09 and 2026-12-10). It is `deadline` in English and `срок` in Russian, and the language is the one the system chose for the app (no picker yet, ADR-0009).
  - What is stored is what was typed: `deadlineTag` holds the trimmed text, and an empty one means the language's name, which the empty field shows as its placeholder.
  - A name stored before U-5 stays exactly as stored (answer 5), `deadline` included, since a stored `deadline` cannot be told apart from a typed one: S4-3c-2 stored the tag on every mode change. Clearing the field brings back the language's name.
  - A mode switch stores the field as typed, so an untouched field stores no name, and clearing a typed name equal to the default is a change that is written (critic finding 1).

**Milestones** group (U-5, owner 2026-12-09)

- Tag: text field, default `milestone` in English and `веха` in Russian, stored as typed under `milestoneTag` in the app's defaults (an empty one means the language's name, the placeholder). It is matched by leaf name on an item's **own** tags, as `anchor` is: trimmed, case ignored.
- A task, action group or project with this tag and a due date of its own is a milestone in Line detail's Ahead (`line-detail.md` § Ahead). Without the tag nothing is guessed.
- Caption: `A task, action group or project with this tag and a due date is a milestone.` When no tag of the workspace shown has the name: `No tag is named “…” — no milestones are shown`.
- The field commits as the deadline tag's does, and the change rebuilds what is shown without an import.

**Reminders** group (S4, ADR-0017; cut with the whole bridge if the timebox is at risk)

- Reminder tag: text field, default `напоминание`, matched by leaf name like `deadline`; trimmed, an empty value reverts to the default, compared case-insensitively. Tasks with this tag are shown in Today's Reminders strip and hidden from every task list, count, statistic, forecast and load.
- Caption: "Tasks with this tag are reminders: you see them on Today; they are not counted as tasks. Notifications stay with OmniFocus for now."

Buttons (sheet variant only): Cancel, Done (default, accent). The Settings scene applies changes immediately.

**Time** tab (draft-5; Timer (Mac), phase 2; `timer-mac.md`)

- **Work:** a list of the lines, each with a checkbox; checked lines are **work** in the day balance and the week table's Work row (owner, 2026-10-28). Asked once on the first open of the timer (`timer-mac.md` § Work lines); until answered, or after `Not now`, none is checked and no Work term is shown anywhere.
- **Activity palette:** sections in order (Lines · Projects · Life ops, reorderable); pinned projects and tasks (up to 8, removable; with eight, `Pin to Palette` is disabled until one is removed); the system-wide shortcut (a recorder, default `⌃⌥T`); `Show in the menu bar: Always | While a timer runs` (with the second and nothing running, ⌃⌥T shows the item while the popover is open).
- **Life ops categories:** eight defaults (Sleep, Food, Cooking, Hygiene, House, Transport, Errands, Inbox); rename, change the emoji, reorder, add, archive (owner, 2026-10-28). Sleep is built in: it can be renamed, not archived (it marks where "today so far" starts). Each category may set its own break-nudge minutes and check limit; by default Sleep has no break nudge and a 12 h check limit, the others use the defaults below.
- **Nudges** (ADR-0016): Break nudge on/off and its **default** minutes (50); the **default** check limit (4 h); day marks on/off; the calendar suggestion on/off. A line overrides the two defaults with `break_after_min` and `check_after_h` in the budget note (owner, 2026-10-28; `docs/discovery/vault-contract.md` § 1, "Nudge values"); caption `A line can set its own values in the budget note: break_after_min, check_after_h.`
- Caption: `Time entries are MoonShine’s own data. They are never written to OmniFocus, your vault or your calendars.`

## Toolbar

On the right of the main window's toolbar (`design/principles.md`): **Refresh**, an `arrow.clockwise` icon with the tooltip `Refresh (⌘R)`, which imports as ⌘R does, in Demo and Live, and is never disabled (the coordinator coalesces requests, ADR-0011); the ⌘R shortcut stays on the menu item (owner feedback 2026-11-06; S4-3c-2, 2026-11-25). Then **Settings**, a `gearshape` icon with the tooltip `Settings (⌘,)` (S4-3c-1).

## Status bar

`.safeAreaInset(edge: .bottom)` HStack, 28 high: the source, "Demo data" or "Live" (S4-4c-1, as `docs/specs/phase-1-see.md` asks) · `Updated 3 min ago` (relative, refreshes every minute, counted from the last committed import's end: `Updated just now` under a minute, `Updated N min ago` under an hour, `Updated N h ago` under a day, then `Updated on 3 October`, with the year only when it is not the current one; owner, 2026-10-28; it redraws on the clock's whole minutes, so a step can show up to a minute late, and at once when an import finishes; owner, 2026-11-04); for 5 s after an open that did not open, the opener's notice stands in its place: `Note not found`, `Could not open it`, `Demo data — opens with Live data`, or in Live `Vault not chosen` / `Vault can't be read`, which may then repeat a vault note further along the bar (S4-5, owner 2026-11-25, `design/copy.md` § Opening links) · in Live, in this order (S4-3c-2, 2026-11-25: the code's order, `StatusBarTests`): first, with data shown, OmniFocus' note: `OmniFocus is not running — showing the last import` while it is not running; when the last import could not read OmniFocus (no permission, no answer in time, data it cannot read), `OmniFocus can't be read — see Settings` / `OmniFocus не читается — см. Настройки`; any other unfinished import, `The last import did not finish`; Today shows no other notice of it while data is shown (owner, 2026-11-24) · then, whatever OmniFocus' state, the mapping file's sentence while the file is invalid (`design/copy.md` § Live source) · then, while the shown import did not read the vault (none shown, or not chosen, unreadable or too large; owner, 2026-11-10), whatever Today shows, the reason, shorter than the Settings row's sentence (`design/copy.md` § Live source): `Vault not chosen` / `Хранилище не выбрано`, `Vault can't be read` / `Хранилище не читается`, `Vault too large to read` / `Хранилище слишком большое — не прочитано`, otherwise `Vault not read yet` (owner, 2026-11-24) · then the hours workbook's short reason (X4b; owner, 2026-12-05; the table of § Data), never for a workbook not chosen or not read yet · then aTimeLogger's short reason (AT-b), on the same terms · then `Logged hours can't be read — quiet lines may be off` (U-3) · last, while a copy of the store that was due was not made, `Backup didn't finish — see Settings` (BK) · while importing: a small `ProgressView` + `Updating…` (never blocks the UI; ADR-0011:64, owner, 2026-10-28) · shortcut hints on the right.

## Acceptance

- [ ] Fresh clone runs in Demo mode with no vault and no OmniFocus.
- [ ] Switching to Live without a vault prompts "Choose…", not an error.
- [ ] No write APIs anywhere (phase 1).
- [ ] The timer offers no interval under 15 min; there is no "incremental" label. Not in phase 1, with the Refresh group (owner, 2026-11-25).
- [ ] Switching the deadline rule changes which due dates are amber on Today, Week and Line detail, and nothing else (strong quotas stay amber whatever the rule: owner, 2026-10-27; ADR-0020).
- [ ] Changing the reminder tag moves those tasks between the Reminders strip and the task lists and counts; nothing else changes (unless the bridge is cut).
- [ ] Language picker switches the whole UI; user data stays untranslated; dates and plurals follow the chosen language. Not in phase 1, with the picker (owner, 2026-11-25).

## Calendar (draft-3)

A new tab **Calendars**: access state, calendars with Show / Counts as busy / Line, day window. Spec: `settings-calendars.md`.
