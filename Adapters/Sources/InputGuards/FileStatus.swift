import Foundation

/// A file as one `lstat` sees it (X4): nothing is opened, so a file a File Provider keeps only in
/// the cloud is never downloaded by looking at it. A link at the file itself is not followed and
/// is unreadable, as `BoundedFile` refuses it.
public enum FileStatus: Equatable, Sendable {
  public struct Stamp: Hashable, Sendable {
    public let modifiedNanoseconds: Int64
    public let size: Int64
    public let inode: UInt64
  }

  case present(Stamp)
  case missing
  /// A dataless file (`SF_DATALESS`): its bytes are only in the cloud.
  case notDownloaded
  /// Not a regular file, or the stat failed; `permission` when it was refused (`EACCES`, `EPERM`).
  case unreadable(permission: Bool)

  public static func of(_ file: URL) -> FileStatus {
    var info = stat()
    guard lstat(file.path(percentEncoded: false), &info) == 0 else {
      switch errno {
      case ENOENT: return .missing
      case EACCES, EPERM: return .unreadable(permission: true)
      default: return .unreadable(permission: false)
      }
    }
    if isDataless(flags: info.st_flags) { return .notDownloaded }
    guard info.st_mode & S_IFMT == S_IFREG else { return .unreadable(permission: false) }
    let modified =
      Int64(info.st_mtimespec.tv_sec) * 1_000_000_000 + Int64(info.st_mtimespec.tv_nsec)
    return .present(
      Stamp(modifiedNanoseconds: modified, size: Int64(info.st_size), inode: info.st_ino))
  }

  /// `SF_DATALESS` of `<sys/stat.h>`: the file's data is not on this Mac.
  static let datalessFlag: UInt32 = 0x4000_0000

  static func isDataless(flags: UInt32) -> Bool { flags & datalessFlag != 0 }
}
