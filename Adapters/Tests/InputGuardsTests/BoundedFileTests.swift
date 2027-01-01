import Foundation
import Testing

@testable import InputGuards

/// `BoundedFile` (X1a): one open that never blocks and refuses a link at the file itself (a link
/// in a parent folder is followed: the temporary folder is reached through one), then the checks
/// on what was opened. Every file here is invented, in the test's own temporary folder.
@Suite struct BoundedFileTests {
  let folder: URL

  init() throws {
    folder = FileManager.default.temporaryDirectory.appending(
      path: "bounded-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  var file: URL { folder.appending(path: "input.bin") }

  func write(_ count: Int) throws -> Data {
    let data = Data((0..<count).map { UInt8($0 % 251) })
    try data.write(to: file)
    return data
  }

  @Test func aFileUnderTheCapIsReadWhole() throws {
    let data = try write(100)
    #expect(try BoundedFile.read(file, maxBytes: 101) == data)
  }

  @Test func aFileOfExactlyTheCapIsReadWhole() throws {
    let data = try write(100)
    #expect(try BoundedFile.read(file, maxBytes: 100) == data)
  }

  @Test func aFileOverTheCapIsTooLarge() throws {
    _ = try write(101)
    #expect(throws: BoundedFileError.fileTooLarge) { try BoundedFile.read(file, maxBytes: 100) }
  }

  /// TD: the time of the file opened, to the nanosecond the file system keeps.
  @Test func theReadGivesTheOpenFilesTime() throws {
    let data = try write(10)
    let saved = Date(timeIntervalSince1970: 1_950_000_123.5)
    try FileManager.default.setAttributes(
      [.modificationDate: saved], ofItemAtPath: file.path(percentEncoded: false))
    let read = try BoundedFile.readStamped(file, maxBytes: 10)
    #expect(read.data == data)
    #expect(abs(read.modified.timeIntervalSince(saved)) < 0.001)
  }

  @Test func anEmptyFileIsReadAsNoBytes() throws {
    _ = try write(0)
    #expect(try BoundedFile.read(file, maxBytes: 1) == Data())
  }

  @Test func nothingAtThePathIsMissing() {
    #expect(throws: BoundedFileError.fileMissing) { try BoundedFile.read(file, maxBytes: 1) }
  }

  @Test func aFolderAtThePathIsUnreadable() throws {
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    #expect(throws: BoundedFileError.fileUnreadable) { try BoundedFile.read(file, maxBytes: 1) }
  }

  /// A link is never followed, dangling or not: a dangling one is not missing.
  @Test func aLinkAtThePathIsUnreadable() throws {
    let target = folder.appending(path: "elsewhere.bin")
    try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
    #expect(throws: BoundedFileError.fileUnreadable) { try BoundedFile.read(file, maxBytes: 8) }
    try Data([1, 2, 3]).write(to: target)
    #expect(throws: BoundedFileError.fileUnreadable) { try BoundedFile.read(file, maxBytes: 8) }
  }

  /// The open does not wait for a writer. The limit turns a regression that waits into a
  /// failure, not a hung run.
  @Test(.timeLimit(.minutes(1))) func aFIFOAtThePathIsUnreadable() throws {
    #expect(mkfifo(file.path(percentEncoded: false), 0o600) == 0)
    #expect(throws: BoundedFileError.fileUnreadable) { try BoundedFile.read(file, maxBytes: 8) }
  }

  /// A refused open is a permission, not a broken file: a folder macOS guards looks like this (X4).
  @Test func aFileThatCannotBeOpenedIsPermissionDenied() throws {
    _ = try write(10)
    let path = file.path(percentEncoded: false)
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: path) }
    #expect(throws: BoundedFileError.permissionDenied) {
      try BoundedFile.read(file, maxBytes: 64)
    }
  }

  @Test func aFileInAFolderThatCannotBeSearchedIsPermissionDenied() throws {
    _ = try write(10)
    let path = folder.path(percentEncoded: false)
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path) }
    #expect(throws: BoundedFileError.permissionDenied) {
      try BoundedFile.read(file, maxBytes: 64)
    }
  }

  @Test func theLargestCapIsOneGibibyte() {
    #expect(BoundedFile.maxLimit == 1 << 30)
  }
}
