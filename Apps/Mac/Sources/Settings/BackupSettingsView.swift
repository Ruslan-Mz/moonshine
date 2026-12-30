import MoonShineCore
import SwiftUI

/// Settings → Backup (U-12; `design/screens/settings.md` § Tabs): the Backup folder row moved
/// from Data with its sentences, its caption, and where the export is.
struct BackupSettingsView: View {
  let model: AppModel
  /// The one picker, on the `TabView`.
  let choose: () -> Void
  /// The rows that need a look, the status bar's.
  let rows: [SettingsRow]
  @State private var marked: SettingsRow?
  @FocusState private var focused: SettingsRow?
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    ScrollViewReader { proxy in
      Form {
        Section {
          SourceRow(
            row: .backup, name: Text("Backup folder"), gives: nil,
            needsALook: rows.contains(.backup),
            steps: NextStep.shown(
              NextStep.steps(BackupLine(model)), omniFocus: OmniFocusLine(model)),
            own: [.choose, .backUpNow],
            accented: SettingsRow.accented(
              tab: .backup, needingALook: rows, lastLooked: model.lastLooked) == .backup,
            marked: marked == .backup, focus: $focused, act: act, enabled: enabled
          ) {
            BackupState(model: model)
          }
        } footer: {
          VStack(alignment: .leading, spacing: 4) {
            BackupCaption()
            Text("Export Time Entries… is in the File menu")
              .font(.caption)
              .foregroundStyle(.tertiary)
          }
        }
      }
      .formStyle(.grouped)
      .frame(width: 640)
      .frame(maxHeight: 720)
      .modifier(
        LandsOnRow(tab: .backup, model: model, proxy: proxy, marked: $marked, focus: $focused))
    }
  }

  private func act(_ step: NextStep) {
    switch step {
    case .choose: choose()
    case .backUpNow: model.backup.look(asked: true)
    default: if let target = step.target { openTarget(target) }
    }
  }

  /// Live only, as before U-12; `Back Up Now` needs a store and a folder, and no copy running.
  private func enabled(_ step: NextStep) -> Bool {
    switch step {
    case .choose: model.source == .live && model.backup.copying != nil
    case .backUpNow: model.canBackUp
    default: model.source == .live
    }
  }
}
