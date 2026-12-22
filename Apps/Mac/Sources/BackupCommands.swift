import SwiftUI

/// The File menu's backup and export (BK), Live only.
struct BackupCommands: Commands {
  let model: AppModel

  var body: some Commands {
    CommandGroup(replacing: .importExport) {
      Button("Export Time Entries…") { TimeEntryExport.run(model) }
        .disabled(model.liveStore == nil)
      Button("Back Up Now") { model.backup.look(asked: true) }
        .disabled(!model.canBackUp)
    }
  }
}
