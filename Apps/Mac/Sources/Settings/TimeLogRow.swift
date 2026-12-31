import MoonShineCore
import SwiftUI

/// Why aTimeLogger's days are not as the exports have them (AT): the status bar's short reason,
/// and with its next step the Settings row's sentence (`design/copy.md` § Live source). Nil for a
/// stored step with nothing to say, and for `notChosen`, which the status bar never says.
enum TimeLogReason: Hashable {
  case folderMissing, permissionDenied, unreadable
  case mappingMissing, mappingInvalid
  case notStored
  /// Stored, but the folder held no export.
  case noExport
  /// An export was not read, so no stored day changed (plan A2).
  case someNotRead
  /// Days kept as they were: a stored entry of theirs does not read.
  case leftAlone
  /// Records that could not be imported, their line aside.
  case problemDays
  /// An activity's line is not among the lines read from the budget note.
  case unknownLine

  init?(_ status: TimeLogStatus) {
    switch status {
    case .unavailable(.notChosen): return nil
    case .unavailable(.mappingMissing): self = .mappingMissing
    case .unavailable(.mappingInvalid): self = .mappingInvalid
    case .unavailable(.folderMissing): self = .folderMissing
    case .unavailable(.permissionDenied): self = .permissionDenied
    case .unavailable(.folderUnreadable): self = .unreadable
    case .notStored: self = .notStored
    case .stored(let counts):
      if counts.exports == 0 && counts.notRead == 0 {
        self = .noExport
      } else if counts.notRead > 0 {
        self = .someNotRead
      } else if counts.leftAlone > 0 {
        self = .leftAlone
      } else if counts.unknownLineDays > 0 {
        self = .unknownLine
      } else if counts.problemDays > 0 {
        self = .problemDays
      } else {
        return nil
      }
    }
  }
}

/// The aTimeLogger exports row of the Data group (AT): the folder's name only, never its path.
enum TimeLogLine: Equatable {
  case notReadInDemo
  case notChosen
  /// Chosen after the last pass over the hours started, or no pass has run since.
  case notReadYet
  /// Not read yet, and the running read of the hours started after the choice: it reads this
  /// folder (U-8).
  case reading
  /// Read; `removed` entries went with the last read of the exports (D3), shown until the next
  /// read: an import that finds them unchanged does not read them (owner, PR #113 round 1).
  case folder(String, removed: Int)
  case reason(TimeLogReason)

  @MainActor init(_ model: AppModel) {
    self.init(
      source: model.source, chosen: model.timeLogExports.chosen, status: model.timeLogStatus,
      hoursRead: model.hoursRead, hoursStartedAt: model.hoursStartedAt)
  }

  init(
    source: AppModel.Source, chosen: StoredBookmark?, status: TimeLogStatus?,
    hoursRead: HoursRead?, hoursStartedAt: Date?
  ) {
    guard source == .live else {
      self = .notReadInDemo
      return
    }
    guard let chosen else {
      self = .notChosen
      return
    }
    // As the workbook's row: a step in a pass that started before the choice read the folder
    // chosen before, or none.
    let readSince = hoursRead.map { $0.startedAt >= chosen.savedAt } ?? false
    guard readSince, let status, status != .unavailable(.notChosen) else {
      self = VaultLine.readsIt(chosen, hoursStartedAt) ? .reading : .notReadYet
      return
    }
    if let reason = TimeLogReason(status) {
      self = .reason(reason)
    } else if case .stored(let counts) = status {
      self = .folder(chosen.name, removed: counts.removed)
    } else {
      self = .folder(chosen.name, removed: 0)
    }
  }
}

/// aTimeLogger's sentences (`design/copy.md` § Live source). None says "failed".
enum TimeLogWords {
  static func short(_ reason: TimeLogReason) -> Text {
    Text(shortWords(reason))
  }

  /// The status bar's words, which the copied week repeats (U-15, decision A).
  static func shortWords(_ reason: TimeLogReason) -> LocalizedStringResource {
    switch reason {
    case .folderMissing: "aTimeLogger folder not found"
    case .permissionDenied: "aTimeLogger folder not allowed"
    case .unreadable: "aTimeLogger folder can't be read"
    case .mappingMissing: "aTimeLogger mapping file not found"
    case .mappingInvalid: "aTimeLogger mapping file can't be read"
    case .notStored: "aTimeLogger hours not saved"
    case .noExport: "No aTimeLogger export in the folder"
    case .someNotRead: "Some aTimeLogger exports not read"
    case .leftAlone: "Some aTimeLogger days kept as they were"
    case .problemDays: "Some aTimeLogger entries not imported"
    // True whether the line left the note or is new in it and not read yet: the hours are read
    // without OmniFocus, the note only with it (U-17, decisions B).
    case .unknownLine: "MoonShine doesn't know the line of an aTimeLogger activity"
    }
  }

  static func withNextStep(_ reason: TimeLogReason) -> Text {
    switch reason {
    case .folderMissing: Text("aTimeLogger folder not found — choose it again")
    case .unreadable: Text("aTimeLogger folder can't be read — choose it again")
    case .permissionDenied:
      Text(
        "aTimeLogger folder not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders"
      )
    case .mappingMissing:
      Text(
        "aTimeLogger mapping file not found — add atimelogger-mapping.yaml to the data folder")
    case .mappingInvalid:
      Text("aTimeLogger mapping file can't be read — fix atimelogger-mapping.yaml")
    case .notStored:
      Text(
        "aTimeLogger hours not saved — ⌘R tries again; if it repeats, a stored entry may be damaged"
      )
    case .noExport:
      Text("No aTimeLogger export in the folder — export all time and every activity into it")
    case .someNotRead:
      Text(
        "Some aTimeLogger exports not read, so stored days are kept — download them in Finder or delete them"
      )
    case .leftAlone:
      Text("Some aTimeLogger days kept as they were — one of their stored entries can't be read")
    case .problemDays:
      Text(
        "Some aTimeLogger entries not imported — check their times in aTimeLogger, then export again"
      )
    case .unknownLine:
      Text(
        "MoonShine doesn't know the line of an aTimeLogger activity — fix atimelogger-mapping.yaml or the budget note; a line added to the note is read once OmniFocus runs"
      )
    }
  }
}

/// The aTimeLogger exports row's state cell in the Data grid (U-8): the state in full, then the
/// removed entries' note, then a refused folder's sentence in the row's problem style.
struct TimeLogState: View {
  let model: AppModel

  var body: some View {
    let line = TimeLogLine(model)
    VStack(alignment: .leading, spacing: 2) {
      Group {
        switch line {
        case .notReadInDemo: Text("not read in Demo mode")
        case .notChosen: Text("Not chosen")
        case .notReadYet: Text("Not read yet")
        case .reading: Text("Reading…")
        case .folder(let name, _): Label(name, systemImage: "folder")
        case .reason(let reason): TimeLogWords.withNextStep(reason)
        }
      }
      if case .folder(_, let removed) = line, removed > 0 {
        Text("Entries removed by the last read of the exports: \(removed)").font(.caption)
      }
      if model.timeLogRefused {
        Text("Couldn't keep this folder — choose it again").foregroundStyle(.primary)
      }
    }
  }
}
