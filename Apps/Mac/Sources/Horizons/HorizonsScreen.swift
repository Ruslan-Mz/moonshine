import Foundation
import MoonShineCore

/// What Horizons shows of one `HorizonsPage` (`design/screens/horizons.md`, HZ-2), in the words
/// of `design/copy.md` § Horizons, for one language. Core decided what stands where; this gives
/// it its words, tones and VoiceOver texts. Every name, phrase and title is the owner's and is
/// shown as written.
struct HorizonsScreen {
  enum Tone: Hashable {
    case text, secondary, tertiary, paused
  }

  /// A rung: its name on the left, its phrase (or the note's title) on the edge.
  struct Rung: Identifiable, Hashable {
    let item: HorizonsItem
    let note: NoteID
    /// `Q4 2026`, `2026`, `2026–2030`, `2037`, `2036, 2041, 2051`, `A lifetime`.
    let name: String
    /// `this quarter`, `5 years`, `in 11 years`; nil where the table has none.
    let words: String?
    let phrase: String
    /// False: `phrase` is the note's title, shown quieter.
    let hasPhrase: Bool
    /// A corridor or a lifetime, light in large type; the year and the quarter are near.
    let isFar: Bool
    let voiceOver: String

    var id: HorizonsItem { item }
  }

  struct LineCell: Hashable {
    let id: LineID
    let item: HorizonsItem
    let emoji: String?
    let name: String
    let reason: String?
    let tone: Tone
    let voiceOver: String
  }

  /// VoiceOver's custom content of a cell: `Steps` of a goal, `For` of a step.
  struct Custom: Hashable {
    let label: String
    let value: String
  }

  struct Cell: Hashable {
    let item: HorizonsItem
    let text: String
    let tone: Tone
    let help: String?
    let voiceOver: String
    let custom: Custom?
    /// The note it opens in Obsidian; nil for a goal without one.
    let note: NoteID?
  }

  /// One line of the grid: a pair of a row, with the row's line on its first.
  struct GridLine: Identifiable, Hashable {
    let id: Int
    /// The row's line, on the row's first grid line only; nil after it and in the row of the
    /// goals without a line.
    let line: LineCell?
    /// The row's line on every one of its grid lines (the arrows' column 0).
    let rowLine: LineID?
    let year: Cell?
    let quarter: Cell?
    /// A new tier begins here: a little more air above.
    let tierAbove: Bool
    /// The row has a goal or a step: without one, its reason may stand across the goal columns.
    let rowHasCells: Bool
  }

  enum Empty: Hashable {
    case noHorizon, vaultNotRead
  }

  let page: HorizonsPage
  let rungs: [Rung]
  let lines: [GridLine]
  /// From the lowest rung to the highest; one rung, its name; none, the shown quarter.
  let subtitle: String
  let yearHead: String?
  let quarterHead: String?
  /// Why the ladder has no rung; nil with rungs.
  let empty: Empty?
  /// The budget note, which ⌘↵ opens for a line.
  let budgetNote: NoteID?
  let locale: Locale
  /// Every item that stands on the page, and each artifact's note.
  private let items: Set<HorizonsItem>
  private let notes: [ArtifactID: NoteID]

  init(_ overview: Overview, page: HorizonsPage, locale: Locale) {
    self.page = page
    self.locale = locale
    budgetNote = overview.workspace.budgetNoteID
    let quarterName = Self.name(page.quarter)
    let year = String(page.quarter.year)
    rungs = page.rungs.map { rung in
      let (name, words, isFar) = Self.label(rung.place, locale: locale)
      let phrase = rung.note.essence ?? rung.note.title
      let lead = words.map { "\(name), \($0)" } ?? name
      return Rung(
        item: rung.item, note: rung.note.id, name: name, words: words, phrase: phrase,
        hasPhrase: rung.note.essence != nil, isFar: isFar, voiceOver: "\(lead): \(phrase)")
    }
    if page.rungs.count == 1, let only = rungs.first {
      subtitle = only.name
    } else if let lowest = page.rungs.last, let highest = page.rungs.first {
      subtitle =
        "\(Self.end(lowest.place, last: false, locale: locale)) – "
        + Self.end(highest.place, last: true, locale: locale)
    } else {
      subtitle = quarterName
    }
    yearHead = page.hasYear ? year : nil
    quarterHead = page.hasQuarter ? quarterName : nil
    empty =
      page.rungs.isEmpty
      ? (VaultLine.vaultNotRead(overview.workspace) ? .vaultNotRead : .noHorizon) : nil

    // Each artifact on the page, and the titles of the steps that serve each goal.
    var artifacts: [ArtifactID: Artifact] = [:]
    for pair in page.rows.flatMap(\.pairs) {
      for cell in [pair.year, pair.quarter].compactMap({ $0 }) {
        artifacts[cell.artifact.id] = cell.artifact
      }
    }
    var steps: [ArtifactID: [String]] = [:]
    for pair in page.rows.flatMap(\.pairs) {
      if let step = pair.quarter?.artifact, let goal = page.goals[step.id] {
        steps[goal, default: []].append(step.title)
      }
    }
    func words(_ value: String.LocalizationValue) -> String { TodayFormat.localized(value, locale) }
    func cell(_ cell: HorizonsCell, inYear: Bool, row: Line?) -> Cell {
      let artifact = cell.artifact
      switch cell.kind {
      case .goal:
        let voiceOver: String =
          switch (inYear, row?.name) {
          case (true, let line?): words("\(artifact.title), goal of year \(year), \(line)")
          case (true, nil): words("\(artifact.title), goal of year \(year)")
          case (false, let line?): words("\(artifact.title), goal of \(quarterName), \(line)")
          case (false, nil): words("\(artifact.title), goal of \(quarterName)")
          }
        var custom: Custom?
        if inYear, let titles = steps[artifact.id] {
          custom = Custom(label: words("Steps"), value: titles.joined(separator: ", "))
        } else if !inYear, let goal = page.goals[artifact.id].flatMap({ artifacts[$0] }) {
          custom = Custom(label: words("For"), value: goal.title)
        }
        return Cell(
          item: cell.item, text: artifact.title, tone: artifact.priority ? .text : .secondary,
          help: artifact.title, voiceOver: voiceOver, custom: custom, note: artifact.noteID)
      case .elsewhere(let line):
        // Its own line's emoji, else its name; `•` for a goal without a line (decision 2).
        let mark = line.map { $0.emoji ?? $0.name } ?? "•"
        let serving = words("For: \(artifact.title)")
        return Cell(
          item: cell.item, text: mark, tone: line?.emoji == nil ? .tertiary : .text,
          help: serving, voiceOver: serving, custom: nil, note: artifact.noteID)
      case .inFocus:
        let focus = words("in focus")
        return Cell(
          item: cell.item, text: focus, tone: .tertiary, help: nil, voiceOver: focus,
          custom: nil, note: artifact.noteID)
      }
    }

    var grid: [GridLine] = []
    for (index, row) in page.rows.enumerated() {
      let tierAbove = index > 0 && page.rows[index - 1].tier != row.tier
      let cells = row.pairs.flatMap { [$0.year, $0.quarter] }.compactMap { $0 }
      let hasGoal = cells.contains { $0.kind == .goal }
      let lineCell = row.line.map { line in
        LineCell(
          id: line.id, item: .line(line.id), emoji: line.emoji, name: line.name,
          reason: line.essence,
          tone: line.state == .paused ? .paused : hasGoal ? .text : .secondary,
          voiceOver: line.essence.map { "\(line.name): \($0)" } ?? line.name)
      }
      guard !row.pairs.isEmpty else {
        grid.append(
          GridLine(
            id: grid.count, line: lineCell, rowLine: row.line?.id, year: nil, quarter: nil,
            tierAbove: tierAbove, rowHasCells: false))
        continue
      }
      for (number, pair) in row.pairs.enumerated() {
        grid.append(
          GridLine(
            id: grid.count, line: number == 0 ? lineCell : nil, rowLine: row.line?.id,
            year: pair.year.map { cell($0, inYear: true, row: row.line) },
            quarter: pair.quarter.map { cell($0, inYear: false, row: row.line) },
            tierAbove: number == 0 && tierAbove, rowHasCells: true))
      }
    }
    lines = grid
    var items = Set(rungs.map(\.item))
    for line in grid {
      if let item = line.line?.item { items.insert(item) }
      if let item = line.year?.item { items.insert(item) }
      if let item = line.quarter?.item { items.insert(item) }
    }
    self.items = items
    notes = artifacts.compactMapValues(\.noteID)
  }

  /// A line name's tooltip: the name, and its reason when the reason has no place of its own.
  func nameHelp(_ line: LineCell, reasonsHaveColumn: Bool) -> String {
    guard !reasonsHaveColumn, let reason = line.reason else { return line.name }
    return "\(line.name): \(reason)"
  }

  /// The item when it stands on this page; nil otherwise: a choice made on another quarter's
  /// page, or on another source's, counts as nothing chosen.
  func onPage(_ item: HorizonsItem?) -> HorizonsItem? {
    item.flatMap { items.contains($0) ? $0 : nil }
  }

  /// What stays lit; nil, everything, with nothing chosen on this page.
  func lit(_ chosen: HorizonsItem?) -> Set<HorizonsItem>? {
    onPage(chosen).map(page.stays(with:))
  }

  /// The note ⌘↵ opens: a rung's, a goal's, and for a line the budget note.
  func note(of item: HorizonsItem?) -> NoteID? {
    switch onPage(item) {
    case .rung(let note): note
    case .line: budgetNote
    case .goal(let id), .elsewhere(let id, _), .inFocus(let id): notes[id]
    case nil: nil
    }
  }

  /// The line ↵ opens in Line detail.
  func line(of item: HorizonsItem?) -> LineID? {
    if case .line(let id) = onPage(item) { id } else { nil }
  }

  /// `in 10 years` · `через 10 лет`, by the app's language.
  static func distance(_ years: Int, locale: Locale) -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = locale
    formatter.unitsStyle = .full
    formatter.dateTimeStyle = .numeric
    return formatter.localizedString(from: DateComponents(year: years))
  }

  /// `4 years` · `4 года`.
  static func length(_ years: Int, locale: Locale) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    let formatter = DateComponentsFormatter()
    formatter.calendar = calendar
    formatter.unitsStyle = .full
    formatter.allowedUnits = [.year]
    return formatter.string(from: DateComponents(year: years)) ?? String(years)
  }

  /// The ladder's place with no rung, its code spans as code.
  static func emptyText(locale: Locale) -> AttributedString {
    var resource = LocalizedStringResource(
      "Put `type: lifetime` and `essence: \"…\"` at the top of a note, and your phrase stands here."
    )
    resource.locale = locale
    return AttributedString(localized: resource)
  }

  /// `Q4 2026`: the same in every language.
  static func name(_ period: ReviewPeriod) -> String {
    switch period {
    case .quarter(let year, let quarter): "Q\(quarter) \(year)"
    case .year(let year): String(year)
    }
  }

  /// A rung's name, its words and whether it is far (`horizons.md` § The ladder's table).
  private static func label(
    _ place: HorizonsRung.Place, locale: Locale
  ) -> (name: String, words: String?, isFar: Bool) {
    func words(_ value: String.LocalizationValue) -> String { TodayFormat.localized(value, locale) }
    switch place {
    case .quarter(let period, let relative):
      let near: String? =
        switch relative {
        case .this: words("this quarter")
        case .next: words("next quarter")
        case .last: words("last quarter")
        case nil: nil
        }
      return (name(period), near, false)
    case .year(let year, let relative):
      let near: String? =
        switch relative {
        case .this: words("this year")
        case .next: words("next year")
        case .last: words("last year")
        case nil: nil
        }
      return (String(year), near, false)
    case .range(let first, let last, let length):
      return ("\(first)–\(last)", length.map { Self.length($0, locale: locale) }, true)
    case .targetYears(let years, let distance):
      return (
        years.map(String.init).joined(separator: ", "),
        distance.map { Self.distance($0, locale: locale) }, true
      )
    case .lifetime:
      return (words("A lifetime"), nil, true)
    }
  }

  /// One end of the subtitle: a range or several years by their first or last year, a lifetime
  /// in lower case.
  private static func end(_ place: HorizonsRung.Place, last: Bool, locale: Locale) -> String {
    switch place {
    case .quarter(let period, _): name(period)
    case .year(let year, _): String(year)
    case .range(let first, let lastYear, _): String(last ? lastYear : first)
    case .targetYears(let years, _): (last ? years.last : years.first).map(String.init) ?? ""
    case .lifetime: TodayFormat.localized("a lifetime", locale)
    }
  }
}
