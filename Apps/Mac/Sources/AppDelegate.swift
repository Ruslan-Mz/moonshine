import AppKit

/// Quitting waits for what is not stored yet: Log by text's texts, and Add time's typed rows
/// (LT4b-1). The stores close after it, on `willTerminate`.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  weak var model: AppModel?

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let model, model.quitWaits else { return .terminateNow }
    Task {
      let quits = await model.settleBeforeQuit()
      sender.reply(toApplicationShouldTerminate: quits)
      // What holds the quit is said in the main window: it comes forward.
      if !quits { RootView.reviewTarget()?.makeKeyAndOrderFront(nil) }
    }
    return .terminateLater
  }
}
