import Foundation
import InputGuards
import MoonShineCore
import ObsidianAdapter
import Testing

@testable import TimeLogAdapter

/// The folder of exports (AT): which files are read, in which order, and what is said about the
/// others. Every file is invented, in the test's own temporary folder.
@Suite struct TimeLogFolderTests {
  let base: URL
  let folder: URL
  let mapping: URL

  init() throws {
    base = FileManager.default.temporaryDirectory.appending(
      path: "timelog-\(UUID().uuidString)", directoryHint: .isDirectory)
    folder = base.appending(path: "exports", directoryHint: .isDirectory)
    mapping = base.appending(path: "atimelogger-mapping.yaml")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("from: 2031-02-01\ntime_zone: Europe/Riga\n".utf8).write(to: mapping)
  }

  /// An export with one record named `activity`, modified at `time`.
  func write(_ name: String, _ activity: String, at time: Int) throws {
    let text =
      TimeLogExportTests.header
      + "\(activity),0:30,\"мар. 4, 2031, 09:00 AM\",\"мар. 4, 2031, 09:30 AM\",,\n"
    try write(name, Data(text.utf8), at: time)
  }

  func write(_ name: String, _ data: Data, at time: Int) throws {
    let file = folder.appending(path: name)
    try data.write(to: file)
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSince1970: 1_950_000_000 + Double(time))],
      ofItemAtPath: file.path(percentEncoded: false))
  }

  func source(
    limits: TimeLogLimits = TimeLogLimits(),
    status: @escaping @Sendable (URL) -> FileStatus = FileStatus.of
  ) -> TimeLogFolder {
    TimeLogFolder(
      folder: folder, mappingFile: mapping,
      readMapping: { TimeLogMappingFile.forImport(file: $0) }, limits: limits, status: status)
  }

  func snapshot(_ source: TimeLogFolder) async throws -> TimeLogSnapshot {
    guard case .read(_, let snapshot) = await source.read() else {
      Issue.record("not read")
      throw CancellationError()
    }
    return snapshot
  }

  func names(_ snapshot: TimeLogSnapshot) -> [String] {
    snapshot.exports.flatMap { $0.records.map(\.activity) }
  }

  @Test func everyExportIsReadNewestFirst() async throws {
    try write("a.csv", "Old", at: 1)
    try write("b.CSV", "New", at: 3)
    try write("c.csv", "Middle", at: 2)
    try write("d.csv", "Tied", at: 2)
    let read = try await snapshot(source())
    #expect(names(read) == ["New", "Tied", "Middle", "Old"])
    #expect(read.unread.isEmpty)
  }

  /// TD: each export carries the time it was saved, from the open its records come from.
  @Test func eachExportCarriesItsTime() async throws {
    try write("a.csv", "Old", at: 1)
    try write("b.csv", "New", at: 3)
    let read = try await snapshot(source())
    #expect(
      read.exports.map(\.modified) == [
        Date(timeIntervalSince1970: 1_950_000_003), Date(timeIntervalSince1970: 1_950_000_001),
      ])
  }

  @Test func hiddenAndOtherFilesAreNoExports() async throws {
    try write("a.csv", "Scales", at: 1)
    try write(".b.csv", "Hidden", at: 2)
    try write("notes.txt", "Notes", at: 3)
    let read = try await snapshot(source())
    #expect(names(read) == ["Scales"])
    #expect(read.unread.isEmpty)
  }

  @Test func whatCannotBeReadIsCountedByKind() async throws {
    try write("a.csv", "Scales", at: 1)
    try write("other.csv", Data("name,value\n".utf8), at: 2)
    try write("broken.csv", Data((TimeLogExportTests.header + "Scales,0:30\n").utf8), at: 3)
    try FileManager.default.createSymbolicLink(
      at: folder.appending(path: "link.csv"),
      withDestinationURL: folder.appending(path: "a.csv"))
    try FileManager.default.createDirectory(
      at: folder.appending(path: "folder.csv"), withIntermediateDirectories: false)
    let read = try await snapshot(source())
    #expect(names(read) == ["Scales"])
    #expect(read.unread == [.notAnExport: 1, .malformed: 1, .fileUnreadable: 2])
  }

  /// No test can make a dataless file: its status is given. Opening it would read "Cloud".
  @Test func aFileOnlyInTheCloudIsNotOpened() async throws {
    try write("a.csv", "Scales", at: 1)
    try write("cloud.csv", "Cloud", at: 2)
    let source = source(status: {
      $0.lastPathComponent == "cloud.csv" ? .notDownloaded : FileStatus.of($0)
    })
    let read = try await snapshot(source)
    #expect(names(read) == ["Scales"])
    #expect(read.unread == [.notDownloaded: 1])
    #expect(await source.stamps() == nil)
  }

  @Test func theLimitsHold() async throws {
    try write("a.csv", "Old", at: 1)
    try write("b.csv", "New", at: 2)
    var limits = TimeLogLimits()
    limits.maxExports = 1
    let read = try await snapshot(source(limits: limits))
    #expect(names(read) == ["New"])
    #expect(read.olderNotRead == 1)
    #expect(read.unread.isEmpty)
    limits = TimeLogLimits()
    limits.maxFileBytes = 20
    #expect(try await snapshot(source(limits: limits)).unread == [.fileTooLarge: 2])
    limits.maxFileBytes = -1
    limits.maxExports = -1
    let none = try await snapshot(source(limits: limits))
    #expect(none.exports.isEmpty && none.olderNotRead == 2)
  }

  @Test func aFolderThatCannotBeListedIsSaidByKind() async throws {
    try FileManager.default.setAttributes(
      [.posixPermissions: 0], ofItemAtPath: folder.path(percentEncoded: false))
    #expect(await source().read() == .unavailable(.permissionDenied))
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o755], ofItemAtPath: folder.path(percentEncoded: false))
    try FileManager.default.removeItem(at: folder)
    #expect(await source().read() == .unavailable(.folderMissing))
    // A file where the folder was: macOS answers as for no folder.
    try Data().write(to: folder)
    #expect(await source().read() == .unavailable(.folderMissing))
    #expect(await source().stamps() == nil)
  }

  @Test func withoutTheMappingFileNothingIsRead() async throws {
    try write("a.csv", "Scales", at: 1)
    try Data("from: soon\n".utf8).write(to: mapping)
    #expect(await source().read() == .unavailable(.mappingInvalid))
    try FileManager.default.removeItem(at: mapping)
    #expect(await source().read() == .unavailable(.mappingMissing))
  }

  @Test func theStampsChangeWithAnyFile() async throws {
    try write("a.csv", "Scales", at: 1)
    let first = try #require(await source().stamps())
    #expect(await source().stamps() == first)
    try write("b.csv", "Scales", at: 1)
    let second = try #require(await source().stamps())
    #expect(second != first)
    try Data("from: 2031-02-02\ntime_zone: Europe/Riga\n".utf8).write(to: mapping)
    #expect(await source().stamps() != second)
  }
}
