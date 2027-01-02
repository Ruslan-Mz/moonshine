import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import MoonShineMac

/// The design's two nights (`design/demo-data.md` § Log by text), read through the app's own
/// wiring from a reply made here: no model, no network, and nothing in it is the owner's.
@MainActor struct LogTextNights {
  enum Night { case rows, night }

  let world = LogTextModelTests()
  static let zone = DemoVault.calendar.timeZone
  static func at(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    LocalDay(year: 2027, month: 2, day: day)!.interval(in: zone)!.start
      .addingTimeInterval(Double(hour * 60 + minute) * 60)
  }

  static let mapping: Result<TimeLogMapping, TimeLogUnavailable> = {
    let targets: [(String, WorkbookTarget)] = [
      ("risotto", .lifeOps(.cooking)), ("ризотто", .lifeOps(.cooking)),
      ("breath counting", .line("core")), ("счёт дыхания", .line("core")),
      ("long tones", .line("violin")), ("долгие ноты", .line("violin")),
      ("quartet parts", .line("violin")), ("Italian podcast", .line("italian")),
    ]
    let mapping = try? TimeLogMapping.validated(
      from: LocalDay(year: 2026, month: 1, day: 1)!, timeZone: zone,
      rules: targets.map { TimeLogRule(activity: $0.0, target: $0.1, also: []) })
    return mapping.map { .success($0) } ?? .failure(.mappingInvalid)
  }()

  static func activity(
    _ name: String, _ start: String? = nil, _ end: String? = nil, lasts: String? = nil,
    candidates: [String] = [], known: String? = nil
  ) -> [String: Any] {
    func said(_ span: String?, _ none: Any) -> Any {
      span.map { ["span": $0, "value": none] as [String: Any] } ?? NSNull()
    }
    return [
      "kind": "activity", "name": name, "then": NSNull(), "part": NSNull(),
      "start": said(start, ""), "end": said(end, ""), "duration": said(lasts, 0),
      "candidates": candidates, "known": known ?? NSNull(),
    ]
  }
  static func boundary(_ kind: String, _ word: String, _ at: String) -> [String: Any] {
    ["kind": kind, "word": word, "at": ["span": at, "value": ""]]
  }

  static func reply(_ items: [[String: Any]], day: String?) -> Data {
    let day: Any = day.map { ["span": $0] } ?? NSNull()
    return (try? JSONSerialization.data(withJSONObject: ["items": items, "day": day])) ?? Data()
  }

  static func text(_ night: Night, russian: Bool) -> (text: String, reply: Data) {
    switch (night, russian) {
    case (.rows, false):
      (
        "February 4, phone in the drawer. From 7:20 to 20:10 I made a risotto with far too much saffron, then supper together, 35 minutes. Then the Dante episode until 22:00, and breath counting from 22:10 to 22:30. Went to bed at 22:30. The radiators ticked all night long. Woke up at 6:40, long tones for 25 minutes, and frost ferns on the kitchen window the whole time.",
        reply(
          [
            activity("risotto", "7:20", "to 20:10"),
            activity("supper together", lasts: "35 minutes", candidates: ["food", "family"]),
            activity("the Dante episode", nil, "until 22:00", known: "Italian podcast"),
            activity("breath counting", "from 22:10", "to 22:30"),
            boundary("bed", "Went to bed", "at 22:30"), boundary("wake", "Woke up", "at 6:40"),
            activity("long tones", lasts: "25 minutes"),
          ], day: "February 4")
      )
    case (.rows, true):
      (
        "4 февраля, телефон в ящике. С 7:20 до 20:10 варил ризотто, шафрана вышло с избытком, потом ужинали вместе, 35 минут. Потом выпуск про Данте до 22:00, а с 22:10 до 22:30 счёт дыхания. Лёг в 22:30. Всю ночь тикали батареи. Проснулся в 6:40, 25 минут долгие ноты, и всё это время ледяные папоротники на кухонном окне.",
        reply(
          [
            activity("ризотто", "7:20", "до 20:10"),
            activity("ужинали вместе", lasts: "35 минут", candidates: ["food", "family"]),
            activity("выпуск про Данте", nil, "до 22:00", known: "Italian podcast"),
            activity("счёт дыхания", "с 22:10", "до 22:30"),
            boundary("bed", "Лёг", "в 22:30"), boundary("wake", "Проснулся", "в 6:40"),
            activity("долгие ноты", lasts: "25 минут"),
          ], day: "4 февраля")
      )
    case (.night, _):
      (
        "February 5. From 21:10 to 22:20 quartet parts with pencil marks for every bowing. Went to bed at 22:50. Woke up at 2:40, the atlas of islands for 30 minutes, went to bed again at 3:20. Woke up at 6:55 and sat with the breath for 20 minutes.",
        reply(
          [
            activity("quartet parts", "From 21:10", "to 22:20"),
            boundary("bed", "Went to bed", "at 22:50"), boundary("wake", "Woke up", "at 2:40"),
            activity("the atlas of islands", lasts: "30 minutes"),
            boundary("bed", "went to bed", "at 3:20"), boundary("wake", "Woke up", "at 6:55"),
            activity("sat with the breath", lasts: "20 minutes", candidates: ["core"]),
          ], day: "February 5")
      )
    }
  }

  /// The app and its text, read, on the morning the design gives the night.
  func read(_ night: Night, russian: Bool = false) async throws -> (AppModel, LogTextModel) {
    let (text, reply) = Self.text(night, russian: russian)
    return try await read(
      text, reply, now: night == .rows ? Self.at(5, 9, 20) : Self.at(7, 9, 15), russian: russian)
  }

  func read(_ words: String, _ reply: Data, now: Date, russian: Bool = false) async throws
    -> (AppModel, LogTextModel)
  {
    let mapping = LogTextModelTests.Mapping(nil)
    mapping.set(Self.mapping)
    let (app, text) = try await world.loaded(
      .init(.success(reply)), mapping: mapping,
      clock: ImportClock(wall: { now }, monotonic: { .zero }))
    app.assistant.setSendsNames(true)
    if russian { await text.windowOpened(locale: Locale(identifier: "ru_RU")) }
    await world.read(text, words)
    return (app, text)
  }
}

/// What the read rows show and where the keyboard goes (LT4b-2; `log-by-text.md` § Rows).
@MainActor @Suite(.serialized) struct LogTextPageTests {
  let nights = LogTextNights()

  /// `risotto | Cooking · Life ops | 19:20–20:10 | 50 min | ○`, with the days and gaps between.
  static func lines(_ page: LogTextPage, _ locale: Locale) -> [String] {
    page.items.map { item in
      switch item {
      case .day(let day, _): LogTextWords.day(day, LogTextNights.zone, locale)
      case .gap(_, let minutes): "gap \(minutes)"
      case .row(let row):
        ([row.name, row.line, row.time, row.length]
          + [row.mark.map { $0 == .toAnswer ? "●" : "○" } ?? ""]).joined(separator: " | ")
      }
    }
  }
  static func totals(_ page: LogTextPage, _ locale: Locale) -> [String?] {
    let totals = LogTextWords.totals(page, locale)
    return [totals.rows, totals.toAnswer, totals.toLookAt]
  }
  static let english = AssistantModelTests.english
  static let russian = Locale(identifier: "ru_RU")

  @Test func theRowsAreTheDesigns() async throws {
    let (_, text) = try await nights.read(.rows)
    let page = try #require(text.page())
    #expect(
      Self.lines(page, Self.english) == [
        "Thu 4 Feb", "risotto | Cooking · Life ops | 19:20–20:10 | 50 min | ○",
        "supper together | Which line? | 20:10–20:45 | 35 min | ●",
        "Italian podcast | 🇮🇹 Italian | 20:45–22:00 | 1 h 15 min | ○", "gap 10",
        "breath counting | 🧘 Core practice | 22:10–22:30 | 20 min | ",
        "Went to bed | Thursday’s bedtime | 22:30 |  | ",
        "Sleep | from bedtime to waking | 22:30–06:40 | 8 h 10 min | ", "Fri 5 Feb",
        "Woke up | Friday’s wake | 06:40 |  | ",
        "long tones | 🎻 Violin | 06:40–07:05 | 25 min | ",
      ])
    #expect(text.current.reading?.sentencesWithoutRow == 1)
    #expect(
      LogTextWords.source(sentencesWithoutRow: 1, Self.english)
        == "Read by the assistant · api.anthropic.com · 1 sentence gave no row")
    #expect(
      Self.totals(page, Self.english) == ["8 rows · 11 h 35 min", "1 to answer", "2 to look at"])
    let rows = page.rows
    try #require(rows.count == 8)
    #expect(rows[0].underlined == [.start])
    #expect(rows[0].notes == ["“7:20”: morning or evening isn’t said · taken as 19:20"])
    #expect(rows[1].asked == .line)
    #expect(rows[1].question == "Two lines fit")
    let family = try #require(text.lines?.first { $0.key == "family" })
    #expect(
      rows[1].answers == [.line(.lifeOps(.food)), .line(.line(family.id)), .line(.unmapped)])
    #expect(rows.map(\.isChained) == [false, true, true, false, false, false, false, true])
    #expect(rows[2].underlined == [.activity])
    #expect(rows[2].notes == ["your words: “the Dante episode”"])
    #expect(rows[0].told == rows[0].notes)
    #expect(rows[2].told.contains("your words: “the Dante episode”"))
    #expect(rows.map(\.canKeepWords) == [false, false, true, false, false, false, false, false])
  }

  @Test func theRussianRowsAreTheDesigns() async throws {
    let (_, text) = try await nights.read(.rows, russian: true)
    let page = try #require(text.page())
    #expect(
      Self.lines(page, Self.russian) == [
        "чт, 4 февр.", "ризотто | Готовка · Быт и система | 19:20–20:10 | 50 мин | ○",
        "ужинали вместе | Какая линия? | 20:10–20:45 | 35 мин | ●",
        "Italian podcast | 🇮🇹 Italian | 20:45–22:00 | 1 ч 15 мин | ○", "gap 10",
        "счёт дыхания | 🧘 Core practice | 22:10–22:30 | 20 мин | ",
        "Лёг | отбой, чт | 22:30 |  | ",
        "Сон | от отбоя до пробуждения | 22:30–06:40 | 8 ч 10 мин | ", "пт, 5 февр.",
        "Проснулся | пробуждение, пт | 06:40 |  | ",
        "долгие ноты | 🎻 Violin | 06:40–07:05 | 25 мин | ",
      ])
    #expect(
      LogTextWords.source(
        sentencesWithoutRow: text.current.reading?.sentencesWithoutRow ?? 0, Self.russian)
        == "Прочитал ассистент · api.anthropic.com · 1 предложение без строки")
    #expect(
      Self.totals(page, Self.russian) == [
        "8 строк · 11 ч 35 мин", "1 ждёт ответа", "2 с допущением",
      ])
  }

  @Test func aNightWithAWakingIsTheDesigns() async throws {
    let (_, text) = try await nights.read(.night)
    let page = try #require(text.page())
    #expect(
      Self.lines(page, Self.english) == [
        "Fri 5 Feb", "quartet parts | 🎻 Violin | 21:10–22:20 | 1 h 10 min | ", "gap 30",
        "Went to bed | Friday’s bedtime | 22:50 |  | ",
        "Sleep | from bedtime to waking | 22:50–02:40 | 3 h 50 min | ", "Sat 6 Feb",
        "Woke up | in the night · not stored | 02:40 |  | ",
        "the atlas of islands | Not mapped | 02:40–03:10 | 30 min | ", "gap 10",
        "Went to bed | back to bed · not stored | 03:20 |  | ",
        "Sleep | from bedtime to waking | 03:20–06:55 | 3 h 35 min | ",
        "Woke up | Saturday’s wake | 06:55 |  | ",
        "sat with the breath | 🧘 Core practice | 06:55–07:15 | 20 min | ○",
      ])
    try #require(page.rows.count == 9)
    // The chosen Sleep row's line.
    #expect(
      page.rows[2].quiet == [
        "1 h 10 min on Fri, 2 h 40 min on Sat",
        "it follows the rows around it: change 22:50 or 02:40",
      ])
    #expect(page.rows[2].notes.isEmpty)
    #expect(page.rows[2].told.contains("1 h 10 min on Fri, 2 h 40 min on Sat"))
    #expect(page.rows[2].part == .row)
    #expect(page.first?.id == page.rows[8].id)
    #expect(page.rows[8].part == .line)
  }

  /// A bedtime after midnight stands under the new day and is still the evening's.
  @Test func aBedtimeAfterMidnightIsTheEveningsUnderTheNewDay() async throws {
    let (_, text) = try await nights.read(
      "February 4. Darning from 23:10 to 23:50. Went to bed at 0:20.",
      LogTextNights.reply(
        [
          LogTextNights.activity("Darning", "from 23:10", "to 23:50"),
          LogTextNights.boundary("bed", "Went to bed", "at 0:20"),
        ], day: "February 4"), now: LogTextNights.at(5, 9, 0))
    let page = try #require(text.page())
    #expect(
      Self.lines(page, Self.english) == [
        "Thu 4 Feb", "Darning | Not mapped | 23:10–23:50 | 40 min | ", "Fri 5 Feb", "gap 30",
        "Went to bed | Thursday’s bedtime | 00:20 |  | ",
      ])
  }

  // MARK: The way from row to row

  /// `●` first, then `○`; the whole path of the drawn night is ⌘L, ⌘V, ⇧⌘↩, ↩, ⌘↩.
  @Test func theKeyboardGoesFromAnswersToLooks() async throws {
    let (_, text) = try await nights.read(.rows)
    var page = try #require(text.page())
    let ids = page.rows.map(\.id)
    try #require(ids.count == 8)
    #expect(page.first?.id == ids[1])
    #expect(page.first?.part == .answers)
    #expect(page.marked(1, from: ids[1])?.id == ids[2])
    #expect(page.marked(1, from: ids[2])?.id == ids[0])
    #expect(page.marked(-1, from: ids[1])?.id == ids[0])
    #expect(page.marked(-1, from: ids[4])?.id == ids[2])
    #expect(page.row(1, from: ids[3])?.id == ids[4])
    #expect(page.row(-1, from: ids[0])?.id == nil)
    #expect(page.row(1, from: nil)?.id == ids[0])
    #expect(page.row(1, from: ids[7])?.id == nil)
    // A row that still asks keeps the keyboard.
    #expect(page.afterAnswer(ids[1])?.id == ids[1])
    text.answer(ids[1], .line(.lifeOps(.food)))
    page = try #require(text.page())
    #expect(page.rows.map(\.id) == ids)
    #expect(page.rows[1].line == "Food · Life ops")
    #expect(page.rows[1].mark == nil)
    #expect(page.rows[1].notes == ["changed by you"])
    #expect(page.toAnswer == 0)
    #expect(page.afterAnswer(ids[1])?.id == ids[2])
    #expect(page.first?.id == ids[0])
    #expect(await text.confirm(undoManager: nil))
    #expect(await nights.world.dictated().count == 7)
  }

  /// Every `●` comes before any `○`, wherever they stand (PR #148 round 1).
  @Test func anAnswerGoesToTheNextQuestionPastALook() async throws {
    let (_, text) = try await nights.read(
      "February 4. Porridge from 18:00 to 18:30. The Boccaccio chapter from 19:00 to 19:40. Knitting from 20:20 to 20:40.",
      LogTextNights.reply(
        [
          LogTextNights.activity(
            "Porridge", "from 18:00", "to 18:30", candidates: ["food", "family"]),
          LogTextNights.activity(
            "The Boccaccio chapter", "from 19:00", "to 19:40", known: "Italian podcast"),
          LogTextNights.activity(
            "Knitting", "from 20:20", "to 20:40", candidates: ["food", "family"]),
        ], day: "February 4"), now: LogTextNights.at(5, 9, 0))
    let ids = try #require(text.page()).rows.map(\.id)
    try #require(text.page()?.rows.map(\.mark) == [.toAnswer, .toLookAt, .toAnswer])
    text.answer(ids[0], .line(.lifeOps(.cooking)))
    #expect(text.page()?.afterAnswer(ids[0])?.id == ids[2])
  }

  /// One day can come twice, and every item still has an id of its own (PR #148 round 1).
  @Test func everyItemHasItsOwnID() async throws {
    let (_, text) = try await nights.read(
      "February 4. Darning from 23:10 to 23:50. Humming from 0:10 to 0:40. Then tidying.",
      LogTextNights.reply(
        [
          LogTextNights.activity("Darning", "from 23:10", "to 23:50"),
          LogTextNights.activity("Humming", "from 0:10", "to 0:40"),
          LogTextNights.activity("tidying"),
        ], day: "February 4"), now: LogTextNights.at(5, 9, 0))
    let items = try #require(text.page()).items
    let days = items.compactMap { if case .day(let day, _) = $0 { day.description } else { nil } }
    #expect(days.count > Set(days).count)
    #expect(Set(items.map(\.id)).count == items.count)
  }

  /// The dotted underline stands under the value named, and no more (PR #148 round 1).
  @Test func theUnderlineStandsUnderTheValue() async throws {
    let (_, text) = try await nights.read(.rows)
    let rows = try #require(text.page()).rows
    #expect(rows[0].dotted(.time) == .init(before: "", text: "19:20", after: "–20:10"))
    #expect(rows[0].dotted(.line) == nil)
    #expect(rows[2].dotted(.activity) == .init(before: "", text: "Italian podcast", after: ""))
    let (_, night) = try await nights.read(.night)
    let breath = try #require(night.page()?.rows.last)
    #expect(breath.dotted(.line) == .init(before: "🧘 ", text: "Core practice", after: ""))
    // A bedtime has one time, all of it assumed.
    let (_, bed) = try await nights.read(
      "Went to bed at 10:30.",
      LogTextNights.reply([LogTextNights.boundary("bed", "Went to bed", "at 10:30")], day: nil),
      now: LogTextNights.at(5, 9, 0))
    let row = try #require(bed.page()?.rows.first)
    #expect(row.underlined == [.start])
    #expect(row.dotted(.time) == .init(before: "", text: row.time, after: ""))
  }

  /// `Keep your words` is a stop after the time, in the rows that have it only (PR #148 round 1).
  @Test func keepYourWordsIsAStopAfterTheTime() async throws {
    let (_, text) = try await nights.read(.rows)
    let page = try #require(text.page())
    try #require(page.rows.count == 8)
    #expect(page.rows[1].parts == [.answers, .line, .time])
    #expect(page.rows[2].parts == [.line, .time, .words])
    #expect(page.rows[2].part == .time)
    let words = LogTextFocus(row: page.rows[2].id, part: .words)
    #expect(page.tab(1, from: words) == LogTextFocus(row: page.rows[3].id, part: .line))
    #expect(page.tab(-1, from: words) == LogTextFocus(row: page.rows[2].id, part: .time))
    // ↑ ↓ from it: the next row has none.
    #expect(page.rows[2].part(from: .words) == .words)
    #expect(page.rows[3].part(from: .words) == page.rows[3].part)
    text.correct { $0.keepWords(words.row) }
    #expect(text.page()?.rows[2].parts == [.line, .time])
  }

  @Test func withNothingMarkedNoRowIsChosen() async throws {
    let (_, text) = try await nights.read(
      "Darning from 19:10 to 19:40.",
      LogTextNights.reply(
        [LogTextNights.activity("Darning", "from 19:10", "to 19:40")], day: nil),
      now: LogTextNights.at(5, 9, 0))
    let page = try #require(text.page())
    let row = try #require(page.rows.first)
    #expect(page.rows.count == 1)
    #expect(page.first?.id == nil)
    #expect(page.marked(1, from: nil)?.id == nil)
    #expect(page.afterAnswer(row.id)?.id == nil)
  }

  @Test func theOtherQuestionsHaveTheirAnswers() async throws {
    var odd = LogTextNights.activity("darning", "from 19:10", "to 20:05")
    odd["end"] = ["span": "to 20:05", "value": "20:15"]
    let (_, text) = try await nights.read(
      "darning from 19:10 to 20:05, conked out at 23:30",
      LogTextNights.reply(
        [odd, LogTextNights.boundary("bed", "conked out", "at 23:30")], day: nil),
      now: LogTextNights.at(5, 9, 0))
    var page = try #require(text.page())
    try #require(page.rows.count == 2)
    let (five, fifteen) = (
      LogTextAnswer.value(.end, .clock(try #require(ClockTime(hour: 20, minute: 5)))),
      LogTextAnswer.value(.end, .clock(try #require(ClockTime(hour: 20, minute: 15))))
    )
    #expect(page.rows[0].time == "Which time?")
    #expect(page.rows[0].asked == .time)
    #expect(page.rows[0].answers == [five, fifteen])
    #expect(LogTextWords.answer(fifteen, lines: [], Self.english) == "20:15")
    #expect(page.rows[1].asked == .activity)
    #expect(page.rows[1].name == "Conked out")
    #expect(page.rows[1].answers == [.boundary(.bed), .boundary(.wake)])
    #expect(
      page.rows[1].answers.map { LogTextWords.answer($0, lines: [], Self.english) }
        == ["Bedtime", "Waking"])
    text.answer(page.rows[0].id, fifteen)
    page = try #require(text.page())
    #expect(page.rows[0].time == "19:10–20:15")
    #expect(page.afterAnswer(page.rows[0].id)?.id == page.rows[1].id)
    text.answer(page.rows[1].id, .boundary(.bed))
    page = try #require(text.page())
    #expect(page.toAnswer == 0)
    #expect(page.rows[1].line == "Thursday’s bedtime")
  }

  // MARK: The fields

  /// A line he types: nothing is stored beside a text that names none, and it says so once the
  /// keyboard has left the field, or ⌘↩ was refused.
  @Test func aLineThatNamesNoneStoresNothing() async throws {
    let (_, text) = try await nights.read(.rows)
    let ids = try #require(text.page()).rows.map(\.id)
    try #require(ids.count == 8)
    text.answer(ids[1], .line(.lifeOps(.food)))
    text.typeLine(ids[3], "Basket weaving")
    var row = try #require(text.page(typing: ids[3])?[ids[3]])
    #expect(row.mark == .toAnswer)
    #expect(row.question == nil)
    row = try #require(text.page()?[ids[3]])
    #expect(row.asked == .line)
    #expect(row.line == "Basket weaving")
    #expect(
      row.question
        == "No line or Life ops category is called “Basket weaving”. Choose one, or leave Not mapped."
    )
    #expect(row.part == .line)
    text.leaveLine(ids[3])
    #expect(text.page()?[ids[3]]?.line == "Basket weaving")
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .toAnswer(1))
    #expect(await nights.world.dictated().isEmpty)
    #expect(text.page(typing: ids[3])?[ids[3]]?.question != nil)
    // Typed on, it names one: his pick at once.
    text.typeLine(ids[3], "violin")
    #expect(text.footer == nil)
    #expect(text.page()?[ids[3]]?.line == "🎻 Violin")
    #expect(text.current.lineTexts[ids[3]] == "violin")
    text.leaveLine(ids[3])
    #expect(text.current.lineTexts.isEmpty)
    // Emptied and left, the line that stands is shown again.
    text.typeLine(ids[3], "")
    #expect(text.page()?[ids[3]]?.mark == nil)
    text.leaveLine(ids[3])
    #expect(text.page()?[ids[3]]?.line == "🎻 Violin")
    #expect(await text.confirm(undoManager: nil))
  }

  /// A line spelled in passing is no pick: cleared, the field leaves the line that stood there
  /// (PR #148 round 1).
  @Test func aLineSpelledInPassingIsNoPick() async throws {
    let (_, text) = try await nights.read(.rows)
    let id = try #require(text.page()).rows[3].id
    text.typeLine(id, "Food")
    #expect(text.page()?[id]?.line == "Food · Life ops")
    text.typeLine(id, "Food court")
    #expect(text.page()?[id]?.mark == .toAnswer)
    text.typeLine(id, "")
    text.leaveLine(id)
    #expect(text.page()?[id]?.line == "🧘 Core practice")
    #expect(text.page()?[id]?.notes == [])
  }

  /// A line that is there only later is his pick from then on, and the row never goes back to the
  /// line it had without a word (PR #148 round 1). Here the names change with the language.
  @Test func aLineNamedLaterIsHisPick() async throws {
    let (_, text) = try await nights.read(.rows)
    let id = try #require(text.page()).rows[3].id
    text.typeLine(id, "Готовка")
    text.leaveLine(id)
    #expect(text.page()?[id]?.mark == .toAnswer)
    await text.windowOpened(locale: Self.russian)
    #expect(text.page()?[id]?.mark == nil)
    #expect(text.page()?[id]?.line == "Готовка · Быт и система")
    text.leaveLine(id)
    #expect(text.page()?[id]?.line == "Готовка · Быт и система")
  }

  /// `Undo the earlier list` gives the rows new ids, and what stands typed goes with them (PR #148
  /// round 1).
  @Test func aTypedLineOutlivesTheEarlierList() async throws {
    let (_, text) = try await nights.read(.night)
    nights.world.store.failRun(.afterWriting)
    #expect(!(await text.confirm(undoManager: nil)))
    nights.world.store.failRun(nil)
    let ids = try #require(text.page()).rows.map(\.id)
    text.correct { $0.edit(ids[0], time: "21:10-22:00") }
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .earlierListStored)
    text.typeLine(ids[0], "Basket weaving")
    await text.undoEarlier()
    let row = try #require(text.page()?.rows.first)
    #expect(row.id != ids[0])
    #expect(row.line == "Basket weaving")
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .toAnswer(1))
  }

  /// A deleted row's text blocks nothing, and an answer replaces the text typed before it.
  @Test func aTypedLineGoesWithItsRowOrItsAnswer() async throws {
    let (_, text) = try await nights.read(.rows)
    let ids = try #require(text.page()).rows.map(\.id)
    try #require(ids.count == 8)
    text.typeLine(ids[1], "Basket weaving")
    #expect(text.page()?[ids[1]]?.answers == [])
    text.answer(ids[1], .line(.lifeOps(.food)))
    #expect(text.page()?[ids[1]]?.line == "Food · Life ops")
    text.typeLine(ids[3], "Basket weaving")
    text.correct { $0.delete(ids[3]) }
    #expect(text.page()?.toAnswer == 0)
    #expect(await text.confirm(undoManager: nil))
  }

  /// A time half typed is not judged while he types it; one the text gave none for asks at once.
  @Test func aTimeIsJudgedWhenItIsLeft() async throws {
    let (_, text) = try await nights.read(
      "Darning. Went to bed at 23:10.",
      LogTextNights.reply(
        [
          LogTextNights.activity("Darning"),
          LogTextNights.boundary("bed", "Went to bed", "at 23:10"),
        ], day: nil), now: LogTextNights.at(5, 9, 0))
    let ids = try #require(text.page()).rows.map(\.id)
    try #require(ids.count == 2)
    #expect(
      text.page(typing: ids[0])?[ids[0]]?.question?.hasPrefix("The text gives no time") == true)
    #expect(text.page()?[ids[0]]?.part == .time)
    text.correct { $0.edit(ids[0], time: "20:1") }
    #expect(text.page(typing: ids[0])?[ids[0]]?.question == nil)
    #expect(text.page(typing: ids[0])?[ids[0]]?.typed == "20:1")
    #expect(text.page()?[ids[0]]?.question != nil)
    text.correct { $0.edit(ids[0], time: "20:10-20:40") }
    #expect(text.page()?[ids[0]]?.time == "20:10–20:40")
    // An emptied bedtime asks for one, and quotes no empty words.
    text.correct { $0.edit(ids[1], time: "") }
    #expect(
      text.page()?[ids[1]]?.question
        == "The text gives no time for this bedtime. Type it (22:30).")
  }

  /// Tab meets every field in order, the answers first, and ends at the last one.
  @Test func tabMeetsEveryField() async throws {
    let (_, text) = try await nights.read(.rows)
    let page = try #require(text.page())
    var met: [LogTextFocus.Part] = []
    var focus: LogTextFocus? = LogTextFocus(row: page.rows[0].id, part: .line)
    while let one = focus {
      met.append(one.part)
      focus = page.tab(1, from: one)
    }
    #expect(
      met == [
        .line, .time, .answers, .line, .time, .line, .time, .words, .line, .time, .time, .row,
        .time, .line, .time,
      ])
    let second = LogTextFocus(row: page.rows[1].id, part: .answers)
    #expect(page.tab(-1, from: second) == LogTextFocus(row: page.rows[0].id, part: .time))
  }

  /// Minutes alone stand once, in the Time column, and the field takes them as a number.
  @Test func minutesAloneStandInTheTimeColumn() async throws {
    let (_, text) = try await nights.read(
      "Darning for 25 minutes.",
      LogTextNights.reply([LogTextNights.activity("Darning", lasts: "25 minutes")], day: nil),
      now: LogTextNights.at(5, 9, 0))
    let row = try #require(text.page()?.rows.first)
    #expect([row.time, row.length, row.typed] == ["25 min", "", "25"])
    #expect(row.quiet.first == "no clock time before it · counted as 25 min")
    #expect(row.part(from: .line) == .line)
    #expect(text.page()?.minutes == 25)
  }
}
