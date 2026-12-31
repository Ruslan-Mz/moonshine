import AIAdapter
import Foundation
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
    for stop in [AssistantModel.Answer.Stop.keyUnreadable, .mapping, .lines] {
      #expect(Self.english.answer(.stopped([stop])).hasPrefix("Nothing is sent now · "))
    }
  }

  @Test func whatGoesInEveryPlural() {
    #expect(
      Self.english.goes((1, 1))
        == "The whole text, the names and ids of your 1 line and 1 Life ops category")
    #expect(
      Self.english.goes((13, 8))
        == "The whole text, the names and ids of your 13 lines and 8 Life ops categories")
    for (lines, categories, says) in [
      (1, 1, "1 вашей линии и 1 категории"), (3, 2, "3 ваших линий и 2 категорий"),
      (13, 8, "13 ваших линий и 8 категорий"), (21, 21, "21 вашей линии и 21 категории"),
      (0, 8, "0 ваших линий и 8 категорий"),
    ] {
      #expect(
        Self.russian.goes((lines, categories))
          == "Весь текст, названия и идентификаторы \(says) «Быт и система»")
    }
    #expect(
      Self.english.goes(nil)
        == "The whole text, the names and ids of your lines and Life ops categories")
    #expect(
      Self.russian.goes(nil)
        == "Весь текст, названия и идентификаторы ваших линий и категорий «Быт и система»")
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
