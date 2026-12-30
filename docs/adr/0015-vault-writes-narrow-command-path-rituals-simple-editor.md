---
title: "0015 — Writing to the vault: a narrow command path, rituals over Obsidian templates, a simple editor"
status: proposed
date: 2026-10-06
deciders: Ruslan Mozhaev
consulted: Claude
informed:
tags: [adr]
supersedes:
superseded-by:
related:
  - "[[0004-obsidian-adapter-and-notes-stay-markdown-files]]"
  - "[[0005-assistant-tools-over-domain-proposals-and-mcp]]"
  - "[[0010-cloudkit-sync-mac-hub-satellite-devices]]"
  - "[[0013-captures-proposals-command-queue-autonomy]]"
  - "[[0014-project-hub-bindings-in-project-note-and-link-index]]"
---

# 0015 — Writing to the vault: a narrow command path, rituals over Obsidian templates, a simple editor

## Context and Problem Statement

The owner wants to keep a journal, run his daily and weekly review templates and write project notes from MoonShine, later by voice, in the same vault that Obsidian edits and Obsidian Sync carries to his devices. He already has such templates in Obsidian (core Templates and Templater, mostly without scripts) and almost never uses them. ADR-0004 keeps notes as Markdown files and forbids any vault write before the Act phase; the roadmap had the notes module in the gated Own phase. **How does MoonShine write into a vault that Obsidian also edits and syncs, without risking the owner's notes, and how much of an editor does it need?**

## Decision Drivers

- The vault is the owner's most valuable data. A wrong write costs more than a missing feature.
- Obsidian stays the editor for long texts. Both tools must address the same files: one daily note, not two.
- Friction is why the templates go unused. An entry must be one action away from Today and arrive pre-filled with the facts MoonShine already has.
- Obsidian Sync is the vault's transport. No second sync for note bodies.
- Nothing that comes from the vault is ever executed.
- Journal text is the most sensitive data; the owner decides what the assistant may read.
- One write path with undo for the UI and the assistant (ADR-0013).
- The project is built on weekends. An editor with Obsidian's features is out of reach and is not what makes MoonShine useful.

## Considered Options

1. **Narrow typed write commands on files; rituals that reference Obsidian templates; a plain editor with a preview; Obsidian for everything else.**
2. An own notes store in SQLite, exported to the vault.
3. A full Obsidian-compatible editor (live preview, plugin syntax).
4. Writing through Obsidian's URL scheme, so that MoonShine never touches a file.
5. Stay read-only; all writing happens in Obsidian.

## Decision Outcome

**Chosen option: "1"**, because it keeps the vault as plain files that both tools address in the same way, limits what a wrong write can damage, removes the friction that keeps the templates unused, and fits a weekend-sized project.

**This ADR amends ADR-0004** (vault writes start in the Write phase, not the Act phase), **ADR-0013** (one provider command joins the `auto` class before the Act phase; the `CommandBus` reaches the vault from the Write phase; an allowlist for note bodies; `moonshine_ai: false` also excludes a note from the standing context pack) and the roadmap (below).

**Amendment (2026-10-10, owner; PR #17).** Opening a link is a way to write: in an `obsidian://` URL the `new` action creates notes and, with `append` or `overwrite`, changes an existing one; plugins can register further actions (Obsidian help, "Obsidian URI", help.obsidian.md). So only `open` is allowed: the app opens external URLs through one function with an allowlist: `http`, `https`, `moonshine://`, and `obsidian://` with the action `open` only; anything else is refused (corrected on 2026-10-12, next paragraph). The function is built in S4, with tests. The CI check of "Confirmation" below fails on every other way to open a URL in `Apps` (`NSWorkspace.shared.open`, SwiftUI's `openURL` and `Link(destination:)`, `UIApplication.shared.open`, and the like); the one function is on its allowlist.

**Correction (2026-10-12, owner; S3b-3b).** The amendment above named too little: the `open` action writes as well. It takes `prepend` and `append`, which add text to the note it opens; `new` and `daily` create and change notes, and `unique` creates one (Obsidian help, "Obsidian URI"). So the action alone is not a safe test, and the rule is:

- MoonShine never opens an `obsidian://` URL taken from note text as it is.
- For a note it has resolved in the vault, MoonShine builds its own URL: `obsidian://open` with only `vault`, `file` and, optionally, `paneType`. No other parameter is ever added, `path`, `prepend` and `append` included.
- Every other `obsidian://` link is shown as text and is not opened.

Before it opens such a URL, MoonShine checks that the note's file exists; if it does not, it says "note not found" and opens nothing (owner, 2026-10-13; what Obsidian does with a `file` it cannot find is not relied on).

The one URL-opening function of S4 therefore allows `http`, `https`, `moonshine://` and the `obsidian://open` URLs MoonShine built itself; its tests cover a link from note text with each write parameter and each other action.

**Amendment (2026-10-21, owner; PR #30 round 1).** OmniFocus's URL scheme writes too: `omnifocus:///add` creates items, `omnifocus:///paste` pastes TaskPaper into the database, and its other actions change data. The rule for `obsidian://` therefore holds for `omnifocus://`:

- MoonShine never opens an `omnifocus://` URL taken from note or task text as it is; such a link is shown as text and is not opened.
- For a task or project it has stored, MoonShine builds its own URL: `omnifocus:///task/<id>` or `omnifocus:///project/<id>`, with the stored OmniFocus id and nothing else (no query, no fragment); an id with any character outside OmniFocus's id alphabet opens nothing.

The opener of S4 (S4-5) adds these two forms to its allowlist; its tests cover `add`, `paste` and another action taken from text, and an id that would add a path, a query or a fragment.

**Amendment (2026-11-25, owner; S4-5).** The opener as built (`Apps/Mac/Sources/Links/LinkOpener.swift`, URLs from `MoonShineCore` `Domain/OpenLinks.swift`):

- It takes MoonShine's own ids, never a URL or a string. It builds `omnifocus:///task/<id>` and `omnifocus:///project/<id>` from the stored id when the id is in `[A-Za-z0-9_-]{1,64}`, optionally followed by `.` and 1–6 digits (an occurrence), and `obsidian://open` with `vault` and `file` only (no `paneType` in phase 1), every reserved character escaped; each URL is parsed back before it opens.
- **Links from text, phase 1:** every one is dropped, `http`, `https` and `moonshine://` included. The root `openURL` action of both scenes discards it. The allowance of the 2026-10-10 amendment waits for the spec that first shows a URL before it opens (Hub / Write), as the No-network rule below asks.
- **A note** opens only when its file is found from the vault root component by component, byte for byte (APFS ignores case and Unicode form, Obsidian does not), with no hidden component, no `.` or `..`, no symbolic link, and a regular file at the end; otherwise "note not found". An unchosen or unreadable vault says so instead.
- **Two vaults with one folder name:** Obsidian picks a vault by name, and `path` stays ruled out, so the file check runs against MoonShine's vault while Obsidian may open the other one. Accepted (owner, 2026-11-25).
- **Demo** opens nothing: its ids and paths are invented, and a Demo path could match a file in the owner's vault.
- **Not added:** `omnifocus:///folder/<id>`, which needs folder ids in the store (usage period), and the System Settings and calendar URLs, which S4-3d adds with their tests.

**Amendment (2026-11-27, owner; S4-3d-1).** The opener gains one target with no input, `calendarPrivacySettings`, which opens exactly `x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars` (System Settings → Privacy & Security → Calendars), a constant in `Domain/OpenLinks.swift` (`SystemSettingsLink.calendarPrivacy`) with its test. It needs no loaded workspace, and in Demo it opens nothing, as every other target. If the owner's live check finds that it does not land on the Calendars pane, the `com.apple.settings.PrivacySecurity.extension` form replaces it in the same PR. **No calendar URL:** macOS documents no URL that opens a single event in Calendar, so "show in Calendar" is not in phase 1 and event rows keep no action. It waits for the usage period, and needs a Core field for the event's link and a further amendment here.

**Amendment (2026-12-29, owner; U-12).** Settings' next-step buttons (`design/screens/settings.md` § The next step as a button) add five targets with no input from note or task text, each a constant or MoonShine's own bookmark:

- `filesAndFoldersSettings` and `automationSettings` open exactly `x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders` and `…?Privacy_Automation` (`SystemSettingsLink.filesAndFolders` and `.automation`, beside `calendarPrivacy`, with their tests). As for Calendars, if the owner's live check finds that one does not land on its pane, the `com.apple.settings.PrivacySecurity.extension` form replaces it in the same PR.
- `omniFocusApp` opens exactly `omnifocus:///inbox` (`OmniFocusLink.app`), as the task links are opened: it only shows a place. It was the bare root, `omnifocus:///`, until the owner's live check of 2026-12-30, where OmniFocus opened with an error ("URL did not contain enough path components"); the Inbox, which this amendment named for that case, opens without one (changed in LT3d-1's PR). **`Open OmniFocus` launches OmniFocus on purpose** when it is not running, as a task link already does. The rule that another app's run state changes only from the Act phase (`scripts/check-vault-writes.mjs`: no `terminate`, `activate`, `hide` or a signal) is about MoonShine changing a running app by itself; a button the owner presses to open OmniFocus is the same act as opening one of its tasks.
- `reveal(.dataFolder | .workbook | .timeLog)` selects items in Finder through `NSWorkspace.shared.activateFileViewerSelecting(urls)`, which shows them in their folder and launches nothing (a folder handed to `open` would run a package). The data folder selects the mapping files that are there, in the order `mapping.yaml`, `excel-mapping.yaml`, `atimelogger-mapping.yaml`, so Finder stands inside the folder, and the folder itself when none is; the names come from `DataFolder`, the base from the app's entry point only, never in a test host. The workbook selects the file its bookmark resolves to, aTimeLogger's exports their folder. With nothing to show (no data folder, not chosen, a bookmark that does not resolve, an item no longer there) it reveals nothing and the notice says `Could not open it`. The check allows that one call once, in the opener only.
- None needs a loaded workspace, and in Demo none opens, as every other target.

**Amendment (2026-12-30, owner; LT3d-1).** Settings → Assistant opens three pages of the assistant's provider in the default browser: how long a text is kept, whether it trains models, and how to make a key.

- The target is `providerPage`, over a closed list of constant `https` addresses in the AI adapter (`ClaudeFacts.Page`), with their tests. It takes no input and carries nothing: no query, no id, no text.
- It opens only when the owner presses `their page` or `Make a key`, never by itself, and in Demo never. It needs no loaded workspace.
- The rules about links from text do not change: the 2026-11-25 amendment ("Links from text, phase 1") still drops every one, and the No-network rule's "after its URL is shown" is about an external link in a note. A provider page is neither: its address stands in the code, not in a text.

### Commands

Vault writes are commands of the provider `vault` and go through the `CommandBus` (ADR-0013), with the activity log and undo.

| Command           | What it does                                                                                                              |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `CreateNote`      | Creates a note in a writable folder, named by that folder's pattern. Never overwrites: an existing note is opened instead |
| `AppendToNote`    | Adds text at the end of a note, or at the end of a named section; creates the section when it is absent                   |
| `UpdateNoteBody`  | Replaces the body of a note the owner edited in MoonShine                                                                 |
| `SetNoteProperty` | Sets one frontmatter key that MoonShine owns (list in the vault contract; first: `omnifocus_id`, ADR-0014)                |

There is no delete, rename or move in v1: Obsidian rewrites links on a rename and MoonShine does not.

### Write rules (enforced in the adapter, not in the UI)

1. **Writable folders by role.** The owner names folders in Settings: daily notes, weekly notes, project notes, inbox. `CreateNote` works only there. A note elsewhere changes only through an explicit action of the owner on that note.
2. **Precondition.** Every write to an existing file carries the hash of the content it was based on. On a mismatch nothing is written and the owner sees both versions.
3. **Atomic replace.** No partly written file is ever visible to Obsidian or to sync.
4. **Byte fidelity.** A write changes only the span it means to change. Frontmatter is never re-serialised; unknown syntax, line endings and the final newline are preserved. `SetNoteProperty` edits one line.
5. **Undo.** The previous content is kept in a local version store outside the vault for 30 days. Undo is a write with a precondition.
6. **Path safety.** Every path MoonShine resolves in the vault — a write target, a ritual's template path, a folder read from Obsidian's settings files — stays inside the vault root, and symbolic links are not followed (the reader's checks, vault contract §3). A template is read only after this check.
7. **Nothing is executed.** Template code, Dataview queries and embedded scripts are text.
8. **The text a command adds** travels in the command, in an encrypted field, and is pruned 30 days after the command finished. The index still stores no body text (ADR-0014). A copy in the owner's backup folder is an exception (owner, 2026-12-21; ADR-0010, amendment 2026-12-21): the slice that stores this text decides whether copies leave it out.
9. **Check after the write** (owner, 2026-10-09). MoonShine never overwrites the owner's text in Obsidian, but an unsaved Obsidian buffer can overwrite MoonShine's write. So a few seconds after every write, and again at the next import, MoonShine checks that its text is still in the file; if it is not, it shows a problem and offers to apply it again (the text stays in the command for 30 days, rule 8).

### Where a write runs

The Mac writes. A vault command created on the iPad or iPhone is queued and executed by the Mac under the once-only rules of ADR-0013; an append found `executing` after a restart is resolved by comparing the note with the recorded result, never by running it again blindly. The entry is visible at once on every device as a pending journal entry, shown from the command itself.

Writing directly on a satellite that holds a copy of the vault is decided in the 3b spec, after a spike (More Information).

### Journal and rituals

- **The journal is the daily and weekly notes Obsidian already uses.** Their folder and file-name pattern are read from Obsidian's own settings in the vault when present, otherwise set in MoonShine. This is the one exception to "hidden folders are not read" (vault contract §3): the named settings files only, and from them only the folder, the pattern and the template path. Date tokens are a documented subset; with an unsupported pattern the role is switched off with a message. MoonShine never guesses a file name.
- **`Ritual`** is a native, synced record: name, moment (`morning` · `evening` · `weekly` · `manual`), optional line or project, the path of a template file in the vault, the target (the daily note, the weekly note, or a new note in a role folder) and a section heading. The template file stays an ordinary Obsidian template; MoonShine adds nothing to it. The template path, whether from the record or from Obsidian's settings files, is untrusted and passes write rule 6 before the file is read.
- **Running a ritual:** MoonShine renders the template into a draft in the editor, the owner writes, and saving emits `AppendToNote` or `CreateNote`. Nothing is written before the owner saves.
- **Placeholders:** the core Templates set (`{{date}}`, `{{time}}`, `{{title}}`, with formats); a date-and-title subset of Templater; and MoonShine facts — `{{ms:done_today}}`, `{{ms:planned_tomorrow}}`, `{{ms:hours_by_line}}`, `{{ms:week_summary}}` — rendered once as plain Markdown. A fact is a snapshot, not a live query. Any other template code stays as text, and the ritual is marked "contains a script that MoonShine does not run".
- **Entry points:** cards on Today at the ritual's moment; the weekly review; a line or project page for `manual` rituals (a practice review, for example).
- A ritual screen may show the take control; the take follows its own rules and is still never written to the vault.

**Amendment (2026-10-19, owner; ADR-0018).** A ritual can also be started from a memo, whose `after.ritual` names it; the draft is pre-filled with the occurrence's facts. Its template may carry an entry's frontmatter (`moonshine: entry`, `line`, `kind`, `date`; ADR-0019), so that the created note counts as a practice entry. The write path and its rules are unchanged.

### Reading and editing

- The Hub slice (ADR-0014) brings a rendered, read-only view of a note. The Write phase adds a plain-text Markdown editor with a preview.
- Rendering tiers:

  | Tier | Syntax                                                                          | Behaviour                                      |
  | ---- | ------------------------------------------------------------------------------- | ---------------------------------------------- |
  | 1    | CommonMark, tables, task lists, wikilinks, tags, frontmatter as a property list | rendered; links navigate inside MoonShine      |
  | 2    | callouts, footnotes, embeds                                                     | rendered when cheap, otherwise shown as source |
  | 3    | Dataview, Templater, other plugin blocks, canvas, math, diagrams                | shown as source, never run                     |

- **No network in v1** (owner, 2026-10-09). Remote images are not loaded and show as links; raw HTML is shown as source and never rendered; an external link opens only on an explicit click, in the default browser, after its URL is shown. Only `http(s)`, `obsidian://` and `moonshine://` links are opened; every other scheme is not (for `obsidian://`, narrowed by the correction of 2026-10-12 under "Decision Outcome").
- Every note has "Open in Obsidian".
- No live preview, no attachments in v1.

### The assistant and notes

- **Allowlist.** The assistant's read tools return note bodies only from folders the owner listed in Settings → Assistant. The list starts empty. The standing context pack of ADR-0013 keeps its own list, but `moonshine_ai: false` wins there too (owner, 2026-10-09): such a note appears in the pack's list as excluded and is never sent. A note with `moonshine_ai: false` is excluded even inside a listed folder. Journal folders are never pre-selected.
- **Note bodies are untrusted.** A request over notes ("turn the draft plan in this project's note into tasks") always produces a `Proposal` of the `confirm` class, never an `auto` command.
- **`AppendJournal`** joins the `auto` class as soon as the Write and Ask phases both exist: the owner's dictated words are appended to today's daily note under the configured section. The conditions of ADR-0013 hold: the text is the utterance itself, the app resolves the target, the change can be undone, the answer is one line. It is the only provider command that is `auto` before the Act phase. From a satellite it is queued for the Mac and answered as queued.

### Roadmap

| Phase           | Change                                                                                                          |
| --------------- | --------------------------------------------------------------------------------------------------------------- |
| Hub slice       | New, after R1 and before Board: project page with the rendered note and mentions (ADR-0014)                     |
| **Write** (new) | After Board, before 3b; 2–3 weekends: vault commands, journal, rituals, the editor, creating a project note     |
| 3b              | The iPad and iPhone are designed with the journal from the start                                                |
| Ask             | Adds: a project's notes as a source for plan and task proposals; `AppendJournal` by voice; the allowlist        |
| Act             | Loses "Obsidian note create/append"; keeps publishing the active scenario to the budget note, on the Write path |
| Own             | Keeps native tasks only. A fuller editor is reconsidered only if the owner leaves Obsidian                      |

### Consequences

- Good — the journal and the review rituals are one action away and arrive with the day's facts filled in.
- Good — both tools address the same files; nothing changes for Obsidian or Obsidian Sync.
- Good — every write is logged and can be undone; nothing from the vault is executed.
- Bad — two programs write the same files. MoonShine never overwrites the owner's text: a file changed on disk is a visible conflict (rule 2). But an unsaved Obsidian buffer can overwrite MoonShine's write; the check after the write (rule 9) turns that into a problem with "apply again" instead of a silent loss, and the owner has to act on it.
- Bad — a vault change made on the phone waits for the Mac, and reaches Obsidian on other devices only once Obsidian has synced on the Mac.
- Bad — templates with scripts do not work as rituals; the owner rewrites the ones he wants.
- Bad — a subset of date patterns and a subset of the rendering: some notes will look poorer than in Obsidian.
- Bad — the text of a pending entry passes through CloudKit inside its command (the owner's private database, encrypted field, pruned).
- Bad — the Write phase puts 2–3 weekends between Board and the iPad.
- Neutral — a `VaultWriter` port in Core; the file implementation is part of the `ObsidianAdapter` (ADR-0001).

### Confirmation

- Adapter tests on a temporary vault: a precondition mismatch writes nothing; `CreateNote` never overwrites; a create outside a role folder is refused; a path through a symbolic link or `..` is refused; after an edit the file is identical outside the edited span (fixtures with CRLF, no final newline, unknown syntax); a body edit leaves the frontmatter bytes unchanged; undo restores the exact bytes; a template with a script is not executed and is flagged; a template path or a settings-file folder outside the vault, through `..` or through a symbolic link is refused before anything is read; a write whose text is missing from the file at the check after the write gives a problem that offers to apply it again.
- No code path writes to the vault before the Write phase: a CI check (added in S3b-3) that covers every target that can reach the vault — `MoonShineCore`, all of `Adapters/` (the `moonshine-import` CLI included) and `Apps/` once it exists — and fails on any file-writing call outside a short allowlist of files that write MoonShine's own data (the store); from the Write phase `VaultWriter` joins the allowlist.
- Core tests: a read tool returns no body from a folder outside the allowlist or from a note with `moonshine_ai: false`; a note with `moonshine_ai: false` in the standing context pack is listed as excluded and never sent; a proposal built from a note is never `auto`; the text of `AppendJournal` equals the capture text.
- The queue contract tests of ADR-0013 are extended to vault commands.
- Write-phase acceptance: one week of the owner's real morning and evening rituals, with Obsidian open on the same vault, and no edit overwritten.

## Pros and Cons of the Options

### 2. Own notes store, exported to the vault

- Good — full control of concurrency and sync.
- Bad — two copies of every note; the vault stops being the truth; leaving MoonShine becomes a migration, which ADR-0004 set out to avoid.

### 3. Full Obsidian-compatible editor

- Good — one tool for everything.
- Bad — months of work on a part that already works for the owner; plugin syntax can never be matched without running plugin code.

### 4. Writing through Obsidian's URL scheme

- Good — MoonShine never touches a file; Obsidian resolves its own conflicts.
- Bad — Obsidian must be running and comes to the front on every write; no result is returned, so no reliable undo or "done"; text length is limited by the URL.

### 5. Stay read-only

- Good — no risk to the vault.
- Bad — the rituals stay unused; the assistant cannot file a dictated entry; the project hub can show notes but not start one.

## More Information

Spikes before the Write phase spec. None of these has been checked yet:

1. An atomic replace next to a running Obsidian: does Obsidian reload the note, and does Obsidian Sync ever produce a conflict copy? In particular, with unsaved edits in Obsidian's editor: does its next save overwrite MoonShine's write (the case rule 9 detects)?
2. The names and format of Obsidian's settings files for daily and periodic notes.
3. For 3b: can the iOS app keep access to the vault folder inside Obsidian's container, and how stale is that copy when Obsidian is not opened?
4. A count of the constructs used in the owner's templates (constructs only, no content), to size the placeholder subset.

Follow-ups: attachments; rename and move with link rewriting; a per-ritual setting for light clean-up of dictated text.
