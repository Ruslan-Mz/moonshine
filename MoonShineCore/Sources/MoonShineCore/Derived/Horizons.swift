import Foundation

/// Horizons (`design/screens/horizons.md`, HZ-1): a ladder of phrases from a lifetime down to the
/// shown quarter, over a row for each line with the goals of the shown year and quarter. Read from
/// the store only.
public struct HorizonsPage: Hashable, Sendable, Redacted {
  /// The quarter shown.
  public let quarter: ReviewPeriod
  /// The farthest first.
  public let rungs: [HorizonsRung]
  /// Every line by tier, in vault order; then the goals without a line, in a row of their own.
  public let rows: [HorizonsRow]
  /// A column stands when its note does.
  public let hasYear: Bool
  public let hasQuarter: Bool
  /// The quarters the stepper goes through, sorted, each once.
  public let steps: [ReviewPeriod]
  /// Each step on the page, by id, to the goal on the page it serves; public for the screen's
  /// VoiceOver words (`Steps`, `For`), so the screen pairs nothing itself (HZ-2).
  public let goals: [ArtifactID: ArtifactID]

  /// The items that stay lit when `item` is chosen (§ Following a thread): every rung always;
  /// an artifact chosen in any of its cells keeps all of them. Pure: it knows no layout.
  public func stays(with item: HorizonsItem) -> Set<HorizonsItem> {
    var cells: [ArtifactID: [HorizonsCell]] = [:]
    var years: [Artifact] = []
    var quarter: [Artifact] = []
    for pair in rows.flatMap(\.pairs) {
      if let year = pair.year {
        cells[year.artifact.id, default: []].append(year)
        if year.kind == .goal { years.append(year.artifact) }
      }
      // The quarter column holds only the quarter's steps and the year goals in focus.
      if let step = pair.quarter {
        cells[step.artifact.id, default: []].append(step)
        quarter.append(step.artifact)
      }
    }
    let lines = Set(rows.compactMap { $0.line?.id })
    func onPage(_ id: ArtifactID) -> Artifact? { cells[id]?.first?.artifact }
    func own(_ artifact: Artifact) -> Set<HorizonsItem> {
      Set(cells[artifact.id, default: []].map(\.item))
        .union(artifact.lineIDs.filter(lines.contains).map { .line($0) })
    }
    // An artifact with its lines, the goal it serves, and the steps that serve it, with theirs.
    func thread(_ chosen: Artifact) -> Set<HorizonsItem> {
      var lit = own(chosen)
      if let goal = goals[chosen.id].flatMap(onPage) { lit.formUnion(own(goal)) }
      for (step, goal) in goals where goal == chosen.id {
        if let step = onPage(step) { lit.formUnion(own(step)) }
      }
      return lit
    }
    func threads(_ artifacts: [Artifact]) -> Set<HorizonsItem> {
      artifacts.reduce(into: []) { $0.formUnion(thread($1)) }
    }
    let ladder = Set(rungs.map(\.item))
    switch item {
    case .goal(let id), .elsewhere(let id, _), .inFocus(let id):
      return ladder.union(onPage(id).map(thread) ?? [])
    case .line(let id):
      guard lines.contains(id) else { return ladder }
      let named = cells.values.compactMap(\.first?.artifact).filter { $0.lineIDs.contains(id) }
      return ladder.union([.line(id)]).union(threads(named))
    case .rung(let id):
      switch rungs.first(where: { $0.note.id == id })?.place {
      case .quarter: return ladder.union(threads(quarter))
      case .year: return ladder.union(threads(years))
      case nil: return ladder
      default:
        return ladder.union(lines.map { .line($0) }).union(cells.values.flatMap { $0.map(\.item) })
      }
    }
  }
}

/// What can be chosen: a rung, a line, or one cell of an artifact. A goal has a cell of its own,
/// and may stand `elsewhere` in other rows and `inFocus` beside itself: each cell has its own item.
public enum HorizonsItem: Hashable, Sendable {
  case rung(NoteID)
  case line(LineID)
  /// A goal of the year or a step of the quarter, in its own cell.
  case goal(ArtifactID)
  /// A year goal in another row than its own (`row`; nil: the row without a line).
  case elsewhere(ArtifactID, row: LineID?)
  /// `in focus`, in the quarter column beside a year goal.
  case inFocus(ArtifactID)
}

/// A rung: one note and its place, as parts (`horizons.md` § The ladder).
public struct HorizonsRung: Hashable, Sendable, Redacted {
  /// Counted from today's quarter or year, never from the shown one.
  public enum Relative: Hashable, Sendable {
    case last, this, next
  }

  public enum Place: Hashable, Sendable {
    case quarter(ReviewPeriod, Relative?)
    case year(Int, Relative?)
    /// The calendar years a corridor's period touches; `length` in years while the range holds
    /// the shown year, nil before it begins.
    case range(first: Int, last: Int, length: Int?)
    /// A corridor's target years; `distance` from the shown year with one, nil with several.
    case targetYears([Int], distance: Int?)
    case lifetime
  }

  /// Its `essence` is the phrase; without one the screen shows the title.
  public let note: NoteRef
  public let place: Place

  public var item: HorizonsItem { .rung(note.id) }
}

/// A line's row, or the row of the goals without a line (`line` nil).
public struct HorizonsRow: Hashable, Sendable, Redacted {
  public let line: Line?
  public let tier: LineTier.Kind?
  public let pairs: [HorizonsPair]
}

/// A year cell beside a quarter cell; nil is an empty cell.
public struct HorizonsPair: Hashable, Sendable, Redacted {
  public let year: HorizonsCell?
  public let quarter: HorizonsCell?
}

public struct HorizonsCell: Hashable, Sendable, Redacted {
  /// `Redacted`: `elsewhere` holds a whole line, its name and phrase (round 1).
  public enum Kind: Hashable, Sendable, Redacted {
    case goal
    /// A year goal in another row: `line` is its own row's line, nil when it stands without one.
    case elsewhere(Line?)
    case inFocus
  }

  public let artifact: Artifact
  public let kind: Kind
  public let item: HorizonsItem
}

extension Overview {
  /// The page of `period`, read from the store only; a `.year` is its first quarter, as the
  /// stepper takes a year. The quarter's and the year's notes are the review's (`note(for:)`).
  public func horizons(of period: ReviewPeriod) -> HorizonsPage {
    let quarter: ReviewPeriod =
      if case .year(let year) = period { .quarter(year: year, quarter: 1) } else { period }
    let quarterNote = note(for: quarter)
    let yearNote = note(for: .year(quarter.year))
    let (rows, goals) = horizonsRows(quarterNote: quarterNote, yearNote: yearNote)
    return HorizonsPage(
      quarter: quarter, rungs: rungs(quarter, quarterNote: quarterNote, yearNote: yearNote),
      rows: rows, hasYear: yearNote != nil, hasQuarter: quarterNote != nil,
      steps: horizonsSteps, goals: goals)
  }

  /// The quarter that holds today; in its last 21 days (counted as `ReviewPeriod.invite` counts
  /// them, since U-13 no longer `defaultQuarter`) the next one, when it has a note of its own or begins a new year that has one (owner,
  /// 2026-12-29): in March, June and September a year's note alone does not turn the page.
  public var defaultHorizonsQuarter: ReviewPeriod {
    let current = ReviewPeriod.quarter(containing: now, calendar: calendar)
    let next = current.next
    guard let today = LocalDay(containing: now, timeZone: calendar.timeZone),
      let start = next.days?.lowerBound, today.days(to: start) <= ReviewPeriod.reviewWindowDays
    else { return current }
    if note(for: next) != nil { return next }
    if case .quarter(let year, 1) = next, note(for: .year(year)) != nil { return next }
    return current
  }

  /// Every quarter with a quarter note, the running one, the first quarter of every year with a
  /// year note and no quarter note, and the default quarter, whatever it is; sorted, each once.
  private var horizonsSteps: [ReviewPeriod] {
    var quarters: Set<ReviewPeriod> = [
      ReviewPeriod.quarter(containing: now, calendar: calendar), defaultHorizonsQuarter,
    ]
    var withQuarter: Set<Int> = []
    var withYear: Set<Int> = []
    for note in workspace.notes {
      // Read at the middle, as `note(for:)` finds a note: a note kept from an import in another
      // zone keeps its quarter (round 1).
      guard let period = note.period else { continue }
      let middle = period.start.addingTimeInterval(period.end.timeIntervalSince(period.start) / 2)
      if note.type == "quarter_focus", period.scale == .quarter {
        let quarter = ReviewPeriod.quarter(containing: middle, calendar: calendar)
        quarters.insert(quarter)
        withQuarter.insert(quarter.year)
      } else if note.type == "year_artifacts", period.scale == .year {
        withYear.insert(calendar.component(.year, from: middle))
      }
    }
    for year in withYear.subtracting(withQuarter) {
      quarters.insert(.quarter(year: year, quarter: 1))
    }
    return quarters.sorted()
  }

  // MARK: The rungs

  /// The quarter's and the year's notes, and every current corridor and lifetime of no single
  /// line that ends after the quarter begins: the farthest end first, then the longer, then the
  /// path. A lifetime never ends and has no start; target years alone are as long as their last.
  private func rungs(
    _ quarter: ReviewPeriod, quarterNote: NoteRef?, yearNote: NoteRef?
  ) -> [HorizonsRung] {
    let today = ReviewPeriod.quarter(containing: now, calendar: calendar)
    func relative(_ shown: ReviewPeriod, from today: ReviewPeriod) -> HorizonsRung.Relative? {
      switch shown {
      case today: .this
      case today.next: .next
      case today.previous: .last
      default: nil
      }
    }
    let year = quarter.year
    var placed: [(rung: HorizonsRung, start: Date, end: Date)] = []
    if let note = yearNote, let period = note.period {
      let place = HorizonsRung.Place.year(year, relative(.year(year), from: .year(today.year)))
      placed.append((HorizonsRung(note: note, place: place), period.start, period.end))
    }
    if let note = quarterNote, let period = note.period {
      let place = HorizonsRung.Place.quarter(quarter, relative(quarter, from: today))
      placed.append((HorizonsRung(note: note, place: place), period.start, period.end))
    }
    let begins = quarter.horizon(calendar)?.start ?? .distantPast
    for note in workspace.notes where note.isCurrent && note.lineKey == nil {
      if note.type == "lifetime" {
        placed.append((HorizonsRung(note: note, place: .lifetime), .distantPast, .distantFuture))
      } else if note.type == "horizon_corridor", let far = farPlace(note, shownYear: year),
        far.last > begins
      {
        placed.append((HorizonsRung(note: note, place: far.place), far.start, far.end))
      }
    }
    return placed.sorted { a, b in
      if a.end != b.end { return a.end > b.end }
      if a.start != b.start { return a.start < b.start }
      return a.rung.note.path < b.rung.note.path
    }.map(\.rung)
  }

  /// A stored period is read half a day inside its edges: its years, and whether it ends after a
  /// quarter begins, then come out as they were stored whenever the zone that stored it and the
  /// workspace's differ by less than 12 hours (round 1). The next read of the vault stores them
  /// in the workspace's zone again.
  private static let zoneMargin: TimeInterval = 12 * 3600

  /// A corridor's place: its period, else its target years, as long as the last of them; with
  /// neither it has none. A period inside one calendar year is that target year, still ordered
  /// by its period (round 1, O1). `last` is an instant inside the place, to compare with the
  /// quarter's start. One target year at the shown year has no distance.
  private func farPlace(
    _ note: NoteRef, shownYear: Int
  ) -> (place: HorizonsRung.Place, start: Date, end: Date, last: Date)? {
    if let period = note.period {
      // A period kept from an import in another zone is read inside its edges.
      let middle = period.start.addingTimeInterval(period.end.timeIntervalSince(period.start) / 2)
      let firstInside = min(period.start.addingTimeInterval(Self.zoneMargin), middle)
      let lastInside = max(period.end.addingTimeInterval(-Self.zoneMargin), middle)
      let first = calendar.component(.year, from: firstInside)
      let last = calendar.component(.year, from: lastInside)
      if first == last {
        let distance = first != shownYear ? first - shownYear : nil
        return (.targetYears([first], distance: distance), period.start, period.end, lastInside)
      }
      let length = first <= shownYear && shownYear <= last ? last - first + 1 : nil
      return (
        .range(first: first, last: last, length: length), period.start, period.end, lastInside
      )
    }
    guard let last = note.targetYears.max(),
      let start = calendar.date(from: DateComponents(year: last, month: 1, day: 1)),
      let end = calendar.date(from: DateComponents(year: last + 1, month: 1, day: 1))
    else { return nil }
    let distance = note.targetYears.count == 1 && last != shownYear ? last - shownYear : nil
    return (
      .targetYears(note.targetYears, distance: distance), start, end,
      end.addingTimeInterval(-Self.zoneMargin)
    )
  }

  // MARK: The rows

  /// Every line by tier in vault order, then the goals without a line; and each step's goal.
  private func horizonsRows(
    quarterNote: NoteRef?, yearNote: NoteRef?
  ) -> (rows: [HorizonsRow], goals: [ArtifactID: ArtifactID]) {
    // Dropped and carried goals are left out, by the reviews' outcome: done wins over carried
    // (`PeriodReview.swift`, `outcome(of:)`). Priority first, then the note's order.
    func shown(_ note: NoteRef?) -> [Artifact] {
      guard let note else { return [] }
      let artifacts = workspace.artifacts.filter {
        $0.noteID == note.id
          && ($0.status == .done || ($0.status != .dropped && $0.carriedTo == nil))
      }
      return artifacts.filter(\.priority) + artifacts.filter { !$0.priority }
    }
    let years = shown(yearNote)
    let steps = shown(quarterNote)
    let lineByID = Dictionary(
      workspace.lines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    // A goal stands with the first of its lines the workspace has; nil: without a line.
    func row(_ artifact: Artifact) -> LineID? { artifact.lineIDs.first { lineByID[$0] != nil } }
    func otherRows(_ artifact: Artifact) -> [LineID] {
      Array(artifact.lineIDs.filter { lineByID[$0] != nil }.dropFirst())
    }
    let yearByKey = Dictionary(years.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    var goals: [ArtifactID: ArtifactID] = [:]
    for step in steps {
      if let goal = step.serves.flatMap({ yearByKey[$0] }) { goals[step.id] = goal.id }
    }
    let served = Set(goals.values)
    let focus = Set(quarterNote?.focusArtifacts ?? [])

    func pairs(in rowID: LineID?) -> [HorizonsPair] {
      let mine = steps.filter { row($0) == rowID }
      func cell(_ artifact: Artifact, _ kind: HorizonsCell.Kind) -> HorizonsCell {
        let item: HorizonsItem =
          switch kind {
          case .goal: .goal(artifact.id)
          case .elsewhere: .elsewhere(artifact.id, row: rowID)
          case .inFocus: .inFocus(artifact.id)
          }
        return HorizonsCell(artifact: artifact, kind: kind, item: item)
      }
      var pairs: [HorizonsPair] = []
      // Beside the first of this row's steps for it; a second one under it, its year cell empty.
      func stand(_ year: HorizonsCell, besideNone: HorizonsCell?) {
        let serving = mine.filter { goals[$0.id] == year.artifact.id }
        let beside = serving.first.map { cell($0, .goal) } ?? besideNone
        pairs.append(HorizonsPair(year: year, quarter: beside))
        pairs += serving.dropFirst().map { HorizonsPair(year: nil, quarter: cell($0, .goal)) }
      }
      for goal in years where row(goal) == rowID {
        let inFocus = focus.contains(goal.key) && !served.contains(goal.id)
        stand(cell(goal, .goal), besideNone: inFocus ? cell(goal, .inFocus) : nil)
      }
      for goal in years where row(goal) != rowID {
        let named = rowID.map { otherRows(goal).contains($0) } ?? false
        guard named || mine.contains(where: { goals[$0.id] == goal.id }) else { continue }
        stand(cell(goal, .elsewhere(row(goal).flatMap { lineByID[$0] })), besideNone: nil)
      }
      // A step that serves no goal on the page: beside the first own goal with no step.
      for step in mine where goals[step.id] == nil {
        if let free = pairs.firstIndex(where: { $0.quarter == nil && $0.year?.kind == .goal }) {
          pairs[free] = HorizonsPair(year: pairs[free].year, quarter: cell(step, .goal))
        } else {
          pairs.append(HorizonsPair(year: nil, quarter: cell(step, .goal)))
        }
      }
      return pairs
    }

    var rows = LineTier.Kind.allCases.flatMap { tier in
      workspace.lines.filter { LineTier.Kind($0) == tier }.map {
        HorizonsRow(line: $0, tier: tier, pairs: pairs(in: $0.id))
      }
    }
    let withoutLine = pairs(in: nil)
    if !withoutLine.isEmpty { rows.append(HorizonsRow(line: nil, tier: nil, pairs: withoutLine)) }
    return (rows, goals)
  }
}
