import Foundation
import Testing

/// U-12 moved Settings' rows into four tabs and changed no sentence (`design/screens/settings.md`
/// § Acceptance: every sentence from before the Assistant round is still in the catalog and still
/// shown). Each key below is a string literal, outside comments, in Settings' own sources: the
/// files of `Apps/Mac/Sources/Settings/` and the word enums of `RootView.swift` its rows use, not
/// the status bar's copies. Each is also in the catalog with its Russian: tracked files only
/// (CLAUDE.md rule 5). Where each one stands is the plan's table and the owner's live check.
@Suite struct SettingsSentencesTests {
  /// The English keys of the Data tab, the OmniFocus sentences, the Backup row, Deadlines,
  /// Milestones and four of the Calendars tab's, which U-12 only widened, as the catalog has them.
  static let keys = [
    // Data: the source.
    "Source", "Demo", "Live",
    "Demo shows bundled sample data — nothing is read from OmniFocus or your vault.",
    // The vault.
    "Obsidian vault", "not read in Demo mode", "Not chosen", "Not read yet", "Reading…",
    "Can't be read — choose it again", "More than %lld notes — not read",
    "This folder is not an Obsidian vault — choose the folder that holds .obsidian",
    "Couldn't keep the new folder — the vault is still %@",
    "Couldn't keep this folder — choose it again", "Choose…",
    "MoonShine only reads the vault; the folder is remembered as a bookmark",
    // OmniFocus and its tag groups.
    "OmniFocus", "last full import %.1f s", "last full import", "not read yet",
    "Live data could not be opened.", "OmniFocus is not running",
    "MoonShine is not allowed to read OmniFocus yet — allow it in System Settings → Privacy & Security → Automation",
    "OmniFocus did not answer in time. If macOS is asking for permission, answer it, then press ⌘R.",
    "OmniFocus sent data MoonShine cannot read",
    "The mapping file cannot be read — fix it, then quit MoonShine (⌘Q) and open it again",
    "The last import did not finish", "Tag groups", "groups found: %lld of %lld",
    "not counted yet",
    "no mapping file — no tag group is read as attributes. Add mapping.yaml to the data folder, then quit MoonShine (⌘Q) and open it again.",
    "Demo data could not be loaded.",
    // The workbook.
    "Hours workbook", "Workbook not found — choose it again",
    "Workbook not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders",
    "Workbook only in the cloud — download it in Finder", "Workbook too large to read",
    "Workbook can't be read",
    "Workbook mapping file not found — add excel-mapping.yaml to the data folder",
    "Workbook mapping file can't be read — fix excel-mapping.yaml",
    "Workbook hours not saved — ⌘R tries again; if it repeats, a stored entry may be damaged",
    "Some workbook months kept as they were — one of their stored entries can't be read",
    "Couldn't keep this file — choose it again",
    // aTimeLogger.
    "aTimeLogger exports", "aTimeLogger folder not found — choose it again",
    "aTimeLogger folder can't be read — choose it again",
    "aTimeLogger folder not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders",
    "aTimeLogger mapping file not found — add atimelogger-mapping.yaml to the data folder",
    "aTimeLogger mapping file can't be read — fix atimelogger-mapping.yaml",
    "aTimeLogger hours not saved — ⌘R tries again; if it repeats, a stored entry may be damaged",
    "No aTimeLogger export in the folder — export all time and every activity into it",
    "Some aTimeLogger exports not read, so stored days are kept — download them in Finder or delete them",
    "Some aTimeLogger days kept as they were — one of their stored entries can't be read",
    "Some aTimeLogger entries not imported — check their times in aTimeLogger, then export again",
    "MoonShine doesn't know the line of an aTimeLogger activity — fix atimelogger-mapping.yaml or the budget note; a line added to the note is read once OmniFocus runs",
    "Entries removed by the last read of the exports: %lld",
    // Logged hours.
    "Logged hours can't be read — quiet lines may be off",
    // Backup.
    "Backup folder", "Live data only", "Copying…", "No copy yet", "last copy today %@",
    "last copy %@",
    "Far fewer time entries than in an earlier copy — no older copy was deleted",
    "An older copy couldn't be removed", "Back Up Now", "Folder not found — choose it again",
    "Folder not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders",
    "This folder is inside an Obsidian vault — choose another",
    "This folder is inside a git repository — choose another",
    "This is MoonShine's own data folder — choose another",
    "Can't check whether this folder is inside a vault — choose another",
    "Not enough space for a copy",
    "MoonShine's data may be damaged — older copies are kept, see docs/setup/backup.md",
    "The copy didn't finish — MoonShine tries again in an hour",
    "A copy holds everything MoonShine stores, task and note titles and private or expiring text included, and is not encrypted. A cloud folder uploads it to that service. MoonShine can't see whether the upload has finished.",
    // Deadlines and Milestones.
    "Deadlines", "All due dates", "Due date + tag", "Tag",
    "No tag is named “%@” — check the name; no due date is amber now",
    "Only deadlines get the amber due badge. Other due dates are shown as plain text.",
    "Milestones", "No tag is named “%@” — no milestones are shown",
    "A task, action group or project with this tag and a due date is a milestone.",
    // Calendars.
    "Calendars", "Calendar access", "Calendars appear here after you connect.",
    "Events stay on this device. They are not synced by MoonShine.",
  ]

  static let catalog = SystemSymbolTests.sources.deletingLastPathComponent()
    .appending(path: "Resources/Localizable.xcstrings")

  /// The word enums of `RootView.swift` that Settings' rows use: from each start to the next
  /// type, so the status bar's own sentences are left out.
  static let rootViewParts = [
    ("enum OmniFocusWords", "enum LiveNote"), ("enum WorkbookWords", "struct StatusBar"),
  ]

  /// Settings' own sources as one text, comment lines left out.
  static func sourceText() throws -> String {
    var text = ""
    let settings = SystemSymbolTests.sources.appending(
      path: "Settings", directoryHint: .isDirectory)
    let files = FileManager.default.enumerator(at: settings, includingPropertiesForKeys: nil)
    while let file = files?.nextObject() as? URL {
      guard file.pathExtension == "swift" else { continue }
      text += code(try readFileText(file))
    }
    let root = try readFileText(SystemSymbolTests.sources.appending(path: "RootView.swift"))
    for (start, end) in rootViewParts {
      let from = try #require(root.range(of: start), "no \(start) in RootView.swift")
      let to = try #require(
        root.range(of: end, range: from.upperBound..<root.endIndex), "no \(end) after \(start)")
      text += code(String(root[from.lowerBound..<to.lowerBound]))
    }
    return text
  }

  static func code(_ text: String) -> String {
    text.split(separator: "\n", omittingEmptySubsequences: false)
      .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
      .joined(separator: "\n")
  }

  /// A key's literal parts, between its format specifiers (`%lld`, `%@`, `%.1f`): what the
  /// source spells out around each interpolation.
  static func parts(_ key: String) -> [String] {
    key.replacing(/%(lld|@|\.1f)/, with: "\u{0}").split(separator: "\u{0}").map(String.init)
  }

  /// The parts as the source spells them: the first opens a literal and the last closes it,
  /// unless the key starts or ends with a specifier, so a longer string does not count.
  static func needles(_ key: String) -> [String] {
    var needles = parts(key)
    guard !needles.isEmpty else { return [] }
    if key.prefixMatch(of: /%(lld|@|\.1f)/) == nil { needles[0] = "\"" + needles[0] }
    if !key.contains(/%(lld|@|\.1f)$/) { needles[needles.count - 1] += "\"" }
    return needles
  }

  static func isInSources(_ key: String, _ text: String) -> Bool {
    let needles = needles(key)
    return !needles.isEmpty && needles.allSatisfy { text.contains($0) }
  }

  /// A product's name, which the catalog does not hold.
  static let names: Set = ["OmniFocus"]

  @Test func everySentenceIsStillInTheSources() throws {
    let text = try Self.sourceText()
    #expect(Self.keys.count == 89)
    #expect(Set(Self.keys).count == Self.keys.count)
    // The missing keys only: an expectation on the call would print the whole source text.
    let missing = Self.keys.filter { !Self.isInSources($0, text) }
    #expect(missing.isEmpty, "not in the sources: \(missing)")
  }

  @Test func everySentenceIsStillInTheCatalogWithItsRussian() throws {
    let json = try JSONSerialization.jsonObject(with: try readFile(Self.catalog))
    let strings = try #require((json as? [String: Any])?["strings"] as? [String: Any])
    for key in Self.keys where !Self.names.contains(key) {
      let entry = strings[key] as? [String: Any]
      let localizations = entry?["localizations"] as? [String: Any]
      #expect(localizations?["ru"] != nil, "no Russian in the catalog: \(key)")
    }
  }

  /// The check can fail: a sentence nobody wrote, one in a comment only, a shorter key inside a
  /// longer literal, and the status bar's own copy are not found (PR #136 round 1).
  @Test func theCheckFindsWhatIsMissing() throws {
    let text = try Self.sourceText()
    #expect(!Self.isInSources("An invented sentence nobody wrote", text))
    #expect(!Self.isInSources("No tag is named", text))
    #expect(!Self.isInSources("Backup didn't finish — see Settings", text))
    #expect(Self.isInSources("An invented sentence", Self.code("x \"An invented sentence\"")))
    #expect(!Self.isInSources("An invented sentence", Self.code("  // \"An invented sentence\"")))
    #expect(
      Self.needles("No tag is named “%@” — no milestones are shown") == [
        "\"No tag is named “", "” — no milestones are shown\"",
      ])
    #expect(Self.needles("last copy %@") == ["\"last copy "])
    #expect(Self.needles("last full import %.1f s") == ["\"last full import ", " s\""])
  }
}
