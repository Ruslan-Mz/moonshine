import GRDB

extension SQLiteStore {
  /// Numbered migrations; a shipped migration is never edited, only followed by a new one.
  /// Instants are INTEGER Unix milliseconds (UTC); the workspace time zone is a column.
  static var migrator: DatabaseMigrator {
    var migrator = DatabaseMigrator()
    migrator.registerMigration("v1") { db in
      try db.create(table: "workspace") { t in
        t.primaryKey("id", .integer)
        t.column("time_zone", .text).notNull()
        t.column("committed_at", .integer).notNull()
        // Optimistic concurrency: +1 per commit; a commit names the version it was built on.
        t.column("version", .integer).notNull()
        t.column("attrs", .jsonText).notNull()
      }
      // The identity map: one MoonShine id per provider ref. `last_seen` is set for refs an
      // entity carries, null for ids allocated only for a reference.
      try db.create(table: "external_ref") { t in
        t.column("kind", .text).notNull()
        t.column("provider", .text).notNull()
        t.column("external_id", .text).notNull()
        t.column("entity_id", .blob).notNull().indexed()
        t.column("last_seen", .integer)
        t.primaryKey(["kind", "provider", "external_id"])
      }

      func entityTable(_ name: String, columns: (TableDefinition) -> Void) throws {
        try db.create(table: name) { t in
          t.primaryKey("id", .blob)
          t.column("ordinal", .integer).notNull()
          columns(t)
          t.column("removed_at", .integer)
          t.column("attrs", .jsonText).notNull()
        }
      }
      try entityTable("line") { t in
        t.column("key", .text).notNull()
        t.column("name", .text).notNull()
        t.column("emoji", .text)
        t.column("block", .text).notNull()
        t.column("state", .text).notNull()
        t.column("budget_hours_per_week", .double)
      }
      try entityTable("note") { t in
        t.column("path", .text).notNull()
        t.column("title", .text).notNull()
        t.column("type", .text)
        t.column("status", .text)
        t.column("line_key", .text)
      }
      try entityTable("artifact") { t in
        t.column("key", .text).notNull()
        t.column("title", .text).notNull()
        t.column("status", .text).notNull()
        t.column("priority", .boolean).notNull()
        t.column("note_id", .blob)
      }
      try entityTable("tag") { t in
        t.column("name", .text).notNull()
        t.column("parent_id", .blob)
        t.column("is_meta", .boolean).notNull()
      }
      try entityTable("project") { t in
        t.column("title", .text).notNull()
        t.column("status", .text).notNull()
        t.column("line_id", .blob)
      }
      // `line_id` null = Life ops. Effective dates arrive with the live bridge (S3).
      try entityTable("task") { t in
        t.column("title", .text).notNull()
        t.column("project_id", .blob).indexed()
        t.column("parent_task_id", .blob)
        t.column("line_id", .blob).indexed()
        t.column("status", .text).notNull().indexed()
        t.column("flagged", .boolean).notNull()
        t.column("planned_at", .integer)
        t.column("defer_at", .integer)
        t.column("due_at", .integer)
        t.column("effective_planned_at", .integer)
        t.column("effective_defer_at", .integer)
        t.column("effective_due_at", .integer)
        t.column("estimate_minutes", .integer)
        t.column("completed_at", .integer).indexed()
        t.column("modified_at", .integer)
        t.column("occurrence_of", .blob)
      }

      try db.create(table: "changes") { t in
        t.autoIncrementedPrimaryKey("seq")
        t.column("at", .integer).notNull()
        t.column("entity_kind", .text).notNull()
        t.column("entity_id", .blob).notNull()
        t.column("op", .text).notNull()
      }
      for event in ["UPDATE", "DELETE"] {
        try db.execute(
          sql: """
            CREATE TRIGGER changes_append_only_\(event.lowercased()) BEFORE \(event) ON changes
            BEGIN SELECT RAISE(ABORT, 'changes is append-only'); END
            """)
      }
    }
    // Identity kinds were Swift type names; they are the written `EntityKind` names now, so
    // renaming a type can no longer orphan an identity. In place: only `kind` changes, every
    // MoonShine id stays. A row of any other kind is left as it is.
    migrator.registerMigration("v2") { db in
      let renamed = [
        ("Line", "line"), ("NoteRef", "note"), ("Artifact", "artifact"), ("Tag", "tag"),
        ("Project", "project"), ("TaskItem", "task"),
      ]
      for (old, new) in renamed {
        try db.execute(
          sql: "UPDATE external_ref SET kind = ? WHERE kind = ?", arguments: [new, old])
      }
    }
    // One row per recorded import (ADR-0011): times in ms, a duration NULL when it could not be
    // measured. `outcome` is `committed` until failed attempts are recorded too (S4-4c).
    migrator.registerMigration("v3") { db in
      try db.create(table: "imports") { t in
        t.autoIncrementedPrimaryKey("id")
        t.column("trigger", .text).notNull()
        t.column("started_at", .integer).notNull()
        t.column("finished_at", .integer).notNull()
        t.column("waited_ms", .integer)
        t.column("duration_ms", .integer)
        t.column("held_ms", .integer)
        t.column("outcome", .text).notNull()
        t.column("attrs", .jsonText).notNull()
      }
    }
    // Time rows (spec LT2a): a removal sets `removed_at` and keeps the row; `seq` is the order
    // written. The checks keep out what a read could not place in a range of days or would trap
    // on: an id that is no UUID; a day that is not a real `YYYY-MM-DD` date of year 1 or later
    // (SQLite's calendar is Gregorian throughout, so a Julian-only day before 1582-10-15 cannot be
    // written, and one SQLite has but Foundation lacks reads as unreadable in its range); a `seq`
    // that the next insert's +1 could overflow; a key that is not text, which no text compares
    // equal to. A source key is unique among live rows.
    migrator.registerMigration("v4") { db in
      func timeTable(_ name: String, columns: (TableDefinition) -> Void) throws {
        try db.create(table: name) { t in
          t.primaryKey("id", .blob).check(sql: "typeof(id) = 'blob' AND length(id) = 16")
          t.column("seq", .integer).notNull().check(
            sql: "typeof(seq) = 'integer' AND seq BETWEEN 1 AND 1000000000000000000")
          t.column("day", .text).notNull().check(
            sql: """
              typeof(day) = 'text' AND day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
              AND date(day) IS day AND day >= '0001-01-01'
              """)
          columns(t)
          t.column("source", .text).notNull()
          t.column("source_key", .text).check(sql: "typeof(source_key) IN ('text', 'null')")
          t.column("recorded_at", .integer).notNull()
          t.column("removed_at", .integer)
          t.column("attrs", .jsonText).notNull()
        }
        try db.execute(
          sql: "CREATE INDEX \(name)_day ON \(name) (day) WHERE removed_at IS NULL")
        try db.execute(
          sql: """
            CREATE UNIQUE INDEX \(name)_source_key ON \(name) (source_key)
            WHERE source_key IS NOT NULL AND removed_at IS NULL
            """)
      }
      // A clock is `start_at`, `end_at` and `time_zone` together, or none of them.
      try timeTable("time_entry") { t in
        t.column("start_at", .integer)
        t.column("end_at", .integer)
        t.column("time_zone", .text)
        t.column("minutes", .integer).notNull()
        t.column("subject", .text).notNull()
        t.column("line_id", .blob)
        t.column("life_category", .text)
        t.column("project_id", .blob)
        t.column("task_id", .blob)
        t.column("edited", .boolean).notNull()
      }
      try timeTable("day_boundary") { t in
        t.column("kind", .text).notNull()
        t.column("at", .integer).notNull()
        t.column("time_zone", .text).notNull()
      }
    }
    // The activity log (spec LT2b): one row per command, in the order written, with `v4`'s checks on
    // `id` and `seq`. `undo` is JSON, the ids of the rows the command inserted; `undone_at` is set
    // with the state `undone`. An entry's `activity` is its owner's words, null for every row stored
    // before.
    migrator.registerMigration("v5") { db in
      try db.create(table: "command") { t in
        t.primaryKey("id", .blob).check(sql: "typeof(id) = 'blob' AND length(id) = 16")
        t.column("seq", .integer).notNull().unique().check(
          sql: "typeof(seq) = 'integer' AND seq BETWEEN 1 AND 1000000000000000000")
        t.column("kind", .text).notNull()
        t.column("origin", .text).notNull()
        t.column("autonomy", .text).notNull()
        t.column("state", .text).notNull()
        t.column("undo", .jsonText).notNull()
        t.column("recorded_at", .integer).notNull()
        t.column("undone_at", .integer)
        t.column("attrs", .jsonText).notNull()
      }
      try db.alter(table: "time_entry") { t in
        t.add(column: "activity", .text).check(sql: "typeof(activity) IN ('text', 'null')")
      }
    }
    // Captures (spec LT3, plan revision 2 § 3.6): the owner's text before any model call. Local
    // only: hard-deleted, never in `changes`, emptied from every backup copy. `seq` keeps the order
    // stored when two share a millisecond.
    migrator.registerMigration("v6") { db in
      try db.create(table: "capture") { t in
        t.primaryKey("id", .blob).check(sql: "typeof(id) = 'blob' AND length(id) = 16")
        t.column("seq", .integer).notNull().unique().check(
          sql: "typeof(seq) = 'integer' AND seq BETWEEN 1 AND 1000000000000000000")
        t.column("text", .text).notNull()
        t.column("state", .text).notNull()
        t.column("recorded_at", .integer).notNull()
        t.column("interpreted_at", .integer)
        t.column("reply", .text)
      }
    }
    // The record of the plan (BH): one row per day it changed, and its lines in order. Kept in every
    // backup copy, never in `changes` (owner, 2026-12-25). `v4`'s checks on the day; a number is
    // REAL in its range or null.
    migrator.registerMigration("v7") { db in
      func hours(_ column: String, max: Int, above: Bool = false) -> String {
        "typeof(\(column)) = 'null' OR (typeof(\(column)) = 'real' AND \(column) "
          + (above ? "> 0" : ">= 0") + " AND \(column) <= \(max))"
      }
      try db.create(table: "plan_day") { t in
        t.primaryKey("day", .text).check(
          sql: """
            typeof(day) = 'text' AND day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
            AND date(day) IS day AND day >= '0001-01-01'
            """)
        t.column("sleep_h_day", .double).check(sql: hours("sleep_h_day", max: 24, above: true))
        t.column("recorded_at", .integer).notNull().check(sql: "typeof(recorded_at) = 'integer'")
      }
      try db.create(table: "plan_line") { t in
        t.column("day", .text).notNull().references("plan_day", onDelete: .cascade)
        t.column("line_id", .blob).notNull().check(
          sql: "typeof(line_id) = 'blob' AND length(line_id) = 16")
        t.column("ordinal", .integer).notNull().check(sql: "typeof(ordinal) = 'integer'")
        t.column("state", .text).notNull().check(
          sql: "state IN ('active', 'maintenance', 'paused')")
        t.column("budget_h_week", .double).check(sql: hours("budget_h_week", max: 168))
        t.column("floor_h_day", .double).check(sql: hours("floor_h_day", max: 24))
        t.primaryKey(["day", "line_id"])
      }
    }
    // The chosen rows of `Every day` (U-19b): kept in every backup copy, each write in `changes`.
    // `v4`'s check on the id; the rest is checked when read, and a row that fails stays.
    migrator.registerMigration("v8") { db in
      try db.create(table: "every_day_row") { t in
        t.primaryKey("id", .blob).check(sql: "typeof(id) = 'blob' AND length(id) = 16")
        t.column("kind", .text).notNull()
        t.column("name", .text)
        t.column("earlier_names", .jsonText).notNull()
        t.column("subject", .text)
        t.column("line_id", .blob)
        t.column("life_category", .text)
        t.column("ordinal", .integer).notNull()
        t.column("is_on", .boolean).notNull()
        t.column("recorded_at", .integer).notNull()
      }
    }
    return migrator
  }
}
