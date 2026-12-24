import Foundation

/// aTimeLogger's mapping file as the app last read it: a file that is there and does not read is
/// not the same as no file (LT2c plan, critic finding 5).
public enum TimeLogMappingState: Sendable, Redacted {
  case absent
  case invalid
  case read(TimeLogMapping)
}

/// The line an activity's name gives, and the names to complete (`design/screens/add-time.md`
/// § Fields; brief LT2c, Decided): aTimeLogger's rule for the same name, else the line of the
/// typed or dictated entry with that name stored most recently (owner, 2026-12-22; LT1b), else
/// Not mapped. Completions offer typed names only.
public struct ActivityLines: Sendable, Redacted {
  /// Where a name's line came from.
  public enum Origin: Hashable, Sendable {
    case phone, typed, none
  }

  /// What the row says about its line, beside it.
  public enum Fact: Hashable, Sendable {
    /// The phone app's mapping ignores the name: stored as Not mapped (owner, 2026-12-22).
    case ignored
    /// The phone app's rule names a line the workspace does not have.
    case lineMissing
  }

  public struct Resolution: Hashable, Sendable, Redacted {
    public let subject: TimeSubject
    public let origin: Origin
    public let fact: Fact?
  }

  public struct Completion: Hashable, Sendable, Redacted {
    /// As the phone app's rule or the stored entry writes it.
    public let name: String
    public let subject: TimeSubject
    public let fromPhone: Bool
  }

  public static let maxCompletions = 8

  private let mapping: TimeLogMapping?
  public let mappingUnreadable: Bool
  private let lines: [LineKey: LineID]
  private let phoneNames: [String]
  /// Trimmed NFC names of typed entries, newest first, for completions.
  private let typedNames: [String]
  /// Trimmed NFC name → the subject of its newest typed or dictated entry.
  private let typedLines: [String: TimeSubject]

  /// `typed` is the stored rows of any source: typed (`manual`) and dictated ones with a name count
  /// for the line, typed ones only for completions.
  /// `phone` is the stored aTimeLogger entries, whose names are their keys' items.
  public init(
    mapping: TimeLogMappingState, lines: [Line], typed: [StoredRow<TimeEntry>],
    phone: [TimeEntry]
  ) {
    switch mapping {
    case .read(let read):
      self.mapping = read
      mappingUnreadable = false
    case .absent:
      self.mapping = nil
      mappingUnreadable = false
    case .invalid:
      self.mapping = nil
      mappingUnreadable = true
    }
    self.lines = Dictionary(lines.map { ($0.key, $0.id) }, uniquingKeysWith: { first, _ in first })
    // aTimeLogger's names: the rules' first, then those only the stored entries hold; none that
    // a typed entry would refuse (PR #115 round 1).
    var phoneNames: [String] = []
    var seen = Set<String>()
    let stored = phone.compactMap(\.sourceKey).filter { $0.kind == .atimelogger }.map(\.item)
    for name in (self.mapping?.names ?? []) + stored.sorted()
    where TimeEntry.storesActivity(name) && seen.insert(name).inserted {
      phoneNames.append(name)
    }
    self.phoneNames = phoneNames
    // Typed and dictated names by when they were stored, newest first; the later in the read on a
    // tie. History takes both (owner, 2026-12-22; LT1b); completions only typed ones.
    let newest = typed.enumerated()
      .filter {
        [.manual, .dictation].contains($0.element.value.source) && $0.element.value.activity != nil
      }
      .sorted { ($1.element.recordedAt, $1.offset) < ($0.element.recordedAt, $0.offset) }
      .map(\.element.value)
    var typedNames: [String] = []
    var typedLines: [String: TimeSubject] = [:]
    // The newest entry's line, even one the workspace no longer lists: the draft refuses it as an
    // unknown line rather than taking an older choice (PR #115 round 1).
    for entry in newest {
      guard let name = entry.activity else { continue }
      if typedLines[name] == nil { typedLines[name] = entry.subject }
      if entry.source == .manual, seen.insert(name).inserted { typedNames.append(name) }
    }
    self.typedNames = typedNames
    self.typedLines = typedLines
  }

  /// The line of a name as typed. The phone app's rule is matched as written, then trimmed, by
  /// Swift's `==` as the import matches it; the history by the stored form, trimmed and in NFC.
  public func line(for name: String) -> Resolution {
    let stored = name.trimmingCharacters(in: .whitespacesAndNewlines)
      .precomposedStringWithCanonicalMapping
    var fact: Fact?
    if let mapping, let target = mapping.target(for: name) ?? mapping.target(for: stored) {
      switch target {
      case .ignore: return Resolution(subject: .unmapped, origin: .phone, fact: .ignored)
      case .lifeOps(let category):
        return Resolution(subject: .lifeOps(category), origin: .phone, fact: nil)
      case .line(let key):
        if let id = lines[key] { return Resolution(subject: .line(id), origin: .phone, fact: nil) }
        fact = .lineMissing
      }
    }
    if let subject = typedLines[stored] {
      return Resolution(subject: subject, origin: .typed, fact: fact)
    }
    return Resolution(subject: .unmapped, origin: .none, fact: fact)
  }

  /// The phone app's names first, then typed ones, most recent first; in each, names that start
  /// with the text before names with a word that does. Case and diacritics are ignored here only:
  /// accepting a completion writes its exact name, so the line lookup then finds it.
  public func completions(for text: String, limit: Int = maxCompletions) -> [Completion] {
    let query = Self.folded(text.trimmingCharacters(in: .whitespacesAndNewlines))
    guard !query.isEmpty else { return [] }
    func matches(_ names: [String]) -> [String] {
      let folded = names.map { ($0, Self.folded($0)) }
      let starts = folded.filter { $0.1.hasPrefix(query) }
      let words = folded.filter { name in
        !name.1.hasPrefix(query)
          && name.1.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).dropFirst()
            .contains { $0.hasPrefix(query) }
      }
      return (starts + words).map(\.0)
    }
    let phone = matches(phoneNames).map { (name: $0, fromPhone: true) }
    let typed = matches(typedNames).map { (name: $0, fromPhone: false) }
    return (phone + typed).prefix(max(0, limit)).map {
      Completion(name: $0.name, subject: line(for: $0.name).subject, fromPhone: $0.fromPhone)
    }
  }

  private static func folded(_ text: String) -> String {
    text.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
  }
}
