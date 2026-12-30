# Backups of MoonShine's store, and the CSV of time entries

MoonShine keeps everything in one SQLite file, `~/Library/Application Support/MoonShine/MoonShine.sqlite`. Settings → Backup → **Backup folder** makes copies of it by itself; restoring one is done by hand, as below.

## What a copy is

- One file, `MoonShine-2031-02-03-091503+0200.sqlite`, named with the Mac's local time and its offset from UTC. After a trip, the newest copy is the one made last, whatever order Finder shows the names in. A file with such a name is a complete copy that passed SQLite's own check.
- A new one is made when the newest is older than 6 hours, looked at when MoonShine's live data opens and every hour while it runs, and whenever you choose File → **Back Up Now**. What you enter after the last copy is only on this Mac.
- MoonShine keeps every copy of the 30 newest days that have one, and the first copy of each month for good. It deletes nothing when the new copy has under half the live time entries of the newest earlier copy, or of any old copy that would go: entries may have been lost. Settings says so after each new copy for as long as such a copy is held. If you removed the entries on purpose, delete the old copies in Finder. Only files with exactly such a name are ever deleted, and the hidden file of a copy that a quit cut short (`.MoonShine-….sqlite.partial`).
- **It is not encrypted, and it holds everything**: task and note titles, time entries, the record of what you planned (each line's budget, floor and state, and your sleep, by the day they held from) and, once later versions store them, private memos and the text of commands that MoonShine itself deletes after 30 days. In a copy they stay. The one exception: the texts you give Log by text, and the readings kept beside them, are in no copy, so a restored copy brings back no text still waiting to be read or confirmed. MoonShine cannot reach the Mac's own backups: Time Machine, and the APFS local snapshots macOS keeps of the disk, may still hold such a text from before MoonShine deleted it, until macOS removes them.
- Copies and exported CSV files can be read only by your account on this Mac. A cloud service may not keep that on its side or on another computer.
- **A cloud folder uploads it to that service.** "Last copy" in Settings means the file is in the folder. MoonShine can't see whether the upload has finished: look at the file's cloud status in Finder.
- A copy does not hold `mapping.yaml`, `excel-mapping.yaml`, `atimelogger-mapping.yaml` or the app's settings. Keep the three files yourself if you edited them.

MoonShine refuses a folder inside an Obsidian vault, inside a git repository, inside its own data folder, or one it cannot check.

## Looking into a copy

Read-only, so the copy stays as it is:

```sh
sqlite3 -readonly "<copy>" "SELECT COUNT(*) FROM time_entry WHERE removed_at IS NULL"
```

The count is the number of live time entries. An export of all entries made at the same moment reports the same number, as entries exported plus stored entries it can't read.

## Restoring a copy

1. Quit MoonShine (⌘Q).
2. In `~/Library/Application Support/MoonShine/`, move `MoonShine.sqlite`, `MoonShine.sqlite-wal` and `MoonShine.sqlite-shm` (the last two may be absent) to another folder, **all together**: a `-wal` left behind belongs to the old file and would damage the restored one. Keep them until you are sure.
3. Copy the backup into that folder and rename it to `MoonShine.sqlite`.
4. Open MoonShine. The next import brings the tasks and notes up to date; time entries are as they were when the copy was made. So is the record of what you planned: the changes recorded after the copy are gone, and the next import records the budget note as it stands, from that day.

If Settings says that MoonShine's data may be damaged, no new copy is made and the older ones are kept. Export the time entries first (below), then restore the newest copy.

## The CSV of time entries

File → **Export Time Entries…** writes the stored entries of the days you choose, one row each:

| Column                     | Content                                                                                                                        |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `day`                      | the day the entry belongs to                                                                                                   |
| `start`, `end`             | clock times in the entry's own zone; `24:00` ends the day; empty for an entry without clock times                              |
| `time_zone`, `utc_offset`  | that zone, and its offset at the start                                                                                         |
| `minutes`                  | whole minutes                                                                                                                  |
| `kind`                     | `line`, `lifeOps` or `unmapped`                                                                                                |
| `subject`                  | the line's or the Life ops category's key; empty without a category; an id when the name is unknown                            |
| `name`                     | the line's name, also after the line was removed                                                                               |
| `project`, `task`          | their titles, or ids when the names could not be read                                                                          |
| `source`                   | `excel`, `atimelogger`, `manual`, `dictation`, …                                                                               |
| `section`, `group`, `item` | the workbook's own labels; for other sources `item` is the entry's name: aTimeLogger's activity, or what you typed or dictated |

- **Do not sum the whole file.** Where two sources recorded the same day and line, for example the workbook and the timer, both are in the file, and a sum counts that time twice. Filter by `source` first: keep the workbook (`excel`) apart from the others, whose minutes add up. MoonShine itself counts one side (ADR-0016).
- **Do not save it into the folder of aTimeLogger's exports.** MoonShine reads every `.csv` there, and one that is not aTimeLogger's holds the days already stored (`docs/discovery/atimelogger-contract.md`).
- The file is UTF-8 with commas. If Excel puts everything into one column, open it through Data → From Text.
- Names are written exactly as they are. Excel can read a name that starts with `=`, `+`, `-` or `@` as a formula.
