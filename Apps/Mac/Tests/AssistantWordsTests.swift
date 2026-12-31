import AIAdapter
import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// Settings → Assistant's sentences in both languages (`design/copy.md` § Settings: tabs and the
/// Assistant), read from the String Catalog. The dates are invented.
@MainActor struct AssistantWordsTests {
  static let english = AssistantWords(locale: Locale(identifier: "en_GB"), zone: .gmt)
  static let russian = AssistantWords(locale: Locale(identifier: "ru_RU"), zone: .gmt)
  /// 14 March 2027, 08:05 GMT.
  static let day = Date(timeIntervalSince1970: 1_805_011_500)

  @Test func theAnswerLine() {
    #expect(Self.english.answer(.ready) == "Ready · a text is read when you press Read")
    #expect(
      Self.russian.answer(.ready) == "Готово · текст читается, когда вы нажимаете «Прочитать»")
    #expect(Self.english.answer(.toSetUp([.key])) == "One thing to set up · a key")
    #expect(
      Self.english.answer(.toSetUp([.consent, .key])) == "Two things to set up · consent and a key")
    #expect(
      Self.russian.answer(.toSetUp([.consent, .key])) == "Осталось настроить · согласие и ключ")
    #expect(
      Self.russian.answer(.toSetUp([.consent, .key, .model]))
        == "Осталось настроить · согласие, ключ и модель")
    #expect(
      Self.english.answer(.toSetUp([.consent, .key, .model])).hasPrefix("Three things to set up"))
    #expect(
      Self.russian.answer(.stopped([.mapping, .lines]))
        == "Сейчас ничего не отправляется · файл соответствий aTimeLogger не читается и линии не прочитаны"
    )
  }

  /// A refused key and a model that is not offered do not stop a Read, so the line speaks of the
  /// last text; "nothing is sent" leads beside a stop that does (owner, 2026-12-31).
  @Test func nothingIsSentIsSaidOnlyOfWhatStopsARead() {
    for (stops, english, russian) in [
      (
        [.keyRefused], "The last text wasn’t read · the key isn’t accepted",
        "Последний текст не прочитан · ключ не принят"
      ),
      (
        [.modelNotOffered], "The last text wasn’t read · the model isn’t offered",
        "Последний текст не прочитан · такой модели там нет"
      ),
      (
        [.keyRefused, .modelNotOffered],
        "The last text wasn’t read · the key isn’t accepted and the model isn’t offered",
        "Последний текст не прочитан · ключ не принят и такой модели там нет"
      ),
      (
        [.keyRefused, .lines],
        "Nothing is sent now · the key isn’t accepted and the lines haven’t been read",
        "Сейчас ничего не отправляется · ключ не принят и линии не прочитаны"
      ),
    ] as [([AssistantModel.Answer.Stop], String, String)] {
      #expect(Self.english.answer(.stopped(stops)) == english)
      #expect(Self.russian.answer(.stopped(stops)) == russian)
    }
    for stop in [
      AssistantModel.Answer.Stop.keyUnreadable, .mapping, .lines, .leftOutGone,
      .leftOutUnreadable,
    ] {
      #expect(Self.english.answer(.stopped([stop])).hasPrefix("Nothing is sent now · "))
    }
  }

  @Test func whatGoesInEveryPlural() {
    #expect(
      Self.english.goes(Self.goes(1, 1), sendsNames: false)
        == "The whole text, the names and ids of your 1 line and 1 Life ops category")
    #expect(
      Self.english.goes(Self.goes(13, 8), sendsNames: false)
        == "The whole text, the names and ids of your 13 lines and 8 Life ops categories")
    for (lines, categories, says) in [
      (1, 1, "1 вашей линии и 1 категории"), (3, 2, "3 ваших линий и 2 категорий"),
      (13, 8, "13 ваших линий и 8 категорий"), (21, 21, "21 вашей линии и 21 категории"),
      (0, 8, "0 ваших линий и 8 категорий"),
    ] {
      #expect(
        Self.russian.goes(Self.goes(lines, categories), sendsNames: false)
          == "Весь текст, названия и идентификаторы \(says) «Быт и система»")
    }
    #expect(
      Self.english.goes(nil, sendsNames: false)
        == "The whole text, the names and ids of your lines and Life ops categories")
    #expect(
      Self.russian.goes(nil, sendsNames: false)
        == "Весь текст, названия и идентификаторы ваших линий и категорий «Быт и система»")
  }

  static func goes(_ lines: Int, _ categories: Int, names: Int = 0, isPart: Bool = false)
    -> AssistantInput.Goes
  {
    AssistantInput.Goes(
      lines: lines, categories: categories, names: (0..<names).map { "n\($0)" },
      isPartOfLines: isPart)
  }

  /// With a line left out they are not all of his lines; with the names on it says so before any
  /// number is known, so it never says less than goes.
  @Test func whatGoesWithLinesLeftOutAndNames() {
    #expect(
      Self.english.goes(Self.goes(7, 9, isPart: true), sendsNames: false)
        == "The whole text, the names and ids of 7 lines and 9 Life ops categories")
    #expect(
      Self.english.goes(Self.goes(7, 9, names: 52, isPart: true), sendsNames: true)
        == "The whole text, the names and ids of 7 lines and 9 Life ops categories, and the names of 52 activities"
    )
    #expect(
      Self.english.goes(Self.goes(1, 9, names: 1), sendsNames: true)
        == "The whole text, the names and ids of 1 line and 9 Life ops categories, and the name of 1 activity"
    )
    for (lines, names, says) in [
      (7, 52, "7 линий и 9 категорий «Быт и система», названия 52 активностей"),
      (21, 1, "21 линии и 9 категорий «Быт и система», названия 1 активности"),
      (2, 11, "2 линий и 9 категорий «Быт и система», названия 11 активностей"),
    ] {
      #expect(
        Self.russian.goes(Self.goes(lines, 9, names: names), sendsNames: true)
          == "Весь текст, названия и идентификаторы " + says)
    }
    #expect(
      Self.english.goes(nil, sendsNames: true)
        == "The whole text, the names and ids of your lines and Life ops categories, and the names of your activities"
    )
    #expect(
      Self.russian.goes(nil, sendsNames: true)
        == "Весь текст, названия и идентификаторы ваших линий и категорий «Быт и система», названия ваших активностей"
    )
  }

  /// The mapping file is named before the hours; nothing is said while nothing can be sent.
  @Test func theNamesRow() {
    func input(_ names: NamesThatGo?, _ leftOut: LeftOutRead = .absent) -> AssistantInput {
      AssistantModelTests.input(leftOut: leftOut, names: names)
    }
    let names = NamesThatGo.names((0..<22).map { "n\($0)" })
    #expect(Self.english.names(input(nil)) == nil)
    #expect(Self.english.names(input(names)) == "22 names go now")
    #expect(Self.russian.names(input(names)) == "Сейчас уходят 22 названия")
    #expect(Self.english.names(input(.names(["n"]))) == "1 name goes now")
    #expect(Self.russian.names(input(.names([]))) == "Сейчас уходят 0 названий")
    #expect(Self.english.names(input(names, .unreadable)) == nil)
    #expect(
      Self.english.names(input(.mappingUnreadable))
        == "No name goes: the aTimeLogger mapping file can’t be read")
    #expect(
      Self.russian.names(input(.hoursNotRead))
        == "Сейчас названия не уходят: записанные часы прочитаны не полностью")
  }

  @Test func theLinesRow() {
    #expect(Self.english.noneLeftOut(of: 13) == "None. The names of all 13 lines go")
    #expect(Self.russian.noneLeftOut(of: 13) == "Нет. Уходят названия всех 13 линий")
    #expect(
      Self.english.linesThatGo(10, of: 13)
        == "10 of 13 line names go. MoonShine still finds the other 3 in a text, on this Mac.")
    #expect(
      Self.english.linesThatGo(12, of: 13)
        == "12 of 13 line names go. MoonShine still finds the other one in a text, on this Mac.")
    #expect(
      Self.russian.linesThatGo(10, of: 13)
        == "Уходят названия 10 линий из 13. Ещё 3 MoonShine находит в тексте сам, на этом Mac.")
    #expect(Self.english.leftOut(4, of: 19) == "4 of 19 left out")
    #expect(Self.russian.leftOut(4, of: 19) == "Исключены 4 из 19")
    #expect(Self.russian.leftOut(1, of: 19) == "Исключена 1 из 19")
    #expect(
      Self.english.gone("woodcut")
        == "“woodcut” was left out and is no longer in the budget note")
    #expect(
      Self.russian.answer(.stopped([.leftOutGone]))
        == "Сейчас ничего не отправляется · одной из исключённых линий больше нет")
    #expect(
      Self.english.answer(.stopped([.keyRefused, .leftOutUnreadable]))
        == "Nothing is sent now · the key isn’t accepted and the list of lines left out can’t be read"
    )
  }

  /// A mark is never alone: each part has its name, and a word unless it is set.
  @Test func whatItNeedsInWords() {
    typealias Part = AssistantModel.Part
    let parts = [
      Part(row: .assistantConsent, mark: .notSetUp, word: .off),
      Part(row: .assistantKey, mark: .needsYou, word: .refused),
      Part(row: .assistantModel, mark: .needsYou, word: .notOffered),
      Part(row: .assistantLines, mark: .needsYou, word: .toSettle(2)),
      Part(row: .assistantKey, mark: .notSetUp, word: Part.Word.none),
      Part(row: .assistantLines, mark: .needsYou, word: .unreadable),
    ]
    #expect(
      parts.map { Self.english.part($0).name }
        == ["Consent", "Key", "Model", "Lines", "Key", "Lines"])
    #expect(
      parts.map { Self.english.part($0).word }
        == ["off", "not accepted", "not offered", "2 to settle", "none", "can’t be read"])
    #expect(
      parts.map { Self.russian.part($0).word }
        == ["выключено", "не принят", "такой там нет", "2 ждут решения", "нет", "не читается"])
    #expect(Self.english.part(Part(row: .assistantModel, mark: .set)).word == nil)
    #expect(
      [Part.Mark.set, .notSetUp, .needsYou].map(Self.russian.mark)
        == ["настроено", "не настроено", "ждёт вас"])
  }

  /// Checked terms are told; an id nobody checked says so, for both facts.
  @Test func theFactsFollowTheTerms() {
    #expect(
      Self.english.keptThere(.standard)
        == "Up to 30 days. If a text is flagged under their usage policy, up to 2 years, and their safety scores for it up to 7 years; longer if the law requires it"
    )
    #expect(
      Self.russian.keptThere(.standard)
        == "До 30 дней. Если текст отмечен по их правилам использования — до 2 лет, а их оценки безопасности для него — до 7 лет; дольше, если этого требует закон"
    )
    #expect(Self.english.training(.standard) == "Not used to train models")
    #expect(Self.russian.training(.standard) == "Не используется для обучения моделей")
    for words in [Self.english, Self.russian] {
      #expect(words.keptThere(.unknown) == words.training(.unknown))
      #expect(words.keptThere(.unknown).contains("MoonShine"))
      #expect(!words.keptThere(.unknown).contains("30"))
    }
  }

  @Test func theDaysHaveTheirYear() {
    #expect(Self.english.changed(since: Self.day) == "changed since 14 March 2027")
    #expect(Self.russian.changed(since: Self.day) == "изменилось с 14 марта 2027\u{202F}г.")
    #expect(
      Self.english.pagesRead
        == "“Kept there” and “Training” as their pages said on 30 December 2026."
    )
    #expect(
      Self.russian.pagesRead
        == "«Хранится там» и «Обучение» — как на их страницах 30 декабря 2026\u{202F}г.")
    // The day is the pages', in a zone behind GMT too.
    let west = AssistantWords(
      locale: Locale(identifier: "en_GB"), zone: TimeZone(secondsFromGMT: -10 * 3600)!)
    #expect(west.pagesRead == Self.english.pagesRead)
  }

  /// `Off since` only while the consent was for the terms of the model in use.
  @Test func theConsentsLine() {
    let model = ClaudeFacts.defaultModel
    let on = AssistantConsent(isOn: true, day: Self.day, model: model)
    let off = AssistantConsent(isOn: false, day: Self.day, model: model)
    let plain = "Off. Nothing goes there until you turn this on"
    #expect(Self.english.consent(on, isOn: true, model: model) == "On since 14 March 2027")
    #expect(
      Self.russian.consent(on, isOn: true, model: model) == "Включено с 14 марта 2027\u{202F}г.")
    #expect(
      Self.english.consent(off, isOn: false, model: model)
        == "Off since 14 March 2027. Texts read before that stay there as long as “Kept there” says"
    )
    #expect(
      Self.russian.consent(off, isOn: false, model: model)
        == "Выключено с 14 марта 2027\u{202F}г. Тексты, прочитанные раньше, хранятся там, сколько сказано в «Хранится там»"
    )
    #expect(Self.english.consent(nil, isOn: false, model: model) == plain)
    #expect(Self.english.consent(on, isOn: false, model: model) == plain)
    #expect(Self.english.consent(off, isOn: false, model: "invented-model-1") == plain)
    #expect(Self.english.consent(off, isOn: false, model: nil) == plain)
  }

  /// Turned off under an older "Kept there": the sentence would point at words he never saw.
  @Test func offSinceIsNotSaidOfAnOlderFact() throws {
    let model = ClaudeFacts.defaultModel
    let off = AssistantConsent(isOn: false, day: Self.day, model: model)
    var object = try #require(
      try JSONSerialization.jsonObject(with: JSONEncoder().encode(off)) as? [String: Any])
    object["keptThere"] = 0
    let older = try JSONDecoder().decode(
      AssistantConsent.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(
      Self.english.consent(older, isOn: false, model: model)
        == "Off. Nothing goes there until you turn this on")
  }

  @Test func theKeysRow() {
    let now = Self.day + 3600
    #expect(Self.english.key(.none, now: now) == nil)
    #expect(
      Self.english.key(.saved(Self.day), now: now) == "Saved in the Keychain on 14 March 2027")
    #expect(
      Self.russian.key(.saved(Self.day), now: now)
        == "Сохранён в Связке ключей 14 марта 2027\u{202F}г.")
    let refused = Self.english.key(.refused(Self.day), now: now) ?? ""
    #expect(refused.hasPrefix("api.anthropic.com did not accept this key on "))
    #expect(refused.hasSuffix(", 08:05 — replace it"))
    let russian = Self.russian.key(.refused(Self.day), now: now) ?? ""
    #expect(russian.hasPrefix("api.anthropic.com не принял этот ключ "))
    #expect(russian.hasSuffix(" в 08:05 — замените его"))
  }

  /// Every sentence is in the catalog in Russian: none comes back as its English key.
  @Test func nothingIsLeftInEnglish() {
    let states: [AssistantModel.KeyState] = [
      .saved(Self.day), .refused(Self.day), .unreadable, .noAnswer,
    ]
    let notices: [AssistantModel.KeyNotice] = [.notAKey, .notRemoved, .notAdded]
    let stops: [AssistantModel.Answer.Stop] = [
      .keyUnreadable, .keyRefused, .modelNotOffered, .mapping, .lines,
    ]
    let pairs =
      states.map {
        (Self.english.key($0, now: Self.day) ?? "", Self.russian.key($0, now: Self.day) ?? "")
      }
      + notices.map { (Self.english.notice($0), Self.russian.notice($0)) }
      + stops.map { (Self.english.answer(.stopped([$0])), Self.russian.answer(.stopped([$0]))) }
      + [(Self.english.keptThere(.unknown), Self.russian.keptThere(.unknown))]
    for (english, russian) in pairs {
      #expect(!english.isEmpty && english != russian)
      #expect(russian.contains { ("а"..."я").contains($0) }, "\(english)")
      #expect(!russian.contains("%"))
    }
  }
}
