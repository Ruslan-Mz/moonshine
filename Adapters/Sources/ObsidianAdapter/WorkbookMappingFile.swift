import Foundation
import InputGuards
import MoonShineCore

/// The workbook's mapping file (X3; `docs/discovery/excel-contract.md` § Mapping file): the
/// markers and the labels' targets, versioned by first month. The labels are the owner's, so
/// the file stays with him; the caller names it. It is read with the vault's bounded YAML
/// (`FrontNode`), like `mapping.yaml` (`MappingFile`).
public enum WorkbookMappingFile {
  /// Reads `file`. The whole file is valid or none of it is used, and a missing file is an
  /// error: without its markers no row has a kind (`docs/specs/phase-2-plan.md` § Rules this
  /// phase adds).
  public static func read(file: URL) throws(WorkbookMappingFileError) -> WorkbookMapping {
    let limits = VaultLimits()
    let data: Data
    do {
      data = try BoundedFile.read(file, maxBytes: limits.maxFrontmatterBytes)
    } catch {
      switch error {
      case .fileMissing: throw .missing
      // The data folder is not a folder macOS guards: a refused open is one more unreadable file.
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
    let fields = try mapping(root, allowed: ["markers", "versions", "until"], key: .root)
    guard let markers = fields["markers"] else { throw .invalid(.invalidValue, key: .markers) }
    guard let versions = fields["versions"] else { throw .invalid(.invalidValue, key: .versions) }
    // Optional: the workbook's last day (spec AT, owner 2026-12-21).
    var until: LocalDay?
    if let node = fields["until"] {
      guard let read = node.scalar.flatMap(day) else { throw .invalid(.invalidValue, key: .until) }
      until = read
    }
    let read = (markers: try self.markers(markers), versions: try self.versions(versions))
    do {
      return try WorkbookMapping.validated(
        markers: read.markers, versions: read.versions, until: until)
    } catch {
      throw .refused(error)
    }
  }

  /// `read` for the import (X4): a missing file and any other problem as the import's kinds.
  public static func forImport(file: URL) -> Result<WorkbookMapping, WorkbookUnavailable> {
    do {
      return .success(try read(file: file))
    } catch .missing {
      return .failure(.mappingMissing)
    } catch {
      return .failure(.mappingInvalid)
    }
  }

  private static func markers(_ node: FrontNode) throws(WorkbookMappingFileError) -> WorkbookMarkers
  {
    let fields = try mapping(
      node, allowed: ["context", "totals", "indicators", "sections"], key: .markers)
    guard let context = fields["context"].flatMap(label),
      let totals = fields["totals"].flatMap(label),
      let indicators = fields["indicators"].flatMap(labels),
      let sections = fields["sections"].map(labels) ?? []
    else { throw .invalid(.invalidValue, key: .markers) }
    return WorkbookMarkers(
      context: context, totals: totals, indicators: indicators, sections: sections)
  }

  private static func versions(
    _ node: FrontNode
  ) throws(WorkbookMappingFileError) -> [WorkbookMappingVersion] {
    guard case .sequence(let items) = node.value else {
      throw .invalid(.invalidValue, key: .versions)
    }
    var versions: [WorkbookMappingVersion] = []
    for item in items {
      let fields = try mapping(item, allowed: ["from", "groups", "items"], key: .versions)
      guard let from = fields["from"]?.scalar.flatMap(month) else {
        throw .invalid(.invalidValue, key: .from)
      }
      let groups = try rules(fields["groups"], allowed: ["group", "section", "to"]) {
        (fields, target) throws(WorkbookMappingFileError) in
        WorkbookGroupRule(
          group: try required(fields["group"]), section: try optional(fields["section"]),
          target: target)
      }
      let ruled = try rules(fields["items"], allowed: ["item", "group", "section", "to"]) {
        (fields, target) throws(WorkbookMappingFileError) in
        WorkbookItemRule(
          item: try required(fields["item"]), group: try optional(fields["group"]),
          section: try optional(fields["section"]), target: target)
      }
      versions.append(WorkbookMappingVersion(from: from, groups: groups, items: ruled))
    }
    return versions
  }

  /// A version's `groups` or `items`: absent is none, otherwise a list of rules with only the
  /// `allowed` keys and a valid `to`.
  private static func rules<Rule>(
    _ node: FrontNode?, allowed: Set<String>,
    _ make: ([String: FrontNode], WorkbookTarget) throws(WorkbookMappingFileError) -> Rule
  ) throws(WorkbookMappingFileError) -> [Rule] {
    guard let node else { return [] }
    guard case .sequence(let items) = node.value else {
      throw .invalid(.invalidValue, key: .versions)
    }
    var rules: [Rule] = []
    for item in items {
      let fields = try mapping(item, allowed: allowed, key: .rule)
      guard let target = fields["to"]?.scalar.flatMap(target) else {
        throw .invalid(.invalidValue, key: .to)
      }
      rules.append(try make(fields, target))
    }
    return rules
  }

  /// A mapping node's entries by key; another node or a key not in `allowed` is invalid at `key`.
  private static func mapping(
    _ node: FrontNode, allowed: Set<String>, key: WorkbookMappingFileError.Key
  ) throws(WorkbookMappingFileError) -> [String: FrontNode] {
    guard case .mapping(let entries) = node.value, entries.allSatisfy({ allowed.contains($0.key) })
    else { throw .invalid(.invalidValue, key: key) }
    return Dictionary(entries.map { ($0.key, $0.node) }, uniquingKeysWith: { first, _ in first })
  }

  private static func required(_ node: FrontNode?) throws(WorkbookMappingFileError) -> String {
    guard let text = node.flatMap(label) else { throw .invalid(.invalidValue, key: .rule) }
    return text
  }

  private static func optional(_ node: FrontNode?) throws(WorkbookMappingFileError) -> String? {
    guard let node else { return nil }
    return try required(node)
  }

  /// A label by the line `name` rule (vault contract §1): text, 1–120 characters, no control.
  static func label(_ node: FrontNode) -> String? {
    node.scalar.flatMap { Fields.text($0, characters: 120, bytes: 1024) ? $0 : nil }
  }

  /// A list of labels; nil when it is not a list or one item is not a label.
  private static func labels(_ node: FrontNode) -> [String]? {
    guard case .sequence(let items) = node.value else { return nil }
    let labels = items.compactMap(label)
    return labels.count == items.count ? labels : nil
  }

  /// `ignore`, `lifeops`, `lifeops/<one of the eight default categories>`, or a line id.
  static func target(_ text: String) -> WorkbookTarget? {
    if text == "ignore" { return .ignore }
    if text == "lifeops" { return .lifeOps(nil) }
    if text.hasPrefix("lifeops/") {
      let category = LifeCategoryKey(String(text.dropFirst("lifeops/".count)))
      return LifeCategoryKey.defaults.contains(category) ? .lifeOps(category) : nil
    }
    return Fields.isID(text) ? .line(LineKey(text)) : nil
  }

  /// Exactly `YYYY-MM` in ASCII, the year in 2000…2099.
  private static func month(_ text: String) -> CalendarMonth? {
    let bytes = Array(text.utf8)
    let digits = [0, 1, 2, 3, 5, 6]
    guard bytes.count == 7, bytes[4] == UInt8(ascii: "-"),
      digits.allSatisfy({ (0x30...0x39).contains(bytes[$0]) })
    else { return nil }
    let value = { (range: Range<Int>) in range.reduce(0) { $0 * 10 + Int(bytes[$1] - 0x30) } }
    let year = value(0..<4)
    guard (2000...2099).contains(year) else { return nil }
    return CalendarMonth(year: year, month: value(5..<7))
  }

  /// Exactly `YYYY-MM-DD`, the year in 2000…2099; aTimeLogger's mapping file reads its `from` so.
  static func day(_ text: String) -> LocalDay? {
    guard let written = WrittenDate.parse(text, calendar: Calendar.iso8601(in: .gmt)),
      written.shape == .day, (2000...2099).contains(written.year)
    else { return nil }
    return LocalDay(containing: written.start, timeZone: .gmt)
  }
}

/// Why the mapping file cannot be used: a kind and a fixed key, never a value or a label from
/// the file.
public enum WorkbookMappingFileError: Error, Equatable, Sendable {
  public enum Key: String, Sendable {
    case root, markers, versions, from, rule, to, until
  }

  case missing
  /// Not a regular file (a link, a folder), or the open or the read failed.
  case unreadable
  case tooLarge
  case invalid(VaultProblem.Kind, key: Key)
  /// The values parse, but the mapping breaks one of its rules.
  case refused(WorkbookMappingProblem)
}
