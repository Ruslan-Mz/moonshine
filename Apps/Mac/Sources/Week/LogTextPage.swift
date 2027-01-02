import Foundation
import MoonShineCore

/// Where in a row a fact or a question stands.
enum LogTextPlace: Hashable {
  case activity, line, start, time
}

/// One answer to what a row asks.
enum LogTextAnswer: Hashable {
  case line(TimeSubject)
  case value(TextValueField, TextValueChoice)
  case boundary(SpokenBoundary)
}

/// Which part of which row has the keyboard.
struct LogTextFocus: Hashable {
  enum Part: Hashable {
    /// The open answers, as one control.
    case answers
    case line, time
    /// `Keep your words`, under a name the assistant chose.
    case words
    /// Sleep, which has no field.
    case row
  }
  let row: TextRowID
  let part: Part
}

/// The read rows as the window shows them (`design/screens/log-by-text.md` § Rows): what Core
/// checked, in words, with its marks, and the way from row to row. No rule of the reading is here.
struct LogTextPage: Redacted {
  enum Mark: Hashable { case toAnswer, toLookAt }

  struct Row: Identifiable, Redacted {
    let row: TextRow
    let mark: Mark?
    let name: String
    /// The Line column: a line or a category, or what is stored of a boundary.
    let line: String
    /// The line's emoji and the space after it, with which `line` begins.
    let emoji: String
    let time: String
    /// What the Time field holds when the keyboard comes to it.
    let typed: String
    let length: String
    /// The values read with an assumption.
    let underlined: Set<LogTextPlace>
    /// The value the question is about: it gets the ring.
    let asked: LogTextPlace?
    let question: String?
    let answers: [LogTextAnswer]
    /// Said at all times.
    let notes: [String]
    /// Said while the row is chosen.
    let quiet: [String]
    /// Every fact, for its tooltip and its VoiceOver label.
    let told: [String]

    var id: TextRowID { row.id }
    var isChained: Bool { row.facts.contains(.chained) }
    var canKeepWords: Bool { row.facts.contains(.proposedName) }

    /// What of a value the dotted underline stands under, and what stands beside it.
    struct Dotted: Hashable, Redacted {
      let before: String
      let text: String
      let after: String
    }

    /// Nil where nothing was assumed.
    func dotted(_ place: LogTextPlace) -> Dotted? {
      switch place {
      case .activity where underlined.contains(.activity):
        Dotted(before: "", text: name, after: "")
      case .line where underlined.contains(.line):
        Dotted(before: emoji, text: String(line.dropFirst(emoji.count)), after: "")
      case .time where underlined.contains(.time): Dotted(before: "", text: time, after: "")
      case .time where underlined.contains(.start):
        // A bedtime, a waking and minutes alone are one value, with no end beside it.
        Dotted(
          before: "", text: String(time.prefix { $0 != "–" }),
          after: String(time.drop { $0 != "–" }))
      default: nil
      }
    }

    /// Where the keyboard lands when it comes to this row by itself.
    var part: LogTextFocus.Part {
      if !answers.isEmpty { return .answers }
      if row.kind == .sleep { return .row }
      let isAboutLine = asked == .line || (asked == nil && underlined == [.line])
      return row.kind == .activity && isAboutLine ? .line : .time
    }

    /// What takes the keyboard here, in Tab's order.
    var parts: [LogTextFocus.Part] {
      switch row.kind {
      case .sleep: [.row]
      case .activity:
        (answers.isEmpty ? [] : [.answers]) + [.line, .time] + (canKeepWords ? [.words] : [])
      case .bed, .wake: (answers.isEmpty ? [] : [.answers]) + [.time]
      }
    }

    /// The same part as in the row before, if this one has it.
    func part(from part: LogTextFocus.Part) -> LogTextFocus.Part {
      switch part {
      case .line where row.kind == .activity: .line
      case .time where row.kind != .sleep: .time
      case .words where canKeepWords: .words
      default: self.part
      }
    }
  }

  enum Item: Identifiable, Redacted {
    case day(LocalDay, before: TextRowID)
    case gap(before: TextRowID, minutes: Int)
    case row(Row)

    var id: AnyHashable {
      switch self {
      // By the row under it: a day can come twice.
      case .day(_, let row): ["day", row] as [AnyHashable]
      case .gap(let row, _): ["gap", row] as [AnyHashable]
      case .row(let row): row.id
      }
    }
  }

  let items: [Item]
  let rows: [Row]
  let minutes: Int

  var toAnswer: Int { rows.count { $0.mark == .toAnswer } }
  var toLookAt: Int { rows.count { $0.mark == .toLookAt } }

  /// `lineTexts`: what stands typed in Line fields and names no line. `typing`: the row whose
  /// fields are typed in now, whose question about that waits, as Add time's reason does.
  init(
    _ check: TextReadingCheck, of reading: TextReading, lineTexts: [TextRowID: String] = [:],
    typing: TextRowID? = nil, lines: [Line], zone: TimeZone, now: Date, locale: Locale
  ) {
    var items: [Item] = []
    var rows: [Row] = []
    var day: LocalDay?
    for row in check.rows {
      let words = LogTextRowWords(
        row: row, rows: check.rows, reading: reading, lines: lines, zone: zone, now: now,
        locale: locale)
      let shown = Self.row(row, words, lineText: lineTexts[row.id], isTyping: typing == row.id)
      let own = (row.at ?? row.span?.start).flatMap { LocalDay(containing: $0, timeZone: zone) }
      if let own = own ?? row.day, own != day {
        items.append(.day(own, before: row.id))
        day = own
      }
      for case .gap(let minutes) in row.facts {
        items.append(.gap(before: row.id, minutes: minutes))
      }
      items.append(.row(shown))
      rows.append(shown)
    }
    self.items = items
    self.rows = rows
    minutes = rows.reduce(0) { $0 + ($1.row.minutes ?? 0) }
  }

  private static func row(
    _ row: TextRow, _ words: LogTextRowWords, lineText: String?, isTyping: Bool
  ) -> Row {
    let problem = row.problems.first
    let marked = row.facts.filter { LogTextWords.place($0) != nil && words.fact($0) != nil }
    let asked: LogTextPlace? = lineText == nil ? problem.map(LogTextWords.place) : .line
    // What he is typing is not judged before he leaves it.
    let waits =
      isTyping && (lineText != nil || (words.reading.times[row.id] != nil && asked == .time))
    let isOpen = lineText == nil && !waits
    let underlined = Set(marked.compactMap(LogTextWords.place))
    let question =
      lineText.map { words.unknownLine($0) } ?? problem.map { words.problem($0) }
    return Row(
      row: row, mark: asked != nil ? .toAnswer : marked.isEmpty ? nil : .toLookAt,
      name: words.name, line: lineText ?? words.line,
      emoji: lineText == nil ? words.emoji : "", time: words.time,
      typed: words.reading.times[row.id] ?? words.timeField, length: words.length,
      underlined: underlined, asked: waits ? nil : asked, question: waits ? nil : question,
      answers: isOpen ? problem.map { answers($0, of: row) } ?? [] : [],
      notes: (marked + row.facts.filter { $0 == .edited }).compactMap(words.fact),
      quiet: row.facts.filter(LogTextWords.isQuiet).compactMap(words.fact)
        + [words.sleepFollows].compactMap { $0 },
      told: row.facts.compactMap(words.fact))
  }

  private static func answers(_ problem: TextRowProblem, of row: TextRow) -> [LogTextAnswer] {
    switch problem {
    case .subjectAmbiguous: row.candidates.map { .line($0) } + [.line(.unmapped)]
    case .valuesDisagree(let field, let code, let model):
      [.value(field, code), .value(field, model)]
    case .boundaryWordUnread, .boundaryWordMismatch: [.boundary(.bed), .boundary(.wake)]
    case .spanNotInText, .valueUnread, .clockNotOnDay, .boundaryWithoutTime, .noTime, .zero,
      .endBeforeStart, .overADay, .endsAfterNextMorning, .endsAfterNow, .unknownLine,
      .nameNotStorable, .entry, .boundary:
      []
    }
  }

  // MARK: From row to row

  subscript(_ id: TextRowID?) -> Row? { rows.first { $0.id == id } }

  /// After Read: the first row to answer, else the first to look at; with neither none, and ⌘↩
  /// stores the list.
  var first: Row? {
    rows.first { $0.mark == .toAnswer } ?? rows.first { $0.mark == .toLookAt }
  }

  /// ↑ ↓: every row.
  func row(_ delta: Int, from id: TextRowID?) -> Row? {
    guard let index = rows.firstIndex(where: { $0.id == id }) else {
      return delta > 0 ? rows.first : rows.last
    }
    return rows.indices.contains(index + delta) ? rows[index + delta] : nil
  }

  /// Tab and ⇧Tab: the next part, in this row or another; nil past the ends. The system's own Tab
  /// passes over fields that show nothing.
  func tab(_ delta: Int, from focus: LogTextFocus) -> LogTextFocus? {
    let all = rows.flatMap { row in row.parts.map { LogTextFocus(row: row.id, part: $0) } }
    guard let index = all.firstIndex(of: focus), all.indices.contains(index + delta) else {
      return nil
    }
    return all[index + delta]
  }

  /// ⌥⌘↓ ⌥⌘↑: the rows to answer or to look at only, round the end.
  func marked(_ delta: Int, from id: TextRowID?) -> Row? {
    Self.next(in: around(id, delta), where: { $0.mark != nil })
  }

  /// After an answer: the same row while it still asks, the next one that asks, else the next to
  /// look at.
  func afterAnswer(_ id: TextRowID) -> Row? {
    if let row = self[id], row.mark == .toAnswer { return row }
    let rest = around(id, 1)
    return Self.next(in: rest) { $0.mark == .toAnswer } ?? Self.next(in: rest) { $0.mark != nil }
  }

  private static func next(in rows: [Row], where matches: (Row) -> Bool) -> Row? {
    rows.first(where: matches)
  }

  /// The other rows in the order the keyboard meets them, round the end.
  private func around(_ id: TextRowID?, _ delta: Int) -> [Row] {
    let ordered = delta > 0 ? rows : rows.reversed()
    guard let index = ordered.firstIndex(where: { $0.id == id }) else { return ordered }
    return Array(ordered[(index + 1)...] + ordered[..<index])
  }
}
