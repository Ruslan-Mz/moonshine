import Foundation
import Testing

@testable import MoonShineCore

/// The eval's set and scorer (plan LT3c § 3). Every text, name and reply here is invented.
@Suite struct DictationEvalTests {
  static let text = "С 19:00 до 20:30 играл на фортепиано, потом шахматы 40 минут."

  static func row(
    _ kind: String = "activity", day: String = "2027-03-10", start: String? = "19:00",
    end: String? = "20:30", minutes: Int? = nil, at: String? = nil,
    subject: String? = "line:piano", blocks: [String] = []
  ) -> [String: Any] {
    var row: [String: Any] = ["kind": kind, "day": day, "blocks": blocks]
    if let start { row["start"] = start }
    if let end { row["end"] = end }
    if let minutes { row["minutes"] = minutes }
    if let at { row["at"] = at }
    if let subject { row["subject"] = subject }
    return row
  }

  static func setJSON(
    lines: [[String: String]] = [
      ["key": "piano", "name": "Фортепиано"], ["key": "chess", "name": "Шахматы"],
    ],
    categories: [String: String] = ["sleep": "Sleep", "food": "Food"],
    id: String = "ru-01", secondID: String = "ru-02", language: String = "ru", text: String = text,
    now: String = "2027-03-10 22:40", zone: String = "Europe/Moscow", after: String? = nil,
    rows: [[String: Any]] = [
      row(), row(start: "20:30", end: "21:10", subject: "line:chess"),
    ]
  ) -> Data {
    var first: [String: Any] = [
      "id": id, "language": language, "text": text, "now": now, "zone": zone, "rows": rows,
    ]
    if let after { first["after"] = after }
    let second: [String: Any] = [
      "id": secondID, "language": "ru", "text": "Шахматы 40 минут.",
      "now": "2027-03-10 22:40", "zone": "Europe/Moscow", "after": "LT3d",
      "rows": [row(start: nil, end: nil, minutes: 40, subject: "line:chess")],
    ]
    let set: [String: Any] = [
      "lines": lines, "categories": categories, "cases": [first, second],
    ]
    return try! JSONSerialization.data(withJSONObject: set)
  }

  static let ideal = Data(
    (#"{"items":[{"kind":"activity","name":"играл на фортепиано","then":null,"part":null,"#
      + #""start":{"span":"С 19:00","value":"19:00"},"end":{"span":"до 20:30","value":"20:30"},"#
      + #""duration":null,"candidates":["piano"]},"#
      + #"{"kind":"activity","name":"шахматы","then":"потом","part":null,"start":null,"#
      + #""end":null,"duration":{"span":"40 минут","value":40},"candidates":[]}],"day":null}"#)
      .utf8)

  func set() throws -> DictationSet {
    try DictationSet.decode(Self.setJSON()).get()
  }

  func score(_ reply: Result<Data, AIFailure>) throws -> DictationCaseScore {
    let set = try set()
    let item = try #require(set.cases.first)
    let (_, sent) = try DictationEval.request(item, in: set, effort: .low).get()
    return DictationEval.score(item, in: set, sent: sent, reply: reply)
  }

  // MARK: The set

  @Test func aGoodSetDecodes() throws {
    let set = try set()
    #expect(set.lines.map(\.key) == ["piano", "chess"])
    #expect(set.cases.map(\.id) == ["ru-01", "ru-02"])
    #expect(set.cases[0].expected.count == 2)
    #expect(set.cases[0].expected[1].start == ClockTime(hour: 20, minute: 30))
    #expect(set.cases[1].after == "LT3d")
    #expect(set.cases[0].zone.identifier == "Europe/Moscow")
    let expectedNow = Calendar.iso8601(in: set.cases[0].zone).date(
      from: DateComponents(year: 2027, month: 3, day: 10, hour: 22, minute: 40))
    #expect(set.cases[0].now == expectedNow)
  }

  /// The edges that are accepted: a whole day's minutes, and a summer-time `now` that exists.
  @Test func theAcceptedEdgesDecode() throws {
    let day = Self.setJSON(rows: [Self.row(start: nil, end: nil, minutes: 1440)])
    #expect(try DictationSet.decode(day).get().cases[0].expected[0].minutes == 1440)
    let summer = Self.setJSON(now: "2027-03-14 03:20", zone: "America/New_York")
    let item = try DictationSet.decode(summer).get().cases[0]
    #expect(ClockTime(of: item.now, in: item.zone) == ClockTime(hour: 3, minute: 20))
  }

  /// Two keys that fit equally leave the row to the owner: expected with no subject and the block.
  @Test func anAmbiguousActivityIsExpectedWithNoSubject() throws {
    let json = Self.setJSON(rows: [Self.row(subject: nil, blocks: ["subjectAmbiguous"])])
    let set = try DictationSet.decode(json).get()
    let row = try #require(set.cases.first?.expected.first)
    #expect(row.subject == nil)
    #expect(row.blocks == ["subjectAmbiguous"])
  }

  typealias T = DictationEvalTests

  @Test(arguments: [
    (T.setJSON(secondID: "ru-01"), DictationSetProblem.duplicateID),
    (T.setJSON(id: "ru-0\u{0663}"), .badID),
    (T.setJSON(id: "RU-01"), .badID),
    (T.setJSON(now: "2027-03-10 25:61"), .badNow),
    (T.setJSON(now: "2027-02-30 10:00"), .badNow),
    // A clock the zone skips when summer time starts: refused, never rolled forward.
    (T.setJSON(now: "2027-03-14 02:20", zone: "America/New_York"), .badNow),
    (T.setJSON(lines: [["key": "", "name": "Фортепиано"]]), .badLine),
    (T.setJSON(lines: [["key": "piano", "name": " \n"]]), .badLine),
    (T.setJSON(categories: ["garden": "Garden"]), .badCategory),
    (T.setJSON(categories: ["sleep": ""]), .badCategory),
    (T.setJSON(language: "de"), .badLanguage),
    (T.setJSON(rows: [T.row(start: nil, end: nil, minutes: 1441)]), .badRow),
    (T.setJSON(zone: "Mars/Olympus"), .badZone),
    (T.setJSON(text: "играл\u{0007} 40 минут"), .badText),
    (T.setJSON(text: "   "), .badText),
    (T.setJSON(rows: [T.row(end: "29:30")]), .badRow),
    (T.setJSON(rows: [T.row(day: "2027-13-01")]), .badRow),
    (T.setJSON(rows: [T.row("nap")]), .badRow),
    (T.setJSON(rows: [T.row(start: nil, end: nil, minutes: 0)]), .badRow),
    (T.setJSON(rows: [T.row(subject: "line:violin")]), .badSubject),
    (T.setJSON(rows: [T.row(subject: "cat:garden")]), .badSubject),
    (T.setJSON(rows: [T.row(subject: nil)]), .badSubject),
    // An ambiguous row is the owner's to pick: it names no subject.
    (T.setJSON(rows: [T.row(blocks: ["subjectAmbiguous"])]), .badSubject),
    (T.setJSON(rows: [T.row(blocks: ["notAProblem"])]), .badBlock),
    (T.setJSON(after: "LT4"), .badAfter),
    (
      T.setJSON(lines: [["key": "piano", "name": "A"], ["key": "piano", "name": "B"]]),
      .duplicateLine
    ),
    (Data("not json".utf8), .notJSON),
  ])
  func eachBadValueIsRefusedWithItsKind(json: Data, problem: DictationSetProblem) {
    guard case .failure(let refused) = DictationSet.decode(json) else {
      Issue.record("accepted")
      return
    }
    #expect(refused == problem)
  }

  // MARK: Scoring

  @Test func theIdealReplyPasses() throws {
    let score = try score(.success(Self.ideal))
    #expect(score.passed)
    #expect(score.rowsExpected == 2)
    #expect(score.rowsMatched == 2)
    #expect(score.missingRows == 0 && score.extraRows == 0)
    #expect(score.mismatches.values.allSatisfy { $0 == 0 })
  }

  @Test func aWrongSubjectIsCountedInItsField() throws {
    let wrong = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(of: #""candidates":["piano"]"#, with: #""candidates":["chess"]"#)
    let score = try score(.success(Data(wrong.utf8)))
    #expect(!score.passed)
    #expect(score.mismatches[.subject] == 1)
    #expect(score.rowsMatched == 1)
  }

  @Test func aWrongEndFailsTheRow() throws {
    let wrong = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(
        of: #""span":"до 20:30","value":"20:30""#, with: #""span":"до 20:30","value":"21:30""#)
    let score = try score(.success(Data(wrong.utf8)))
    #expect(!score.passed)
    #expect(score.mismatches[.time, default: 0] + score.mismatches[.blocks, default: 0] > 0)
  }

  @Test func anExtraRowIsCountedAndFails() throws {
    let extra = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(
        of: #"],"day":null}"#,
        with: #",{"kind":"activity","name":"шахматы","then":null,"part":null,"start":null,"#
          + #""end":null,"duration":{"span":"40 минут","value":40},"candidates":[]}],"day":null}"#)
    let score = try score(.success(Data(extra.utf8)))
    #expect(!score.passed)
    #expect(score.extraRows == 1)
    // Rows of unequal counts are not compared field by field: one extra row is one extra row.
    #expect(score.mismatches.isEmpty)
  }

  @Test func anExtraRowFirstShiftsNoFieldCount() throws {
    let extra = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(
        of: #"{"items":["#,
        with: #"{"items":[{"kind":"activity","name":"шахматы","then":null,"part":null,"#
          + #""start":null,"end":null,"duration":{"span":"40 минут","value":40},"#
          + #""candidates":[]},"#)
    let score = try score(.success(Data(extra.utf8)))
    #expect(!score.passed)
    #expect(score.extraRows == 1)
    #expect(score.mismatches.isEmpty)
  }

  /// A reply with a row fewer: counted as missing, on its own line, and named in the case's reason.
  @Test func aMissingRowIsCountedAndFails() throws {
    let fewer = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(
        of: #",{"kind":"activity","name":"шахматы","then":"потом","part":null,"start":null,"#
          + #""end":null,"duration":{"span":"40 минут","value":40},"candidates":[]}"#,
        with: "")
    let score = try score(.success(Data(fewer.utf8)))
    #expect(!score.passed)
    #expect(score.missingRows == 1)
    #expect(score.extraRows == 0)
    #expect(score.mismatches.isEmpty)
    var summary = DictationSummary()
    summary.add(score)
    let printed = summary.lines.joined(separator: "\n")
    #expect(printed.contains("rows matched 1 / 2 · missing 1 · extra 0"))
    #expect(printed.contains("failed cases: ru-01 (missing)"))
  }

  static func seenRow(
    kind: TextRow.Kind = .activity, day: Int = 10, start: Int? = 19, minutes: Int? = nil,
    at: Int? = nil, subject: String? = "line:piano", blocks: Set<String> = []
  ) -> DictationRow {
    DictationRow(
      kind: kind, day: LocalDay(year: 2027, month: 3, day: day),
      start: start.flatMap { ClockTime(hour: $0, minute: 0) }, end: ClockTime(hour: 21, minute: 0),
      minutes: minutes, at: at.flatMap { ClockTime(hour: $0, minute: 0) }, subject: subject,
      blocks: blocks)
  }

  /// Each field is compared on its own: a row that differs in one field differs in that field
  /// alone (review round 1: only the subject and the end were tested).
  @Test(arguments: [
    (T.seenRow(kind: .sleep), DictationField.kind),
    (T.seenRow(day: 11), .day),
    (T.seenRow(start: 18), .time),
    (T.seenRow(minutes: 15), .time),
    (T.seenRow(at: 7), .time),
    (T.seenRow(subject: "unmapped"), .subject),
    (T.seenRow(blocks: ["noTime"]), .blocks),
  ])
  func eachFieldIsComparedOnItsOwn(read: DictationRow, field: DictationField) {
    #expect(DictationEval.fields(read, T.seenRow()) == [field])
  }

  @Test func aProviderFailureIsAFailedCaseAndNoMissingRow() throws {
    let score = try score(.failure(.timeout))
    #expect(!score.passed)
    #expect(score.failure == .timeout)
    // Counted on its own line; missing and extra are what a read reply did.
    #expect(score.missingRows == 0)
    #expect(score.extraRows == 0)
  }

  @Test func aReplyThatDoesNotReadIsAReadingProblem() throws {
    let score = try score(.success(Data("not json".utf8)))
    #expect(!score.passed)
    #expect(score.readingProblem == "extraction:notJSON")
  }

  @Test func theSummaryCountsAndHoldsNoText() throws {
    var summary = DictationSummary()
    summary.add(try score(.success(Self.ideal)))
    summary.add(try score(.failure(.timeout)))
    summary.skipped = 1
    let printed = summary.lines.joined(separator: "\n")
    #expect(printed.contains("passed 1 / scored 2"))
    #expect(printed.contains("skipped 1"))
    #expect(printed.contains("timeout 1"))
    #expect(printed.contains("ru-01"))
    for word in ["фортепиано", "шахматы", "19:00", "Фортепиано", "piano"] {
      #expect(!printed.contains(word))
    }
  }

  // MARK: Details (`--details`, lt3c-run1 § 4)

  func details(_ reply: Result<Data, AIFailure>) throws -> [String] {
    let item = try #require(try set().cases.first)
    return DictationEval.details(try score(reply), expected: item.expected)
  }

  @Test func aFailedCaseShowsItsExpectedAndReadRowsAndNoText() throws {
    let wrong = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(of: #""candidates":["piano"]"#, with: #""candidates":["chess"]"#)
    let lines = try details(.success(Data(wrong.utf8)))
    #expect(lines.first == "details ru-01:")
    #expect(lines.contains("  1 expected: activity 2027-03-10 19:00-20:30 line:piano"))
    #expect(lines.contains("  1 read: activity 2027-03-10 19:00-20:30 line:chess"))
    #expect(lines.contains("  2 expected: activity 2027-03-10 20:30-21:10 line:chess"))
    #expect(lines.contains("  2 read: activity 2027-03-10 20:30-21:10 line:chess"))
    let printed = lines.joined(separator: "\n")
    for word in ["фортепиано", "шахматы", "Фортепиано", "играл", "потом"] {
      #expect(!printed.contains(word))
    }
  }

  @Test func aPassedCaseHasNoDetails() throws {
    #expect(try details(.success(Self.ideal)).isEmpty)
  }

  @Test func aProviderFailureShowsItsKindAndTheExpectedRowsOnly() throws {
    let lines = try details(.failure(.timeout))
    #expect(lines.contains("  read: provider timeout"))
    #expect(lines.contains("  1 expected: activity 2027-03-10 19:00-20:30 line:piano"))
    #expect(!lines.contains { $0.contains(" read: activity") })
  }

  @Test func anExtraRowIsShownAgainstNone() throws {
    let extra = String(decoding: Self.ideal, as: UTF8.self)
      .replacingOccurrences(
        of: #"],"day":null}"#,
        with: #",{"kind":"activity","name":"шахматы","then":null,"part":null,"start":null,"#
          + #""end":null,"duration":{"span":"40 минут","value":40},"candidates":[]}],"day":null}"#)
    let lines = try details(.success(Data(extra.utf8)))
    #expect(lines.contains("  3 expected: none"))
    #expect(lines.contains { $0.hasPrefix("  3 read: activity 2027-03-10 ") })
  }

  @Test func aRowIsWrittenWithItsTimeSubjectAndBlocks() {
    let day = LocalDay(year: 2027, month: 3, day: 11)
    let wake = DictationRow(
      kind: .wake, day: day, start: nil, end: nil, minutes: nil,
      at: ClockTime(hour: 6, minute: 50), subject: nil, blocks: [])
    #expect(DictationEval.written(wake) == "wake 2027-03-11 at 06:50")
    let ambiguous = DictationRow(
      kind: .activity, day: nil, start: nil, end: nil, minutes: 15, at: nil, subject: nil,
      blocks: ["subjectAmbiguous", "noTime"])
    #expect(
      DictationEval.written(ambiguous)
        == "activity no day 15 min no subject blocks: noTime, subjectAmbiguous")
  }

  // MARK: The real set

  static let root = URL(filePath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

  static func fixture(_ name: String) throws -> Data {
    let path = root.appending(path: "fixtures/eval/\(name)").path(percentEncoded: false)
    return try #require(FileManager.default.contents(atPath: path))
  }

  /// Every scored case passes with an ideal reply, so a miss is the model's and never the set's.
  @Test func everyScoredCaseOfTheSetPassesWithItsIdealReply() throws {
    let set = try DictationSet.decode(try Self.fixture("dictations.json")).get()
    let replies = try #require(
      try JSONSerialization.jsonObject(with: try Self.fixture("ideal-replies.json"))
        as? [String: Any])
    #expect(set.cases.count == 21)
    // Every case is on: the names of LT3d-2 give `ru-10` and `en-08` their line.
    #expect(set.cases.filter { $0.after == nil }.count == 21)
    #expect(set.cases.filter(\.long).count == 1)
    // At least three activities no key fits, and one that two keys fit equally (lt3c-run2 § 3).
    let rows = set.cases.filter { $0.after == nil }.flatMap(\.expected)
    #expect(rows.filter { $0.subject == "unmapped" }.count >= 3)
    #expect(rows.contains { $0.blocks == ["subjectAmbiguous"] })
    for item in set.cases where item.after == nil {
      let reply = try #require(replies[item.id], "no ideal reply for \(item.id)")
      let data = try JSONSerialization.data(withJSONObject: reply)
      let (_, sent) = try DictationEval.request(item, in: set, effort: .low).get()
      let score = DictationEval.score(item, in: set, sent: sent, reply: .success(data))
      #expect(score.passed, "\(item.id): \(score.mismatches) \(score.readingProblem ?? "")")
    }
  }

  /// No example from the set in the system text, in either language (lt3c-run2 § 4): no letter
  /// outside ASCII, so no Russian at all; none of the set's line names; no clock time; and no run
  /// of three words of any case's text (two-word runs such as "in the" are common English).
  @Test func theSystemTextHoldsNoExampleFromTheSet() throws {
    let set = try DictationSet.decode(try Self.fixture("dictations.json")).get()
    let system = LogByTextRequest.systemWithNames
    for name in set.names {
      #expect(!system.localizedCaseInsensitiveContains(name.name))
    }
    let ascii = system.unicodeScalars.allSatisfy { $0.isASCII }
    #expect(ascii)
    for line in set.lines {
      #expect(!system.localizedCaseInsensitiveContains(line.name), "\(line.key.rawValue)")
    }
    #expect(system.range(of: "[0-9]{1,2}[:.][0-9]{2}", options: .regularExpression) == nil)
    func runs(_ text: String) -> Set<String> {
      let words = text.lowercased().split { !$0.isLetter }.map(String.init)
      guard words.count >= 3 else { return [] }
      return Set((0...(words.count - 3)).map { words[$0..<$0 + 3].joined(separator: " ") })
    }
    let systemRuns = runs(system)
    for item in set.cases {
      #expect(systemRuns.isDisjoint(with: runs(item.text)), "\(item.id)")
    }
  }

  /// Code reads no weekday (owner, 2026-12-22), so a scored text that names one blocks however
  /// well a model reads it; the weekday slice brings its own case (lt3c-run1 § 2).
  @Test func noScoredTextNamesAWeekday() throws {
    let set = try DictationSet.decode(try Self.fixture("dictations.json")).get()
    let weekdays: Set<String> = [
      "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
      "понедельник", "понедельника", "вторник", "вторника", "среда", "среду", "среды",
      "четверг", "четверга", "пятница", "пятницу", "пятницы", "суббота", "субботу", "субботы",
      "воскресенье", "воскресенья",
    ]
    for item in set.cases where item.after == nil {
      let words = item.text.lowercased().split { !$0.isLetter }.map(String.init)
      #expect(!words.contains { weekdays.contains($0) }, "\(item.id) names a weekday")
    }
  }
}
