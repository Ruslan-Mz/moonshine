import Foundation

extension Array where Element: Hashable {
  /// Each element at its first place.
  fileprivate var once: [Element] {
    var seen = Set<Element>()
    return filter { seen.insert($0).inserted }
  }
}

extension TextReading.Values {
  mutating func block(_ problem: TextRowProblem) {
    if !problems.contains(problem) { problems.append(problem) }
  }

  /// A time value's problems and facts, which an edited time replaces.
  mutating func blockTime(_ problem: TextRowProblem) {
    if !timeProblems.contains(problem) { timeProblems.append(problem) }
  }
}

extension TextReading.Walk {
  typealias Values = TextReading.Values
  typealias Placed = TextReading.Placed

  /// What code reads in each of an item's spans (LT1a), and the half a part of the day settles.
  static func values(_ item: ExtractedItem, _ place: LocatedItem) -> Values {
    var values = Values()
    if place.outOfOrder { values.facts.append(.spansOutOfOrder) }
    func found(_ index: Int, time: Bool = false) -> Bool {
      guard index < place.spans.count, case .notInText = place.spans[index] else { return true }
      if time { values.blockTime(.spanNotInText) } else { values.block(.spanNotInText) }
      return false
    }
    func clock(_ spoken: Spoken<ClockTime>, _ index: Int, part: DayPart?) -> SpokenClock? {
      guard found(index, time: true) else { return nil }
      let read: SpokenClock
      switch SpokenReaders.read(spoken) {
      case .agreed(let value), .code(let value): read = value
      case .modelOnly(let value):
        if !values.timeFacts.contains(.modelRead) { values.timeFacts.append(.modelRead) }
        read = value
      case .disagree:
        values.blockTime(.valuesDisagree)
        return nil
      case .unread:
        values.blockTime(.valueUnread)
        return nil
      }
      guard let part, read.twelveHour, let settled = read.settled(by: part) else { return read }
      return SpokenClock(settled)
    }
    switch item {
    case .activity(let activity):
      _ = found(0)
      _ = found(1)
      let part = activity.part.flatMap { found(2) ? SpokenReaders.part($0) : nil }
      values.start = activity.start.flatMap { clock($0, 3, part: part) }
      values.end = activity.end.flatMap { clock($0, 4, part: part) }
      if let duration = activity.duration, found(5, time: true) {
        switch SpokenReaders.read(duration) {
        case .agreed(let minutes), .code(let minutes): values.duration = minutes
        case .modelOnly(let minutes):
          values.timeFacts.append(.modelRead)
          values.duration = minutes
        case .disagree: values.blockTime(.valuesDisagree)
        case .unread: values.blockTime(.valueUnread)
        }
      }
    case .wake(let word, let at), .bed(let word, let at):
      let kind: SpokenBoundary
      if case .wake = item { kind = .wake } else { kind = .bed }
      if found(0) {
        switch SpokenReaders.boundary(word) {
        case nil: values.block(.boundaryWordUnread)
        case let said? where said != kind: values.block(.boundaryWordMismatch)
        default: break
        }
      }
      if let at { values.at = clock(at, 1, part: nil) } else { values.block(.boundaryWithoutTime) }
    }
    return values
  }

  /// The rows in order: each start nearest the chain's end, forward only across a wake (A2); the
  /// derived Sleep before the first wake (spec LT1b).
  mutating func chain(
    items: [ExtractedItem], indices: [Int], located: [LocatedItem], values: [Values],
    first: Int?, firstInstant: Date?, day: LocalDay, today: LocalDay
  ) {
    let rose = indices.count < extraction.items.count
    var chainEnd: Date?
    var acrossWake = false
    var afterWake = false
    var segmentDay = day
    var eveningEnd: Date?
    var lastEveningTimed = false
    var anyEvening = false
    var bed: Date?
    var slept = false
    var previous: DateInterval?
    for k in items.indices {
      let ids = reading.itemIDs[indices[k]]
      guard !reading.deleted.contains(ids.row) else { continue }
      var value = values[k]
      let isFirst = k == first
      let end = chainEnd
      func instant(_ clock: SpokenClock?, forward: Bool) -> Date? {
        clock.flatMap {
          resolve($0, isFirst: isFirst, firstInstant: firstInstant, chainEnd: end, forward: forward)
        }
      }
      switch items[k] {
      case .activity(let activity):
        let edited = reading.times[ids.row]
        var placed =
          edited.map { placeEdited($0, chainEnd: end, forward: acrossWake, day: segmentDay) }
          ?? placeSpoken(
            value, start: instant(value.start, forward: acrossWake), chainEnd: end,
            day: segmentDay)
        if edited == nil {
          placed.problems = value.timeProblems + placed.problems
          placed.facts = value.timeFacts + placed.facts
        }
        let subject = TextReading.subject(
          name: activity.name, candidates: activity.candidates, picked: reading.picked[ids.row],
          context: context)
        let pinned = placed.span == nil ? reading.pinned[ids.row] : nil
        if pinned != nil { placed.facts.append(.edited) }
        let rowDay =
          placed.span.flatMap { LocalDay(containing: $0.start, timeZone: zone) }
          ?? pinned ?? segmentDay
        if let span = placed.span {
          // Against the row before: a gap after it, or the time both hold.
          if let previous {
            let gap = Int(span.start.timeIntervalSince(previous.end) / 60)
            let shared = Int((span.intersection(with: previous)?.duration ?? 0) / 60)
            if gap > 0 { placed.facts.append(.gap(minutes: gap)) }
            if shared > 0 { placed.facts.append(.overlap(minutes: shared)) }
          }
          previous = span
          chainEnd = span.end
          if span.end > now { placed.problems.append(.endsAfterNow) }
        } else if rowDay > today {
          placed.problems.append(.endsAfterNow)
        }
        acrossWake = false
        if !afterWake {
          anyEvening = true
          lastEveningTimed = placed.span != nil
          if let end = placed.span?.end { eveningEnd = max(eveningEnd ?? end, end) }
        }
        append(
          .activity, ids: ids, item: indices[k], spans: located[k].spans, day: rowDay,
          placed: placed, values: value, subject: subject, name: activity.name)
      case .wake:
        let at = instant(value.at, forward: true)
        if value.at != nil, at == nil { value.blockTime(.clockNotOnDay) }
        var facts: [TextRowFact] = []
        // A rise word that reaches the chain is the text's only wake (PR #120 round 1).
        if let at, !slept {
          slept = true
          if rose { facts.append(.riseNotBoundary) }
          facts += sleep(
            to: at, from: lastEveningTimed ? eveningEnd : nil, bed: bed, anyEvening: anyEvening,
            day: segmentDay)
        }
        boundary(
          .wake, ids: ids, item: indices[k], spans: located[k].spans, at: at, values: value,
          facts: facts)
        afterWake = true
        acrossWake = at != nil
        chainEnd = at
        previous = nil
        segmentDay =
          at.flatMap { LocalDay(containing: $0, timeZone: zone) } ?? day.adding(days: 1) ?? day
      case .bed:
        let at = instant(value.at, forward: false)
        if value.at != nil, at == nil { value.blockTime(.clockNotOnDay) }
        var facts: [TextRowFact] = []
        if let at {
          if !afterWake {
            bed = max(bed ?? at, at)
            if lastEveningTimed, let eveningEnd, at < eveningEnd { facts.append(.bedBeforeEnd) }
          }
          chainEnd = max(chainEnd ?? at, at)
        }
        boundary(
          .bed, ids: ids, item: indices[k], spans: located[k].spans, at: at, values: value,
          facts: facts)
      }
    }
  }

  /// A spoken clock's instant: the first clock time's from D (spec :199-200), any other the one
  /// nearest the chain's end (A2); with no chain end yet, on D as the first is (PR #120 round 1).
  private func resolve(
    _ clock: SpokenClock, isFirst: Bool, firstInstant: Date?, chainEnd: Date?, forward: Bool
  ) -> Date? {
    if isFirst { return firstInstant }
    guard let chainEnd else {
      guard let day, let today else { return nil }
      return Self.first(clock, given: day, today: today, now: now, zone: zone)?.instant
    }
    return WallTime.nearest(clock.halves, to: chainEnd, forwardOnly: forward, in: zone)
  }

  /// A row's time as said (plan revision 2 §4.2).
  private func placeSpoken(_ value: Values, start: Date?, chainEnd: Date?, day: LocalDay)
    -> Placed
  {
    var placed = Placed()
    guard value.timeProblems.isEmpty else { return placed }
    if value.start != nil, start == nil {
      placed.problems.append(.clockNotOnDay)
      return placed
    }
    let saysTime = value.end != nil || value.duration != nil
    guard let start = start ?? (saysTime ? chainEnd : nil) else {
      if value.end == nil, let minutes = value.duration {
        placed.minutes = minutes
        placed.facts.append(.noAnchor)
      } else {
        placed.problems.append(.noTime)
      }
      return placed
    }
    if value.start == nil { placed.facts.append(.chained) }
    if let end = value.end {
      guard let startClock = ClockTime(of: start, in: zone) else {
        placed.problems.append(.clockNotOnDay)
        return placed
      }
      // An open end is the half that comes first after the start, not the start itself.
      let others = end.halves.filter { $0 != startClock }
      guard
        let endAt = WallTime.nearest(
          end.twelveHour && !others.isEmpty ? others : end.halves, to: start, forwardOnly: true,
          in: zone),
        let endClock = ClockTime(of: endAt, in: zone)
      else {
        placed.problems.append(.clockNotOnDay)
        return placed
      }
      return finish(
        TypedTime.validated(range: startClock, endClock, chained: true), ghost: start, day: day,
        placed)
    }
    guard let minutes = value.duration else {
      placed.problems.append(.noTime)
      return placed
    }
    return finish(TypedTime.validated(after: minutes), ghost: start, day: day, placed)
  }

  /// A time the owner corrected, read as the add-time window reads it (A5).
  private func placeEdited(_ text: String, chainEnd: Date?, forward: Bool, day: LocalDay)
    -> Placed
  {
    var placed = Placed(facts: [.edited])
    switch TypedTime.parse(text, ghost: chainEnd.flatMap { ClockTime(of: $0, in: zone) }) {
    case .failure(let refusal):
      placed.problems.append(.of(refusal))
      return placed
    case .success(.empty):
      placed.problems.append(.noTime)
      return placed
    case .success(.minutes(let minutes)):
      placed.minutes = minutes
      return placed
    case .success(.after(let minutes)):
      placed.facts.append(.chained)
      return finish(.success(.after(minutes: minutes)), ghost: chainEnd, day: day, placed)
    case .success(.range(let start, let end, true)):
      placed.facts.append(.chained)
      return finish(
        .success(.range(start: start, end: end, chained: true)), ghost: chainEnd, day: day, placed)
    case .success(.range(let start, let end, false)):
      let at =
        chainEnd.flatMap { WallTime.nearest([start], to: $0, forwardOnly: forward, in: zone) }
        ?? WallTime.on(start, day: day, in: zone)
      guard let at else {
        placed.problems.append(.clockNotOnDay)
        return placed
      }
      return finish(
        .success(.range(start: start, end: end, chained: true)), ghost: at, day: day, placed)
    }
  }

  private func finish(
    _ time: Result<TypedTime, TypedTime.Refusal>, ghost: Date?, day: LocalDay, _ placed: Placed
  ) -> Placed {
    var placed = placed
    switch time {
    case .failure(let refusal): placed.problems.append(.of(refusal))
    case .success(let typed):
      switch TypedTime.span(typed, on: day, ghost: ghost, in: zone) {
      case .failure(let problem): placed.problems.append(.of(problem))
      case .success(let span?):
        placed.span = span
        placed.minutes = Int(span.duration / 60)
      case .success(nil): placed.problems.append(.noTime)
      }
    }
    return placed
  }

  /// The derived Sleep row from S to the wake, or the fact why there is none (owner, 2026-12-22;
  /// plan revision 2 §4.3). An edited Sleep row keeps its edited time.
  private mutating func sleep(
    to wake: Date, from end: Date?, bed: Date?, anyEvening: Bool, day: LocalDay
  ) -> [TextRowFact] {
    let ids = reading.sleepIDs
    guard !reading.deleted.contains(ids.row) else { return [] }
    let start = [end, bed].compactMap { $0 }.max()
    var placed: Placed
    if let edited = reading.times[ids.row] {
      placed = placeEdited(edited, chainEnd: start, forward: false, day: day)
    } else {
      guard let start else { return anyEvening ? [.sleepGapUnknown] : [] }
      let minutes = Int(wake.timeIntervalSince(start) / 60)
      guard minutes > 0 else { return [.endAfterWake] }
      guard minutes <= TextReading.maxSleepMinutes else {
        return [.sleepGapTooLong(minutes: minutes)]
      }
      placed = Placed(span: DateInterval(start: start, end: wake), minutes: minutes)
    }
    placed.facts.insert(.derivedSleep, at: 0)
    if let span = placed.span, span.end > now { placed.problems.append(.endsAfterNow) }
    let subject =
      reading.picked[ids.row].map {
        TextReading.subject(name: "", candidates: [], picked: $0, context: context)
      } ?? TextSubject(subject: .lifeOps(.sleep))
    let rowDay = placed.span.flatMap { LocalDay(containing: $0.start, timeZone: zone) } ?? day
    append(
      .sleep, ids: ids, item: nil, spans: [], day: rowDay, placed: placed, values: Values(),
      subject: subject, name: nil)
    return []
  }

  /// A row of time: its entries when nothing blocks it.
  private mutating func append(
    _ kind: TextRow.Kind, ids: TextReading.RowIDs, item: Int?, spans: [SpanLocation?],
    day: LocalDay?, placed: Placed, values: Values, subject: TextSubject, name: String?
  ) {
    var problems = values.problems + placed.problems + subject.problems
    var facts = values.facts + placed.facts + subject.facts
    if problems.isEmpty, let chosen = subject.subject, let day {
      do throws(TimeEntryProblem) {
        if let span = placed.span {
          let parts = TimeLogClock.days(of: span, in: zone)
          for (index, part) in parts.enumerated() {
            let entry = try TimeEntry.validated(
              day: part.day,
              clock: ClockSpan(start: part.span.start, end: part.span.end, timeZone: zone),
              minutes: Int(part.span.duration / 60), subject: chosen, source: .dictation,
              activity: name)
            entries.append(Identified(entry, id: index == 0 ? ids.entry : ids.nextDay))
          }
          if parts.count == 2 {
            facts.append(
              .splitsAtMidnight(
                before: Int(parts[0].span.duration / 60), after: Int(parts[1].span.duration / 60)))
          }
        } else if let minutes = placed.minutes {
          entries.append(
            Identified(
              try TimeEntry.validated(
                day: day, clock: nil, minutes: minutes, subject: chosen, source: .dictation,
                activity: name), id: ids.entry))
        }
      } catch {
        problems.append(.of(error))
      }
    }
    rows.append(
      TextRow(
        id: ids.row, kind: kind, item: item, spans: spans, day: day, span: placed.span, at: nil,
        minutes: placed.minutes, subject: subject.subject, candidates: subject.candidates,
        problems: problems.once, facts: facts.once))
  }

  /// A wake or a bed the text says, on the day `DayBoundary.day(for:at:in:)` gives it.
  private mutating func boundary(
    _ kind: DayBoundary.Kind, ids: TextReading.RowIDs, item: Int, spans: [SpanLocation?],
    at: Date?, values: Values, facts: [TextRowFact]
  ) {
    var problems = values.problems + values.timeProblems
    let day = at.flatMap { DayBoundary.day(for: kind, at: $0, in: zone) }
    if let at, at > now { problems.append(.endsAfterNow) }
    if problems.isEmpty, let at, let day {
      do throws(DayBoundaryProblem) {
        boundaries.append(
          Identified(
            try DayBoundary.validated(
              kind: kind, at: at, timeZone: zone, day: day, source: .dictation), id: ids.boundary))
      } catch {
        problems.append(.boundary(error))
      }
    }
    rows.append(
      TextRow(
        id: ids.row, kind: kind == .wake ? .wake : .bed, item: item, spans: spans, day: day,
        span: nil, at: at, minutes: nil, subject: nil, candidates: [], problems: problems.once,
        facts: (values.facts + values.timeFacts + facts).once))
  }

  func result() -> TextReadingCheck {
    let blocked = !problems.isEmpty || rows.contains { !$0.problems.isEmpty }
    guard !blocked else {
      return TextReadingCheck(day: day, problems: problems, rows: rows, command: nil)
    }
    do throws(LogEntriesProblem) {
      let command = try LogEntries(
        id: reading.commandID, entries: entries, boundaries: boundaries)
      return TextReadingCheck(day: day, problems: problems, rows: rows, command: command)
    } catch {
      let problem: TextReadingProblem = error == .empty ? .nothingToStore : .list(error)
      return TextReadingCheck(day: day, problems: [problem], rows: rows, command: nil)
    }
  }
}
