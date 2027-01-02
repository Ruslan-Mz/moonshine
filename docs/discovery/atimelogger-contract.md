# aTimeLogger's CSV export — import contract

> Structure only: no activity, time or count of the owner's. Every example is invented. The exports and the mapping file stay with the owner and never enter the repository. Built by slice AT (`docs/specs/phase-2-plan.md`): AT-a reads, AT-b stores.

## How to export

- Export **all time and every activity**, each time. An export of some activities looks exactly like a full one, so it would remove the others from the days it covers.
- Save it into the one folder MoonShine reads. Replacing the file of the same name is fine. If several are kept, delete only the oldest: deleting the newest makes the next newest give its days, and copying an old export again can make it the newest.
- Export at home. The file names no time zone, and whether an export made abroad shifts earlier days is not checked yet (the owner's first trip after the cutover).

## The file

- UTF-8, with or without a byte-order mark; LF or CRLF; quoted fields may hold commas, doubled quotes and line breaks.
- The header is exactly `Activity type,Duration,From,To,Комментарий,Tags`. The comment column follows the phone's language, so an export in another language is not read until its header is added here (`notAnExport`).
- **Records**, newest first; the order is not relied on. They end at the first row whose fields are all empty. The summary after that row is not read, and a file without one is fine.

```
Scales,00:31,"мар. 5, 2031, 08:03 AM","мар. 5, 2031, 08:35 AM",,
```

- **Activity type:** the leaf name only; groups appear in the summary alone and are not used. Kept exactly as written, a trailing space included; at most 1,024 bytes, without a control character.
- **Duration:** `H:MM`, the elapsed time.
- **From, To:** month, day, year and a 12-hour clock, in whole minutes, without a zone. Month names: `янв.` `февр.` `марта` (or `мар.`) `апр.` `мая` `июня` `июля` `авг.` `сент.` `окт.` `нояб.` `дек.`, or `Jan` … `Dec`. They are Apple's short names; some of the Russian ones, March among them, have not been seen in an export yet. An empty To is an activity still running: it is stored nowhere, and of the newest export's the import keeps in memory the earliest start, and the earliest of one that is no background, in the mapping's zone; a start in the hour the zone skips counts from its day's start. From it on, Time's Day calls no gap `Not tracked` (TD, PR #149 round 1).
- **Комментарий, Tags:** never kept.

A file that breaks any of this is not read as a whole, by kind (`TimeLogUnread`), never naming a value.

## Mapping file

`atimelogger-mapping.yaml` in the data folder, a fixed name; bounded YAML with the vault's guards (64 KiB, no anchor with an alias, no directive). The whole file is valid or none of it is used. A missing file is `mappingMissing`, any other problem `mappingInvalid`; either keeps every stored entry. An invented one: `fixtures/timelog/mapping.yaml`.

- **`from`** (`YYYY-MM-DD`, required): the cutover. No day before it is imported.
- **`time_zone`** (required): the IANA name of the zone the wall times are read in.
- **`activities`**: up to 500 rules of `activity` and `to`. An `activity` is 1–120 characters, as a workbook label; a longer one refuses the file, so an activity with a longer name can only be Not mapped. Names compare exactly, by Unicode canonical equivalence and without trimming, so quote a name that ends with a space. A name without a rule is Not mapped.
- **`to`**: a line id of the budget note, `lifeops/<category>` (one of the nine defaults, `leaks` the ninth since LT2c-5), or `ignore`. `lifeops` alone is refused: an entry on MoonShine's side carries its category (ADR-0016 § Records).
- **`also`** (optional, LT2c-5): the owner's other words for the activity, a list of 1–20 labels of 1–120 characters (a word of spaces only refuses the file; the 20 count the words as written); the same word in two rules is allowed. A word that repeats an earlier one of its rule, compared trimmed and with case, diacritics, width, `ё` and `й` ignored as completion compares them (`run` beside ` run`, `бой` beside `бои`), is dropped and the first kept as written: a repeat never refuses the file (owner, PR #126 round 1). Only the add-time window's completion reads it, from a word's first letter; the import and the line lookup never do. Log by text does not read it in the first version (owner, 2026-12-26; `docs/specs/phase-2-plan.md`, LT4b). An empty list, a word that is not a label, or a bound broken refuses the file, as any other problem does.
- **`background`** (optional, TD): exactly `true` or `false`, absent being `false`; `True`, `yes` or a number refuses the file, and so does `true` on an `ignore` rule, since an ignored activity is stored nowhere. Time's Day draws such an activity under the others, matched by its name trimmed and in NFC, whatever the source, so a typed record of the same name is one too. The import never reads it.
- An app older than LT2c-5 reads neither `lifeops/leaks` nor `also`, and calls a file with either invalid as a whole: such a file is written only for an app that has LT2c-5. An app older than TD calls a file with `background` invalid as a whole.
- An activity mapped to `ignore` is not stored, so on a day the phone has given, its time between two records is `Not tracked` in Time's Day (owner, 2027-01-01, TD).
- There are no versions: a changed rule applies to every day still in the exports (ADR-0016, amendment 2026-12-21).

## From a record to entries

- **The times.** To − From, as real elapsed time in the zone, agrees with Duration within one minute, since each is cut to whole minutes: the entry is From–To. A night over a clock change agrees too. If they disagree (a flight), or To does not exist in the zone, the entry is From + Duration and is counted as `clockShifted`; the day stays clean.
- **Problems.** From falls in the hour the zone skips (`timeNotInZone`), or in the repeated hour with neither To nor Duration deciding (`ambiguousTime`); more than seven days (`tooLong`); a line the budget note lacks (`unknownLine`); two records with one key, neither imported (`duplicateKey`); any other refusal of an entry (`entryRefused`), such as an activity's name with a bidi control character (ADR-0016, amendment 2026-12-21, LT2b). A problem marks every day the record touches, the days between its ends included; when its start is no time, the duration says how far it may reach.
- **Not problems, counted:** `running`, `underAMinute`, `ignored`, `clockShifted`.
- **Midnight:** a record is split at the zone's midnights, one entry per day.
- **Overlaps** are kept: Time's In parallel shows them.
- **The key** is the day, the start as the wall clock showed it (and whether for the second time), and the activity. It holds no instant, so a corrected `time_zone` replaces entries and doubles none.

## Which export gives a day

- Every `.csv` directly in the folder is read, the newest 400 by modification time, 8 MiB and 100,000 records each. Every one is read in full (about 0.15 s for a year), another reason to keep few. Hidden files are left out. A link or a folder with such a name is counted as not read. A file only in the cloud is never opened.
- An export **covers** a day when it has a record that starts and ends on it, a refused or ignored one too. One under a minute does not count: it leaves no time, so an older export may still give the day. The newest one that covers a day gives the whole day.
- **Night pieces.** On the first day of the export that gives it, a piece from 00:00 that it does not hold comes from another export; on its last day, the same for a piece up to 24:00. A day no export covers has night pieces only. A piece that overlaps an entry of the day is not used, and is counted.

## Storing (AT-b)

- A covered day without a problem ends as the export has it, except for the night pieces above. A day with a problem, or not covered, adds and replaces by key and loses nothing.
- **While one of the newest 400 exports is not read, only days with nothing stored are written:** it may be the newest. Exports past the 400 are older than all of those and change nothing. An unread file of any age holds stored days; delete it or download it (owner, 2026-12-21, PR #112 round 1).
- A day in no export keeps what is stored, so an entry moved to a day outside every export stays on its old day too.
- A stored night piece the export that gives the day does not hold (from 00:00 on its first day, up to 24:00 on its last) stays when it overlaps none of the day's entries; one that overlaps goes, and is counted with the night pieces not used.
- A day with a stored entry that does not read, of any source, is left as stored and counted.
- `from` moved later removes the stored days before it, once every export is read. The store is read by day, so the import reads the days before `from` only when `from` differs from the one it last cleared before: at its first import after a launch, and after the mapping file moves `from`.
- The key is stored as `["atimelogger", day, null, null, activity, "HH:MM"]`, with `+` after the start for the hour that comes twice (AT-b).
- Settings → Data names the folder, the first reason by the order of `design/copy.md` § Live source, and how many entries the last read of the exports removed, until the next read (owner, 2026-12-21, D3; PR #113 round 1).
- Minutes add up with MoonShine's other own sources (ADR-0016, amendment 2026-12-21).
