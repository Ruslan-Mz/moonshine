import Foundation
import MoonShineCore
import SwiftUI
import Testing

@testable import MoonShineMac

/// Add time's day stepper (U-13, PR #134 round 1): the slot between the arrows has one width
/// for every day it shows, and for none, so the arrows never move. Invented days.
@Suite struct AddTimeDaySlotTests {
  @MainActor @Test func theSlotHasOneWidthWhateverTheDay() throws {
    let day = try #require(LocalDay(year: 2026, month: 12, day: 23))
    for identifier in ["en", "ru"] {
      let locale = Locale(identifier: identifier)
      let titles: [String?] = [
        nil,
        AddTimeWords.dayTitle(day, today: nil, .gmt, locale),
        AddTimeWords.dayTitle(day, today: day, .gmt, locale),
        AddTimeWords.dayTitle(day, today: day.adding(days: 1), .gmt, locale),
      ]
      let widths = titles.map { title in
        NSHostingView(rootView: AddTimeDaySlot(title: title, zone: .gmt, locale: locale))
          .fittingSize.width
      }
      #expect(Set(widths).count == 1, "\(identifier) \(widths)")
      // The day alone is narrower than the slot: the samples, not the title, give its width.
      let alone = NSHostingView(rootView: Text(verbatim: titles[1] ?? "").monospacedDigit())
        .fittingSize.width
      #expect(widths[0] > alone, "\(identifier) \(widths[0]) \(alone)")
    }
  }
}
