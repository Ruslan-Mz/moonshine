import Darwin
import Foundation
import MoonShineCore

/// Copies of the open store in a folder the owner chose, and the export's file (BK; ADR-0002,
/// amendment 2026-12-21). SQLite works only in the data folder: the chosen one, which a cloud
/// service may watch, gets finished files under a name that means a complete copy.
public struct StoreCopier: Sendable {
  let store: SQLiteStore
  let dataFolder: URL

  public init(store: SQLiteStore, dataFolder: URL) {
    self.store = store
    self.dataFolder = dataFolder
  }

  /// Why nothing may be written into `folder`; nil when it may. `vault` is the vault chosen in
  /// Settings, refused even without its `.obsidian`.
  public func refusal(for folder: URL, vault: URL?) -> StoreCopyProblem? {
    switch Self.resolved(folder) {
    case .failure(let problem): problem
    case .success(let path): refusal(inside: path, vault: vault, inTrash: .folderMissing)
    }
  }

  /// One look at the folder: a copy when one is due or `asked` for, then old copies deleted.
  public func copy(into folder: URL, vault: URL?, asked: Bool, now: Date, timeZone: TimeZone)
    throws(StoreCopyProblem) -> StoreCopyReport
  {
    if let refusal = refusal(for: folder, vault: vault) { throw refusal }
    let names = try Self.inFolder { try Self.copies(in: folder) }
    let latest = StoreCopies.latest(names, now: now)
    guard asked || StoreCopies.isDue(names, now: now) else {
      return StoreCopyReport(latest: latest, copied: false)
    }
    guard let name = StoreCopyName(at: now, timeZone: timeZone) else { throw .unfinished }

    let staging = DataFolder.backupStaging(in: dataFolder)
    try? FileManager.default.removeItem(at: staging)
    defer { try? FileManager.default.removeItem(at: staging) }
    do {
      try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
    } catch {
      throw StoreCopyProblem(error) == .noSpace ? .noSpace : .unfinished
    }
    let staged = staging.appending(path: name.fileName)
    let entries = try store.backup(toNewFile: staged.path(percentEncoded: false))
    try Self.inFolder {
      try Self.makePrivate(staged)
      try Self.place(staged, in: folder, as: name)
    }
    let expired = StoreCopies.expired(names + [name], now: now)
    let note = Self.delete(expired, in: folder, latest: latest, liveEntries: entries)
    return StoreCopyReport(latest: name, copied: true, note: note)
  }

  /// Under half the entries of the newest earlier copy, or of any copy about to go, means entries
  /// may have been lost: then none goes (owner, PR #110 round 1). The newest alone would not do:
  /// the second small copy is compared with the first one. Every copy is read before any goes.
  private static func delete(
    _ expired: [StoreCopyName], in folder: URL, latest: StoreCopyName?, liveEntries entries: Int
  ) -> StoreCopyReport.Note? {
    let counts = expired.map { ($0, liveEntries(in: folder, $0)) }
    let earlier = counts.compactMap(\.1) + [latest.flatMap { liveEntries(in: folder, $0) } ?? 0]
    guard !earlier.contains(where: { StoreCopies.holdsDeletion(liveEntries: entries, earlier: $0) })
    else { return .fewerEntries }
    var note: StoreCopyReport.Note?
    for (name, count) in counts {
      let old = folder.appending(path: name.fileName)
      do {
        guard count != nil else { throw StoreCopyProblem.unfinished }
        try FileManager.default.removeItem(at: old)
      } catch {
        note = .oldCopyKept
      }
    }
    return note
  }

  /// The export's file, whole or not at all, never inside a vault, a checkout or the data folder;
  /// a link is judged by the file it names. Readable by the owner's account only from its first
  /// byte (owner, PR #110 round 1), so it is not `Data`'s atomic write, which others can read.
  public func export(_ text: String, to file: URL, vault: URL?) throws(StoreCopyProblem) {
    var folders = [file.deletingLastPathComponent()]
    if case .success(let target) = Self.resolved(file) {
      folders.append(URL(filePath: target).deletingLastPathComponent())
    }
    for folder in folders {
      let path = try Self.resolved(folder).get()
      if let refusal = refusal(inside: path, vault: vault, inTrash: nil) { throw refusal }
    }
    let partial = file.deletingLastPathComponent().appending(path: ".\(UUID().uuidString).partial")
    try Self.inFolder { try Self.saveText(text, to: partial, then: file) }
  }

  private static func saveText(_ text: String, to partial: URL, then file: URL) throws {
    let path = partial.path(percentEncoded: false)
    let descriptor = open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
    guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    do {
      try handle.write(contentsOf: Data(text.utf8))
      try handle.close()
      guard rename(path, file.path(percentEncoded: false)) == 0 else {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
      }
    } catch {
      unlink(path)
      throw error
    }
  }

  /// A copy keeps the staged file's mode; the chosen folder's own is never changed.
  private static func makePrivate(_ staged: URL) throws {
    let path = staged.path(percentEncoded: false)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
  }

  // MARK: - The folder

  /// The regular files with a name of ours: a link or a folder is never read or deleted.
  private static func copies(in folder: URL) throws -> [StoreCopyName] {
    try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
      .compactMap(StoreCopyName.init(fileName:))
      .filter { isRegular(folder.appending(path: $0.fileName)) }
  }

  private static func isRegular(_ file: URL) -> Bool {
    var status = stat()
    return lstat(file.path(percentEncoded: false), &status) == 0
      && status.st_mode & S_IFMT == S_IFREG
  }

  private static func liveEntries(in folder: URL, _ name: StoreCopyName) -> Int? {
    SQLiteStore.liveEntries(
      inCopyAt: folder.appending(path: name.fileName).path(percentEncoded: false))
  }

  /// Under a hidden name until every byte is on the disk, the drive's own cache included where
  /// the volume can say so; the move never overwrites. What a quit left under such a name goes
  /// first, regular files only.
  private static func place(_ staged: URL, in folder: URL, as name: StoreCopyName) throws {
    let (before, after) = (".", ".partial")
    for left in try FileManager.default.contentsOfDirectory(
      atPath: folder.path(percentEncoded: false))
    where left.hasPrefix(before) && left.hasSuffix(after)
      && StoreCopyName(fileName: String(left.dropFirst().dropLast(after.count))) != nil
    {
      let leftover = folder.appending(path: left)
      if isRegular(leftover) { try? FileManager.default.removeItem(at: leftover) }
    }
    let partial = folder.appending(path: before + name.fileName + after)
    do {
      try FileManager.default.copyItem(at: staged, to: partial)
      let from = try FileHandle(forReadingFrom: staged)
      let to = try FileHandle(forReadingFrom: partial)
      defer {
        try? from.close()
        try? to.close()
      }
      // `fsync` alone leaves the drive's cache; some volumes have only that (PR #110 round 1).
      guard try from.seekToEnd() == to.seekToEnd(),
        fcntl(to.fileDescriptor, F_FULLFSYNC) == 0 || fsync(to.fileDescriptor) == 0
      else {
        throw StoreCopyProblem.unfinished
      }
      try FileManager.default.moveItem(at: partial, to: folder.appending(path: name.fileName))
    } catch {
      try? FileManager.default.removeItem(at: partial)
      throw error
    }
  }

  private static func inFolder<Value>(_ work: () throws -> Value) throws(StoreCopyProblem) -> Value
  {
    do { return try work() } catch { throw StoreCopyProblem(error) }
  }

  // MARK: - Where nothing may go

  /// The real path: links followed, so a link into a vault is the vault.
  private static func resolved(_ url: URL) -> Result<String, StoreCopyProblem> {
    guard let real = realpath(url.path(percentEncoded: false), nil) else {
      return .failure(errno == ENOENT || errno == ENOTDIR ? .folderMissing : .cannotCheck)
    }
    defer { free(real) }
    return .success(String(cString: real))
  }

  /// Every folder from `path` up to the root, by what it is (device and inode), never by its
  /// text: APFS ignores letter case and Unicode form. "Could not look" refuses.
  private func refusal(inside path: String, vault: URL?, inTrash: StoreCopyProblem?)
    -> StoreCopyProblem?
  {
    let vault = vault.flatMap { Self.identity($0.path(percentEncoded: false)) }
    let data = Self.identity(dataFolder.path(percentEncoded: false))
    var unknown = false
    var folder = URL(filePath: path, directoryHint: .isDirectory)
    while true {
      let here = folder.path(percentEncoded: false)
      let identity = Self.identity(here)
      if identity == nil { unknown = true }
      if let identity, identity == vault { return .insideVault }
      if let identity, identity == data { return .dataFolder }
      for (marker, problem) in [
        (".obsidian", StoreCopyProblem.insideVault), (".git", .insideCheckout),
      ] {
        var status = stat()
        if lstat(folder.appending(path: marker).path(percentEncoded: false), &status) == 0 {
          return problem
        }
        if errno != ENOENT, errno != ENOTDIR { unknown = true }
      }
      if let inTrash, [".trash", ".trashes"].contains(folder.lastPathComponent.lowercased()) {
        return inTrash
      }
      if here == "/" { return unknown ? .cannotCheck : nil }
      folder.deleteLastPathComponent()
    }
  }

  private struct Identity: Equatable {
    let device: dev_t
    let inode: ino_t
  }

  private static func identity(_ path: String) -> Identity? {
    var status = stat()
    guard stat(path, &status) == 0 else { return nil }
    return Identity(device: status.st_dev, inode: status.st_ino)
  }
}

extension StoreCopyProblem {
  /// The kind of a file error; its text and paths go no further.
  init(_ error: any Error) {
    if let problem = error as? StoreCopyProblem {
      self = problem
      return
    }
    switch (error as? POSIXError)?.code {
    case .ENOENT: self = .folderMissing
    case .EACCES, .EPERM, .EROFS: self = .notAllowed
    case .ENOSPC, .EDQUOT: self = .noSpace
    default: self = Self.kind(error as? CocoaError)
    }
  }

  private static func kind(_ error: CocoaError?) -> Self {
    switch error?.code {
    case .fileNoSuchFile, .fileReadNoSuchFile: .folderMissing
    case .fileReadNoPermission, .fileWriteNoPermission, .fileWriteVolumeReadOnly: .notAllowed
    case .fileWriteOutOfSpace: .noSpace
    default: .unfinished
    }
  }
}
