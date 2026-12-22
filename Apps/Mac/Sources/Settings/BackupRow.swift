import MoonShineCore
import SwiftUI

/// The Backup folder row of the Data group (BK): the folder's name only, never its path.
enum BackupLine: Equatable {
  case liveOnly
  case liveUnavailable
  case notChosen
  case copying(String)
  case noCopyYet(String)
  case last(String, StoreCopyName, StoreCopyReport.Note?)
  case problem(StoreCopyProblem)

  @MainActor init(_ model: AppModel) {
    let backup = model.backup
    if model.source != .live {
      self = .liveOnly
    } else if backup.copying == nil {
      self = .liveUnavailable
    } else if let folder = backup.folder.chosen?.name {
      if backup.isCopying {
        self = .copying(folder)
      } else if let problem = backup.problem {
        self = .problem(problem)
      } else if let latest = backup.latest {
        self = .last(folder, latest, backup.note)
      } else {
        self = .noCopyYet(folder)
      }
    } else {
      self = .notChosen
    }
  }
}

/// Why no copy was made, or why a folder or file was refused (`design/copy.md` § Backup and
/// export). None says "failed".
enum BackupWords {
  static func sentence(_ problem: StoreCopyProblem) -> LocalizedStringResource {
    switch problem {
    case .folderMissing: "Folder not found — choose it again"
    case .notAllowed:
      "Folder not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders"
    case .insideVault: "This folder is inside an Obsidian vault — choose another"
    case .insideCheckout: "This folder is inside a git repository — choose another"
    case .dataFolder: "This is MoonShine's own data folder — choose another"
    case .cannotCheck: "Can't check whether this folder is inside a vault — choose another"
    case .noSpace: "Not enough space for a copy"
    case .damaged:
      "MoonShine's data may be damaged — older copies are kept, see docs/setup/backup.md"
    case .unfinished: "The copy didn't finish — MoonShine tries again in an hour"
    }
  }
}

/// The Backup folder row's buttons, in the Data grid's trailing column (U-8).
struct BackupButtons: View {
  let model: AppModel
  let choose: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Button("Choose…", action: choose)
        .disabled(model.source != .live || model.backup.copying == nil)
      Button("Back Up Now") { model.backup.look(asked: true) }
        .disabled(!model.canBackUp)
    }
  }
}

/// What a copy holds, under the Data grid.
struct BackupCaption: View {
  var body: some View {
    Text(
      "A copy holds everything MoonShine stores, task and note titles and private or expiring text included, and is not encrypted. A cloud folder uploads it to that service. MoonShine can't see whether the upload has finished."
    )
    .font(.caption)
    .foregroundStyle(.secondary)
  }
}

/// The Backup folder row's state cell (U-8): the state in full, then a refused folder's sentence
/// in the row's problem style. The folder in use stays named above it.
struct BackupState: View {
  let model: AppModel
  @Environment(\.locale) private var locale

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      line
      if let refusal = model.backup.refusal {
        Group {
          switch refusal {
          case .problem(let problem): Text(BackupWords.sentence(problem))
          case .notKept: Text("Couldn't keep this folder — choose it again")
          }
        }
        .foregroundStyle(.primary)
      }
    }
  }

  @ViewBuilder private var line: some View {
    switch BackupLine(model) {
    case .liveOnly: Text("Live data only")
    case .liveUnavailable: Text("Live data could not be opened.")
    case .notChosen: Text("Not chosen")
    case .copying(let folder): named(folder, Text("Copying…"))
    case .noCopyYet(let folder): named(folder, Text("No copy yet"))
    case .last(let folder, let copy, let note):
      VStack(alignment: .leading, spacing: 2) {
        named(folder, last(copy))
        switch note {
        case .fewerEntries:
          Text("Far fewer time entries than in an earlier copy — no older copy was deleted")
            .font(.caption)
        case .oldCopyKept: Text("An older copy couldn't be removed").font(.caption)
        case nil: EmptyView()
        }
      }
    case .problem(let problem): Text(BackupWords.sentence(problem)).foregroundStyle(.primary)
    }
  }

  private func named(_ folder: String, _ state: Text) -> some View {
    HStack(spacing: 8) {
      Label(folder, systemImage: "folder")
      state.foregroundStyle(.secondary)
    }
  }

  /// On this Mac's clock now, wherever the copy was made.
  private func last(_ copy: StoreCopyName) -> Text {
    let zone = TimeZone.current
    let now = Date()
    let made = LocalDay(containing: copy.instant, timeZone: zone) ?? copy.day
    guard made == LocalDay(containing: now, timeZone: zone) else {
      let day = TodayFormat.lastDay(made, today: now, timeZone: zone, locale: locale)
      return Text("last copy \(day)")
    }
    let time = TodayFormat.time(copy.instant, timeZone: zone, locale: locale)
    return Text("last copy today \(time)")
  }
}
