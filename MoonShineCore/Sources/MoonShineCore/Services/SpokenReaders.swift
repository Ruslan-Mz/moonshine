import Foundation

/// A clock time as code read it from the owner's words.
public struct SpokenClock: Hashable, Sendable, Redacted {
  public let time: ClockTime
  /// An hour 1–12 said with no marker and no leading zero, or any time only the model read: the
  /// half of the day is open.
  public let twelveHour: Bool

  public init(_ time: ClockTime, twelveHour: Bool = false) {
    self.time = time
    self.twelveHour = twelveHour
  }

  /// Both halves when open, morning first; else the time.
  public var halves: [ClockTime] {
    guard twelveHour else { return [time] }
    let hour = time.hour % 12
    return [hour, hour + 12].compactMap { ClockTime(hour: $0, minute: time.minute) }
  }

  /// The half a part of the day gives; nil when it gives none or two. A time said in full keeps
  /// its own (A6).
  public func settled(by part: DayPart) -> ClockTime? {
    guard twelveHour else { return time }
    let fitting = halves.filter { part.hours.contains($0.hour) }
    return fitting.count == 1 ? fitting[0] : nil
  }
}

public enum DayPart: Hashable, Sendable {
  case morning, afternoon, evening, night

  fileprivate var hours: Set<Int> {
    switch self {
    case .morning: Set(4...11)
    case .afternoon: Set(12...17)
    case .evening: Set(17...23)
    case .night: Set(21...23).union(0...5)
    }
  }
}

/// The boundary a wake or bed item's word says (owner, PR #117 round 1).
public enum SpokenBoundary: Hashable, Sendable {
  case wake, bed
}

/// A day the text names, before it is read against today.
public enum DayRef: Hashable, Sendable, Redacted {
  /// 0 today, −1 yesterday, −2 the day before.
  case relative(Int)
  case date(month: Int, day: Int, year: Int?)
  /// 0 Monday … 6 Sunday (WD).
  case weekday(Int)

  /// The day; a date with no year in the latest year it exists and is not after `today` (owner,
  /// 2026-12-22), a weekday the latest such day not after `today` (WD). Nil for no such day.
  public func day(today: LocalDay) -> LocalDay? {
    switch self {
    case .weekday(let weekday):
      // Counted on the labels from a Monday, 2024-01-01, with a remainder that is never negative.
      guard (0...6).contains(weekday), let monday = LocalDay(year: 2024, month: 1, day: 1) else {
        return nil
      }
      let today7 = (monday.days(to: today) % 7 + 7) % 7
      return today.adding(days: -((today7 - weekday + 7) % 7))
    case .relative(let days): return today.adding(days: days)
    case .date(let month, let day, let year?): return LocalDay(year: year, month: month, day: day)
    case .date(let month, let day, nil):
      // Four years back reaches the 29th of February.
      return (0...4).lazy.compactMap { LocalDay(year: today.year - $0, month: month, day: day) }
        .first { $0 <= today }
    }
  }
}

/// A value read from its span by code and by the model (spec Q19, Q20).
public enum ReadValue<Value: Hashable & Sendable>: Hashable, Sendable, Redacted {
  case agreed(Value)
  /// The model gave no value.
  case code(Value)
  /// Code's table does not read the span: shown as read by the model only (Q19).
  case modelOnly(Value)
  /// Blocking: the owner picks (Q20).
  case disagree(code: Value, model: Value)
  /// Blocking: nothing read it, or the model's value was out of range (A9).
  case unread

  public var value: Value? {
    switch self {
    case .agreed(let value), .code(let value), .modelOnly(let value): value
    case .disagree, .unread: nil
    }
  }

  static func combine(
    code: Value?, model: ModelValue<Value>, agree: (Value, Value) -> Bool = (==)
  ) -> ReadValue {
    switch (code, model) {
    case (_, .outOfRange), (nil, .none): .unread
    case (nil, .value(let model)): .modelOnly(model)
    case (let code?, .none): .code(code)
    case (let code?, .value(let model)):
      agree(code, model) ? .agreed(code) : .disagree(code: code, model: model)
    }
  }
}

/// Code's readers for spoken times, lengths, parts of the day and days: a fixed table, RU and EN
/// (spec Q19). Words outside the table are not guessed at.
public enum SpokenReaders {
  /// One time in the span: `20:40`, `21.25`, `06:30`, or an hour after `в`, `с`, `до`, `at`,
  /// `from`, … or before a marker (`утра`, `вечера`, `pm`, …); or `полночь`, `noon`, …, which are
  /// said exactly and never open (owner, PR #117 round 1). Other words are the span's verb.
  public static func clock(_ span: String) -> SpokenClock? {
    let tokens = Token.split(span)
    let numbers = tokens.indices.filter { tokens[$0].isNumber }
    if numbers.isEmpty {
      let named = tokens.compactMap { namedTimes[$0.text] }
      return named.count == 1 ? SpokenClock(named[0]) : nil
    }
    guard numbers.count == 1, let index = numbers.first else { return nil }
    let token = tokens[index].text
    let pieces = token.split(separator: ":", omittingEmptySubsequences: false)
      .flatMap { $0.split(separator: ".", omittingEmptySubsequences: false) }
    guard (1...2).contains(pieces.count), (1...2).contains(pieces[0].count),
      pieces.count == 1 || pieces[1].count == 2,
      let said = Int(pieces[0]), let minute = pieces.count == 2 ? Int(pieces[1]) : 0
    else { return nil }
    // «в 9 часов вечера», "at 9 o'clock pm": an hour word may stand before the marker (PR #117
    // round 1).
    let next = tokens.dropFirst(index + 1).first { !hourWords.contains($0.text) }?.text
    let marker = next.flatMap { markers[$0] }
    let before = tokens[..<index].last?.text
    guard pieces.count == 2 || marker != nil || before.map(prepositions.contains) == true else {
      return nil
    }
    guard let marker else {
      let open = (1...12).contains(said) && !token.hasPrefix("0")
      return ClockTime(hour: said, minute: minute).map { SpokenClock($0, twelveHour: open) }
    }
    guard let hour = marker.hour(said) else { return nil }
    return ClockTime(hour: hour, minute: minute).map { SpokenClock($0) }
  }

  /// `8 минут`, `1 час 20 минут`, `1h20`, `полчаса`, `twenty five minutes`: 1 to 1440, else nil.
  public static func minutes(_ span: String) -> Int? {
    var words = Token.split(span).map(\.text).filter { !fillers.contains($0) }
    for (phrase, minutes) in phrases where words == phrase { return minutes }
    var total = 0
    var pending: Int?
    var lastUnit: Int?
    while let word = words.first {
      words.removeFirst()
      if let unit = units[word] {
        // `час` with no number is one hour, said first and in the singular only: «часа два» is
        // "about two hours", not 62 minutes (PR #117 round 1).
        guard pending != nil || (["час", "hour"].contains(word) && lastUnit == nil) else {
          return nil
        }
        total += (pending ?? 1) * unit
        pending = nil
        lastUnit = unit
      } else if let value = number(word) {
        guard let current = pending else {
          pending = value
          continue
        }
        // "двадцать пять": tens, then ones.
        guard current % 10 == 0, current >= 20, value < 10 else { return nil }
        pending = current + value
      } else {
        return nil
      }
    }
    // `1h20`: minutes after hours need no unit.
    if let pending {
      guard lastUnit == 60, pending < 60 else { return nil }
      total += pending
    }
    return (1...1440).contains(total) ? total : nil
  }

  /// One part of the day among the span's words.
  public static func part(_ span: String) -> DayPart? {
    let found = Set(Token.split(span).compactMap { parts[$0.text] })
    return found.count == 1 ? found.first : nil
  }

  /// A part of the day with no other word but `in`, `the` or `at`, which is no day (WD). `tonight`
  /// says today's evening, so it is none.
  public static func partOnly(_ span: String) -> DayPart? {
    let words = Token.split(span).map(\.text).filter { !["in", "the", "at"].contains($0) }
    guard words.count == 1, words[0] != "tonight" else { return nil }
    return parts[words[0]]
  }

  /// `вчера`, `yesterday`, `22 декабря`, `22.12.2026`, `2026-12-22`, `December 22, 2026` (owner,
  /// 2026-12-22); a weekday alone, `в четверг`, `Thu` (WD).
  public static func day(_ span: String) -> DayRef? {
    let trimmed = span.trimmingCharacters(in: .whitespacesAndNewlines)
    let iso = trimmed.split(separator: "-", omittingEmptySubsequences: false)
    if iso.count == 3, iso[0].count == 4, let y = Int(iso[0]), let m = Int(iso[1]),
      let d = Int(iso[2])
    {
      return date(m, d, y)
    }
    let words = Token.split(trimmed).map(\.text).filter { !dayFillers.contains($0) }
    if let days = relative[words.joined(separator: " ")] { return .relative(days) }
    // Any other word beside a weekday changes it, so the guard below refuses it (WD).
    if words.count == 1, let weekday = weekdays[words[0]] { return .weekday(weekday) }
    let numbers = words.filter { $0.first?.isNumber == true }
    let months = words.compactMap { monthNames[$0] }
    guard numbers.count + months.count == words.count else { return nil }
    if months.isEmpty, numbers.count == 1 {
      let parts = numbers[0].split(separator: ".").map { Int($0) }
      guard (2...3).contains(parts.count), parts.allSatisfy({ $0 != nil }) else { return nil }
      if parts.count == 3, numbers[0].split(separator: ".")[2].count != 4 { return nil }
      return date(parts[1]!, parts[0]!, parts.count == 3 ? parts[2] : nil)
    }
    guard months.count == 1, (1...2).contains(numbers.count),
      let day = Int(numbers[0]), numbers[0].count <= 2
    else { return nil }
    guard numbers.count == 1 || numbers[1].count == 4, let year = Int(numbers.last!) else {
      return nil
    }
    return date(months[0], day, numbers.count == 2 ? year : nil)
  }

  private static func date(_ month: Int, _ day: Int, _ year: Int?) -> DayRef? {
    // Any leap year tells whether the day can exist at all.
    guard LocalDay(year: year ?? 2024, month: month, day: day) != nil else { return nil }
    return .date(month: month, day: day, year: year)
  }

  /// The boundary a word says: a fixed table, RU and EN (owner, PR #117 round 1). Nil for any
  /// other word, which blocks its row.
  public static func boundary(_ span: String) -> SpokenBoundary? {
    boundaryWords[Token.split(span).map(\.text).joined(separator: " ")]
  }

  /// A wake word that says getting up, not waking: beside «проснулся» it is no second boundary
  /// (owner, PR #117 round 1).
  public static func isRise(_ span: String) -> Bool {
    riseWords.contains(Token.split(span).map(\.text).joined(separator: " "))
  }

  /// A twelve-hour reading agrees with either half of the model's; the model never picks it. A
  /// time only the model read is open whatever its hour: «около восьми» read as 20:00 or 08:00 is
  /// 8 with both halves (owner, PR #117 round 1; spec LT1a).
  public static func read(_ spoken: Spoken<ClockTime>) -> ReadValue<SpokenClock> {
    let code = clock(spoken.span)
    switch spoken.model {
    case .value(let time) where code == nil:
      let hour = time.hour % 12 == 0 ? 12 : time.hour % 12
      return ClockTime(hour: hour, minute: time.minute)
        .map { .modelOnly(SpokenClock($0, twelveHour: true)) } ?? .unread
    case .value(let time):
      return .combine(code: code, model: .value(SpokenClock(time))) { code, model in
        code.halves.contains(model.time)
      }
    case .none: return .combine(code: code, model: .none)
    case .outOfRange: return .unread
    }
  }

  public static func read(_ spoken: Spoken<Int>) -> ReadValue<Int> {
    .combine(code: minutes(spoken.span), model: spoken.model)
  }

  /// A day code cannot read is unread, whatever the model says (owner, 2026-12-22).
  public static func read(_ spoken: Spoken<LocalDay>, today: LocalDay) -> ReadValue<LocalDay> {
    guard let code = day(spoken.span)?.day(today: today) else { return .unread }
    return .combine(code: code, model: spoken.model)
  }

  // MARK: The table

  private enum Marker {
    case am, pm, afternoon, night, noon, midnight

    func hour(_ said: Int) -> Int? {
      switch (self, said) {
      case (.noon, 12): 12
      case (.am, 12), (.night, 12), (.midnight, 12): 0
      case (.am, 1...11), (.night, 1...5): said
      case (.pm, 12), (.afternoon, 12): 12
      case (.pm, 1...11), (.afternoon, 1...5), (.night, 9...11): said + 12
      case (.pm, 13...23): said
      default: nil
      }
    }
  }

  private static let markers: [String: Marker] = [
    "am": .am, "утра": .am, "pm": .pm, "вечера": .pm, "дня": .afternoon, "ночи": .night,
    "noon": .noon, "midnight": .midnight,
  ]
  /// Said exactly; `полуночи` and `полудня` are their forms after `до`, `около` and `с`.
  private static let namedTimes: [String: ClockTime] = [
    "полночь": ClockTime(hour: 0, minute: 0)!, "полуночи": ClockTime(hour: 0, minute: 0)!,
    "midnight": ClockTime(hour: 0, minute: 0)!, "полдень": ClockTime(hour: 12, minute: 0)!,
    "полудня": ClockTime(hour: 12, minute: 0)!, "noon": ClockTime(hour: 12, minute: 0)!,
  ]
  /// `ё` reads as `е`, as everywhere in the table.
  private static let boundaryWords: [String: SpokenBoundary] = [
    "проснулся": .wake, "проснулась": .wake, "подъем": .wake, "встал": .wake, "встала": .wake,
    "woke up": .wake, "woke": .wake, "got up": .wake, "лег": .bed, "легла": .bed,
    "лег спать": .bed, "заснул": .bed, "заснула": .bed, "уснул": .bed, "уснула": .bed,
    "отбой": .bed, "went to bed": .bed, "fell asleep": .bed,
  ]
  private static let riseWords: Set<String> = ["встал", "встала", "подъем", "got up"]
  private static let hourWords: Set<String> = ["час", "часа", "часов", "ч", "o", "clock"]
  private static let prepositions: Set<String> = [
    "в", "во", "с", "со", "до", "к", "около", "at", "from", "to", "until", "till", "by", "since",
  ]
  private static let units: [String: Int] = [
    "минута": 1, "минуты": 1, "минут": 1, "минуту": 1, "мин": 1, "м": 1, "min": 1, "mins": 1,
    "minute": 1, "minutes": 1, "m": 1, "час": 60, "часа": 60, "часов": 60, "ч": 60, "h": 60,
    "hour": 60, "hours": 60, "hr": 60, "hrs": 60,
  ]
  private static let numberWords: [String: Int] = [
    "один": 1, "одна": 1, "одну": 1, "два": 2, "две": 2, "три": 3, "четыре": 4, "пять": 5,
    "шесть": 6, "семь": 7, "восемь": 8, "девять": 9, "десять": 10, "одиннадцать": 11,
    "двенадцать": 12, "двадцать": 20, "тридцать": 30, "сорок": 40, "пятьдесят": 50, "one": 1,
    "a": 1, "an": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
    "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "twenty": 20, "thirty": 30, "forty": 40,
    "fifty": 50,
  ]
  private static let phrases: [([String], Int)] = [
    (["полчаса"], 30), (["полтора", "часа"], 90), (["четверть", "часа"], 15),
    (["half", "an", "hour"], 30), (["an", "hour", "and", "a", "half"], 90),
    (["a", "quarter", "of", "an", "hour"], 15), (["quarter", "of", "an", "hour"], 15),
  ]
  private static let fillers: Set<String> = ["на", "for"]
  private static let parts: [String: DayPart] = [
    "утром": .morning, "morning": .morning, "днем": .afternoon, "afternoon": .afternoon,
    "вечером": .evening, "evening": .evening, "tonight": .evening, "ночью": .night,
    "night": .night,
    // The markers' own words, as a part span may give them (PR #117 round 1).
    "утра": .morning, "дня": .afternoon, "вечера": .evening, "ночи": .night,
  ]
  private static let relative: [String: Int] = [
    "сегодня": 0, "today": 0, "вчера": -1, "yesterday": -1, "позавчера": -2,
    "day before yesterday": -2,
  ]
  /// Words around a day that say nothing more about it.
  private static let dayFillers: Set<String> = [
    "on", "the", "of", "in", "at", "в", "во", "утром", "днем", "вечером", "ночью", "morning",
    "afternoon", "evening", "night",
  ]
  /// The nominative and accusative and the short forms, 0 Monday (WD); a range or a habit
  /// («со вторника», «по четвергам», `Fridays`) is no day.
  private static let weekdays: [String: Int] = {
    let forms = [
      ["понедельник", "пн", "monday", "mon"], ["вторник", "вт", "tuesday", "tue", "tues"],
      ["среда", "среду", "ср", "wednesday", "wed"],
      ["четверг", "чт", "thursday", "thu", "thur", "thurs"],
      ["пятница", "пятницу", "пт", "friday", "fri"],
      ["суббота", "субботу", "сб", "saturday", "sat"],
      ["воскресенье", "вс", "sunday", "sun"],
    ]
    var names: [String: Int] = [:]
    for (index, day) in forms.enumerated() {
      for name in day { names[name] = index }
    }
    return names
  }()
  private static let monthNames: [String: Int] = {
    let ru = [
      ["январь", "января"], ["февраль", "февраля"], ["март", "марта"], ["апрель", "апреля"],
      ["май", "мая"], ["июнь", "июня"], ["июль", "июля"], ["август", "августа"],
      ["сентябрь", "сентября"], ["октябрь", "октября"], ["ноябрь", "ноября"],
      ["декабрь", "декабря"],
    ]
    let en = [
      ["january", "jan"], ["february", "feb"], ["march", "mar"], ["april", "apr"], ["may"],
      ["june", "jun"], ["july", "jul"], ["august", "aug"], ["september", "sep", "sept"],
      ["october", "oct"], ["november", "nov"], ["december", "dec"],
    ]
    var names: [String: Int] = [:]
    for (index, forms) in zip(ru.indices, zip(ru, en)) {
      for name in forms.0 + forms.1 { names[name] = index + 1 }
    }
    return names
  }()

  private static func number(_ word: String) -> Int? {
    if let value = numberWords[word] { return value }
    guard (1...4).contains(word.count), word.allSatisfy({ $0.isASCII && $0.isNumber }) else {
      return nil
    }
    return Int(word)
  }

  /// Lower-cased words and numbers; `ё` as `е`; `a.m.` as `am`. A number keeps its `:` and `.`.
  private struct Token {
    let text: String
    let isNumber: Bool

    static func split(_ span: String) -> [Token] {
      let text = span.lowercased().replacingOccurrences(of: "ё", with: "е")
        .replacingOccurrences(of: "a.m.", with: "am").replacingOccurrences(of: "p.m.", with: "pm")
      var tokens: [Token] = []
      var current = ""
      var number = false
      func flush() {
        let word = number ? String(current.reversed().drop { $0 == "." }.reversed()) : current
        if !word.isEmpty { tokens.append(Token(text: word, isNumber: number)) }
        current = ""
      }
      for character in text {
        let digit = character.isASCII && character.isNumber
        if digit || (number && !current.isEmpty && (character == ":" || character == ".")) {
          if !number { flush() }
          number = true
          current.append(character)
        } else if character.isLetter {
          if number { flush() }
          number = false
          current.append(character)
        } else {
          flush()
          number = false
        }
      }
      flush()
      return tokens
    }
  }
}
