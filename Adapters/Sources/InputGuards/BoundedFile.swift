import Foundation

/// One bounded read of a file from outside the repository (X1a; the Health reader reuses it, H1).
public enum BoundedFile {
  /// The largest cap a caller may pass: 1 GiB.
  public static let maxLimit = 1 << 30

  /// The bytes of `file`, at most `maxBytes` of them (1 ... `maxLimit`, the caller's constant).
  /// One open that never blocks (a FIFO) and refuses a link at the file itself (`O_NOFOLLOW`:
  /// its last path component; a link in a parent folder is followed), then every check on what
  /// was opened: nothing can be swapped in between a check and the read (as `MappingFile` reads).
  public static func read(_ file: URL, maxBytes: Int) throws(BoundedFileError) -> Data {
    try readStamped(file, maxBytes: maxBytes).data
  }

  /// `read`, with the modification time of the file it opened, from the same `fstat` (TD).
  public static func readStamped(_ file: URL, maxBytes: Int) throws(BoundedFileError) -> (
    data: Data, modified: Date
  ) {
    precondition(maxBytes > 0 && maxBytes <= maxLimit, "maxBytes")
    let path = file.path(percentEncoded: false)
    let descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard descriptor >= 0 else {
      switch errno {
      case ENOENT: throw .fileMissing
      case EACCES, EPERM: throw .permissionDenied
      default: throw .fileUnreadable
      }
    }
    let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    var info = stat()
    guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG else {
      throw .fileUnreadable
    }
    if info.st_size > maxBytes { throw .fileTooLarge }
    // Up to one byte past the cap, in case the file grew since its size was read.
    let data: Data
    do {
      data = try handle.read(upToCount: maxBytes + 1) ?? Data()
    } catch {
      throw .fileUnreadable
    }
    guard data.count <= maxBytes else { throw .fileTooLarge }
    let modified =
      Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1_000_000_000
    return (data, Date(timeIntervalSince1970: modified))
  }
}

/// Why a file was not read: a kind only, never a path or a byte of it.
public enum BoundedFileError: Error, Equatable, Sendable {
  /// Nothing at the path.
  case fileMissing
  /// Not a regular file (a link, a folder, a FIFO), or the open, the stat or the read failed.
  case fileUnreadable
  /// The open was refused (`EACCES`, `EPERM`): a folder macOS guards, or the file's own mode (X4).
  case permissionDenied
  /// Larger than the caller's cap.
  case fileTooLarge
}
