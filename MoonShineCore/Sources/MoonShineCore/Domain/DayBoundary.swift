import Foundation

/// Why a day boundary was refused: a kind, never a value.
public enum DayBoundaryProblem: String, Error, Hashable, Sendable {
  case atNotWholeMinute
  /// The capture zone has no identifier to store it by.
  case zoneWithoutIdentifier
  /// The day has no interval in the capture zone.
  case dayNotInZone
  /// The day is neither the instant's day nor, for a bed, the day before.
  case dayFarFromInstant
  case workbookKeyOnBoundary
  case timeLogKeyOnBoundary
}

/// A wake or a bed (ADR-0016 § Records, amendment 2026-11-01): the instant, the zone it was
/// captured in and the day it belongs to, as its writer set it. Which of two days a bed gets is
/// the boundary-day function's (spec LT2); readers take the day as stored. Built only through
/// `validated`.
public struct DayBoundary: Hashable, Sendable {
  public enum Kind: String, Hashable, Sendable {
    case wake, bed
  }

  public enum Source: String, Hashable, Sendable {
    case health, dictation
  }

  public let kind: Kind
  public let at: Date
  public let timeZone: TimeZone
  public let day: LocalDay
  public let source: Source
  public let sourceKey: SourceKey?

  private init(
    kind: Kind, at: Date, timeZone: TimeZone, day: LocalDay, source: Source,
    sourceKey: SourceKey?
  ) {
    self.kind = kind
    self.at = at
    self.timeZone = timeZone
    self.day = day
    self.source = source
    self.sourceKey = sourceKey
  }

  public static func validated(
    kind: Kind, at: Date, timeZone: TimeZone, day: LocalDay, source: Source,
    sourceKey: SourceKey? = nil
  ) throws(DayBoundaryProblem) -> DayBoundary {
    guard TimeEntry.isWholeMinute(at) else { throw .atNotWholeMinute }
    guard let zone = TimeZone(identifier: timeZone.identifier) else {
      throw .zoneWithoutIdentifier
    }
    guard day.interval(in: zone) != nil else { throw .dayNotInZone }
    guard let own = LocalDay(containing: at, timeZone: zone) else { throw .dayFarFromInstant }
    // The evening before is the zone's day before: past a day the zone skipped, the one before it.
    var before = own.previous
    if let skipped = before, skipped.interval(in: zone) == nil { before = skipped.previous }
    let allowed = kind == .bed ? [own, before].compactMap { $0 } : [own]
    guard allowed.contains(day) else { throw .dayFarFromInstant }
    if sourceKey?.kind == .workbook { throw .workbookKeyOnBoundary }
    if sourceKey?.kind == .atimelogger { throw .timeLogKeyOnBoundary }
    return DayBoundary(
      kind: kind, at: at, timeZone: zone, day: day, source: source, sourceKey: sourceKey)
  }
}
