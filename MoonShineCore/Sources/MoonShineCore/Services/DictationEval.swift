import Foundation

/// Why the eval set is refused: a kind, never a value of it.
public enum DictationSetProblem: String, Error, Hashable, Sendable {
  case notJSON, badLine, duplicateLine, badCategory, badID, duplicateID, badLanguage, badText,
    badNow, badZone, badAfter, badRow, badSubject, badBlock, badName, duplicateName
}

/// The eval set (plan LT3c § 3, § 5): an invented workspace and the cases, every field validated.
public struct DictationSet: Sendable, Redacted {
  public struct ExpectedRow: Hashable, Sendable, Redacted {
    public let kind: TextRow.Kind
    public let day: LocalDay
    public let start: ClockTime?
    public let end: ClockTime?
    public let minutes: Int?
    /// A wake's or bed's time.
    public let at: ClockTime?
    /// `line:<key>`, `cat:<key>`, `unmapped`; nil for a wake, a bed or a `subjectAmbiguous` row.
    public let subject: String?
    /// The row's blocking `TextRowProblem` names.
    public let blocks: Set<String>
  }

  public struct Case: Sendable, Redacted {
    public let id: String
    public let language: String
    public let text: String
    public let now: Date
    public let zone: TimeZone
    /// The one long text, timed apart.
    public let long: Bool
    /// The slice that turns the case on; skipped until then.
    public let after: String?
    public let expected: [ExpectedRow]
  }

  /// One of the invented owner's activity names, with the line or category it goes to.
  public struct Name: Hashable, Sendable, Redacted {
    public let name: String
    public let target: WorkbookTarget
  }

  public let lines: [Line]
  public let categoryNames: [LifeCategoryKey: String]
  /// Sent with every case, in this order (LT3d-2); none in a set that has no `names`.
  public let names: [Name]
  public let cases: [Case]

  /// The set, or the kind of its first bad value. Digits are ASCII only; a time that does not
  /// exist is refused, never rolled over.
  public static func decode(_ data: Data) -> Result<DictationSet, DictationSetProblem> {
    guard let raw = try? JSONDecoder().decode(RawSet.self, from: data) else {
      return .failure(.notJSON)
    }
    do {
      return .success(try validated(raw))
    } catch let problem as DictationSetProblem {
      return .failure(problem)
    } catch {
      return .failure(.notJSON)
    }
  }

  struct RawSet: Decodable {
    let lines: [RawLine]
    let categories: [String: String]
    let names: [RawName]?
    let cases: [RawCase]
  }
  struct RawName: Decodable {
    let name, subject: String
  }
  struct RawLine: Decodable {
    let key: String
    let name: String
  }
  struct RawCase: Decodable {
    let id, language, text, now, zone: String
    let long: Bool?
    let after: String?
    let rows: [RawRow]
  }
  struct RawRow: Decodable {
    let kind, day: String
    let start, end, at, subject: String?
    let minutes: Int?
    let blocks: [String]?
  }

  static func validated(_ raw: RawSet) throws -> DictationSet {
    var keys = Set<String>()
    let lines = try raw.lines.map { line -> Line in
      guard !line.key.isEmpty, line.name.contains(where: { !$0.isWhitespace }) else {
        throw DictationSetProblem.badLine
      }
      guard keys.insert(line.key).inserted else { throw DictationSetProblem.duplicateLine }
      return Line(
        id: .generate(), refs: [], key: LineKey(line.key), name: line.name, emoji: nil, block: "",
        state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    }
    var categories: [LifeCategoryKey: String] = [:]
    for (key, name) in raw.categories {
      let category = LifeCategoryKey(key)
      guard LifeCategoryKey.defaults.contains(category), !name.isEmpty else {
        throw DictationSetProblem.badCategory
      }
      categories[category] = name
    }
    var ids = Set<String>()
    var cases: [Case] = []
    for item in raw.cases {
      guard isID(item.id) else { throw DictationSetProblem.badID }
      guard ids.insert(item.id).inserted else { throw DictationSetProblem.duplicateID }
      cases.append(try validated(item, lineKeys: keys))
    }
    return DictationSet(
      lines: lines, categoryNames: categories, names: try validated(raw.names ?? [], keys),
      cases: cases)
  }

  /// Every name can be sent and stored, and has a line or a category of the set.
  static func validated(_ raw: [RawName], _ lineKeys: Set<String>) throws -> [Name] {
    guard raw.count <= LogByTextRequest.maxNames else { throw DictationSetProblem.badName }
    var seen = Set<String>()
    return try raw.map { item in
      guard TimeEntry.storesActivity(item.name) else { throw DictationSetProblem.badName }
      guard seen.insert(item.name).inserted else { throw DictationSetProblem.duplicateName }
      guard item.subject != "unmapped", isSubject(item.subject, lineKeys: lineKeys) else {
        throw DictationSetProblem.badSubject
      }
      let isLine = item.subject.hasPrefix("line:")
      let key = String(item.subject.dropFirst(isLine ? 5 : 4))
      return Name(
        name: item.name, target: isLine ? .line(LineKey(key)) : .lifeOps(LifeCategoryKey(key)))
    }
  }

  static func validated(_ raw: RawCase, lineKeys: Set<String>) throws -> Case {
    guard ["ru", "en", "mixed"].contains(raw.language) else {
      throw DictationSetProblem.badLanguage
    }
    let controls = raw.text.unicodeScalars.contains {
      $0.properties.generalCategory == .control && $0 != "\t" && $0 != "\n"
    }
    guard TextExtraction.checkText(raw.text) == nil, !controls else {
      throw DictationSetProblem.badText
    }
    guard let zone = TimeZone(identifier: raw.zone) else { throw DictationSetProblem.badZone }
    let parts = raw.now.split(separator: " ", omittingEmptySubsequences: false)
    guard parts.count == 2, let day = Self.day(parts[0]), let clock = Self.clock(parts[1]),
      let now = Calendar.iso8601(in: zone).date(
        from: DateComponents(
          year: day.year, month: day.month, day: day.day, hour: clock.hour, minute: clock.minute)),
      ClockTime(of: now, in: zone) == clock, LocalDay(containing: now, timeZone: zone) == day
    else { throw DictationSetProblem.badNow }
    guard raw.after == nil || raw.after == "LT3d" else { throw DictationSetProblem.badAfter }
    return Case(
      id: raw.id, language: raw.language, text: raw.text, now: now, zone: zone,
      long: raw.long ?? false, after: raw.after,
      expected: try raw.rows.map { try validated($0, lineKeys: lineKeys) })
  }

  static func validated(_ raw: RawRow, lineKeys: Set<String>) throws -> ExpectedRow {
    let kinds: [String: TextRow.Kind] = [
      "activity": .activity, "sleep": .sleep, "wake": .wake, "bed": .bed,
    ]
    guard let kind = kinds[raw.kind], let day = Self.day(Substring(raw.day)) else {
      throw DictationSetProblem.badRow
    }
    func clock(_ text: String?) throws -> ClockTime? {
      guard let text else { return nil }
      guard let clock = Self.clock(Substring(text)) else { throw DictationSetProblem.badRow }
      return clock
    }
    let start = try clock(raw.start)
    let end = try clock(raw.end)
    let at = try clock(raw.at)
    if let minutes = raw.minutes, !(1...1440).contains(minutes) { throw DictationSetProblem.badRow }
    let blocks = Set(raw.blocks ?? [])
    let timed = (start != nil && end != nil && raw.minutes == nil) || (start == nil && end == nil)
    let boundary = kind == .wake || kind == .bed
    let shape =
      boundary
      ? start == nil && end == nil && raw.minutes == nil && (at != nil || !blocks.isEmpty)
      : at == nil && timed && (start != nil || raw.minutes != nil || !blocks.isEmpty)
    guard shape else { throw DictationSetProblem.badRow }
    // A wake or a bed has no subject, nor has an activity two keys fit: the owner picks it.
    if boundary || blocks.contains("subjectAmbiguous") {
      guard raw.subject == nil else { throw DictationSetProblem.badSubject }
    } else {
      guard let subject = raw.subject, Self.isSubject(subject, lineKeys: lineKeys) else {
        throw DictationSetProblem.badSubject
      }
    }
    guard blocks.isSubset(of: DictationEval.rowProblemNames) else {
      throw DictationSetProblem.badBlock
    }
    return ExpectedRow(
      kind: kind, day: day, start: start, end: end, minutes: raw.minutes, at: at,
      subject: raw.subject, blocks: blocks)
  }

  static func isSubject(_ subject: String, lineKeys: Set<String>) -> Bool {
    if subject == "unmapped" { return true }
    if subject.hasPrefix("line:") { return lineKeys.contains(String(subject.dropFirst(5))) }
    if subject.hasPrefix("cat:") {
      return LifeCategoryKey.defaults.contains(LifeCategoryKey(String(subject.dropFirst(4))))
    }
    return false
  }

  /// Two lower-case ASCII letters, `-`, two ASCII digits.
  static func isID(_ id: String) -> Bool {
    let s = Array(id.unicodeScalars)
    guard s.count == 5, s[2] == "-" else { return false }
    return [0, 1].allSatisfy { ("a"..."z").contains(s[$0]) }
      && [3, 4].allSatisfy { ("0"..."9").contains(s[$0]) }
  }

  static func number(_ text: Substring, digits: Int) -> Int? {
    guard text.unicodeScalars.count == digits,
      text.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) })
    else { return nil }
    return Int(text)
  }

  /// `YYYY-MM-DD` of a day that exists.
  static func day(_ text: Substring) -> LocalDay? {
    let parts = text.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3, let y = number(parts[0], digits: 4),
      let m = number(parts[1], digits: 2), let d = number(parts[2], digits: 2)
    else { return nil }
    return LocalDay(year: y, month: m, day: d)
  }

  /// `HH:MM`, 00:00 to 23:59.
  static func clock(_ text: Substring) -> ClockTime? {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2, let h = number(parts[0], digits: 2), let m = number(parts[1], digits: 2)
    else { return nil }
    return ClockTime(hour: h, minute: m)
  }
}

/// What one case's reply was checked against.
public enum DictationField: String, CaseIterable, Hashable, Sendable {
  case kind, day, time, subject, blocks
}

/// A row as the eval compares and writes it: kind, day, times, key and block names, never a text.
public struct DictationRow: Hashable, Sendable {
  public let kind: TextRow.Kind
  public let day: LocalDay?
  public let start: ClockTime?
  public let end: ClockTime?
  public let minutes: Int?
  public let at: ClockTime?
  public let subject: String?
  public let blocks: Set<String>
}

extension DictationSet.ExpectedRow {
  var row: DictationRow {
    DictationRow(
      kind: kind, day: day, start: start, end: end, minutes: minutes, at: at, subject: subject,
      blocks: blocks)
  }
}

/// One case's score: counts and kinds, and the rows read, which only `details` writes.
public struct DictationCaseScore: Hashable, Sendable {
  public let id: String
  public let passed: Bool
  public let failure: AIFailure?
  public let readingProblem: String?
  public let rowsExpected: Int
  public let rowsMatched: Int
  public let missingRows: Int
  public let extraRows: Int
  public let mismatches: [DictationField: Int]
  /// Empty when the provider failed or the reading had a problem.
  public let read: [DictationRow]
}

/// The eval's scorer (plan LT3c § 3): the app's request, the app's reading, and counts.
public enum DictationEval {
  /// The case's reading context: the set's lines, categories and names, the names as an invented
  /// mapping (LT3d-2); no history and no stored time, which the eval says outright (LT4a): it
  /// measures the model, not the owner's data.
  public static func context(_ item: DictationSet.Case, in set: DictationSet)
    -> TextReadingContext
  {
    let rules = set.names.map {
      TimeLogRule(activity: $0.name, target: $0.target, also: [], background: false)
    }
    let day = LocalDay(containing: item.now, timeZone: item.zone)
    // A mapping that is refused blocks every case, so it is never taken for a miss of the model.
    let mapping = day.flatMap {
      try? TimeLogMapping.validated(from: $0, timeZone: item.zone, rules: rules)
    }
    return TextReadingContext(
      zone: item.zone, lines: .read(set.lines),
      activities: ActivityLines(
        mapping: mapping.map { .read($0) } ?? .invalid, lines: set.lines, typed: [], phone: []),
      categoryNames: set.categoryNames, stored: [])
  }

  /// The request a Read would send for the case: nothing left out, the set's names.
  public static func request(_ item: DictationSet.Case, in set: DictationSet, effort: AIEffort)
    -> Result<(request: AIRequest, sent: SentToModel), AIFailure>
  {
    LogByTextRequest.build(
      text: item.text, lines: .read(set.lines), leftOut: .absent,
      categoryNames: set.categoryNames, names: set.names.map(\.name), effort: effort)
  }

  /// The names of `TextRowProblem`'s cases, without their values.
  static let rowProblemNames: Set<String> = [
    "spanNotInText", "valueUnread", "valuesDisagree", "clockNotOnDay", "boundaryWithoutTime",
    "boundaryWordUnread", "boundaryWordMismatch", "noTime", "zero", "endBeforeStart", "overADay",
    "endsAfterNextMorning", "endsAfterNow", "subjectAmbiguous", "unknownLine", "nameNotStorable",
    "entry", "boundary",
  ]

  /// An enum case's name, without its values.
  static func name(_ value: some Any) -> String {
    String(String(describing: value).prefix { $0 != "(" })
  }

  static func name(_ problem: TextReadingProblem) -> String {
    if case .extraction(let kind) = problem { return "extraction:" + kind.rawValue }
    return name(problem as Any)
  }

  /// One case's reply through the app's reading, row by row against the expected rows. A provider
  /// failure and a reading problem are failed cases, so a model is never scored on the cases it
  /// answered alone (plan LT3c § 3, critic 1).
  public static func score(
    _ item: DictationSet.Case, in set: DictationSet, sent: SentToModel,
    reply: Result<Data, AIFailure>
  ) -> DictationCaseScore {
    let expected = item.expected
    // Counted on their own lines: missing and extra rows are what a read reply did (critic 5).
    func failed(_ failure: AIFailure?, _ problem: String?) -> DictationCaseScore {
      DictationCaseScore(
        id: item.id, passed: false, failure: failure, readingProblem: problem,
        rowsExpected: expected.count, rowsMatched: 0, missingRows: 0, extraRows: 0,
        mismatches: [:], read: [])
    }
    let data: Data
    switch reply {
    case .failure(let failure): return failed(failure, nil)
    case .success(let reply): data = reply
    }
    let reading = TextReading(
      text: item.text, extraction: TextExtraction.decode(data), sent: sent, capture: nil)
    let check = reading.recheck(context(item, in: set), now: item.now)
    if let problem = check.problems.first { return failed(nil, name(problem)) }
    let keys = Dictionary(
      set.lines.map { ($0.id, $0.key.rawValue) }, uniquingKeysWith: { first, _ in first })
    let read = check.rows.map { seen($0, zone: item.zone, keys: keys) }
    // Fields are compared only when the counts agree: with a row more or fewer, every later row
    // would differ, and one extra row would be counted in every field (critic 6).
    var mismatches: [DictationField: Int] = [:]
    var matched = 0
    let aligned = read.count == expected.count
    for (row, want) in zip(read, expected) {
      let wrong = fields(row, want.row)
      if wrong.isEmpty { matched += 1 }
      if aligned { for field in wrong { mismatches[field, default: 0] += 1 } }
    }
    let missing = max(0, expected.count - read.count)
    let extra = max(0, read.count - expected.count)
    return DictationCaseScore(
      id: item.id, passed: matched == expected.count && missing == 0 && extra == 0,
      failure: nil, readingProblem: nil, rowsExpected: expected.count, rowsMatched: matched,
      missingRows: missing, extraRows: extra, mismatches: mismatches, read: read)
  }

  /// For a failed case, its expected rows and the rows read, side by side by position, or the
  /// provider's failure or the reading's problem: kinds, days, times, keys and block names only.
  /// For the repository's invented set alone (`--details`, lt3c-run1 § 4).
  public static func details(_ score: DictationCaseScore, expected: [DictationSet.ExpectedRow])
    -> [String]
  {
    guard !score.passed else { return [] }
    var lines = ["details \(score.id):"]
    if let failure = score.failure { lines.append("  read: provider \(failure.rawValue)") }
    if let problem = score.readingProblem { lines.append("  read: reading \(problem)") }
    let wasRead = score.failure == nil && score.readingProblem == nil
    for index in 0..<max(expected.count, wasRead ? score.read.count : 0) {
      let want = index < expected.count ? written(expected[index].row) : "none"
      lines.append("  \(index + 1) expected: \(want)")
      if wasRead {
        let got = index < score.read.count ? written(score.read[index]) : "none"
        lines.append("  \(index + 1) read: \(got)")
      }
    }
    return lines
  }

  /// `activity 2027-03-10 19:00-20:30 line:piano`, `wake 2027-03-11 at 06:50`, then any blocks.
  static func written(_ row: DictationRow) -> String {
    func clock(_ time: ClockTime?) -> String {
      time.map { String(format: "%02d:%02d", $0.hour, $0.minute) } ?? "?"
    }
    var parts = [name(row.kind), row.day?.description ?? "no day"]
    if row.at != nil {
      parts.append("at \(clock(row.at))")
    } else if row.start != nil || row.end != nil {
      parts.append("\(clock(row.start))-\(clock(row.end))")
    }
    if let minutes = row.minutes { parts.append("\(minutes) min") }
    if row.at == nil, row.start == nil, row.end == nil, row.minutes == nil {
      parts.append("no time")
    }
    if let subject = row.subject {
      parts.append(subject)
    } else if row.kind == .activity || row.kind == .sleep {
      parts.append("no subject")
    }
    if !row.blocks.isEmpty {
      parts.append("blocks: " + row.blocks.sorted().joined(separator: ", "))
    }
    return parts.joined(separator: " ")
  }

  /// A read row as the eval sees it: the zone's clock, the line's key, the block names.
  static func seen(_ row: TextRow, zone: TimeZone, keys: [LineID: String]) -> DictationRow {
    let subject: String? =
      switch row.subject {
      case .line(let id): "line:" + (keys[id] ?? "?")
      case .lifeOps(let category): "cat:" + (category?.rawValue ?? "none")
      case .unmapped: "unmapped"
      case nil: nil
      }
    return DictationRow(
      kind: row.kind, day: row.day,
      start: row.span.flatMap { ClockTime(of: $0.start, in: zone) },
      end: row.span.flatMap { ClockTime(of: $0.end, in: zone) },
      minutes: row.span == nil ? row.minutes : nil,
      at: row.at.flatMap { ClockTime(of: $0, in: zone) },
      subject: subject, blocks: Set(row.problems.map { name($0) }))
  }

  /// The fields in which a read row differs from its expected row.
  static func fields(_ row: DictationRow, _ want: DictationRow) -> [DictationField] {
    var wrong: [DictationField] = []
    if row.kind != want.kind { wrong.append(.kind) }
    if row.day != want.day { wrong.append(.day) }
    if row.start != want.start || row.end != want.end || row.at != want.at
      || row.minutes != want.minutes
    {
      wrong.append(.time)
    }
    if row.subject != want.subject { wrong.append(.subject) }
    if row.blocks != want.blocks { wrong.append(.blocks) }
    return wrong
  }
}

/// A run's summary, as the lines the CLI prints: counts, kinds and case ids only.
public struct DictationSummary: Sendable {
  public private(set) var scores: [DictationCaseScore] = []
  public var skipped = 0

  public init() {}

  public mutating func add(_ score: DictationCaseScore) { scores.append(score) }

  public var lines: [String] {
    func counted(_ names: [String]) -> (total: Int, text: String) {
      let counts = Dictionary(names.map { ($0, 1) }, uniquingKeysWith: +)
      let text = counts.keys.sorted().map { "\($0) \(counts[$0]!)" }.joined(separator: ", ")
      return (names.count, text.isEmpty ? "" : " (\(text))")
    }
    let failures = counted(scores.compactMap { $0.failure?.rawValue })
    let problems = counted(scores.compactMap(\.readingProblem))
    let expected = scores.map(\.rowsExpected).reduce(0, +)
    let matched = scores.map(\.rowsMatched).reduce(0, +)
    let missing = scores.map(\.missingRows).reduce(0, +)
    let extra = scores.map(\.extraRows).reduce(0, +)
    let fields = DictationField.allCases.map { field in
      "\(field.rawValue) \(scores.map { $0.mismatches[field, default: 0] }.reduce(0, +))"
    }
    let failed = scores.filter { !$0.passed }.map { score -> String in
      if let failure = score.failure { return "\(score.id) (provider: \(failure.rawValue))" }
      if let problem = score.readingProblem { return "\(score.id) (reading: \(problem))" }
      var why = DictationField.allCases.filter { score.mismatches[$0, default: 0] > 0 }
        .map(\.rawValue)
      if score.missingRows > 0 { why.append("missing") }
      if score.extraRows > 0 { why.append("extra") }
      return "\(score.id) (\(why.joined(separator: ", ")))"
    }
    return [
      "passed \(scores.filter(\.passed).count) / scored \(scores.count) · skipped \(skipped)",
      "failed by the provider: \(failures.total)\(failures.text)",
      "failed by a reading problem: \(problems.total)\(problems.text)",
      "rows matched \(matched) / \(expected) · missing \(missing) · extra \(extra)",
      "mismatches: " + fields.joined(separator: " · "),
      "failed cases: " + (failed.isEmpty ? "none" : failed.joined(separator: "; ")),
    ]
  }
}
