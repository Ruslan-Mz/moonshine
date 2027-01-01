import Foundation
import InputGuards
import MoonShineCore

public struct TimeLogLimits: Sendable {
  /// The newest exports read; the older ones are counted.
  public var maxExports = 400
  public var maxFileBytes = 8 << 20

  public init() {}
}

/// The folder the owner saves aTimeLogger's exports to, and the mapping file, as Core's
/// `TimeLogSource`. Read-only. The mapping file's reader is the caller's (ObsidianAdapter's
/// `TimeLogMappingFile.forImport`), so this target reads no YAML.
public struct TimeLogFolder: TimeLogSource {
  public let folder: URL
  public let mappingFile: URL
  public let readMapping: @Sendable (URL) -> Result<TimeLogMapping, TimeLogUnavailable>
  public let limits: TimeLogLimits
  /// One `lstat`; tests pass their own.
  let status: @Sendable (URL) -> FileStatus

  public init(
    folder: URL, mappingFile: URL,
    readMapping: @escaping @Sendable (URL) -> Result<TimeLogMapping, TimeLogUnavailable>,
    limits: TimeLogLimits = TimeLogLimits()
  ) {
    self.init(
      folder: folder, mappingFile: mappingFile, readMapping: readMapping, limits: limits,
      status: FileStatus.of)
  }

  init(
    folder: URL, mappingFile: URL,
    readMapping: @escaping @Sendable (URL) -> Result<TimeLogMapping, TimeLogUnavailable>,
    limits: TimeLogLimits, status: @escaping @Sendable (URL) -> FileStatus
  ) {
    self.folder = folder
    self.mappingFile = mappingFile
    self.readMapping = readMapping
    self.limits = limits
    self.status = status
  }

  public func stamps() async -> TimeLogStamps? {
    guard case .present(let mapping) = status(mappingFile), case .success(let files) = files()
    else { return nil }
    var exports: [FileStamp] = []
    for file in files {
      guard case .present(let stamp) = status(file) else { return nil }
      exports.append(Self.stamp(stamp))
    }
    return TimeLogStamps(exports: exports, mapping: Self.stamp(mapping))
  }

  /// The mapping first, as the workbook's import. A file's status is taken before any open: one
  /// only in the cloud is never opened, since the open would download it.
  public func read() async -> TimeLogInput {
    let mapping: TimeLogMapping
    switch readMapping(mappingFile) {
    case .failure(let kind): return .unavailable(kind)
    case .success(let read): mapping = read
    }
    let files: [URL]
    switch self.files() {
    case .failure(let kind): return .unavailable(kind)
    case .success(let listed): files = listed
    }
    var present: [(file: URL, modified: Int64)] = []
    var unread: [TimeLogUnread: Int] = [:]
    for file in files {
      switch status(file) {
      case .present(let stamp): present.append((file, stamp.modifiedNanoseconds))
      case .missing: unread[.fileMissing, default: 0] += 1
      case .notDownloaded: unread[.notDownloaded, default: 0] += 1
      case .unreadable(permission: true): unread[.permissionDenied, default: 0] += 1
      case .unreadable(permission: false): unread[.fileUnreadable, default: 0] += 1
      }
    }
    present.sort {
      ($0.modified, $0.file.lastPathComponent) > ($1.modified, $1.file.lastPathComponent)
    }
    var exports: [TimeLogFile] = []
    let most = max(0, limits.maxExports)
    for (file, _) in present.prefix(most) {
      do {
        exports.append(try export(file))
      } catch {
        unread[error, default: 0] += 1
      }
    }
    return .read(
      mapping: mapping,
      snapshot: TimeLogSnapshot(
        exports: exports, unread: unread, olderNotRead: max(0, present.count - most)))
  }

  private func export(_ file: URL) throws(TimeLogUnread) -> TimeLogFile {
    let read: (data: Data, modified: Date)
    do {
      read = try BoundedFile.readStamped(
        file, maxBytes: min(max(1, limits.maxFileBytes), BoundedFile.maxLimit))
    } catch {
      switch error {
      case .fileMissing: throw .fileMissing
      case .fileUnreadable: throw .fileUnreadable
      case .permissionDenied: throw .permissionDenied
      case .fileTooLarge: throw .fileTooLarge
      }
    }
    return TimeLogFile(modified: read.modified, records: try TimeLogExport.records(read.data))
  }

  /// The `.csv` names directly in the folder, in any letter case, hidden ones left out, by name. A
  /// link or a folder with such a name is listed, and then not read.
  private func files() -> Result<[URL], TimeLogUnavailable> {
    let names: [String]
    do {
      names = try FileManager.default.contentsOfDirectory(
        atPath: folder.path(percentEncoded: false))
    } catch let error as CocoaError {
      switch error.code {
      case .fileReadNoSuchFile, .fileNoSuchFile: return .failure(.folderMissing)
      case .fileReadNoPermission: return .failure(.permissionDenied)
      default: return .failure(.folderUnreadable)
      }
    } catch {
      return .failure(.folderUnreadable)
    }
    return .success(
      names.filter { !$0.hasPrefix(".") && $0.lowercased().hasSuffix(".csv") }.sorted()
        .map { folder.appending(path: $0, directoryHint: .notDirectory) })
  }

  private static func stamp(_ stamp: FileStatus.Stamp) -> FileStamp {
    FileStamp(
      modifiedNanoseconds: stamp.modifiedNanoseconds, size: stamp.size, inode: stamp.inode)
  }
}
