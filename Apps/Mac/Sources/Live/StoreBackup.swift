import Foundation
import MoonShineCore
import Observation
import SQLiteStore

/// What the app asks of the store's copier (BK); tests pass their own. Each call works on files
/// and runs off the main actor.
struct StoreCopying: Sendable {
  let refusal: @Sendable (_ folder: URL, _ vault: URL?) -> StoreCopyProblem?
  let copy:
    @Sendable (_ folder: URL, _ vault: URL?, _ asked: Bool) throws(StoreCopyProblem) ->
      StoreCopyReport
  let export:
    @Sendable (_ text: String, _ file: URL, _ vault: URL?) throws(StoreCopyProblem) -> Void

  static func live(_ copier: StoreCopier) -> StoreCopying {
    StoreCopying(
      refusal: { copier.refusal(for: $0, vault: $1) },
      copy: { (folder, vault, asked) throws(StoreCopyProblem) in
        try copier.copy(
          into: folder, vault: vault, asked: asked, now: Date(), timeZone: localTimeZone())
      },
      export: { (text, file, vault) throws(StoreCopyProblem) in
        try copier.export(text, to: file, vault: vault)
      })
  }
}

/// Copies Live's store into the chosen folder: a look when the store opens, then every hour;
/// the copier decides whether a copy is due (6 hours; owner, 2026-12-21). The folder itself is
/// the record of what was copied. It goes on while Demo is shown.
@MainActor @Observable
final class StoreBackup {
  let folder: BackupFolder
  /// Nil until Live's store has opened in this run.
  private(set) var copying: StoreCopying?
  private(set) var isCopying = false
  private(set) var latest: StoreCopyName?
  /// The last copy's, until the next one.
  private(set) var note: StoreCopyReport.Note?
  /// Why the last look made no copy it owed.
  private(set) var problem: StoreCopyProblem?
  /// Why the last folder picked was not kept; cleared by a kept one.
  private(set) var refusal: Refusal?
  private let vault: VaultFolder
  private let pause: Duration
  /// How long a copy shows as running at least, so `Copying…` is seen and `Back Up Now` stays
  /// off (owner, 2026-12-22, U-8): a copy within the same minute changes no shown time.
  private let held: Duration
  private var running: Task<Void, Never>?

  enum Refusal: Equatable {
    case problem(StoreCopyProblem)
    case notKept
  }

  init(
    folder: BackupFolder, vault: VaultFolder, pause: Duration = .seconds(3_600),
    held: Duration = .seconds(1)
  ) {
    self.folder = folder
    self.vault = vault
    self.pause = pause
    self.held = held
  }

  /// Once, with Live's open store.
  func start(_ copying: StoreCopying) {
    guard self.copying == nil else { return }
    self.copying = copying
    Task { [weak self, pause] in
      while let self {
        self.look(asked: false)
        // Counts sleep, so a Mac that wakes looks again without waiting out the hour.
        try? await Task.sleep(for: pause)
      }
    }
  }

  /// `Back Up Now` when `asked`. One look at a time: a request during one gets that one.
  @discardableResult
  func look(asked: Bool) -> Task<Void, Never>? {
    guard let copying else { return nil }
    if let running { return running }
    let task = Task {
      await look(copying, asked: asked)
      running = nil
    }
    running = task
    return task
  }

  /// The folder a picker returned: refused with nothing saved, or kept and looked at once, after
  /// the copy that is running into the folder before.
  func choose(_ url: URL) async {
    guard let copying else { return }
    let vault = await vaultURL()
    if let problem = await Self.offMain({ copying.refusal(url, vault) }) {
      refusal = .problem(problem)
      return
    }
    guard folder.choose(url) else {
      refusal = .notKept
      return
    }
    (refusal, latest, note, problem) = (nil, nil, nil, nil)
    await running?.value
    await look(asked: false)?.value
  }

  /// Nil when none is chosen or its bookmark does not resolve: the copier still looks for
  /// `.obsidian` itself.
  func vaultURL() async -> URL? {
    if case .folder(let url) = await vault.resolve() { url } else { nil }
  }

  private func look(_ copying: StoreCopying, asked: Bool) async {
    let chosenAt = folder.chosen?.savedAt
    let result: Result<StoreCopyReport, StoreCopyProblem>
    switch await folder.resolve() {
    case .notChosen: return
    case .unreadable: result = .failure(.folderMissing)
    case .folder(let url):
      isCopying = true
      let shownUntil = ContinuousClock.now.advanced(by: held)
      let vault = await vaultURL()
      result = await Self.offMain {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return Result { () throws(StoreCopyProblem) in try copying.copy(url, vault, asked) }
      }
      // Only for Back Up Now or a copy made: an hourly or on-choose look that finds a recent copy
      // copies nothing and shows nothing (U-8 round 1). A cancelled sleep ends the hold early.
      if asked || (try? result.get())?.copied == true {
        try? await Task.sleep(until: shownUntil, clock: .continuous)
      }
      isCopying = false
    }
    // Another folder was chosen meanwhile: this says nothing about it.
    guard folder.chosen?.savedAt == chosenAt else { return }
    switch result {
    case .success(let report):
      (latest, problem) = (report.latest, nil)
      if report.copied { note = report.note }
    case .failure(let problem): self.problem = problem
    }
  }

  @concurrent static func offMain<Value: Sendable>(_ work: @Sendable () -> Value) async -> Value {
    work()
  }
}
