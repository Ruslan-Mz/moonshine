import Foundation

/// The lines as the reading got them: a read that failed is not "no lines" (A4).
public enum LinesRead: Sendable, Redacted {
  case read([Line])
  case unreadable
}

/// A row's line, and what is said about where it came from.
struct TextSubject: Redacted {
  var subject: TimeSubject?
  var facts: [TextRowFact] = []
  var problems: [TextRowProblem] = []
  var candidates: [TimeSubject] = []
  /// The owner's name the model chose for his words; nil keeps them.
  var activity: String?
}

extension TextReading {
  /// In order (spec LT1b, Subjects; plan revision 2 §4.4): the owner's pick; the name lookup, whose
  /// `ignore` ends the search; the newest stored entry's line; a line's or category's own name; the
  /// name of his the model chose, sent and with a line still (question 40); the model's candidates,
  /// never before any of these, and only keys it was sent; else Not mapped, kept by name. A lookup
  /// or lines that do not read give no subject, and the reading-level problem blocks. With a line
  /// he picked the entry has his own words: the chosen name on another line would take its later
  /// entries there.
  static func subject(
    name: String, candidates: [String], picked: TimeSubject?, context: TextReadingContext,
    sent: SentToModel, chosen: String? = nil, keepsWords: Bool = false
  ) -> TextSubject {
    var result = TextSubject()
    let lines: [Line]
    if case .read(let read) = context.lines { lines = read } else { lines = [] }
    let known = Set(lines.map(\.id))
    func found(_ subject: TimeSubject) -> TextSubject {
      var done = result
      done.subject = subject
      if case .line(let id) = subject, !known.contains(id) { done.problems.append(.unknownLine) }
      return done
    }
    if let picked {
      // Marked as the owner's correction, as an edited time is (spec LT1b, "A value the owner corrects").
      result.facts.append(.edited)
      return found(picked)
    }
    guard !context.activities.mappingUnreadable else { return result }
    let resolved = context.activities.line(for: name)
    switch (resolved.origin, resolved.fact) {
    case (_, .ignored):
      result.facts.append(.ignoredByMapping)
      return found(.unmapped)
    case (.phone, _): return found(resolved.subject)
    case (_, .lineMissing): result.facts.append(.mappingLineMissing)
    case (_, nil): break
    }
    if resolved.origin == .typed {
      result.facts.append(.fromHistory)
      return found(resolved.subject)
    }
    guard case .read = context.lines else { return result }
    let folded = Self.folded(name)
    if let line = lines.first(where: {
      Self.folded($0.key.rawValue) == folded || Self.folded($0.name) == folded
    }) {
      return found(.line(line.id))
    }
    let categories = Self.categories(context)
    if let key = categories.first(where: {
      Self.folded($0.key.rawValue) == folded || $0.title.map(Self.folded) == folded
    })?.key {
      return found(.lifeOps(key))
    }
    if let chosen {
      let line = context.activities.line(for: chosen)
      let holds =
        switch line.subject {
        case .line(let id): known.contains(id)
        case .lifeOps: true
        case .unmapped: false
        }
      if sent.names.contains(chosen), holds {
        if !keepsWords { result.activity = chosen }
        result.facts += keepsWords ? [.proposed, .edited] : [.proposedName]
        return found(line.subject)
      }
      result.facts.append(.knownNameUnknown)
    }
    var proposals: [TimeSubject] = []
    for key in candidates {
      // A key the model was not sent (a line left out, or none of the workspace's) is unknown. A
      // line is looked up among the line keys sent, a category among the category keys sent, so a
      // left-out line whose key is also a category's is never the line (PR #123 round 1).
      let subject: TimeSubject? =
        (sent.lineKeys.contains(key)
          ? lines.first { $0.key.rawValue == key }.map { .line($0.id) } : nil)
        ?? (sent.categoryKeys.contains(key)
          ? categories.first { $0.key.rawValue == key }.map { .lifeOps($0.key) } : nil)
      guard let subject else {
        if !result.facts.contains(.proposalUnknown) { result.facts.append(.proposalUnknown) }
        continue
      }
      if !proposals.contains(subject) { proposals.append(subject) }
    }
    switch proposals.count {
    case 0:
      result.facts.append(.notMapped)
      return found(.unmapped)
    case 1:
      result.facts.append(.proposed)
      return found(proposals[0])
    default:
      result.candidates = proposals
      result.problems.append(.subjectAmbiguous)
      return result
    }
  }

  /// The nine default keys, then any other key the workspace names, each with its name.
  private static func categories(_ context: TextReadingContext)
    -> [(key: LifeCategoryKey, title: String?)]
  {
    let extra = context.categoryNames.keys.filter { !LifeCategoryKey.defaults.contains($0) }
      .sorted { $0.rawValue < $1.rawValue }
    return (LifeCategoryKey.defaults + extra).map { ($0, context.categoryNames[$0]) }
  }

  /// Trimmed, in NFC, case-folded (plan revision 2 §4.4, step 3).
  private static func folded(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
      .folding(options: .caseInsensitive, locale: nil)
  }
}
