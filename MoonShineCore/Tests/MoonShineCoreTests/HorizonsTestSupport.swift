import Foundation

@testable import MoonShineCore

/// Notes, goals and readable rows for the Horizons tests (HZ-1). Moscow time; every path, key and
/// phrase is invented for these tests.
extension TestWorld {
  static func quarter(_ q: Int, _ year: Int) -> ReviewPeriod { .quarter(year: year, quarter: q) }

  /// The first instant of a month.
  static func month(_ year: Int, _ month: Int) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: 1))!
  }

  @discardableResult
  mutating func horizonNote(
    _ path: String, type: String, scale: Scale? = nil, period: Horizon? = nil,
    status: String? = nil, line: LineKey? = nil, essence: String? = nil, targetYears: [Int] = [],
    focus: [String] = []
  ) -> NoteRef {
    let note = NoteRef(
      id: .generate(), refs: [], path: path, title: path, type: type, scale: scale,
      period: period, parentLink: nil, lineKey: line, status: status, essence: essence,
      targetYears: targetYears, focusArtifacts: focus)
    workspace.notes.append(note)
    return note
  }

  @discardableResult
  mutating func quarterNote(
    _ q: Int, _ year: Int, path: String? = nil, essence: String? = nil, focus: [String] = []
  ) -> NoteRef {
    horizonNote(
      path ?? "Years/Q\(q)_\(year).md", type: "quarter_focus", scale: .quarter,
      period: Self.quarter(q, year).horizon(Self.calendar), essence: essence, focus: focus)
  }

  @discardableResult
  mutating func yearNote(_ year: Int, essence: String?) -> NoteRef {
    horizonNote(
      "Years/Y\(year).md", type: "year_artifacts", scale: .year,
      period: ReviewPeriod.year(year).horizon(Self.calendar), essence: essence)
  }

  /// A corridor from the start of `from` to the end of `to`, each a (year, month).
  @discardableResult
  mutating func corridor(
    _ path: String, from: (Int, Int), to: (Int, Int), status: String? = nil,
    line: LineKey? = nil, essence: String? = nil, targetYears: [Int] = []
  ) -> NoteRef {
    let start = Self.month(from.0, from.1)
    let end = Self.calendar.date(byAdding: .month, value: 1, to: Self.month(to.0, to.1))!
    let count = to.0 - from.0 + 1
    return horizonNote(
      path, type: "horizon_corridor", scale: .years(count),
      period: Horizon(scale: .years(count), start: start, end: end), status: status, line: line,
      essence: essence, targetYears: targetYears)
  }

  @discardableResult
  mutating func goal(
    _ key: String, _ lines: [Line?] = [], in note: NoteRef, status: ArtifactStatus = .inProgress,
    priority: Bool = false, carriedTo: String? = nil, serves: String? = nil
  ) -> Artifact {
    let artifact = Artifact(
      id: .generate(), refs: [], key: key, title: key, lineIDs: lines.compactMap { $0?.id },
      status: status, priority: priority, noteID: note.id, carriedTo: carriedTo, serves: serves)
    workspace.artifacts.append(artifact)
    return artifact
  }

  func overview(at now: Date) -> Overview { Overview(workspace: workspace, now: now) }
}

extension HorizonsRow {
  /// Each pair as `year | quarter`: a goal by its key, `key→line` elsewhere (`none` without a
  /// line), `focus key` in focus, `·` an empty cell.
  var readable: [String] {
    func cell(_ cell: HorizonsCell?) -> String {
      guard let cell else { return "·" }
      switch cell.kind {
      case .goal: return cell.artifact.key
      case .elsewhere(let line): return "\(cell.artifact.key)→\(line?.key.rawValue ?? "none")"
      case .inFocus: return "focus \(cell.artifact.key)"
      }
    }
    return pairs.map { "\(cell($0.year)) | \(cell($0.quarter))" }
  }
}

extension HorizonsPage {
  func row(_ key: LineKey?) -> HorizonsRow? { rows.first { $0.line?.key == key } }

  /// Every item on the page: rungs, lines and cells.
  var allItems: Set<HorizonsItem> {
    Set(rungs.map(\.item)).union(rows.compactMap { $0.line.map { .line($0.id) } })
      .union(rows.flatMap { $0.pairs.flatMap { [$0.year, $0.quarter].compactMap { $0?.item } } })
  }
}
