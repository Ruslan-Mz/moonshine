---
title: "0002 — SQLite (GRDB) as the engine, document-style attributes, append-only change log"
status: accepted
date: 2026-09-30
deciders: Ruslan Mozhaev
consulted: Claude
informed:
tags: [adr]
supersedes:
superseded-by:
related:
  - "[[0001-own-domain-model-with-ports-and-adapters]]"
  - "[[0006-plan-model-steps-effort-levels-simulated-forecast]]"
---

# 0002 — SQLite (GRDB) as the engine, document-style attributes, append-only change log

## Context and Problem Statement

MoonShine keeps a local cache of provider data (OmniFocus, Obsidian) and native data that providers don't have (plans, scenarios, time entries, measurements, forecast snapshots, undo log). It must be fast for timeline and planning-board queries, work offline, survive provider swaps, and later sync across devices (own server or iCloud). The owner prefers a document/NoSQL model over writing SQL. **Which storage engine and data shape?**

## Decision Drivers

- Query shape: heavy aggregations over time ranges (hours per line per week, completions per ISO week, forecast inputs) and relations (task → project → line → artifact → horizon).
- Flexible, evolving fields per provider and per step kind.
- Nobody hand-writes SQL: typed Swift records; agents generate and test queries.
- Future sync without re-keying; history and undo.
- Longevity and licence compatible with AGPL-3.0 and a future proprietary build.

## Considered Options

1. **SQLite via GRDB**: typed Codable records, core fields as columns, flexible fields as a JSON `attrs` column, append-only `changes` table.
2. SwiftData (object API over SQLite, CloudKit sync).
3. Couchbase Lite (embedded document NoSQL with sync).
4. Realm.
5. JSON/markdown files per entity (document store on disk).
6. Automerge (CRDT documents).

## Decision Outcome

**Chosen option: "1"**, because the dominant queries are relational aggregations over time, which SQL engines do well and document stores do poorly; JSON columns give document-style flexibility where needed; GRDB's typed query interface means no hand-written SQL in app code; and a change log gives history, undo and a sync feed. CRDT documents (option 6) are re-evaluated when sync starts (phase 7, new ADR).

**Amendment (2026-11-01, owner; ADR-0010).** Sync starts in phase 3b, not phase 7: ADR-0010 chose CloudKit with the Mac as the only importer, and `docs/ROADMAP.md` puts the iPad and iPhone in 3b. The CRDT question is settled there, not in a new ADR.

**Amendment (2026-11-29, owner; spec slice LT2a).** Time rows (`time_entry`, `day_boundary`) read back only through their Core constructors (`TimeEntry.validated`, `DayBoundary.validated`). A row that does not pass, or whose column holds the wrong type, is reported with its id and its problem's kind, never thrown: one damaged row must not fail the read of a month, and a writer can remove it by that id. The entity tables keep throwing on an unknown value. A time row's removal is soft (`removed_at`), and its id is never used again by an insert; the undo of a command that removed it brings the same row back under that id (U-19a, 2027-01-01).

**Amendment (2026-12-21, owner; slice BK).** The store is copied into a folder the owner chose in Settings:

- **How.** SQLite's online backup from the open store into a staging folder of the data folder, never a file copy of a database in use. The copy leaves WAL mode, so that it is one file that opens read-only, passes `integrity_check`, is written to the chosen folder under a hidden name, flushed, and renamed without overwriting. The copy's name, `MoonShine-<day>-<time><UTC offset>.sqlite`, therefore means a complete copy, and the folder is the only record of the copies. Which copy is newer is decided by the instant the name gives, never by the names' order, so a flight to another zone changes nothing (owner, PR #110 round 1). A copy and an export are readable and writable by the owner's account only (0600); the chosen folder's own mode is not changed (owner, PR #110 round 1).
- **When.** When the newest copy is older than 6 hours (looked at when Live's store opens, then hourly), and on `Back Up Now`.
- **Where not.** Never inside an Obsidian vault (ADR-0015), a git checkout or the data folder. A folder that cannot be checked is refused.
- **What goes.** Every copy of the 30 newest days that have one stays, and the first copy of each month for good. Nothing is deleted after a copy with under half the live time entries of the newest earlier copy, or of any copy that would go: a copy with more than twice the new one's is never deleted, and while one is held no other goes either (owner, PR #110 round 1). Held copies stay until the store grows back or the owner deletes them. Only regular files with a copy's exact name are deleted, and a copy's unfinished hidden file (`.<name>.partial`) that a quit left behind.
- **Restore** is by hand (`docs/setup/backup.md`). The single-writer note below holds: a restore happens with the app closed.
- **Export.** Time entries can be written to a CSV file through a save panel, under the same refusals.

**Amendment (2026-12-24, owner; spec slice LT3a).** The `capture` table (ADR-0013, amendment 2026-12-24) is the one native table whose rows are hard-deleted: no `removed_at`, no `changes` entry. The writer connection, the only one that deletes, runs with `PRAGMA secure_delete = ON`, and a capture delete is followed by a `TRUNCATE` checkpoint behind a barrier that waits for the store's own reads in flight, so a deleted capture's text, and the reply kept beside it, leave the store's file and its WAL (`CaptureStoreSQLiteTests`). What stays open: another process's open reader, such as `moonshine-import`'s read-only opens, keeps the checkpoint from finishing; the text then stays in the WAL until the next capture delete or the quit. A backup copy, and the live check's copy, are emptied of captures, with `secure_delete`, before they are used. The CSV export holds time entries only. Out of the app's reach, and accepted (owner, 2026-12-25, PR #123 round 1): Time Machine and APFS local snapshots of the data folder's volume may keep a deleted capture's text until the system removes them.

**Amendment (2026-12-25, owner; slice BH).** The record of the plan lives in two native tables, `plan_day` (a day, the budget note's `sleep_h_day`) and `plan_line` (that day's lines in order: id, state, `budget_h_week`, `floor_h_day`), written only inside `Store.commit`'s transaction, from a clean read of the budget note (`docs/specs/phase-2-plan.md` → BH). They are outside the `changes` log (owner, 2026-12-25): they are themselves a complete dated history, from which a later sync (ADR-0010) can be seeded. A backup copy holds them, since it is the whole file; the CSV export does not. A day whose rows do not read back is left out and counted, never thrown, and is rewritten by the next commit that day; the store names it, so the plan on the days it covers reads as unknown, never as the record before it (PR #128 round 1). Their rows are hard-deleted too, beside `capture`'s: a day's rows are replaced when its record is rewritten, and removed when a change is undone on its day; nothing in them is secret, so no `secure_delete` rule follows from it. They are read through the port `PlanStore`, beside `Store`, as `capture` is through `CaptureStore`: many types conform to `Store`, and only the stores keep the record.

**Amendment (2027-01-01, owner; spec slice U-19b-1).** The chosen rows of `Every day` live in `every_day_row` (migration `v8`): id, kind, name, the names it had before, line, order, switched on. They are the owner's setting of the workspace, not of one Mac, so they are in every backup copy and each write is in `changes`, ids only. A write touches one row. A row that does not read through `EveryDayRow.validated` stays stored and is counted, never thrown. The port is `EveryDayStore`, a facet of `Store` kept as its own protocol, as `CaptureStore` and `PlanStore` are. A build from before `v8` opens the store too, since GRDB's migrator passes over a migration it does not know; it reads a typed boundary as an unreadable row, and its undo of a command that replaced boundaries does not bring them back.

### Consequences

- Good — one fast local engine; planning-board and timeline queries are indexed aggregates.
- Good — "document feel" in code: every entity is a Codable struct; provider-specific data lives in `attrs` JSON without migrations.
- Good — change log = audit of AI proposals and undo now, sync feed later.
- Bad — schema migrations for core columns (numbered GRDB migrations).
- Bad — sync logic is ours when it comes (or a CRDT layer then).
- Neutral — notes stay markdown files (ADR-0004), not rows.
- Note (2026-10-01, P1-S2) — history outlives the provider. A full import never removes a completed task: the snapshot only covers a 12-week window, so a completed task missing from it has aged out and stays in the store. Anything else missing from an import is soft-deleted (`removed_at`, logged as `delete`) and restored with the same id if it reappears. Trade-off: a completed task deleted in OmniFocus stays in MoonShine's history; the provider cannot tell "deleted" from "aged out", and history matters more for stats and forecasts. The rule lives in Core (`StoredWorkspace.merging`), so every `Store` applies it.
- Note (2026-10-07, P1-S3b-2a) — lines are the exception to "anything else missing is soft-deleted": a line is soft-deleted only after a clean vault read (budget note found, `lines:` parsed, no item skipped). When the vault cannot read the lines, or skips an item, the stored lines are kept and keep mapping tasks (`VaultLines`, `Importer.makeWorkspace`). From S4-4e (2026-11-09) a clean read that would remove more than 3 lines holds them until the owner approves exactly that set (`ImportIssue.lineRemovalHeld`, `Importer.heldLineRemovals`).
- Note (2026-10-10, P1-S3b-3a) — notes and artifacts are exceptions too: one leaves the store only when the read saw that it is gone. A stored note that exists and could not be read, or is no longer recognised, stays with its artifacts; a note whose `artifacts:` list was not read in full keeps its unread artifacts; a vault that was not read at all keeps everything (`VaultUnread`, `VaultSnapshot.notRead`, `Importer.makeWorkspace`; vault contract §3).
- Note (2026-10-01, P1-S2) — single writer process by design: imports are single-flight per `ImportService`, and a commit carries the store version its identity map was read at; an `IdentityConflict` means a second writer exists (an architecture violation), so it is never retried and stays loud.

### Confirmation

All persistence goes through GRDB records in the `Store` adapter; raw SQL only inside tested query functions; re-import idempotency test; migration tests from each previous schema version.

## Pros and Cons of the Options

### 2. SwiftData

- Good — least code, CloudKit for free. Bad — sync locked to CloudKit (blocks own server/web/Android), weaker control over aggregations and migrations.

### 3. Couchbase Lite

- Good — real document DB with N1QL-style queries and built-in sync. Bad — sync needs Couchbase server infrastructure; Community Edition binaries come under Couchbase's own licence agreement (check before any commercial build); heavier dependency.

### 4. Realm

- Bad — MongoDB deprecated Atlas Device Sync and the Realm SDKs (2024–2025); community-maintained only. Rejected for a long-lived project.

### 5. Files per entity

- Good — transparent, git-friendly. Bad — aggregations mean loading everything; no transactions. Kept only for notes.

### 6. Automerge

- Good — conflict-free multi-device sync, offline-first by design. Bad — queries/aggregations still need an index (SQLite anyway); premature for a single device.
