import AppKit
import MoonShineCore
import SwiftUI
import UniformTypeIdentifiers

/// File → Export Time Entries… (BK): a CSV of the stored entries of the days chosen in the save
/// panel, where the owner picks.
enum TimeEntryExport {
  enum Outcome: Equatable, Sendable {
    /// `named` is false when the names could not be read and the file has ids.
    case exported(Int, unreadable: Int, named: Bool)
    /// No readable entry in the days: no file.
    case empty(unreadable: Int)
    case entriesUnreadable
    case refused(StoreCopyProblem)
  }

  /// Every day a stored entry can have.
  static let allDays =
    LocalDay(year: 1, month: 1, day: 1)!...LocalDay(year: 9_999, month: 12, day: 31)!

  static func export(
    _ store: any Store, _ copying: StoreCopying, days: ClosedRange<LocalDay>, to file: URL,
    vault: URL?
  ) async -> Outcome {
    guard let read = try? await store.timeEntries(in: days) else { return .entriesUnreadable }
    let unreadable = read.problems.count
    guard !read.rows.isEmpty else { return .empty(unreadable: unreadable) }
    // Apart from the entries: a damaged task or note must not close the way out.
    let names = (try? await store.stored()).map(TimeEntryNames.init)
    let result = await StoreBackup.offMain {
      Result { () throws(StoreCopyProblem) in
        let text = TimeEntryCSV.text(read.rows.map(\.value), names: names ?? .none)
        try copying.export(text, file, vault)
      }
    }
    switch result {
    case .success:
      return .exported(read.rows.count, unreadable: unreadable, named: names != nil)
    case .failure(let problem): return .refused(problem)
    }
  }

  static func message(_ outcome: Outcome) -> String {
    var sentences: [String] = []
    var left = 0
    switch outcome {
    case .exported(let count, let unreadable, let named):
      sentences.append(String(localized: "\(count) entries exported."))
      left = unreadable
      if !named {
        sentences.append(String(localized: "Names can't be read, so the file has ids."))
      }
    case .empty(unreadable: 0):
      sentences.append(String(localized: "No entries in these dates."))
    case .empty(let unreadable):
      sentences.append(
        String(
          localized:
            "\(unreadable) stored entries in these dates can't be read — nothing was exported"))
    case .entriesUnreadable:
      sentences.append(String(localized: "Time entries can't be read — nothing was exported"))
    case .refused(let problem):
      switch problem {
      case .insideVault, .insideCheckout, .dataFolder, .cannotCheck, .notAllowed:
        sentences.append(String(localized: BackupWords.sentence(problem)))
      case .folderMissing, .noSpace, .damaged, .unfinished:
        sentences.append(String(localized: "The file couldn't be written — nothing was exported"))
      }
    }
    if left > 0 {
      sentences.append(
        String(localized: "\(left) stored entries can't be read and are not in the file."))
    }
    return sentences.joined(separator: " ")
  }

  /// The panel's days; two dates picked the wrong way round are read as the range between them.
  @MainActor @Observable final class Range {
    var isAll = false
    var from: Date
    var to: Date

    init(now: Date, calendar: Calendar) {
      from = calendar.dateInterval(of: .year, for: now)?.start ?? now
      to = now
    }

    func days(in zone: TimeZone) -> ClosedRange<LocalDay> {
      guard !isAll, let first = LocalDay(containing: min(from, to), timeZone: zone),
        let last = LocalDay(containing: max(from, to), timeZone: zone)
      else { return allDays }
      return first...last
    }
  }

  private struct RangeView: View {
    @Bindable var range: Range

    var body: some View {
      HStack(spacing: 16) {
        DatePicker("From", selection: $range.from, displayedComponents: .date)
          .disabled(range.isAll)
        DatePicker("To", selection: $range.to, displayedComponents: .date)
          .disabled(range.isAll)
        Toggle("All entries", isOn: $range.isAll)
      }
      .padding(12)
    }
  }

  @MainActor static func run(_ model: AppModel) {
    guard let store = model.liveStore, let copying = model.backup.copying else { return }
    let zone = TimeZone.current
    let range = Range(now: Date(), calendar: TodayFormat.calendar(zone))
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.commaSeparatedText]
    panel.nameFieldStringValue = String(localized: "MoonShine time entries")
    let accessory = NSHostingView(rootView: RangeView(range: range))
    accessory.setFrameSize(accessory.fittingSize)
    panel.accessoryView = accessory
    panel.begin { response in
      guard response == .OK, let file = panel.url else { return }
      let days = range.days(in: zone)
      Task {
        let outcome = await export(
          store, copying, days: days, to: file, vault: await model.backup.vaultURL())
        let alert = NSAlert()
        alert.messageText = message(outcome)
        alert.runModal()
      }
    }
  }
}
