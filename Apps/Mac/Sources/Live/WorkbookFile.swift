import ExcelAdapter
import Foundation
import MoonShineCore
import Observation
import ObsidianAdapter
import UniformTypeIdentifiers

/// The hours workbook the owner chose (X4b; `design/screens/settings.md`, Data group): a
/// security-scoped, read-only bookmark kept in `AppSettings`, as `VaultFolder` keeps the vault's.
/// The stored bookmark is read and written on the main actor; resolving it runs off it. The path
/// is never logged, printed or put into an error.
@MainActor @Observable
final class WorkbookFile {
  enum Resolved: Equatable, Sendable {
    case notChosen
    /// The bookmark does not resolve, or a stale one cannot be made again.
    case unreadable
    case file(URL)
  }

  /// What the picker offers: `.xlsx` by its extension (owner, 2026-12-05).
  static let contentTypes: [UTType] = [UTType(filenameExtension: "xlsx")].compactMap(\.self)

  /// What the Settings row shows.
  private(set) var chosen: StoredBookmark?
  private let settings: any AppSettings
  private nonisolated let bookmarks: VaultFolder.Bookmarks
  private let now: () -> Date

  init(
    settings: any AppSettings, bookmarks: VaultFolder.Bookmarks = .securityScoped,
    now: @escaping () -> Date = Date.init
  ) {
    self.settings = settings
    self.bookmarks = bookmarks
    self.now = now
    chosen = settings.workbookBookmark
  }

  /// Keeps the file a picker returned; nothing is saved when no bookmark can be made.
  func choose(_ url: URL) throws(VaultFolder.Refusal) {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    guard let data = try? bookmarks.make(url) else { throw .bookmarkFailed }
    save(StoredBookmark(data: data, name: url.lastPathComponent, savedAt: now()))
  }

  /// The file for one import, resolved off the main actor. A stale bookmark is made again and
  /// saved only if the stored one is still the one resolved (compare-and-set, on the main actor),
  /// keeping the time it was chosen, as `VaultFolder.resolve` does. A stale bookmark that cannot
  /// be made again still names the file it resolved to: that file is read, and the stored
  /// bookmark is kept (PR #89 round 1; a save that renames a new copy over the file makes it
  /// stale).
  @concurrent nonisolated func resolve() async -> Resolved {
    guard let stored = await storedBookmark() else { return .notChosen }
    guard let resolved = try? bookmarks.resolve(stored.data) else { return .unreadable }
    guard resolved.isStale else { return .file(resolved.url) }
    let url = resolved.url
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    guard let data = try? bookmarks.make(url) else { return .file(url) }
    await replace(
      stored, with: StoredBookmark(data: data, name: url.lastPathComponent, savedAt: stored.savedAt)
    )
    return .file(url)
  }

  private func storedBookmark() -> StoredBookmark? { settings.workbookBookmark }

  private func replace(_ stored: StoredBookmark, with fresh: StoredBookmark) {
    if settings.workbookBookmark == stored { save(fresh) }
  }

  private func save(_ bookmark: StoredBookmark) {
    settings.setWorkbookBookmark(bookmark)
    chosen = bookmark
  }
}

/// The import's workbook (X4b): the chosen file, read through its bookmark, with the mapping
/// file of the data folder (`ExcelTimeSource`). It never throws: a bookmark that does not
/// resolve reads as a file not found, after the mapping file as the port's order says, and
/// everything stored from the workbook stays (X4a).
struct BookmarkedWorkbook: TimeSource {
  let file: WorkbookFile
  let mappingFile: URL

  func stamps() async -> WorkbookStamps {
    guard case .file(let url) = await file.resolve() else {
      return WorkbookStamps(workbook: nil, mapping: nil)
    }
    return await scoped(url) { await $0.stamps() }
  }

  func read() async -> WorkbookInput {
    switch await file.resolve() {
    case .notChosen: .unavailable(.notChosen)
    case .unreadable:
      switch WorkbookMappingFile.forImport(file: mappingFile) {
      case .failure(let kind): .unavailable(kind)
      case .success: .unavailable(.workbook(.fileMissing))
      }
    case .file(let url): await scoped(url) { await $0.read() }
    }
  }

  /// Unsandboxed, the scope may not open; that is no failure (`project.yml`).
  private func scoped<T>(_ url: URL, _ body: (ExcelTimeSource) async -> T) async -> T {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    return await body(
      ExcelTimeSource(
        file: url, mappingFile: mappingFile,
        readMapping: { WorkbookMappingFile.forImport(file: $0) }))
  }
}
