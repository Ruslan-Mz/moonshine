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

  /// What code reads in each of an item's spans (LT1a), and the half a part of the day settles:
  /// the row's own, else the text's day's when the row has it (WD). A value read two ways takes
  /// the owner's choice when it is one of the two (LT4a); a wake's or bed's word he answered is no
  /// longer read against the table, though it must still be his.
  static func values(
    _ item: ExtractedItem, _ place: LocatedItem, settled: [TextValueField: TextValueChoice],
    answered: Bool, textPart: DayPart?
  ) -> Values {
    var values = Values()
    if place.outOfOrder { values.facts.append(.spansOutOfOrder) }
    func found(_ index: Int, time: Bool = false) -> Bool {
      guard index < place.spans.count, case .notInText = place.spans[index] else { return true }
      if time { values.blockTime(.spanNotInText) } else { values.block(.spanNotInText) }
      return false
    }
    func chosen() {
      if !values.timeFacts.contains(.edited) { values.timeFacts.append(.edited) }
    }
    func clock(_ spoken: Spoken<ClockTime>, _ index: Int, _ field: TextValueField, part: DayPart?)
      -> SpokenClock?
    {
      guard found(index, time: true) else { return nil }
      let read: SpokenClock
      switch SpokenReaders.read(spoken) {
      case .agreed(let value), .code(let value): read = value
      case .modelOnly(let value):
        if !values.timeFacts.contains(.modelRead) { values.timeFacts.append(.modelRead) }
        read = value
      case .disagree(let code, let model):
        // A part of the day settles code's half first, as it does with the model silent (A6;
        // PR #131 round 1).
        let offered = part.flatMap { code.settled(by: $0) } ?? nearest(code, to: model.time)
        if case .clock(let pick)? = settled[field], pick == offered || pick == model.time {
          chosen()
          return SpokenClock(pick)
        }
        values.offered[field] = offered
        values.blockTime(
          .valuesDisagree(field: field, code: .clock(offered), model: .clock(model.time)))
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
      // An empty name is no name to store (PR #123, before the merge).
      if activity.name.isEmpty { values.block(.nameNotStorable) }
      _ = found(0)
      _ = found(1)
      // A part, the row's own or the text's, settles the row's first clock; an end after a start
      // takes only the part its own words say (PR #143 round 1, owner).
      let own = activity.part.flatMap { found(2) ? SpokenReaders.part($0) : nil }
      let firstPart = own ?? textPart
      values.firstPart = firstPart
      values.start = activity.start.flatMap { clock($0, 3, .start, part: firstPart) }
      values.end = activity.end.flatMap { end in
        let part = activity.start == nil ? firstPart : SpokenReaders.part(end.span)
        return clock(end, 4, .end, part: part)
      }
      if let duration = activity.duration, found(5, time: true) {
        switch SpokenReaders.read(duration) {
        case .agreed(let minutes), .code(let minutes): values.duration = minutes
        case .modelOnly(let minutes):
          values.timeFacts.append(.modelRead)
          values.duration = minutes
        case .disagree(let code, let model):
          if case .minutes(let pick)? = settled[.duration], pick == code || pick == model {
            chosen()
            values.duration = pick
          } else {
            values.blockTime(
              .valuesDisagree(field: .duration, code: .minutes(code), model: .minutes(model)))
          }
        case .unread: values.blockTime(.valueUnread)
        }
      }
    case .wake(let word, let at), .bed(let word, let at):
      let kind: SpokenBoundary
      if case .wake = item { kind = .wake } else { kind = .bed }
      if answered {
        // The owner said which (LT4a; owner, 2026-12-26): only the word's place is checked.
        _ = found(0)
        values.facts.append(.edited)
      } else if word.isEmpty {
        values.block(.boundaryWordUnread)
      } else if found(0) {
        switch SpokenReaders.boundary(word) {
        case nil: values.block(.boundaryWordUnread)
        case let said? where said != kind: values.block(.boundaryWordMismatch)
        default: break
        }
      }
      if let at {
        values.at = clock(at, 1, .at, part: nil)
      } else {
        values.block(.boundaryWithoutTime)
      }
    }
    return values
  }

  /// Code's reading as offered beside the model's, when no part of the day settles it: its half
  /// nearest the model's time on the 24-hour clock, the later half on a tie (LT4a, C1).
  static func nearest(_ code: SpokenClock, to model: ClockTime) -> ClockTime {
    func minutes(_ clock: ClockTime) -> Int { clock.hour * 60 + clock.minute }
    func distance(_ clock: ClockTime) -> Int {
      let apart = abs(minutes(clock) - minutes(model))
      return min(apart, 24 * 60 - apart)
    }
    return code.halves.min { (distance($0), -minutes($0)) < (distance($1), -minutes($1)) }
      ?? code.time
  }

  /// The rows in order: each start nearest the chain's end, forward only across a wake (A2); a
  /// derived Sleep row before each wake (spec LT1b; PR #120 round 1, O5).
  mutating func chain(
    items: [ExtractedItem], indices: [Int], located: [LocatedItem], values: [Values],
    first: Int?, firstInstant: Date?, day: LocalDay, today: LocalDay
  ) {
    var chainEnd: Date?
    var acrossWake = false
    var segmentDay = day
    // The night's row does not say the move: the first row after it on the morning does (owner,
    // WD-2).
    var factDue = false
    // After the night's row, whatever the owner did to it, the rows after it go on from where the
    // text puts it: its spoken span and day (owner, PR #147 round 1).
    func follow(_ night: TextReading.Walk.Night, _ value: Values, said: Bool) {
      chainEnd = anchor(value, night)
      segmentDay = night.follows
      factDue = night.followsOnMorning && !said
    }
    // Since the wake before: the latest end while the last row had clock times, a spoken bed,
    // and the beds' rows (PR #120 round 1, O5).
    var timedEnd: Date?
    var lastTimed = false
    var anyRow = false
    var bed: Date?
    var beds: [Int] = []
    var previous: DateInterval?
    // The row just before is an activity with clock times: a bed after it tells its gap (LT4a).
    var afterTimedActivity = false
    // Where the next gap is measured from: the row just above, so after a bed the later of the bed
    // and the activity before it; one hole is told once (owner, PR #131 round 1).
    var gapFrom: Date?
    for k in items.indices {
      let ids = reading.itemIDs[indices[k]]
      let moved = night.flatMap { $0.item == k ? $0 : nil }
      // The night's row stands on its own day; a row said before it stays on D (PR #147 round 1).
      if let moved { segmentDay = moved.stands }
      guard !reading.deleted.contains(ids.row) else {
        if let moved { follow(moved, values[k], said: false) }
        continue
      }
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
          context: context, sent: reading.sent, chosen: activity.known,
          keepsWords: reading.wordsKept.contains(ids.row))
        let pinned = placed.span == nil ? reading.pinned[ids.row] : nil
        if pinned != nil { placed.facts.append(.edited) }
        let rowDay =
          placed.span.flatMap { LocalDay(containing: $0.start, timeZone: zone) }
          ?? pinned ?? segmentDay
        // The move is said: on the night's row while it stands on the morning, unless its clock
        // waits for a pick; else on the first activity after it on the morning (owner, WD-2).
        if let moved {
          if moved.onMorning, !moved.waiting, rowDay == moved.stands {
            placed.facts.append(.nightAfterDay(moved.named))
          }
        } else if factDue, let night, rowDay == night.follows {
          placed.facts.append(.nightAfterDay(night.named))
          factDue = false
        }
        if let span = placed.span {
          // A gap after the row above, or the time it shares with the activity before.
          if let gapFrom {
            let gap = Int(span.start.timeIntervalSince(gapFrom) / 60)
            if gap > 0 { placed.facts.append(.gap(minutes: gap)) }
          }
          if let previous {
            let shared = Int((span.intersection(with: previous)?.duration ?? 0) / 60)
            if shared > 0 { placed.facts.append(.overlap(minutes: shared)) }
          }
          previous = span
          gapFrom = span.end
          chainEnd = span.end
          if span.end > now { placed.problems.append(.endsAfterNow) }
        } else if rowDay > today {
          placed.problems.append(.endsAfterNow)
        }
        acrossWake = false
        anyRow = true
        lastTimed = placed.span != nil
        afterTimedActivity = placed.span != nil
        if let end = placed.span?.end { timedEnd = max(timedEnd ?? end, end) }
        append(
          .activity, ids: ids, item: indices[k], spans: located[k].spans, day: rowDay,
          placed: placed, values: value, subject: subject,
          name: subject.activity ?? activity.name)
        if let moved {
          follow(moved, value, said: placed.facts.contains(.nightAfterDay(moved.named)))
        }
      case .wake:
        let at = instant(value.at, forward: true)
        if value.at != nil, at == nil { value.blockTime(.clockNotOnDay) }
        var facts: [TextRowFact] = risen.contains(indices[k]) ? [.riseNotBoundary] : []
        // Each wake ends a stretch of sleep, from the later of the last timed end and a bed. A
        // stretch after an earlier wake with neither has a gap to tell (PR #120 round 2).
        if let at {
          let start = [lastTimed ? timedEnd : nil, bed].compactMap { $0 }.max()
          facts += sleep(
            to: at, from: start, anyRow: anyRow || !stretches.isEmpty, day: segmentDay,
            ids: reading.sleepIDs[indices[k]])
          stretches.append(Stretch(start: start, at: at, wake: rows.count, beds: beds))
        }
        boundary(
          .wake, ids: ids, item: indices[k], spans: located[k].spans, at: at, values: value,
          facts: facts)
        (timedEnd, lastTimed, anyRow, bed, beds) = (nil, false, false, nil, [])
        afterTimedActivity = false
        acrossWake = at != nil
        chainEnd = at
        previous = nil
        gapFrom = nil
        segmentDay =
          at.flatMap { LocalDay(containing: $0, timeZone: zone) } ?? day.adding(days: 1) ?? day
      case .bed:
        let at = instant(value.at, forward: false)
        if value.at != nil, at == nil { value.blockTime(.clockNotOnDay) }
        var facts: [TextRowFact] = []
        if let at {
          bed = max(bed ?? at, at)
          if lastTimed, let timedEnd, at < timedEnd { facts.append(.bedBeforeEnd) }
          if afterTimedActivity, let previous {
            let gap = Int(at.timeIntervalSince(previous.end) / 60)
            if gap > 0 { facts.append(.gap(minutes: gap)) }
          }
          gapFrom = max(gapFrom ?? at, at)
          chainEnd = max(chainEnd ?? at, at)
        }
        afterTimedActivity = false
        beds.append(rows.count)
        boundary(
          .bed, ids: ids, item: indices[k], spans: located[k].spans, at: at, values: value,
          facts: facts)
      }
    }
  }

  /// A spoken clock's instant: the first clock time's from D (spec LT1b, "One text spans two days"), any other the one
  /// nearest the chain's end (A2); with no chain end yet, on D as the first is (PR #120 round 1).
  private func resolve(
    _ clock: SpokenClock, isFirst: Bool, firstInstant: Date?, chainEnd: Date?, forward: Bool
  ) -> Date? {
    if isFirst { return firstInstant }
    guard let chainEnd else {
      // In the night, its day: the night's row has no instant in an hour the zone skips (PR #147
      // round 1).
      guard let day = night?.follows ?? day, let today else { return nil }
      return Self.first(clock, given: day, today: today, now: now, zone: zone)?.instant
    }
    return WallTime.nearest(clock.halves, to: chainEnd, forwardOnly: forward, in: zone)
  }

  /// Where the night's row would end as it was said, else where it starts: the rows after it stay
  /// there when it is deleted or gives no span of its own (owner, WD-2).
  private func anchor(_ value: Values, _ night: TextReading.Walk.Night) -> Date? {
    var said = value
    said.timeProblems = []
    said.start = said.start ?? said.offered[.start].map { SpokenClock($0) }
    said.end = said.end ?? said.offered[.end].map { SpokenClock($0) }
    let start = said.start != nil ? night.start : nil
    return placeSpoken(said, start: start, chainEnd: nil, day: night.stands).span?.end
      ?? night.start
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
        TypedTime.validated(
          range: startClock, endClock, chained: true, nextDayEnd: TypedTime.latestNextDayEnd),
        ghost: start, day: day,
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
    switch TypedTime.parse(
      text, ghost: chainEnd.flatMap { ClockTime(of: $0, in: zone) },
      nextDayEnd: TypedTime.latestNextDayEnd)
    {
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
      // Log by text keeps 04:00: its sleep is derived, never a typed night (LT2c-3).
      switch TypedTime.span(
        typed, on: day, ghost: ghost, until: TypedTime.latestNextDayEnd, nextMorningBefore: nil,
        in: zone)
      {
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
  /// plan revision 2 §4.3). Its time is never edited (PR #120 round 1, O3).
  private mutating func sleep(
    to wake: Date, from start: Date?, anyRow: Bool, day: LocalDay, ids: TextReading.RowIDs
  ) -> [TextRowFact] {
    // Its own time is never edited: it moves through the evening's last row, a bed or the wake
    // (owner, PR #120 round 1).
    guard !reading.deleted.contains(ids.row) else { return [] }
    guard let start else { return anyRow ? [.sleepGapUnknown] : [] }
    let night: DateInterval
    // No phone's Sleep is given: a told night over it is stored, with the overlap said (LT4a).
    switch SleepNight.judge(from: start, to: wake, phone: []) {
    case .wakingNotAfterBed: return [.endAfterWake]
    case .tooLong(let minutes): return [.sleepGapTooLong(minutes: minutes)]
    case .kept(let span), .phoneHas(let span): night = span
    }
    var placed = Placed(
      span: night, minutes: Int(night.duration / 60), facts: [.derivedSleep])
    if night.end > now { placed.problems.append(.endsAfterNow) }
    let subject =
      reading.picked[ids.row].map {
        TextReading.subject(
          name: "", candidates: [], picked: $0, context: context, sent: reading.sent)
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
    // Against the stored entries of the days given, by Add time's rule; a row waiting for its
    // line too, never the same entry until it has one (LT4a; owner, 2026-12-26).
    if let span = placed.span,
      let overlap = AddTimeOverlap.largest(
        of: span, subject: subject.subject,
        among: context.stored.flatMap { $0.blocks.map { ($0.span, $0.subject) } })
    {
      facts.append(.overlapsStored(overlap))
    }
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
        minutes: placed.minutes, subject: subject.subject, activity: name,
        candidates: subject.candidates, problems: problems.once, facts: facts.once))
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
        pending[rows.count] = Identified(
          try DayBoundary.validated(
            kind: kind, at: at, timeZone: zone, day: day, source: .dictation), id: ids.boundary)
      } catch {
        problems.append(.boundary(error))
      }
    }
    rows.append(
      TextRow(
        id: ids.row, kind: kind == .wake ? .wake : .bed, item: item, spans: spans, day: day,
        span: nil, at: at, minutes: nil, subject: nil, activity: nil, candidates: [],
        problems: problems.once, facts: (values.facts + values.timeFacts + facts).once))
  }

  /// Which wakes and beds are boundaries (owner, PR #120 rounds 1 and 2). A stretch is judged from
  /// S, else from the wake before it. Starting from 06:00 to before 18:00 and waking that calendar
  /// day, it is a daytime sleep: no boundaries. The others with the same bed day (of S or the wake
  /// before; with neither, the day before a wake before 18:00, else the wake's day) are one night:
  /// its last wake is the wake, and every earlier wake and the beds after it a night waking. Of the
  /// beds left with one bed day, only the first is the boundary.
  mutating func nights() {
    defer { boundaries = pending.keys.sorted().compactMap { pending[$0] } }
    func mark(_ rows: [Int], _ fact: TextRowFact) {
      for row in rows {
        pending[row] = nil
        if !self.rows[row].facts.contains(fact) { self.rows[row].facts.append(fact) }
      }
    }
    let zone = zone
    func day(_ date: Date) -> LocalDay? { LocalDay(containing: date, timeZone: zone) }
    func hour(_ date: Date) -> Int { Calendar.iso8601(in: zone).component(.hour, from: date) }
    var groups: [(day: LocalDay, stretches: [Stretch])] = []
    var before: Date?
    for stretch in stretches {
      defer { before = stretch.at }
      let start = stretch.start ?? before
      if let start, (6..<18).contains(hour(start)), day(start) == day(stretch.at) {
        mark(stretch.beds + [stretch.wake], .daytimeSleep)
        continue
      }
      let own = hour(stretch.at) < 18 ? day(stretch.at)?.previous : day(stretch.at)
      guard let bedDay = start.flatMap({ DayBoundary.day(for: .bed, at: $0, in: zone) }) ?? own
      else { continue }
      if let last = groups.indices.last, groups[last].day == bedDay {
        groups[last].stretches.append(stretch)
      } else {
        groups.append((bedDay, [stretch]))
      }
    }
    for group in groups {
      for (index, stretch) in group.stretches.enumerated() {
        if index > 0 { mark(stretch.beds, .nightWaking) }
        if index < group.stretches.count - 1 { mark([stretch.wake], .nightWaking) }
      }
    }
    var bedDays = Set<LocalDay>()
    for row in pending.keys.sorted() where rows[row].kind == .bed {
      if let bed = pending[row], !bedDays.insert(bed.value.day).inserted { mark([row], .laterBed) }
    }
  }

  func result() -> TextReadingCheck {
    // The days the timed rows touch, the end's minute included; those not read in full were
    // compared with nothing (LT4a; owner, 2026-12-26).
    let days = Set(
      rows.compactMap(\.span).flatMap { span in
        [span.start, span.end.addingTimeInterval(-1)].compactMap {
          LocalDay(containing: $0, timeZone: zone)
        }
      })
    let read = Set(context.stored.filter { $0.readState == .read }.map(\.day))
    let unchecked = days.subtracting(read)
    func check(_ problems: [TextReadingProblem], _ command: LogEntries?) -> TextReadingCheck {
      TextReadingCheck(
        day: day, problems: problems, rows: rows, command: command, days: days,
        unchecked: unchecked)
    }
    let blocked = !problems.isEmpty || rows.contains { !$0.problems.isEmpty }
    guard !blocked else { return check(problems, nil) }
    do throws(LogEntriesProblem) {
      return check(
        problems,
        try LogEntries(
          id: reading.commandID, entries: entries, boundaries: boundaries,
          capture: reading.capture))
    } catch {
      return check([error == .empty ? .nothingToStore : .list(error)], nil)
    }
  }
}
