import Foundation
import InputGuards
import MoonShineCore

/// aTimeLogger's mapping file (`docs/discovery/atimelogger-contract.md` § Mapping file): the
/// cutover, the time zone and the activities' targets, read with the vault's bounded YAML like
/// `WorkbookMappingFile`. The names are the owner's, so the file stays with him.
public enum TimeLogMappingFile {
  /// The whole file is valid or none of it is used.
  public static func read(file: URL) throws(TimeLogMappingFileError) -> TimeLogMapping {
    let limits = VaultLimits()
    let data: Data
    do {
      data = try BoundedFile.read(file, maxBytes: limits.maxFrontmatterBytes)
    } catch {
      switch error {
      case .fileMissing: throw .missing
      case .fileUnreadable, .permissionDenied: throw .unreadable
      case .fileTooLarge: throw .tooLarge
      }
    }
    guard let text = String(data: data, encoding: .utf8) else {
      throw .invalid(.notUTF8, key: .root)
    }
    let root: FrontNode
    do {
      root = try FrontNode.parse(text, limits: limits)
    } catch {
      throw .invalid(error.kind, key: .root)
    }
    let fields = try mapping(root, allowed: ["from", "time_zone", "activities"], key: .root)
    guard let from = fields["from"]?.scalar.flatMap(WorkbookMappingFile.day) else {
      throw .invalid(.invalidValue, key: .from)
    }
    guard let name = fields["time_zone"]?.scalar, TimeZone.knownTimeZoneIdentifiers.contains(name),
      let timeZone = TimeZone(identifier: name)
    else { throw .invalid(.invalidValue, key: .timeZone) }
    var rules: [TimeLogRule] = []
    if let activities = fields["activities"] {
      guard case .sequence(let items) = activities.value else {
        throw .invalid(.invalidValue, key: .activities)
      }
      for item in items { rules.append(try rule(item)) }
    }
    do {
      return try TimeLogMapping.validated(from: from, timeZone: timeZone, rules: rules)
    } catch {
      throw .refused(error)
    }
  }

  /// `read` for the import: a missing file and any other problem as the import's kinds.
  public static func forImport(file: URL) -> Result<TimeLogMapping, TimeLogUnavailable> {
    do {
      return .success(try read(file: file))
    } catch .missing {
      return .failure(.mappingMissing)
    } catch {
      return .failure(.mappingInvalid)
    }
  }

  private static func rule(_ node: FrontNode) throws(TimeLogMappingFileError) -> TimeLogRule {
    let fields = try mapping(
      node, allowed: ["activity", "to", "also", "background"], key: .activities)
    guard let activity = fields["activity"].flatMap(WorkbookMappingFile.label) else {
      throw .invalid(.invalidValue, key: .activity)
    }
    guard let target = fields["to"]?.scalar.flatMap(WorkbookMappingFile.target) else {
      throw .invalid(.invalidValue, key: .to)
    }
    return TimeLogRule(
      activity: activity, target: target, also: try also(fields["also"]),
      background: try background(fields["background"]))
  }

  /// `background` (TD): absent, or exactly `true` or `false`, as the budget note's `foundation`
  /// (`BudgetLines`).
  private static func background(_ node: FrontNode?) throws(TimeLogMappingFileError) -> Bool {
    guard let node else { return false }
    switch node.scalar {
    case "true": return true
    case "false": return false
    default: throw .invalid(.invalidValue, key: .background)
    }
  }

  /// `also` (LT2c-5): absent, or a list of one or more labels; its bounds are Core's
  /// (`TimeLogMapping.validated`).
  private static func also(_ node: FrontNode?) throws(TimeLogMappingFileError) -> [String] {
    guard let node else { return [] }
    guard case .sequence(let items) = node.value, !items.isEmpty else {
      throw .invalid(.invalidValue, key: .also)
    }
    let words = items.compactMap(WorkbookMappingFile.label)
    guard words.count == items.count else { throw .invalid(.invalidValue, key: .also) }
    return words
  }

  /// A mapping node's entries by key; another node or a key not in `allowed` is invalid at `key`.
  private static func mapping(
    _ node: FrontNode, allowed: Set<String>, key: TimeLogMappingFileError.Key
  ) throws(TimeLogMappingFileError) -> [String: FrontNode] {
    guard case .mapping(let entries) = node.value, entries.allSatisfy({ allowed.contains($0.key) })
    else { throw .invalid(.invalidValue, key: key) }
    return Dictionary(entries.map { ($0.key, $0.node) }, uniquingKeysWith: { first, _ in first })
  }
}

/// Why the mapping file cannot be used: a kind and a fixed key, never a value or a name from it.
public enum TimeLogMappingFileError: Error, Equatable, Sendable {
  public enum Key: String, Sendable {
    case root, from, timeZone, activities, activity, to, also, background
  }

  case missing
  /// Not a regular file (a link, a folder), or the open or the read failed.
  case unreadable
  case tooLarge
  case invalid(VaultProblem.Kind, key: Key)
  /// The values parse, but the mapping breaks one of its rules.
  case refused(TimeLogMappingProblem)
}
