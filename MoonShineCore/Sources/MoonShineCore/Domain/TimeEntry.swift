import Foundation

/// A Life ops category's key (`sleep`), stored on an entry at capture like its line, so a rename
/// never rewrites history (ADR-0016 § Records, amendment 2026-10-28). Names, order and archiving
/// are native settings (TM6); Core knows the keys only.
public struct LifeCategoryKey: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(_ rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }

  public static let sleep: LifeCategoryKey = "sleep"
  public static let food: LifeCategoryKey = "food"
  public static let cooking: LifeCategoryKey = "cooking"
  public static let hygiene: LifeCategoryKey = "hygiene"
  public static let house: LifeCategoryKey = "house"
  public static let transport: LifeCategoryKey = "transport"
  public static let errands: LifeCategoryKey = "errands"
  public static let inbox: LifeCategoryKey = "inbox"

  /// The eight defaults, in their default order.
  public static let defaults: [LifeCategoryKey] = [
    .sleep, .food, .cooking, .hygiene, .house, .transport, .errands, .inbox,
  ]
}

/// What an entry's time went to: the unit the hours ledger counts by, with the day.
public enum TimeSubject: Hashable, Sendable {
  case line(LineID)
  /// Life ops with its category; nil is uncategorised, a unit of its own (spec question 16).
  case lifeOps(LifeCategoryKey?)
  /// A workbook label or a Health workout that no mapping names (spec question 15), or a typed or
  /// dictated activity with no line, kept by its name (owner, 2026-12-21).
  case unmapped
}

/// How an entry knows its minutes (ADR-0016 § Two sources).
public enum TimeEvidence: String, Hashable, Sendable {
  case measured, stated, derived
}

/// The side ADR-0016 § Two sources compares: MoonShine's own capture, the workbook, or an
/// estimate. Dictation and Health count with the native entries (amendment 2026-11-01).
public enum TimeSide: String, Hashable, Sendable {
  case native, workbook, derived
}

/// Where an entry came from (ADR-0016 § Records, amendment 2026-11-01). `manual` is what the owner
/// types in the add-time window (amendment 2026-12-21); `calendar` is reserved: no phase-2 slice
/// builds it.
public enum TimeEntrySource: String, Hashable, Sendable, CaseIterable {
  case timer, manual, excel, calendar, dictation, health, omnifocusEstimate

  public var evidence: TimeEvidence {
    switch self {
    case .timer, .health: .measured
    case .manual, .excel, .calendar, .dictation: .stated
    case .omnifocusEstimate: .derived
    }
  }

  public var side: TimeSide {
    switch self {
    case .timer, .manual, .calendar, .dictation, .health: .native
    case .excel: .workbook
    case .omnifocusEstimate: .derived
    }
  }
}

/// The key that lets a re-import replace exactly its own rows. The workbook's is its cell:
/// the contract's (sheet, row label, date) (`docs/discovery/excel-contract.md`), held as the day
/// (which names the sheet) and the row's section, group and item labels, since an item label
/// alone may repeat across groups. Health's kind joins with slice H.
/// Labels are stored trimmed and in NFC, so equal cells give byte-equal keys. Its description
/// names the kind only, never a label (CLAUDE.md rule 5).
public struct SourceKey: Hashable, Sendable, CustomStringConvertible {
  public enum Kind: String, Hashable, Sendable {
    case workbook
  }

  public let kind: Kind
  public let day: LocalDay
  public let section: String?
  public let group: String?
  public let item: String

  /// A workbook cell's key; nil when the item label is empty. An empty section or group is none.
  public static func workbook(day: LocalDay, section: String?, group: String?, item: String)
    -> SourceKey?
  {
    guard let item = label(item) else { return nil }
    return SourceKey(
      kind: .workbook, day: day, section: section.flatMap(label), group: group.flatMap(label),
      item: item)
  }

  /// Trimmed and in NFC; nil when nothing is left.
  private static func label(_ text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
      .precomposedStringWithCanonicalMapping
    return trimmed.isEmpty ? nil : trimmed
  }

  public var description: String { kind.rawValue }
}

/// An entry's clock times, with the time zone it was captured in.
public struct ClockSpan: Hashable, Sendable {
  public let start: Date
  public let end: Date
  public let timeZone: TimeZone

  public init(start: Date, end: Date, timeZone: TimeZone) {
    self.start = start
    self.end = end
    self.timeZone = timeZone
  }
}

/// Why a time entry was refused: a kind, never a value.
public enum TimeEntryProblem: String, Error, Hashable, Sendable {
  /// Minutes without clock times outside 1…1440.
  case minutesOutOfRange
  case clockNotWholeMinutes
  case endNotAfterStart
  case minutesDisagreeWithClock
  /// The start is not on the entry's day in the capture zone.
  case startNotOnDay
  /// The end is after the day's end: an interval is split at local midnight (ADR-0016).
  case crossesMidnight
  /// The day has no interval in the capture zone.
  case dayNotInZone
  case clockOnWorkbookEntry
  case workbookKeyMissing
  case workbookKeyOnOtherSource
  case sourceKeyDayDiffers
  /// `.unmapped` is only for the workbook, Health and a named typed or dictated activity.
  case unmappedSubjectForSource
  /// A typed or dictated entry with no line has no name either.
  case activityMissing
  /// Nothing visible, over `TimeEntry.maxActivityScalars`, or a control character or line break; for
  /// every source, the workbook's item too, a bidi control.
  case activityInvalid
  /// The name is only for typed and dictated entries: a workbook entry's label is in its key.
  case activityOnOtherSource
  /// Uncategorised Life ops is only for the workbook: an entry MoonShine captures carries its
  /// category (ADR-0016 § Records; spec question 16).
  case uncategorisedLifeOpsForSource
  /// A Life ops task gives no derived time (ADR-0016, amendment 2026-11-29).
  case lifeOpsFromEstimate
  /// The capture zone has no identifier to store it by.
  case zoneWithoutIdentifier
}

/// One entry of time (ADR-0016 § Records; fields from X2, amendment 2026-11-01): a day, optional
/// clock times, minutes, a subject and a source. `session` comes with TM1, `step` with F2. The
/// id is the store's (`StoredRow`), so two equal entries are equal values. Built only through
/// `validated`.
public struct TimeEntry: Hashable, Sendable, CustomStringConvertible,
  CustomDebugStringConvertible, CustomReflectable
{
  public let day: LocalDay
  public let clock: ClockSpan?
  public let minutes: Int
  public let subject: TimeSubject
  public let project: ProjectID?
  public let task: TaskItemID?
  public let source: TimeEntrySource
  public let sourceKey: SourceKey?
  public let edited: Bool
  /// What the owner typed or dictated, trimmed and in NFC (ADR-0016, amendment 2026-12-21). His own
  /// words: never in a log, a problem or a description (CLAUDE.md rule 5).
  public let activity: String?

  public static let maxActivityScalars = 200

  /// Names the source only, in every printed form.
  public var description: String { "TimeEntry(\(source.rawValue))" }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: []) }

  private init(
    day: LocalDay, clock: ClockSpan?, minutes: Int, subject: TimeSubject, project: ProjectID?,
    task: TaskItemID?, source: TimeEntrySource, sourceKey: SourceKey?, edited: Bool,
    activity: String?
  ) {
    self.day = day
    self.clock = clock
    self.minutes = minutes
    self.subject = subject
    self.project = project
    self.task = task
    self.source = source
    self.sourceKey = sourceKey
    self.edited = edited
    self.activity = activity
  }

  public static func validated(
    day: LocalDay, clock: ClockSpan?, minutes: Int, subject: TimeSubject,
    project: ProjectID? = nil, task: TaskItemID? = nil, source: TimeEntrySource,
    sourceKey: SourceKey? = nil, edited: Bool = false, activity: String? = nil
  ) throws(TimeEntryProblem) -> TimeEntry {
    var clock = clock
    if let span = clock {
      guard let zone = TimeZone(identifier: span.timeZone.identifier) else {
        throw .zoneWithoutIdentifier
      }
      clock = ClockSpan(start: span.start, end: span.end, timeZone: zone)
      try check(span, minutes: minutes, on: day)
    } else if !(1...1440).contains(minutes) {
      throw .minutesOutOfRange
    }
    switch (source, sourceKey?.kind) {
    case (.excel, .workbook):
      guard clock == nil else { throw .clockOnWorkbookEntry }
      guard sourceKey?.day == day else { throw .sourceKeyDayDiffers }
    case (.excel, nil): throw .workbookKeyMissing
    case (_, .workbook): throw .workbookKeyOnOtherSource
    case (_, nil): break
    }
    // For every source: a bidi control could show a name in another order than it is stored. A
    // workbook entry's name is its key's item.
    let names = [activity, sourceKey?.item].compactMap { $0 }
    if names.contains(where: { $0.unicodeScalars.contains(where: \.properties.isBidiControl) }) {
      throw .activityInvalid
    }
    var name: String?
    switch source {
    case .manual, .dictation:
      name = try activity.map(activityName)
      if subject == .unmapped, name == nil { throw .activityMissing }
    case .timer, .excel, .calendar, .health, .omnifocusEstimate:
      if activity != nil { throw .activityOnOtherSource }
      if subject == .unmapped, source != .excel, source != .health {
        throw .unmappedSubjectForSource
      }
    }
    if case .lifeOps = subject, source == .omnifocusEstimate { throw .lifeOpsFromEstimate }
    if subject == .lifeOps(nil), source.side == .native {
      throw .uncategorisedLifeOpsForSource
    }
    return TimeEntry(
      day: day, clock: clock, minutes: minutes, subject: subject, project: project, task: task,
      source: source, sourceKey: sourceKey, edited: edited, activity: name)
  }

  /// Trimmed and in NFC. Counted in Unicode scalars, so both stores agree on the limit. Format
  /// characters are allowed (a joined emoji holds U+200D), but not alone.
  private static func activityName(_ text: String) throws(TimeEntryProblem) -> String {
    let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
      .precomposedStringWithCanonicalMapping
    let scalars = name.unicodeScalars
    let breaks: [Unicode.GeneralCategory] = [.control, .lineSeparator, .paragraphSeparator]
    guard scalars.count <= maxActivityScalars,
      !scalars.contains(where: { breaks.contains($0.properties.generalCategory) }),
      scalars.contains(where: isSeen)
    else { throw .activityInvalid }
    return name
  }

  /// Not blank on its own: some letters (U+3164) and the empty braille cell draw nothing.
  private static func isSeen(_ scalar: Unicode.Scalar) -> Bool {
    let unseen: [Unicode.GeneralCategory] = [
      .format, .spaceSeparator, .nonspacingMark, .enclosingMark, .unassigned,
    ]
    return !unseen.contains(scalar.properties.generalCategory)
      && !scalar.properties.isDefaultIgnorableCodePoint && scalar != "\u{2800}"
  }

  /// Whole minutes inside one local day of the capture zone, so a 25-hour day may hold 1500
  /// minutes; the minutes are the instants' difference, right across a daylight-saving change.
  private static func check(_ clock: ClockSpan, minutes: Int, on day: LocalDay)
    throws(TimeEntryProblem)
  {
    guard let span = day.interval(in: clock.timeZone) else { throw .dayNotInZone }
    guard isWholeMinute(clock.start), isWholeMinute(clock.end) else {
      throw .clockNotWholeMinutes
    }
    guard clock.end > clock.start else { throw .endNotAfterStart }
    guard span.start <= clock.start, clock.start < span.end else { throw .startNotOnDay }
    guard clock.end <= span.end else { throw .crossesMidnight }
    guard minutes == Int(clock.end.timeIntervalSince(clock.start) / 60) else {
      throw .minutesDisagreeWithClock
    }
  }

  static func isWholeMinute(_ date: Date) -> Bool {
    date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60) == 0
  }
}
