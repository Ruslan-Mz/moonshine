import Foundation
import MoonShineCore

/// The quarterly review as data (R1; `design/screens/quarterly-review.md` draft-3): the reviewed
/// quarter's words and section 1, what happened to each artifact of its note. Every fact is
/// Core's (`Overview.review(of:)`); this only formats. Read-only: decisions go into the note.
struct QuarterReviewScreen {
  struct Row: Identifiable {
    let id: ArtifactID
    let outcome: ArtifactOutcome.Outcome
    let emoji: String?
    let title: String
    /// The title of the year artifact it serves.
    let serves: String?
    let outcomeText: String
    let evidence: String?
  }

  /// Why section 1 has no rows.
  enum Empty: Equatable {
    /// The vault was not read for the workspace shown: nothing can be said about the note.
    case vaultNotRead
    case noNote
    case noArtifacts
  }

  /// A tier of section 3's chips: `Foundation`, then `🎻 Violin`, `🧘 Core · floor 3 h/day`.
  struct Tier: Identifiable {
    let id: LineTier.Kind
    let name: String
    let chips: [Chip]
  }

  struct Chip: Identifiable {
    let id: LineID
    let text: String
  }

  /// An artifact of the next note: its title and, under it, `carried from Q3 · ↳ <year step>`.
  struct NextRow: Identifiable {
    let id: ArtifactID
    let title: String
    let detail: String?
  }

  /// One of "Questions for this review": its words, the note it is answered in (nil: shown
  /// without a link) and, on a no-hours row, the line's next action (R1b, (f)).
  struct Question: Identifiable {
    let id: Int
    let text: String
    let note: NoteID?
    let nextAction: TaskItem?
  }

  let review: PeriodReview
  let rows: [Row]
  let empty: Empty?
  let weeks: Int
  let tiers: [Tier]
  let nextRows: [NextRow]
  let questions: [Question]
  /// Not the default quarter: the tiers are today's, not the reviewed quarter's.
  let tiersAreToday: Bool
  /// Section 2 (R1c).
  let lines: QuarterLinesSection
  private let locale: Locale

  /// `unreadable`: the last read of the stored hours did not succeed, so the lines section says
  /// so (R1c), and (e), no hours in the quarter, is not asked (A2; PR #106 round 1, owner).
  init(_ overview: Overview, period: ReviewPeriod, unreadable: Bool = false, locale: Locale) {
    let review = overview.review(of: period)
    self.review = review
    self.locale = locale
    lines = QuarterLinesSection(overview, review: review, unreadable: unreadable, locale: locale)
    weeks = period.weeks(overview.calendar).count
    tiersAreToday = period != .defaultQuarter(now: overview.now, calendar: overview.calendar)
    tiers = Self.tiers(review.setup, locale)
    nextRows = review.nextArtifacts.map { next in
      let carried = next.carriedFrom.map {
        TodayFormat.localized("carried from \(Self.label($0, year: period.next.year))", locale)
      }
      let detail = [carried, next.serves.map { "↳ \($0.title)" }].compactMap { $0 }
      return NextRow(
        id: next.artifact.id, title: next.artifact.title,
        detail: detail.isEmpty ? nil : detail.joined(separator: " · "))
    }
    let asked = review.questions.filter { question in
      if case .noHours = question.kind { !unreadable } else { true }
    }
    questions = asked.enumerated().map { index, question in
      Question(
        id: index, text: Self.question(question.kind, reviewed: period, locale),
        note: question.note, nextAction: question.nextAction)
    }
    rows = review.outcomes.map { outcome in
      Row(
        id: outcome.artifact.id, outcome: outcome.outcome, emoji: outcome.line?.emoji,
        title: outcome.artifact.title, serves: outcome.serves?.title,
        outcomeText: Self.outcome(outcome.outcome, year: period.year, locale),
        evidence: outcome.evidence.map { Self.evidence($0, year: period.year, locale) })
    }
    empty =
      if VaultLine.vaultNotRead(overview.workspace) { .vaultNotRead } else if review.note == nil {
        .noNote
      } else if rows.isEmpty { .noArtifacts } else { nil }
  }

  // MARK: Words

  /// `Q3 2026`.
  var period: String { Self.label(review.period.key, year: nil) }

  /// `Q3 2026 review`.
  var title: String { TodayFormat.localized("\(period) review", locale) }

  /// `July – September · 14 ISO weeks · read-only — decisions go into the quarter note`.
  var subtitle: String {
    [
      months, TodayFormat.localized("\(weeks) ISO weeks", locale),
      TodayFormat.localized("read-only — decisions go into the quarter note", locale),
    ].compactMap { $0 }.joined(separator: " · ")
  }

  /// `Q3 focus — what happened`; `Q1 focus — so far` while it is under way (U-16).
  var sectionTitle: String {
    let quarter = Self.label(review.period.key, year: review.period.year)
    return review.underWay
      ? TodayFormat.localized("\(quarter) focus — so far", locale)
      : TodayFormat.localized("\(quarter) focus — what happened", locale)
  }

  /// In section 3's and the questions' place while the quarter is under way (U-16): `Q2 setup
  /// and the questions come on 11 March`; nil in review.
  var comesOnText: String? {
    guard review.underWay, let from = review.period.reviewFrom else { return nil }
    let parts = DateComponents(year: from.year, month: from.month, day: from.day, hour: 12)
    guard let noon = TodayFormat.calendar(.gmt).date(from: parts) else { return nil }
    let calendar = TodayFormat.calendar(.gmt)
    var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt)
      .day().month(.wide)
    if from.year != review.period.year { style = style.year() }
    return TodayFormat.localized(
      "\(nextLabel) setup and the questions come on \(noon.formatted(style))", locale)
  }

  /// `Lines over the quarter`, and its caption for a quarter other than the default one.
  var linesTitle: String { TodayFormat.localized("Lines over the quarter", locale) }

  /// The sparkline's VoiceOver label, `Q3 weeks`.
  var weeksLabel: String {
    let quarter = Self.label(review.period.key, year: review.period.year)
    return TodayFormat.localized("\(quarter) weeks", locale)
  }

  var emptyText: String? {
    switch empty {
    case .vaultNotRead:
      TodayFormat.localized("The vault was not read — the status bar says why", locale)
    case .noNote: TodayFormat.localized("No quarter note for \(period)", locale)
    case .noArtifacts: TodayFormat.localized("The quarter note lists no artifacts", locale)
    case nil: nil
    }
  }

  /// `Q4 setup`, or `Q1 2027 setup` across a year.
  var setupTitle: String {
    TodayFormat.localized("\(nextLabel) setup", locale)
  }

  /// `7 active lines — the plan says 3–5. Move 2 to maintenance or not in focus?`
  var activeText: String? {
    review.activeAbove.map { Self.active($0, locale) }
  }

  /// `No Q4 note yet`; nil with a next note, or while the vault was not read.
  var noNextNoteText: String? {
    review.nextNote == nil && empty != .vaultNotRead
      ? TodayFormat.localized("No \(nextLabel) note yet", locale) : nil
  }

  var budgetNoteNowText: String? {
    tiersAreToday ? TodayFormat.localized("as the budget note says now", locale) : nil
  }

  var noQuestionsText: String {
    TodayFormat.localized("No questions for this review", locale)
  }

  /// The inspector's artifact: its title and its keys as written in the note.
  struct InspectorArtifact: Identifiable {
    let id: ArtifactID
    let title: String
    let fields: [String]
  }

  /// The reviewed note's keys as MoonShine read them: `period: 2026-Q3`, `status: active`.
  var inspectorFields: [String] {
    [
      "period: \(review.period.key)", review.note?.status.map { "status: \($0)" },
    ].compactMap { $0 }
  }

  /// Each artifact with `status`, `done`, `carried_to` and `serves` as written (Q2).
  var inspectorArtifacts: [InspectorArtifact] {
    review.outcomes.map(\.artifact).map(Self.inspectorArtifact)
  }

  /// An artifact's keys as written; the year review's inspector shows the same (R1-Yb).
  static func inspectorArtifact(_ artifact: Artifact) -> InspectorArtifact {
    InspectorArtifact(
      id: artifact.id, title: artifact.title,
      fields: [
        "status: \(artifact.status.rawValue)", artifact.done.map { "done: \($0)" },
        artifact.carriedTo.map { "carried_to: \($0)" }, artifact.serves.map { "serves: \($0)" },
      ].compactMap { $0 })
  }

  private var nextLabel: String { Self.label(review.period.next.key, year: review.period.year) }

  /// The chips of each tier, a foundation line with its floor; the year review's too (R1-Yc).
  static func tiers(_ setup: [SetupTier], _ locale: Locale) -> [Tier] {
    setup.map { tier in
      Tier(
        id: tier.kind, name: TimeTableRow.tier(tier.kind, locale),
        chips: tier.lines.map { line in
          let name = [line.emoji, line.name].compactMap { $0 }.joined(separator: " ")
          let floor = tier.kind == .foundation ? TimeWeekScreen.budget(line, locale) : ""
          return Chip(id: line.id, text: floor.isEmpty ? name : "\(name) · \(floor)")
        })
    }
  }

  static func active(_ above: ActiveAbove, _ locale: Locale) -> String {
    let count = TodayFormat.localized("\(above.count) active lines", locale)
    // As many as are above the plan's max (owner, 2026-12-14, PR #103 round 1, fix (b)).
    let move = TodayFormat.localized(
      "Move \(above.count - above.rule.max) to maintenance or not in focus?", locale)
    return TodayFormat.localized(
      "\(count) — the plan says \(above.rule.min)–\(above.rule.max). \(move)", locale)
  }

  /// Each question in the words of `design/screens/quarterly-review.md` § Layout 3.
  static func question(
    _ kind: ReviewQuestion.Kind, reviewed: ReviewPeriod, _ locale: Locale
  ) -> String {
    let next = label(reviewed.next.key, year: reviewed.year)
    switch kind {
    case .decide(let artifact):
      return TodayFormat.localized("\(artifact.title) — carry, reshape or drop?", locale)
    case .tooManyActive(let above): return active(above, locale)
    case .yearStep(let artifact, _):
      return TodayFormat.localized("\(artifact.title) — what must happen in \(next)?", locale)
    case .budgets:
      return TodayFormat.localized("Weekly budgets for \(next) — still right?", locale)
    case .noHours(let line):
      let name = [line.emoji, line.name].compactMap { $0 }.joined(separator: " ")
      let budget = TimeWeekScreen.budget(line, locale)
      let quarter = label(reviewed.key, year: reviewed.year)
      return TodayFormat.localized("\(name) — budget \(budget), no hours in \(quarter)", locale)
    }
  }

  /// `Open Q4 2026 focus`: the next quarter's note; nil without one.
  var nextNoteButton: String? {
    review.nextNote.map { TodayFormat.localized("Open \($0.title)", locale) }
  }

  /// The period's first and last month, `July – September`; the first letter capitalised, as
  /// a Russian stand-alone month name is lower case. Gregorian names whatever calendar the
  /// locale carries, as every date in the app (`TodayFormat.calendar`; round 1).
  private var months: String? {
    guard let days = review.period.days else { return nil }
    func month(_ day: LocalDay) -> String? {
      let names = DateFormatter()
      names.locale = locale
      names.calendar = TodayFormat.calendar(.gmt)
      return names.standaloneMonthSymbols.indices.contains(day.month - 1)
        ? names.standaloneMonthSymbols[day.month - 1] : nil
    }
    guard let first = month(days.lowerBound), let last = month(days.upperBound) else { return nil }
    let range = "\(first) – \(last)"
    return range.prefix(1).uppercased(with: locale) + range.dropFirst()
  }

  /// `Q4`, or `Q1 2027` when its year is not `year`; `2027` for a year.
  static func label(_ key: String, year: Int?) -> String {
    switch ReviewPeriod(key: key) {
    case .quarter(let quarterYear, let quarter)?:
      quarterYear == year ? "Q\(quarter)" : "Q\(quarter) \(quarterYear)"
    case .year(let only)?: "\(only)"
    case nil: key
    }
  }

  static func outcome(_ outcome: ArtifactOutcome.Outcome, year: Int, _ locale: Locale) -> String {
    switch outcome {
    case .done: TodayFormat.localized("done", locale)
    case .carried(let key): TodayFormat.localized("carried to \(label(key, year: year))", locale)
    case .dropped: TodayFormat.localized("dropped on purpose", locale)
    case .toDecide: TodayFormat.localized("to decide", locale)
    case .inFocus: TodayFormat.localized("in focus", locale)
    }
  }

  /// One plain fact, never a judgement (CLAUDE.md rule 8).
  static func evidence(
    _ evidence: ArtifactOutcome.Evidence, year: Int, _ locale: Locale
  ) -> String {
    switch evidence {
    case .doneOn(let day):
      TodayFormat.localized("done \(Self.day(day, year: year, locale))", locale)
    case .continuesAs(let title, _): TodayFormat.localized("continues as “\(title)”", locale)
    case .inNote(let key): TodayFormat.localized("in the \(label(key, year: year)) note", locale)
    case .notInNote(let key):
      TodayFormat.localized("not in the \(label(key, year: year)) note yet", locale)
    case .noNote(let key): TodayFormat.localized("no \(label(key, year: year)) note yet", locale)
    case .lastActivity(let day):
      TodayFormat.localized("last activity \(Self.day(day, year: year, locale))", locale)
    case .quietSince(let day):
      TodayFormat.localized("line quiet since \(Self.day(day, year: year, locale))", locale)
    case .paused: TodayFormat.localized("line paused on purpose", locale)
    }
  }

  /// `18 Sep`, with its year when not the reviewed one; the label in no zone, as Lines writes
  /// a logged day.
  static func day(_ day: LocalDay, year: Int, _ locale: Locale) -> String {
    let parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)
    guard let noon = TodayFormat.calendar(.gmt).date(from: parts) else { return day.description }
    let calendar = TodayFormat.calendar(.gmt)
    var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt)
      .day().month(.abbreviated)
    if day.year != year { style = style.year() }
    return noon.formatted(style)
  }
}
