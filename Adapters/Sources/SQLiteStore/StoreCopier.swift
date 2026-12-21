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
    let latest = StoreCopies.latest(names, now: now, timeZone: timeZone)
    guard asked || StoreCopies.isDue(names, now: now, timeZone: timeZone) else {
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
    try Self.inFolder { try Self.place(staged, in: folder, as: name) }

    // Under half the entries of the newest copy, or of the one about to go, means entries may
    // have been lost: compared with the newest alone, the second small copy would let them go.
    var note: StoreCopyReport.Note?
    let earlier = latest.flatMap { Self.liveEntries(in: folder, $0) }
    let shrank = earlier.map { StoreCopies.holdsDeletion(liveEntries: entries, earlier: $0) }
    if shrank == true { note = .fewerEntries }
    for old in StoreCopies.expired(names + [name], now: now, timeZone: timeZone)
    where shrank != true {
      guard let held = Self.liveEntries(in: folder, old) else {
        note = note ?? .oldCopyKept
        continue
      }
      if StoreCopies.holdsDeletion(liveEntries: entries, earlier: held) {
        note = .fewerEntries
        continue
      }
      let expired = folder.appending(path: old.fileName)
      do { try FileManager.default.removeItem(at: expired) } catch { note = note ?? .oldCopyKept }
    }
    return StoreCopyReport(latest: name, copied: true, note: note)
  }

  /// The export's file, whole or not at all, never inside a vault, a checkout or the data folder;
  /// a link is judged by the file it names.
  public func export(_ text: String, to file: URL, vault: URL?) throws(StoreCopyProblem) {
    var folders = [file.deletingLastPathComponent()]
    if case .success(let target) = Self.resolved(file) {
      folders.append(URL(filePath: target).deletingLastPathComponent())
    }
    for folder in folders {
      let path = try Self.resolved(folder).get()
      if let refusal = refusal(inside: path, vault: vault, inTrash: nil) { throw refusal }
    }
    try Self.inFolder { try Data(text.utf8).write(to: file, options: .atomic) }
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
    switch (error as? CocoaError)?.code {
    case .fileNoSuchFile, .fileReadNoSuchFile: self = .folderMissing
    case .fileReadNoPermission, .fileWriteNoPermission, .fileWriteVolumeReadOnly:
      self = .notAllowed
    case .fileWriteOutOfSpace: self = .noSpace
    default: self = .unfinished
    }
  }
}
