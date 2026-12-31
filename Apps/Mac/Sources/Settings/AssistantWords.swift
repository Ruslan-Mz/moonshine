import Foundation
import MoonShineCore

/// The sentences of Settings → Assistant that say a state (`design/copy.md` § Settings: tabs and
/// the Assistant), in a locale and a zone given, so tests read them in both languages. The two
/// facts about the provider are its pages' of `AssistantProvider.pagesRead`: a change of one raises
/// its version in the adapter's facts.
struct AssistantWords {
  let locale: Locale
  let zone: TimeZone

  private func text(_ value: String.LocalizationValue) -> String {
    TodayFormat.localized(value, locale)
  }

  private func list(_ items: [String]) -> String {
    items.formatted(.list(type: .and).locale(locale))
  }

  /// `5 February 2027`, with its year always: the row is read a year later.
  func day(_ date: Date, zone: TimeZone? = nil) -> String {
    var style = Date.FormatStyle(date: .long, time: .omitted, locale: locale)
    style.timeZone = zone ?? self.zone
    return date.formatted(style)
  }

  // MARK: The first card

  func answer(_ answer: AssistantModel.Answer) -> String {
    switch answer {
    case .ready: return text("Ready · a text is read when you press Read")
    case .toSetUp(let needs):
      let list = list(needs.map(need))
      switch needs.count {
      case 1: return text("One thing to set up · \(list)")
      case 2: return text("Two things to set up · \(list)")
      default: return text("Three things to set up · \(list)")
      }
    case .stopped(let stops):
      let list = list(stops.map(stop))
      return stops.contains(where: \.stopsARead)
        ? text("Nothing is sent now · \(list)") : text("The last text wasn’t read · \(list)")
    }
  }

  private func need(_ need: AssistantModel.Answer.Need) -> String {
    switch need {
    case .consent: text("consent")
    case .key: text("a key")
    case .model: text("a model")
    }
  }

  private func stop(_ stop: AssistantModel.Answer.Stop) -> String {
    switch stop {
    case .keyUnreadable: text("the key can’t be read")
    case .keyRefused: text("the key isn’t accepted")
    case .modelNotOffered: text("the model isn’t offered")
    case .mapping: text("the aTimeLogger mapping file can’t be read")
    case .lines: text("the lines haven’t been read")
    }
  }

  var modelNotOffered: String { text("\(AssistantProvider.host) doesn’t offer this model") }

  // MARK: The facts

  /// Without numbers while no request can be built.
  func goes(_ counts: (lines: Int, categories: Int)?) -> String {
    guard let counts else {
      return text("The whole text, the names and ids of your lines and Life ops categories")
    }
    return text(
      "The whole text, the names and ids of your \(counts.lines) lines and \(counts.categories) Life ops categories"
    )
  }

  func keptThere(_ terms: AssistantProvider.Terms) -> String {
    switch terms {
    case .standard:
      text(
        "Up to 30 days. If a text is flagged under their usage policy, up to 2 years, and their safety scores for it up to 7 years; longer if the law requires it"
      )
    case .unknown: unchecked
    }
  }

  func training(_ terms: AssistantProvider.Terms) -> String {
    switch terms {
    case .standard: text("Not used to train models")
    case .unknown: unchecked
    }
  }

  private var unchecked: String {
    text(
      "MoonShine hasn’t checked this model’s terms. Read their page before you turn this on")
  }

  func changed(since date: Date) -> String { text("changed since \(day(date))") }

  /// The day the pages were read, the same in every zone.
  var pagesRead: String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let date = calendar.date(from: AssistantProvider.pagesRead) ?? .distantPast
    return text("“Kept there” and “Training” as their pages said on \(day(date, zone: .gmt)).")
  }

  // MARK: The consent and the key

  /// `Off since` points at "Kept there", so it is said only while that fact is the one he agreed
  /// to; after a move to other terms, or a new version of the fact, the plain sentence stands.
  func consent(_ consent: AssistantConsent?, isOn: Bool, model: String?) -> String {
    if let consent, isOn { return text("On since \(day(consent.day))") }
    if let consent, !consent.isOn, consent.isKeptThereCurrent, let model, consent.covers(model) {
      return text(
        "Off since \(day(consent.day)). Texts read before that stay there as long as “Kept there” says"
      )
    }
    return text("Off. Nothing goes there until you turn this on")
  }

  /// Nil with no key: its row is the field.
  func key(_ state: AssistantModel.KeyState, now: Date) -> String? {
    switch state {
    case .none: nil
    case .saved(let date): text("Saved in the Keychain on \(day(date))")
    case .refused(let date):
      text(
        "\(AssistantProvider.host) did not accept this key on \(TodayFormat.lastDate(date, today: now, timeZone: zone, locale: locale)), \(TodayFormat.time(date, timeZone: zone, locale: locale)) — replace it"
      )
    case .unreadable:
      text(
        "The key is in the Keychain but can’t be read — press Try Again and allow it when macOS asks, or replace the key"
      )
    case .noAnswer: text("The Keychain didn’t answer — try again")
    }
  }

  func notice(_ notice: AssistantModel.KeyNotice) -> String {
    switch notice {
    case .notAKey:
      text("This can’t be a key: it has spaces or other characters a key never has")
    case .notRemoved:
      text("The old key couldn’t be removed from the Keychain — it is still there")
    case .notAdded: text("The Keychain didn’t take the key — try again")
    }
  }
}
