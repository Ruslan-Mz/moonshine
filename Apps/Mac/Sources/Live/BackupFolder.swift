import Foundation
import Observation

/// The folder the owner chose for copies of the store (BK; `design/screens/settings.md`, Data
/// group): a bookmark in `AppSettings`, as `WorkbookFile` keeps the workbook's, but writable.
/// The path is never logged, printed or put into an error.
@MainActor @Observable
final class BackupFolder {
  /// What the Settings row shows.
  private(set) var chosen: StoredBookmark?
  private let settings: any AppSettings
  private nonisolated let bookmarks: VaultFolder.Bookmarks
  private let now: () -> Date

  init(
    settings: any AppSettings, bookmarks: VaultFolder.Bookmarks = .writable,
    now: @escaping () -> Date = Date.init
  ) {
    self.settings = settings
    self.bookmarks = bookmarks
    self.now = now
    chosen = settings.backupBookmark
  }

  /// False when no bookmark can be made: nothing is saved, and the folder before stays.
  func choose(_ url: URL) -> Bool {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    guard let data = try? bookmarks.make(url) else { return false }
    save(StoredBookmark(data: data, name: url.lastPathComponent, savedAt: now()))
    return true
  }

  /// The folder for one copy, resolved off the main actor. A stale bookmark is made again and
  /// saved only if the stored one is still the one resolved, keeping the time it was chosen;
  /// one that cannot be made again still names its folder.
  @concurrent nonisolated func resolve() async -> VaultFolder.Resolved {
    guard let stored = await chosen else { return .notChosen }
    guard let (url, isStale) = try? bookmarks.resolve(stored.data) else { return .unreadable }
    if isStale, let data = try? bookmarks.make(url) {
      let fresh = StoredBookmark(data: data, name: url.lastPathComponent, savedAt: stored.savedAt)
      await replace(stored, with: fresh)
    }
    return .folder(url)
  }

  private func replace(_ stored: StoredBookmark, with fresh: StoredBookmark) {
    if chosen == stored { save(fresh) }
  }

  private func save(_ bookmark: StoredBookmark) {
    settings.setBackupBookmark(bookmark)
    chosen = bookmark
  }
}
