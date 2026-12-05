import Foundation
import Testing

@testable import InputGuards

/// `FileStatus` (X4): one `lstat`, never an open. A stamp changes with the size, the modification
/// time and the file itself (its inode); a file only in the cloud is told apart by its flag.
/// Every file here is invented, in the test's own temporary folder.
@Suite struct FileStatusTests {
  let folder: URL

  init() throws {
    folder = FileManager.default.temporaryDirectory.appending(
      path: "file-status-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  var file: URL { folder.appending(path: "hours.xlsx") }

  func stamp() throws -> FileStatus.Stamp {
    guard case .present(let stamp) = FileStatus.of(file) else {
      Issue.record("no stamp")
      throw CancellationError()
    }
    return stamp
  }

  @Test func nothingAtThePathIsMissing() {
    #expect(FileStatus.of(file) == .missing)
  }

  @Test func aFileHasItsSize() throws {
    try Data(repeating: 1, count: 12).write(to: file)
    #expect(try stamp().size == 12)
  }

  @Test func theStampChangesWithTheSize() throws {
    try Data(repeating: 1, count: 12).write(to: file, options: [])
    let first = try stamp()
    let handle = try FileHandle(forWritingTo: file)
    try handle.seekToEnd()
    try handle.write(contentsOf: Data([2]))
    try handle.close()
    // The same modification time, so only the size tells them apart.
    try FileManager.default.setAttributes(
      [
        .modificationDate: Date(
          timeIntervalSince1970: TimeInterval(first.modifiedNanoseconds) / 1e9)
      ],
      ofItemAtPath: file.path(percentEncoded: false))
    #expect(try stamp() != first)
  }

  @Test func theStampChangesWithTheModificationTime() throws {
    try Data(repeating: 1, count: 12).write(to: file)
    let first = try stamp()
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSince1970: 2_000_000_000)],
      ofItemAtPath: file.path(percentEncoded: false))
    let second = try stamp()
    #expect(second.modifiedNanoseconds == 2_000_000_000 * 1_000_000_000)
    #expect(second != first)
  }

  @Test func theStampChangesWhenTheFileIsReplaced() throws {
    try Data(repeating: 1, count: 12).write(to: file)
    let first = try stamp()
    let other = folder.appending(path: "saved.xlsx")
    try Data(repeating: 1, count: 12).write(to: other)
    try FileManager.default.setAttributes(
      [
        .modificationDate: Date(
          timeIntervalSince1970: TimeInterval(first.modifiedNanoseconds) / 1e9)
      ],
      ofItemAtPath: other.path(percentEncoded: false))
    // Excel saves by replacing the file: same size and time, another inode.
    _ = try FileManager.default.replaceItemAt(file, withItemAt: other)
    let second = try stamp()
    #expect(second.inode != first.inode)
    #expect(second != first)
  }

  @Test func aFolderThatCannotBeSearchedIsAPermission() throws {
    try Data([1]).write(to: file)
    let path = folder.path(percentEncoded: false)
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path) }
    #expect(FileStatus.of(file) == .unreadable(permission: true))
  }

  @Test func aLinkIsNotFollowedAndIsUnreadable() throws {
    try Data([1]).write(to: folder.appending(path: "target.xlsx"))
    try FileManager.default.createSymbolicLink(
      at: file, withDestinationURL: folder.appending(path: "target.xlsx"))
    #expect(FileStatus.of(file) == .unreadable(permission: false))
  }

  @Test func aFolderIsUnreadable() throws {
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    #expect(FileStatus.of(file) == .unreadable(permission: false))
  }

  /// No test can make a dataless file; the flag's reading is checked on its own.
  @Test func theDatalessFlagMeansOnlyInTheCloud() {
    #expect(FileStatus.isDataless(flags: 0x4000_0000))
    #expect(FileStatus.isDataless(flags: 0x4000_0000 | 0x20))
    #expect(!FileStatus.isDataless(flags: 0x20))
    #expect(!FileStatus.isDataless(flags: 0))
  }
}
