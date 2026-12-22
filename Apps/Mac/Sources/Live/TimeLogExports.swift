import Foundation
import MoonShineCore
import Observation
import ObsidianAdapter
import TimeLogAdapter

/// The folder the owner saves aTimeLogger's exports to (spec AT; `design/screens/settings.md`,
/// Data group): a security-scoped, read-only bookmark kept in `AppSettings`, as `WorkbookFile`
/// keeps the workbook's. The stored bookmark is read and written on the main actor; resolving it
/// runs off it. The path is never logged, printed or put into an error.
@MainActor @Observable
final class TimeLogExports {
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
    chosen = settings.timeLogBookmark
  }

  /// Keeps the folder a picker returned; nothing is saved when no bookmark can be made.
  func choose(_ url: URL) throws(VaultFolder.Refusal) {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    guard let data = try? bookmarks.make(url) else { throw .bookmarkFailed }
    save(StoredBookmark(data: data, name: url.lastPathComponent, savedAt: now()))
  }

  /// The folder for one import, resolved off the main actor, as `VaultFolder.resolve`: a stale
  /// bookmark is made again and saved only if the stored one is still the one resolved.
  @concurrent nonisolated func resolve() async -> VaultFolder.Resolved {
    guard let stored = await storedBookmark() else { return .notChosen }
    guard let resolved = try? bookmarks.resolve(stored.data) else { return .unreadable }
    guard resolved.isStale else { return .folder(resolved.url) }
    let url = resolved.url
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    guard let data = try? bookmarks.make(url) else { return .unreadable }
    await replace(
      stored, with: StoredBookmark(data: data, name: url.lastPathComponent, savedAt: stored.savedAt)
    )
    return .folder(url)
  }

  private func storedBookmark() -> StoredBookmark? { settings.timeLogBookmark }

  private func replace(_ stored: StoredBookmark, with fresh: StoredBookmark) {
    if settings.timeLogBookmark == stored { save(fresh) }
  }

  private func save(_ bookmark: StoredBookmark) {
    settings.setTimeLogBookmark(bookmark)
    chosen = bookmark
  }
}

/// The import's exports (spec AT): the chosen folder, read through its bookmark, with the mapping
/// file of the data folder (`TimeLogFolder`). It never throws: a folder not chosen or whose
/// bookmark does not resolve is unavailable, and everything stored from it stays.
struct BookmarkedTimeLog: TimeLogSource {
  let folder: TimeLogExports
  let mappingFile: URL

  func stamps() async -> TimeLogStamps? {
    guard case .folder(let url) = await folder.resolve() else { return nil }
    return await scoped(url) { await $0.stamps() }
  }

  func read() async -> TimeLogInput {
    switch await folder.resolve() {
    case .notChosen: .unavailable(.notChosen)
    case .unreadable: .unavailable(.folderUnreadable)
    case .folder(let url): await scoped(url) { await $0.read() }
    }
  }

  /// Unsandboxed, the scope may not open; that is no failure (`project.yml`).
  private func scoped<T>(_ url: URL, _ body: (TimeLogFolder) async -> T) async -> T {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    return await body(
      TimeLogFolder(
        folder: url, mappingFile: mappingFile,
        readMapping: { TimeLogMappingFile.forImport(file: $0) }))
  }
}
