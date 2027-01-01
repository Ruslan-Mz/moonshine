import Foundation
import MoonShineCore

/// What the one button beside a text that was not read does (`log-by-text.md` § What to do next,
/// by kind).
enum LogTextNext: Hashable {
  case readAgain
  /// On the row that settles it; with none, on the tab.
  case openSettings(SettingsRow?)
  case editText
}

/// Log by text's words (`design/screens/log-by-text.md`'s tables; `design/copy.md` § Log by
/// text). The quoted words are the owner's, shown on screen only.
enum LogTextWords {
  private static func localized(_ value: String.LocalizationValue, _ locale: Locale) -> String {
    TodayFormat.localized(value, locale)
  }

  // MARK: A text that was not read

  static func trouble(_ trouble: LogText.Trouble, _ locale: Locale) -> String {
    switch trouble {
    case .assistant(let failure): self.failure(failure, locale)
    case .reply(let problem): extraction(problem, locale)
    case .notKept: localized("Couldn’t keep the text on this Mac, so nothing was sent.", locale)
    case .choicesChanged:
      localized(
        "You changed what goes while macOS asked for the key, so nothing was sent.", locale)
    case .demo: localized("Demo never sends anything.", locale)
    }
  }

  /// Nil in Demo, where no press would ever read it.
  static func next(_ trouble: LogText.Trouble) -> LogTextNext? {
    switch trouble {
    case .assistant(let failure): next(failure)
    case .reply, .notKept, .choicesChanged: .readAgain
    case .demo: nil
    }
  }

  static func failure(_ failure: AIFailure, _ locale: Locale) -> String {
    let host = AssistantProvider.host
    return switch failure {
    case .offline: localized("No network. The text is kept on this Mac.", locale)
    case .rateLimited, .overloaded:
      localized("The provider is busy. Nothing was read; the text is kept on this Mac.", locale)
    case .timeout: localized("No answer in time. The text is kept on this Mac.", locale)
    case .serverError, .noReply, .rejected, .other:
      localized("The provider couldn’t answer. The text is kept on this Mac.", locale)
    case .insecure, .redirected:
      localized("The connection to \(host) couldn’t be trusted, so it was closed.", locale)
    case .mappingUnreadable:
      localized("The phone app’s mapping can’t be read, so nothing was sent.", locale)
    case .linesUnreadable:
      localized("The budget note can’t be read, so nothing was sent.", locale)
    case .unauthorized: localized("The key was refused.", locale)
    case .billing:
      localized(
        "Your account with the provider has a billing problem, settled on their site. The text is kept on this Mac.",
        locale)
    case .keyUnreadable: localized("The key can’t be read from the Keychain.", locale)
    case .notConfigured, .modelNotFound:
      localized("The model chosen for Log by text isn’t available.", locale)
    case .endpointRefused:
      localized(
        "The provider’s address can’t be used: it needs HTTPS or a server on this Mac.", locale)
    case .leftOutUnreadable, .leftOutStale:
      localized(
        "The list of lines left out has to be checked, so nothing was sent.", locale)
    case .noConsent, .noKey:
      localized("Nothing was sent. To read a text, the assistant needs:", locale)
    case .refused: localized("The assistant declined to read this text.", locale)
    case .cutOff:
      localized(
        "The answer was cut off. A shorter text will fit: read it in two parts.", locale)
    }
  }

  /// Each `Open Settings` lands on the row that settles it (`settings-assistant.md` § Arriving
  /// from Log by text). The address has no row until AP2 (owner, 2027-01-01).
  static func next(_ failure: AIFailure) -> LogTextNext {
    switch failure {
    case .noConsent: .openSettings(.assistantConsent)
    case .noKey, .keyUnreadable, .unauthorized: .openSettings(.assistantKey)
    case .notConfigured, .modelNotFound: .openSettings(.assistantModel)
    case .leftOutUnreadable, .leftOutStale: .openSettings(.assistantLines)
    case .endpointRefused: .openSettings(nil)
    case .refused, .cutOff: .editText
    case .mappingUnreadable, .linesUnreadable, .offline, .timeout, .insecure, .redirected,
      .billing, .rateLimited, .overloaded, .rejected, .serverError, .noReply, .other:
      .readAgain
    }
  }

  private static func extraction(_ problem: ExtractionProblem, _ locale: Locale) -> String {
    switch problem {
    case .notJSON, .unknownField, .wrongType, .missingField, .unknownKind, .noItems,
      .tooManyItems, .tooManyCandidates, .spanInvalid, .textInvalid, .tooLarge:
      localized("The answer couldn’t be used. The text is kept on this Mac.", locale)
    }
  }

  // MARK: The whole list

  static func problem(_ problem: TextReadingProblem, of reading: TextReading, _ locale: Locale)
    -> String
  {
    switch problem {
    case .extraction(let problem): extraction(problem, locale)
    case .mappingUnreadable:
      localized(
        "The phone app’s mapping can’t be read now, so nothing can be stored. The rows are kept.",
        locale)
    case .linesUnreadable:
      localized(
        "The budget note can’t be read now, so nothing can be stored. The rows are kept.", locale)
    case .dayUnread:
      localized(
        "“\((try? reading.extraction.get())?.day?.span ?? "")” can’t be read as a day. Set it with ⌘[ ⌘].",
        locale)
    case .nothingToStore: localized("The text has nothing with a time.", locale)
    case .list(.tooMany): AddTimeWords.footer(.tooManyEntries, locale)
    case .list(.empty), .list(.sourceNotAllowed), .list(.boundaryOnOtherDay):
      AddTimeWords.footer(.notStored, locale)
    }
  }

  /// `○`: to look at, with the dotted underline under the value; the rest are quiet.
  static func isMarked(_ fact: TextRowFact) -> Bool {
    switch fact {
    case .halfAssumed, .nightAfterDay, .modelRead, .proposed, .proposedName, .spansOutOfOrder,
      .overlap, .overlapsStored, .bedBeforeEnd, .sleepGapUnknown, .sleepGapTooLong, .endAfterWake:
      true
    case .chained, .noAnchor, .gap, .splitsAtMidnight, .derivedSleep, .nightWaking, .laterBed,
      .daytimeSleep, .riseNotBoundary, .fromHistory, .notMapped, .ignoredByMapping,
      .mappingLineMissing, .proposalUnknown, .knownNameUnknown, .edited:
      false
    }
  }
}

/// One row's facts and problems in words. What they name (the words said, a clock, the row above)
/// is found here, from the reading and the rows Core checked; no rule is made here.
struct LogTextRowWords: Redacted {
  let row: TextRow
  let rows: [TextRow]
  let reading: TextReading
  let lines: [Line]
  let zone: TimeZone
  let now: Date
  let locale: Locale

  private func localized(_ value: String.LocalizationValue) -> String {
    TodayFormat.localized(value, locale)
  }
  private func clock(_ date: Date) -> String { AddTimeWords.clock(date, zone) }
  /// `Sun 7 Feb`, `вс, 7 февр.`: inside a sentence Russian writes it lowercase, as
  /// `WeekFormat.weekdayInText` does.
  private func dayInText(_ day: LocalDay) -> String {
    let text = AddTimeWords.day(day, zone, locale)
    return locale.language.languageCode == .russian ? text.lowercased(with: locale) : text
  }
  private func length(_ minutes: Int) -> String { AddTimeWords.length(minutes, locale) }

  // MARK: What is named

  private var item: ExtractedItem? {
    guard let index = row.item, let items = try? reading.extraction.get().items,
      items.indices.contains(index)
    else { return nil }
    return items[index]
  }

  /// A time said, the instant the row takes it as, and its half of the day when open.
  private var clocks: [(said: Spoken<ClockTime>, taken: Date?)] {
    switch item {
    case .activity(let said)?:
      [(said.start, row.span?.start), (said.end, row.span?.end)].compactMap { said, taken in
        said.map { ($0, taken) }
      }
    case .wake(_, let at)?, .bed(_, let at)?: at.map { [($0, row.at)] } ?? []
    case nil: []
    }
  }

  private var duration: Spoken<Int>? {
    if case .activity(let said)? = item { said.duration } else { nil }
  }

  /// A wake's or bed's word, or an activity's name.
  private var word: String {
    switch item {
    case .activity(let said)?: said.name
    case .wake(let word, _)?, .bed(let word, _)?: word
    case nil: ""
    }
  }

  private var typed: String? { reading.times[row.id] }
  private var above: ArraySlice<TextRow> {
    rows.firstIndex { $0.id == row.id }.map { rows[..<$0] } ?? []
  }
  /// Where a start not said begins, as Core's chain has it: after a waking at its time, after a
  /// bedtime at the later of that and the row above. A Sleep row ends at the waking under it.
  private var chainEnd: ClockTime? {
    above.reduce(nil as Date?) { end, row in
      switch row.kind {
      case .activity: row.span?.end ?? end
      case .wake: row.at
      case .bed: [end, row.at].compactMap { $0 }.max()
      case .sleep: end
      }
    }.flatMap { ClockTime(of: $0, in: zone) }
  }

  /// `“a bit past nine” read by the assistant as 21:05`, for each value only the model read.
  private var modelReads: [String] {
    var reads = clocks.compactMap { said, taken -> String? in
      guard case .modelOnly = SpokenReaders.read(said), let taken else { return nil }
      return localized("“\(said.span)” read by the assistant as \(clock(taken))")
    }
    if let duration, case .modelOnly(let minutes) = SpokenReaders.read(duration) {
      reads.append(
        localized("“\(duration.span)” read by the assistant as \(length(minutes))"))
    }
    return reads
  }

  /// The words of a value nothing read: what he typed, else the span.
  private var unreadWords: String {
    if let typed { return typed.trimmingCharacters(in: .whitespaces) }
    if let said = clocks.first(where: { SpokenReaders.read($0.said) == .unread }) {
      return said.said.span
    }
    return duration?.span ?? ""
  }

  /// The range that ends before it starts, as it was typed or said.
  private var backwards: (start: ClockTime, end: ClockTime)? {
    if let typed {
      guard
        case .failure(.endBeforeStart(let start, let end)) = TypedTime.parse(
          typed, ghost: chainEnd, nextDayEnd: TypedTime.latestNextDayEnd)
      else { return nil }
      return (start, end)
    }
    guard case .activity(let said)? = item,
      let end = said.end.flatMap({ SpokenReaders.read($0).value }),
      let start = said.start.flatMap({ SpokenReaders.read($0).value?.time }) ?? chainEnd
    else { return nil }
    // As Core takes it: the half that comes first after the start.
    func after(_ clock: ClockTime) -> Int {
      (clock.minuteOfDay - start.minuteOfDay + 24 * 60) % (24 * 60)
    }
    return end.halves.min { after($0) < after($1) }.map { (start, $0) }
  }

  /// The time the zone's clock skips, with its day.
  private var skipped: (time: ClockTime, day: LocalDay)? {
    let typedTimes = (typed ?? "").split { !$0.isNumber && $0 != ":" }.compactMap { part in
      let pieces = part.split(separator: ":").compactMap { Int($0) }
      return pieces.count == 2 ? ClockTime(hour: pieces[0], minute: pieces[1]) : nil
    }
    let times =
      typed == nil
      ? clocks.flatMap { SpokenReaders.read($0.said).value?.halves ?? [] } : typedTimes
    let days = [row.day, row.day?.adding(days: 1)].compactMap { $0 }
    for day in days {
      guard let interval = day.interval(in: zone) else { continue }
      let calendar = TodayFormat.calendar(zone)
      for time in times {
        let shown = calendar.date(
          bySettingHour: time.hour, minute: time.minute, second: 0, of: interval.start,
          matchingPolicy: .strict)
        // A skipped time is found on the day after, or not at all.
        if !(shown.map { $0 < interval.end } ?? false) { return (time, day) }
      }
    }
    return nil
  }

  // MARK: Facts

  /// Nil when the row has no time yet and the fact is about it: the row's problem asks for one.
  func fact(_ fact: TextRowFact) -> String? {
    switch fact {
    case .halfAssumed:
      guard let said = clocks.first, let taken = said.taken else { return nil }
      return localized(
        "“\(said.said.span)”: morning or evening isn’t said · taken as \(clock(taken))")
    case .nightAfterDay(let named):
      let next = named.adding(days: 1).map(dayInText) ?? ""
      return localized("the night after \(dayInText(named)) · taken as \(next)")
    case .modelRead: return modelReads.isEmpty ? nil : modelReads.joined(separator: " · ")
    case .proposed: return localized("line proposed by the assistant")
    case .proposedName: return localized("your words: “\(word)”")
    case .spansOutOfOrder:
      return localized("in the text these words stand in another order")
    case .overlap(let minutes):
      return localized("⧉ Overlaps the row above by \(length(minutes)) · both will count")
    case .overlapsStored(let overlap): return addTime(.overlap(overlap))
    case .bedBeforeEnd:
      let end = above.compactMap { $0.span?.end }.max().map(clock) ?? ""
      return localized("the row above ends at \(end), after this · sleep starts at \(end)")
    case .sleepGapUnknown:
      return localized("no Sleep row: the text doesn’t say when the night began")
    case .sleepGapTooLong(let minutes):
      return localized("no Sleep row: \(length(minutes)) before this waking, more than 14 h")
    case .endAfterWake: return localized("no Sleep row: the row above ends after this waking")
    case .chained: return localized("starts when the row above ends")
    case .noAnchor:
      return localized("no clock time before it · counted as \(length(row.minutes ?? 0))")
    case .gap(let minutes): return localized("no entry · \(length(minutes))")
    case .splitsAtMidnight(let before, let after):
      guard row.kind == .sleep, let day = row.day else {
        return addTime(.splitsAtMidnight(before: before, after: after))
      }
      let next = day.adding(days: 1).map { AddTimeWords.weekday($0, zone, locale) } ?? ""
      return localized(
        "\(length(before)) on \(AddTimeWords.weekday(day, zone, locale)), \(length(after)) on \(next)"
      )
    case .derivedSleep:
      // A bedtime said is the start, unless the evening went on after it.
      return above.contains { $0.kind == .bed && $0.at == row.span?.start }
        ? localized("from bedtime to waking") : localized("from the row above to waking")
    case .nightWaking:
      return row.kind == .bed
        ? localized("back to bed · not stored") : localized("in the night · not stored")
    case .laterBed: return localized("a later bedtime · not stored")
    case .daytimeSleep: return localized("a nap · not stored")
    case .riseNotBoundary: return localized("the text also says “got up”; the waking is stored")
    case .fromHistory: return localized("line as last time")
    case .notMapped: return addTime(.notMapped)
    case .ignoredByMapping: return addTime(.ignoredByMapping)
    case .mappingLineMissing: return addTime(.mappingLineMissing)
    case .proposalUnknown, .knownNameUnknown:
      return localized("the assistant named something not on your list; it isn’t used")
    case .edited: return localized("changed by you")
    }
  }

  private func addTime(_ fact: AddTimeFact) -> String {
    guard let day = row.day ?? LocalDay(containing: now, timeZone: zone) else { return "" }
    return AddTimeWords.fact(
      fact, activity: row.activity ?? word, day: day, lines: lines, zone, locale)
  }

  // MARK: Problems

  func problem(_ problem: TextRowProblem) -> String {
    switch problem {
    case .subjectAmbiguous:
      return row.candidates.count > 2
        ? localized("Three lines fit") : localized("Two lines fit")
    case .valuesDisagree: return localized("Read two ways")
    case .noTime:
      return localized(
        "The text gives no time here. Type minutes (25) or a time (22:10–22:30).")
    case .boundaryWithoutTime:
      return row.kind == .bed
        ? localized("The text gives no time for this bedtime. Type it (22:30).")
        : localized("The text gives no time for this waking. Type it (06:40).")
    case .spanNotInText:
      return localized(
        "Some of these words aren’t in the text. Type the time, or delete the row.")
    case .valueUnread: return localized("“\(unreadWords)” can’t be read as a time. Type it.")
    case .clockNotOnDay:
      guard let skipped else { return notStorable }
      return localized(
        "There is no \(AddTimeWords.clock(skipped.time)) on \(dayInText(skipped.day)): the clock moves forward. Type another time."
      )
    case .boundaryWordUnread, .boundaryWordMismatch:
      return localized("“\(word)”: a bedtime or a waking?")
    case .endsAfterNow: return refusal(.inTheFuture)
    case .zero: return refusal(.zero)
    case .endBeforeStart:
      return backwards.map { refusal(.endBeforeStart(start: $0.start, end: $0.end)) }
        ?? notStorable
    case .overADay: return refusal(.overADay)
    case .endsAfterNextMorning: return refusal(.endsAfterNextMorning)
    case .unknownLine: return refusal(.unknownLine)
    case .nameNotStorable: return refusal(.nameNotStorable)
    case .entry, .boundary: return notStorable
    }
  }

  private var notStorable: String {
    localized("This row can’t be stored as it is. Change it, or delete it.")
  }

  private func refusal(_ refusal: AddTimeRefusal) -> String {
    AddTimeWords.refusal(
      refusal, time: typed ?? "", line: .fromActivity, now: now, zone, locale)
  }
}
