import Foundation

/// Whether the hours the app holds were read when names are chosen from them (LT3d-2): a caller
/// says it, since a name known only in part could stand on a line left out. The app holds at least
/// the last 365 days, and all of last year; an older entry is not seen (owner, 2027-01-01).
public enum HoursRead: Hashable, Sendable {
  case read, notReadYet, partly, failed
}

/// The owner's activity names that may go with a text, or why none does (question 40).
public enum NamesThatGo: Hashable, Sendable, Redacted {
  /// The most used first; the request takes the first `LogByTextRequest.maxNames`.
  case names([String])
  case mappingUnreadable
  case hoursNotRead
}

extension ActivityLines {
  /// The names whose every known line or category goes itself, and at least one is known: the
  /// mapping's rules and `entries`, the stored ones of every source, all count, and one line left
  /// out or gone from the workspace keeps the name here (owner, 2026-12-26). So does a rule that
  /// ignores the name, and a line left out named inside it as whole words; an inflected form of
  /// that name still goes. A name spelled another way, in case, accents, width or spaces, is the same
  /// name here. A name the lookup gives no line for would be of no use, so it stays too.
  /// The most stored entries first, then by Unicode scalars.
  public func namesThatGo(
    entries: [TimeEntry], hours: HoursRead, leftOut: LeftOutRead,
    categoryNames: [LifeCategoryKey: String]
  ) -> NamesThatGo {
    guard !mappingUnreadable else { return .mappingUnreadable }
    guard hours == .read else { return .hoursNotRead }
    let excluded: Set<LineKey>
    switch leftOut {
    case .unreadable: return .names([])
    case .absent: excluded = []
    case .read(let keys): excluded = keys
    }
    let going = Set(lines.filter { !excluded.contains($0.key) }.values)
    let categories = Set(LogByTextRequest.categories(categoryNames))
    func goes(_ subject: TimeSubject) -> Bool {
      switch subject {
      case .line(let id): going.contains(id)
      case .lifeOps(let category): category.map(categories.contains) ?? true
      case .unmapped: true
      }
    }
    func stored(_ name: String) -> String {
      name.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
    }

    func alike(_ name: String) -> String {
      Self.folded(name).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var counts: [String: Int] = [:]
    // Folded: only what is sent keeps its spelling.
    var staysHere = Set<String>()
    for rule in mapping?.names ?? [] {
      let name = stored(rule)
      counts[name, default: 0] += 0
      let ruleGoes =
        switch mapping?.target(for: rule) {
        case .line(let key): lines[key].map(going.contains) ?? false
        case .lifeOps(let category): goes(.lifeOps(category))
        case .ignore, nil: false
        }
      if !ruleGoes { staysHere.insert(alike(name)) }
    }
    for entry in entries {
      guard let said = entry.activity ?? entry.sourceKey?.item else { continue }
      let name = stored(said)
      counts[name, default: 0] += 1
      if !goes(entry.subject) { staysHere.insert(alike(name)) }
    }

    let hidden = excluded.flatMap { key in
      [key.rawValue, lines[key].flatMap { lineNames[$0] } ?? ""]
        .map { Self.words(Self.folded($0)) }
    }.filter { !$0.isEmpty }
    let names = counts.filter { name, _ in
      guard !staysHere.contains(alike(name)), TimeEntry.storesActivity(name),
        line(for: name).subject != .unmapped
      else { return false }
      let words = Self.words(Self.folded(name))
      return !hidden.contains { words.contains($0) }
    }
    return .names(names.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key))
  }
}
