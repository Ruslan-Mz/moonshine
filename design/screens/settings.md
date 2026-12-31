---
title: Settings and status bar
status: draft-2
date: 2026-10-01
slice: S4
artboards:
  [
    mockups/SettingsData.dc.html,
    mockups/SettingsData-Dark.dc.html,
    mockups/SettingsData-RU.dc.html,
    mockups/SettingsData-RU-Dark.dc.html,
  ]
related: ["[[settings-calendars]]", "[[settings-assistant]]"]
---

# Settings + status bar (draft-2)

`Settings.dc.html` (the draft-2 sheet) stays as history: the shipped window has not looked like it since S4-3d-2. The tabs and the path from the status bar to a row are the Assistant round's (2026-12-24, accepted).

## Tabs

The owner opens Settings to do one of three things. **Choose a file or a folder** and **see why something is not read** are the same place: the row of that source, in Data. **Change a rule** is another place, Rules. What goes out of MoonShine has its own tab each: Assistant (to a provider), Backup (to a folder).

| Tab           | RU        | Holds                                                                                                                                                                                | When                 |
| ------------- | --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------- |
| General       | Общие     | Language · Content languages · Refresh timer                                                                                                                                         | the usage period     |
| **Data**      | Данные    | Source Demo / Live · what MoonShine reads: OmniFocus with its tag groups, Obsidian vault, Hours workbook, aTimeLogger exports, later the Health folder · MoonShine's own data folder | now                  |
| **Calendars** | Календари | access · calendars · day window (`settings-calendars.md`)                                                                                                                            | now                  |
| **Rules**     | Правила   | Deadlines · Milestones · Reminders when it is built: which tag means what                                                                                                            | now, moved from Data |
| Time          | Время     | Work lines · Activity palette · Life ops categories · Nudges (§ Time tab, unchanged)                                                                                                 | Timer (Mac)          |
| **Assistant** | Ассистент | per feature: model, effort · per provider: consent, key · what goes with a text (`settings-assistant.md`)                                                                            | LT3d                 |
| **Backup**    | Копии     | Backup folder · `Back Up Now` · what a copy holds                                                                                                                                    | now, moved from Data |

The order is the reading order above, so a tab that comes later never moves another. Five tabs now, seven at most. **Every tab is 640 wide** (was 580; Calendars drew 780): the window changes height between tabs, never width. It is at most 720 high and scrolls inside.

**Why Rules is a tab.** A rule changes what a due date means; it never fails to be read. Beside sources that can, it made the form long and hid the row with the problem.

**Why Backup is a tab.** Data is what comes in, Backup is what goes out. Its caption (what a copy holds, that it is not encrypted) has to stay visible, and in Data it stood between the owner and the next row.

Rules and Backup move out of Data in their own slice, U-12, before LT3d: code moves, sentences do not change (owner, 2026-12-24).

### Where each thing went

| Today (Data tab)                           | Now                                    | Sentences |
| ------------------------------------------ | -------------------------------------- | --------- |
| Source, its caption                        | Data, first card                       | unchanged |
| Obsidian vault, its refusals               | Data, second row                       | unchanged |
| OmniFocus                                  | Data, first row                        | unchanged |
| Tag groups                                 | Data, second line of the OmniFocus row | unchanged |
| Hours workbook                             | Data, third row                        | unchanged |
| aTimeLogger exports, `Entries removed by…` | Data, fourth row                       | unchanged |
| Backup folder, buttons, caption            | Backup                                 | unchanged |
| Deadlines, its two captions                | Rules                                  | unchanged |
| Milestones, its two captions               | Rules                                  | unchanged |

## From the status bar to the row

1. **A note in the status bar is a button.** Its words stay as they are, followed by `›`; a click opens Settings at the row it speaks of. VoiceOver: `Workbook only in the cloud, opens Settings`. From the keyboard, **⌥⌘,** (View ▸ `What Needs a Look`) opens the first note's row, and pressed again goes to the next, after the last row looked at, a note's row included (when that row no longer needs a look, the first listed after it; PR #136 round 1); with no note it is off. Once Settings has closed it starts again at the first row: the row looked at and the target go with the window, the tab stays (owner, 2026-12-29, U-12). It is ⌘, with one more finger, chosen by its character, so Dvorak and the Russian layout do not move it more than they move ⌘,.
2. **The row begins with the same words.** The status bar's reason is the start of the row's sentence, as today; the row adds the next step. Whoever read the bar recognises the row.
3. **Only that row has weight.** Rows that are read are quiet: name, what the source gives, the folder's or file's name in secondary. A row with a problem has a `●` in the margin, its sentence in primary text at medium weight, and, when he was sent there, the `selection` background until the next click or key.
4. **The next step is a button in that row.** Every sentence already names it; now it can be pressed. It is the only accent button in the tab: in the row he was sent to while that row needs a look, otherwise in the tab's first row that does, and none when that row has no step; a click does not move it (owner, 2026-12-29, U-12). `Choose…` stays beside it.
5. **The tab counts them:** `Data · 1`. The count is text in the tab's title, no badge and no colour. It counts rows with `●`; a source not chosen is not one, except the vault, which the status bar names.

| Status bar                                                                                                | Tab    | Row                                                           |
| --------------------------------------------------------------------------------------------------------- | ------ | ------------------------------------------------------------- |
| `OmniFocus is not running…` · `OmniFocus can't be read — see Settings` · `The last import did not finish` | Data   | OmniFocus                                                     |
| `The mapping file cannot be read…`                                                                        | Data   | OmniFocus, its Tag groups line                                |
| `Vault not chosen` · `Vault can't be read` · `Vault too large to read` · `Vault not read yet`             | Data   | Obsidian vault                                                |
| the workbook's nine reasons                                                                               | Data   | Hours workbook                                                |
| aTimeLogger's eleven reasons                                                                              | Data   | aTimeLogger exports                                           |
| `Logged hours can't be read — quiet lines may be off`                                                     | Data   | Data folder. **New place:** today this note has no row at all |
| `Backup didn't finish — see Settings`                                                                     | Backup | Backup folder                                                 |

The Assistant puts nothing in the status bar: Log by text says at the moment of use what stops it, and its button leads to the row (`settings-assistant.md` § Arriving from Log by text). The clickable notes come in U-12 with the next-step buttons, if the slice's size allows; if not, the buttons follow (owner, 2026-12-24). Both came in U-12.

## Settings

Recommended implementation: a native `Settings` scene (⌘,) with `Form { }.formStyle(.grouped)`. The canvas draws a sheet (580 wide, attached under the toolbar) only to show it in context.

**Data** group

- Source: `Picker(.segmented)` **Demo | Live**.
- Its caption `Demo shows bundled sample data — nothing is read from OmniFocus or your vault.` stands directly under the Source (the Assistant round).
- What MoonShine reads is four rows, in this order: OmniFocus, Obsidian vault, Hours workbook, aTimeLogger exports; Health joins them (the Assistant round, 2026-12-24; built in U-12, which replaced the six rows of U-8 below). Three columns: the name (172 pt) with one tertiary line under it that says what the source gives (`tasks, projects, tags` · `lines, budgets, period notes` · `hours by day` · `the phone’s timers`), the state, and the buttons in one trailing column. The state shows in full and wraps, never cut off with `…`. A row with a problem has its buttons under the sentence, the next step first (§ The next step as a button, below). **Tag groups** is no longer a row: it is the second line of the OmniFocus row, `Tag groups · groups found: 4 of 6`, with all its sentences, since it speaks of `mapping.yaml`, which only OmniFocus' tags use. `MoonShine only reads the vault; the folder is remembered as a bookmark` stands under the four rows. A new last section of Data, **MoonShine’s own folder**: one row, `Data folder` · `the mapping files`, `Show in Finder`, in Demo and Live (disabled in Demo, where nothing opens); its state is empty, or `Logged hours can't be read — quiet lines may be off`. `Show in Finder` here and `Show Data Folder` in a row select the mapping files that are there, so Finder stands inside the folder, and the folder itself when none is (owner, 2026-12-29, U-12). The Backup folder's bullet, its table and its caption move unchanged into the Backup tab, with `Export Time Entries… is in the File menu` in tertiary under the caption. The General and Refresh groups belong to the General tab when they are built.
- Until U-12, the six rows below formed one grid (U-8; owner, 2026-12-22; the aTimeLogger row since #113), in this order: the label, the state, and the buttons in one trailing column, so no button moves with the text before it; since U-12 each source is a row of its own, with the same three columns. The state shows in full and wraps, never cut off with `…`. A refused folder or file shows its sentence in the row's state cell, under the state it leaves as it was, in primary text, where a grey caption under the group was easy to miss. It is never a status-bar note: nothing failed. `Reading…` replaces `Not read yet` while an import that started at or after the choice runs; one that started before reads the source chosen before, so the row stays `Not read yet` until the import the choice asked for starts. OmniFocus says `Reading…` during the first import.
- Obsidian vault (S4-4d): the folder's name with a folder symbol, never its path (owner, 2026-11-10), + `Choose…` (Live only) → `.fileImporter(allowedContentTypes: [.folder])` → a security-scoped, read-only bookmark, then an import as ⌘R. A folder without `.obsidian/` is refused with one sentence in the row, under the vault in use, `This folder is not an Obsidian vault — choose the folder that holds .obsidian`, and nothing is saved (owner, 2026-10-28). A folder whose bookmark cannot be made keeps the vault chosen before: `Couldn't keep the new folder — the vault is still <name>` (owner, 2026-11-10, PR #53 round 1); with none chosen before, `Couldn't keep this folder — choose it again` (owner, 2026-11-10). Switching to Live with no folder chosen opens the picker; cancelling keeps Live. The row says, in this order: `not read in Demo mode` in Demo (the bookmark is never shown there); `Not chosen`; `Not read yet` (no import since the folder was chosen, or that import had none), `Reading…` while the import that reads it runs; `Can't be read — choose it again` (the bookmark does not resolve, or the folder no longer holds `.obsidian/`: nothing is read and nothing stored is removed, owner 2026-11-10); `More than 20,000 notes — not read`; otherwise the name.
- OmniFocus: status text (`not read in Demo mode` / `last full import 14.0 s`, one decimal; S4-4c-1: `last full import` with no number when the duration was not measured, `not read yet`, `Reading…` during the first import (U-8), `Live data could not be opened.` when Today says so, or the words of `design/copy.md` § Live source when OmniFocus is not running or the last import did not commit).
- Tag groups (S4-4c-2): `groups found: n of m`, the names of `mapping.yaml` (Demo: its own invented set) that a top-level tag of the workspace shown has, whatever groups it was imported under; `not counted yet` while no workspace is shown (before the first import, or when the store cannot be read); with no file, `no mapping file — …` and the next step; with an invalid one, the OmniFocus line's sentence, `The mapping file cannot be read — fix it, then quit MoonShine (⌘Q) and open it again`; when the source's data could not be set up at all (no data folder, store or bridge script), `Live data could not be opened.` in Live and `Demo data could not be loaded.` in Demo (`design/copy.md` § Live source).
- Hours workbook (X4b; owner, 2026-12-05): the file's name with a table symbol, never its path, + `Choose…` (Live only) → `.fileImporter(allowedContentTypes:)` with the `.xlsx` type by its extension → a security-scoped, read-only bookmark (`workbookBookmark` in the app's defaults, as `vaultBookmark`), then an import as ⌘R. The bookmark is resolved for each import without UI or mounting, and made again when stale (a stale one that cannot be made again still reads the file and keeps the stored bookmark); it is not expected to lift macOS's folder privacy for an unsandboxed app, so a guarded folder would show as not allowed (not seen live yet). The mapping file is `excel-mapping.yaml` in the data folder, a fixed name, read before the workbook. A file whose bookmark cannot be made saves nothing: `Couldn't keep this file — choose it again` (owner, 2026-12-07, PR #89 round 1). The row says, in this order: `not read in Demo mode` in Demo; `Not chosen`; `Not read yet` (no import since the file was chosen, or no workbook step since), `Reading…` while the import that reads it runs; the status bar's reason with its next step (the table below); otherwise the name. While OmniFocus is not running, or an import does not commit, the workbook is read alone, on the stored lines, and the row says what that read found (U-17, ADR-0011's amendment of 2026-12-31; it supersedes X4a's "only after a task import commits"); `Reading…` shows for a launch, ⌘R or a chosen file, never for a tick.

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

  **The next step as a button** (the Assistant round, 2026-12-24), for every row of Data and Backup:

  | Reason                                                                                                                                               | Button                                                                                                                                                                                         |
  | ---------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
  | not found, can't be read (a folder, the vault), the vault not chosen (U-12), too many notes, a backup folder in the wrong place, no space for a copy | `Choose…`                                                                                                                                                                                      |
  | not allowed (Files and Folders, Automation)                                                                                                          | `Open System Settings…`, at the pane the sentence names                                                                                                                                        |
  | only in the cloud; a workbook too large or that can't be read; no export in the folder; exports or entries not read                                  | `Show in Finder`                                                                                                                                                                               |
  | a mapping file missing or invalid (`mapping.yaml`, `excel-mapping.yaml`, `atimelogger-mapping.yaml`); an activity's line not in the budget note      | `Show Data Folder`                                                                                                                                                                             |
  | hours not saved; no answer from OmniFocus in time; the last import did not finish                                                                    | `Refresh`                                                                                                                                                                                      |
  | OmniFocus is not running                                                                                                                             | `Open OmniFocus`                                                                                                                                                                               |
  | the copy didn't finish                                                                                                                               | `Back Up Now`                                                                                                                                                                                  |
  | a stored entry can't be read; data MoonShine cannot read; the store may be damaged                                                                   | none: nothing he can press would help, and the sentence says what is kept                                                                                                                      |
  | `Vault not read yet` (owner, 2026-12-29, U-12)                                                                                                       | the step of what holds it back: the OmniFocus line's, when it has one (`Open OmniFocus`, `Open System Settings…`, `Show Data Folder`); otherwise `Refresh`. None while the row says `Reading…` |
  | `Live data could not be opened.` (owner, 2026-12-29, U-12)                                                                                           | none, in every row, the vault's included                                                                                                                                                       |

  `Show in Finder` shows the file or folder; no path is ever written in the window. A row's buttons follow its lines from top to bottom, so the OmniFocus row's step comes before its Tag groups line's; two equal steps are one button (U-12). A row can have a step and no `●`: a Tag groups line with no mapping file is no status note.

- aTimeLogger exports (AT-b; owner, 2026-12-20 and 2026-12-21): the folder's name with a folder symbol, never its path, + `Choose…` (Live only) → `.fileImporter` with `[.folder]` → a security-scoped, read-only bookmark (`timeLogBookmark` in the app's defaults), then an import as ⌘R, as the workbook's row. The mapping file is `atimelogger-mapping.yaml` in the data folder (`docs/discovery/atimelogger-contract.md`). A folder whose bookmark cannot be made saves nothing: `Couldn't keep this folder — choose it again`, in the row under its state (U-8). The row says, in this order: `not read in Demo mode` in Demo (Demo has no folder); `Not chosen`; `Not read yet`, `Reading…` while the import that reads it runs (U-8); the first reason that applies, with its next step (`design/copy.md` § Live source: the folder not found, not allowed or unreadable; the mapping file missing or invalid; hours not saved; no export in the folder; an export not read, so stored days are kept; days kept as they were; an activity's line not in the budget note; entries not imported); otherwise the name, and under it `Entries removed by the last read of the exports: N` when that read removed some (D3), until the next read; an import that finds the exports unchanged does not read them, and a relaunch clears it (owner, PR #113 round 1). The step runs after the workbook's, in every pass over the hours: with a commit, after an import that did not commit, and alone while OmniFocus is not running (U-17). The status bar says the short reason after the workbook's.

- Backup folder (BK; owner, 2026-12-21; ADR-0002, amendment of that day): the folder's name with a folder symbol, never its path, + `Choose…` (`.fileImporter`, `[.folder]`) and `Back Up Now`, both Live only → a writable security-scoped bookmark (`backupBookmark` in the app's defaults). Choosing looks at the folder at once and copies when its newest copy is older than 6 hours; copies in the folder chosen before stay there. A refused folder saves nothing, the one before stays, and one sentence in the row, under the folder in use, says why (the sentences of the table; a bookmark that cannot be made: `Couldn't keep this folder — choose it again`). The table's sentences come two ways: from a look, as the row's state, with the status bar's note; or from a refused choice, under the state, with no note (U-8). The caption under the row is always shown (`design/copy.md` § Backup and export). `Back Up Now` is disabled without a folder and while a copy is made. A copy shows `Copying…` for at least 1 s, with `Back Up Now` disabled for the hold too, so a copy within the same minute is seen (owner, 2026-12-22, U-8). A problem says `Backup didn't finish — see Settings` last in the status bar, in Live only; copies go on while Demo is shown, if Live was opened in this run.

  | Situation                                                                                                                                      | Row                                                                                                | Status bar |
  | ---------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- | ---------- |
  | Demo                                                                                                                                           | `Live data only`                                                                                   | —          |
  | Live could not be opened                                                                                                                       | `Live data could not be opened.`                                                                   | —          |
  | no folder                                                                                                                                      | `Not chosen`                                                                                       | —          |
  | copying, for 1 s at least                                                                                                                      | the name · `Copying…`                                                                              | —          |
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
- Built in S4-3c-2 (owner, 2026-11-25): a `Section` of the one Settings form, after Data (no tabs until Calendars, S4-3d; since S4-3d-2 the form is the Data tab, beside Calendars; since the Assistant round: the Rules tab); the picker's label hidden, the section header naming it. The tag field starts with the stored tag and commits on Return, on focus loss, when any window resigns key (a click into the main window keeps the field's focus), when Settings closes and, since U-12, when the Rules tab is left (owner, 2026-12-29, decision 6), never per keystroke (a cleared field would revert to the default while typing); an unchanged tag writes nothing; after a commit it shows the stored tag (PR #72 round 1). Stored in the app's defaults as two strings, `deadlineMode` (`allDueDates` | `dueDateAndTag`) and `deadlineTag`, never in the store; an unknown mode reads as all due dates.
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
- **Life ops categories:** nine defaults (Sleep, Food, Cooking, Hygiene, House, Transport, Errands, Inbox, Leaks; Leaks since LT2c-5, owner 2026-12-24); rename, change the emoji, reorder, add, archive (owner, 2026-10-28). Sleep is built in: it can be renamed, not archived (it marks where "today so far" starts). Each category may set its own break-nudge minutes and check limit; by default Sleep has no break nudge and a 12 h check limit, the others use the defaults below.
- **Nudges** (ADR-0016): Break nudge on/off and its **default** minutes (50); the **default** check limit (4 h); day marks on/off; the calendar suggestion on/off. A line overrides the two defaults with `break_after_min` and `check_after_h` in the budget note (owner, 2026-10-28; `docs/discovery/vault-contract.md` § 1, "Nudge values"); caption `A line can set its own values in the budget note: break_after_min, check_after_h.`
- Caption: `Time entries are MoonShine’s own data. They are never written to OmniFocus, your vault or your calendars.`

## Toolbar

On the right of the main window's toolbar (`design/principles.md`): **Refresh**, an `arrow.clockwise` icon with the tooltip `Refresh (⌘R)`, which imports as ⌘R does, in Demo and Live, and is never disabled (the coordinator coalesces requests, ADR-0011); the ⌘R shortcut stays on the menu item (owner feedback 2026-11-06; S4-3c-2, 2026-11-25). Then **Settings**, a `gearshape` icon with the tooltip `Settings (⌘,)` (S4-3c-1).

## Status bar

`.safeAreaInset(edge: .bottom)` HStack, 28 high: the source, "Demo data" or "Live" (S4-4c-1, as `docs/specs/phase-1-see.md` asks) · `Updated 3 min ago` (relative, refreshes every minute, counted from the last committed import's end: `Updated just now` under a minute, `Updated N min ago` under an hour, `Updated N h ago` under a day, then `Updated on 3 October`, with the year only when it is not the current one; owner, 2026-10-28; it redraws on the clock's whole minutes, so a step can show up to a minute late, and at once when an import finishes; owner, 2026-11-04); then, while the newest pass over the hours was not part of a commit (read alone while OmniFocus is not running, or after an import that did not commit), `Hours updated 2 min ago` in the same four forms, counted from that pass's end (U-17, decisions A); for 5 s after an open that did not open, the opener's notice stands in its place: `Note not found`, `Could not open it`, `Demo data — opens with Live data`, or in Live `Vault not chosen` / `Vault can't be read`, which may then repeat a vault note further along the bar (S4-5, owner 2026-11-25, `design/copy.md` § Opening links) · in Live, in this order, each note a button that opens Settings at its row (§ From the status bar to the row) (S4-3c-2, 2026-11-25: the code's order, `StatusBarTests`): first, with data shown, OmniFocus' note: `OmniFocus is not running` while it is not running, with `OmniFocus is not running — tasks and vault from the last import` as its tooltip and VoiceOver label (the bar has no room for those words in Russian at 1100 wide beside one more note; `Updated …` beside it says how old the tasks are; U-17, decisions A); when the last import could not read OmniFocus (no permission, no answer in time, data it cannot read), `OmniFocus can't be read — see Settings` / `OmniFocus не читается — см. Настройки`; any other unfinished import, `The last import did not finish`; Today shows no other notice of it while data is shown (owner, 2026-11-24) · then, whatever OmniFocus' state, the mapping file's sentence while the file is invalid (`design/copy.md` § Live source) · then, while the shown import did not read the vault (none shown, or not chosen, unreadable or too large; owner, 2026-11-10), whatever Today shows, the reason, shorter than the Settings row's sentence (`design/copy.md` § Live source): `Vault not chosen` / `Хранилище не выбрано`, `Vault can't be read` / `Хранилище не читается`, `Vault too large to read` / `Хранилище слишком большое — не прочитано`, otherwise `Vault not read yet` (owner, 2026-11-24) · then the hours workbook's short reason (X4b; owner, 2026-12-05; the table of § Data), never for a workbook not chosen or not read yet · then aTimeLogger's short reason (AT-b), on the same terms · then `Logged hours can't be read — quiet lines may be off` (U-3) · last, while a copy of the store that was due was not made, `Backup didn't finish — see Settings` (BK) · while importing, or reading the hours alone for a launch, ⌘R or a chosen source (never for a tick; U-17): a small `ProgressView` + `Updating…` (never blocks the UI; ADR-0011:64, owner, 2026-10-28) · shortcut hints on the right.

## Acceptance

- [ ] Fresh clone runs in Demo mode with no vault and no OmniFocus.
- [ ] Switching to Live without a vault prompts "Choose…", not an error.
- [ ] No write APIs anywhere (phase 1).
- [ ] The timer offers no interval under 15 min; there is no "incremental" label. Not in phase 1, with the Refresh group (owner, 2026-11-25).
- [ ] Switching the deadline rule changes which due dates are amber on Today, Week and Line detail, and nothing else (strong quotas stay amber whatever the rule: owner, 2026-10-27; ADR-0020).
- [ ] Changing the reminder tag moves those tasks between the Reminders strip and the task lists and counts; nothing else changes (unless the bridge is cut).
- [ ] Language picker switches the whole UI; user data stays untranslated; dates and plurals follow the chosen language. Not in phase 1, with the picker (owner, 2026-11-25).
- [ ] Every note of the status bar opens Settings on the row that carries its sentence; a test walks `LiveNote`'s cases and finds a tab and a row for each.
- [ ] Every sentence of § Settings from before the Assistant round is still in the catalog and still shown, in the place § Where each thing went gives.
- [ ] A row's button does what its sentence says; one accent button at most in the tab.
- [ ] With several problems, ⌥⌘, goes through them in the status bar's order and the tabs' counts agree with it.
- [ ] Switching tabs changes the window's height only.
- [ ] At 1100 × 700 the Data tab with one problem shows without scrolling, in Russian too.

## SwiftUI (the tabs)

`TabView(selection:)` over an enum, one `Form(.grouped)` per tab, `.frame(width: 640)`. The selected tab lives in the app model: ⌘, opens the tab used last in a run, and Data after a launch; no key stores it (owner, 2026-12-29, U-12). A target (`tab`, `row`) in the app model is set by a status note, by ⌥⌘, or by Log by text, then `openSettings()`; the tab scrolls to the row (`ScrollViewReader`), focuses its first button and clears the target. A tab's title is a string with its count, since a Settings tab shows no `.badge`. The one `fileImporter` stays on the `TabView`, for Data and Backup together (one picker, as now).

## Calendar (draft-3)

A new tab **Calendars**: access state, calendars with Show / Counts as busy / Line, day window. Spec: `settings-calendars.md`.
