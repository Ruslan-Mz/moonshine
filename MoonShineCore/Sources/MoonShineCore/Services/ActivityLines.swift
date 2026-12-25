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
    /// What found it: only a completion found by its own name, or by the owner's own `also`
    /// word, is chosen before ↑↓ (PR #126 round 1, owner).
    public let found: Found
  }

  /// What found a completion. The owner wrote his `also` words himself to mean that activity;
  /// a word group and a line's or category's name are guesses (PR #126 round 1, owner).
  public enum Found: Hashable, Sendable {
    /// The name starts with the text, or a later word of it does.
    case byName
    /// A word of the rule's `also` does.
    case byAlsoWord
    /// A word group, or its line's or category's name.
    case byGuess
  }

  public static let maxCompletions = 8

  private let mapping: TimeLogMapping?
  public let mappingUnreadable: Bool
  private let lines: [LineKey: LineID]
  /// The workspace's lines' names by id, folded, for completing by a line's name (LT2c-5).
  private let lineNames: [LineID: String]
  /// Each rule's `also` words, trimmed and folded once per read (PR #126 round 1).
  private let alsoWords: [(activity: String, words: [String])]
  /// Each offered name folded once per read.
  private let foldedNames: [String: String]
  private let phoneNames: [String]
  /// Trimmed NFC names of typed entries, newest first, for completions.
  private let typedNames: [String]
  /// Trimmed NFC name → the subject of its newest typed or dictated entry.
  private let typedLines: [String: TimeSubject]
  /// Each offered name's word groups (`ActivityWordGroups`).
  private let nameGroups: [String: Set<Int>]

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
    lineNames = Dictionary(
      lines.map { ($0.id, Self.folded($0.name)) }, uniquingKeysWith: { first, _ in first })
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
    // Once per read, not per keystroke.
    var nameGroups: [String: Set<Int>] = [:]
    var foldedNames: [String: String] = [:]
    for name in phoneNames + typedNames {
      let folded = Self.folded(name)
      foldedNames[name] = folded
      nameGroups[name] = Self.words(folded).reduce(into: Set<Int>()) {
        $0.formUnion(ActivityWordGroups.groups(word: $1))
      }
    }
    self.nameGroups = nameGroups
    self.foldedNames = foldedNames
    alsoWords = (self.mapping?.alsoWords ?? []).map { rule in
      let words = rule.words.map {
        Self.folded($0.trimmingCharacters(in: .whitespacesAndNewlines))
      }
      return (rule.activity, words)
    }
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

  /// The names to complete for `text` (LT2c-5 brief § 3), each by the first of these that finds
  /// it: the name starts with the text; a later word of it does; a word of its rule's `also` does;
  /// a word of it is in a word group the text means (`ActivityWordGroups`); its line's name or its
  /// Life ops category's shown name (`categoryNames`, the window's words) starts with the text or
  /// has a word that does. Only the phone app's and typed names are offered, so every one can be
  /// stored. At most `limit`, chosen by that order with the phone app's first on a tie, then
  /// returned the phone app's first and typed ones after, each in that order: the window's two
  /// sections (plan revision 2, author 1). Case and diacritics are ignored here only: accepting a
  /// completion writes its exact name, so the line lookup then finds it.
  public func completions(
    for text: String, categoryNames: [LifeCategoryKey: String], limit: Int = maxCompletions
  ) -> [Completion] {
    let query = Self.folded(text.trimmingCharacters(in: .whitespacesAndNewlines))
    guard !query.isEmpty else { return [] }
    let also = Set(
      alsoWords.filter { rule in rule.words.contains { Self.starts($0, query) } }.map(\.activity))
    let groups = ActivityWordGroups.groups(typed: query)
    let lineSubjects = lineNames.filter { Self.starts($0.value, query) }
      .map { TimeSubject.line($0.key) }
    let categorySubjects = categoryNames.filter { Self.starts(Self.folded($0.value), query) }
      .map { TimeSubject.lifeOps($0.key) }
    let subjects = Set(lineSubjects + categorySubjects)
    func tier(_ name: String) -> Int? {
      let folded = foldedNames[name] ?? Self.folded(name)
      if folded.hasPrefix(query) { return 0 }
      if Self.words(folded).dropFirst().contains(where: { $0.hasPrefix(query) }) { return 1 }
      if also.contains(name) { return 2 }
      if !groups.isEmpty, !(nameGroups[name] ?? []).isDisjoint(with: groups) { return 3 }
      if subjects.contains(line(for: name).subject) { return 4 }
      return nil
    }
    let candidates = phoneNames.map { ($0, true) } + typedNames.map { ($0, false) }
    let found = candidates.enumerated().compactMap { offset, item in
      tier(item.0).map { (name: item.0, fromPhone: item.1, tier: $0, offset: offset) }
    }
    let chosen = found.sorted { ($0.tier, $0.offset) < ($1.tier, $1.offset) }.prefix(max(0, limit))
    let shown = chosen.filter(\.fromPhone) + chosen.filter { !$0.fromPhone }
    return shown.map {
      Completion(
        name: $0.name, subject: line(for: $0.name).subject, fromPhone: $0.fromPhone,
        found: $0.tier <= 1 ? .byName : $0.tier == 2 ? .byAlsoWord : .byGuess)
    }
  }

  /// The text starts with the query, or a later word of it does.
  private static func starts(_ folded: String, _ query: String) -> Bool {
    folded.hasPrefix(query) || words(folded).dropFirst().contains { $0.hasPrefix(query) }
  }

  private static func words(_ folded: String) -> [String] {
    folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
  }

  /// Case, diacritics and width folded: completion's comparison, and `also`'s repeats.
  static func folded(_ text: String) -> String {
    text.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
  }
}
