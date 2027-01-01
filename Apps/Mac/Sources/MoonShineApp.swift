import SwiftUI

@main
struct MoonShineApp: App {
  @NSApplicationDelegateAdaptor private var delegate: AppDelegate
  @State private var model = AppModel.production()

  var body: some Scene {
    // Named, so ⌃⌘1 / ⌃⌘2 open one when none is open (U-8 round 1).
    WindowGroup(id: RootView.windowID) {
      // Every link in the window goes through the one opener (S4-5).
      RootView(model: model)
        .linksThroughOpener(model)
        .task {
          delegate.model = model
          model.start()
        }
    }
    .defaultSize(width: 1440, height: 900)
    .commands {
      BackupCommands(model: model)
      ViewCommands(model: model)
      CommandGroup(after: .toolbar) {
        Button("Refresh") { model.refresh() }
          .keyboardShortcut("r", modifiers: .command)
      }
      OpenCommands(model: model)
      TodayCommands()
      LineRemovalCommands()
      // Show / Hide Inspector, ⌃⌘I, in the View menu.
      InspectorCommands()
      // Edit ▸ Copy Week as Markdown, ⇧⌘C, on Time (U-15).
      CopyWeekCommands()
    }
    Settings {
      SettingsView(model: model)
        .linksThroughOpener(model)
    }
  }
}
