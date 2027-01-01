import AIAdapter
import Foundation
import MoonShineCore
import Observation
import Synchronization

/// What a Read needs of the app, for one source: a change of the source shown changes neither.
struct LogTextSource {
  let assistant: AssistantModel
  let isDemo: Bool
  /// What a request is built from at this moment; nil when the app is going away.
  let input: @MainActor (Locale) -> AssistantInput?
}

/// One text: in the window, or among the kept ones.
struct LogText: Identifiable, Redacted {
  /// Why there are no rows, or no new ones.
  enum Trouble: Hashable {
    case assistant(AIFailure)
    /// An answer came and could not be used.
    case reply(ExtractionProblem)
    /// The store did not take the text, so nothing was sent.
    case notKept
    /// The lines left out or the names switch changed while macOS asked for the key.
    case choicesChanged
    /// Demo never sends anything.
    case demo
  }

  struct Stored: Hashable, Redacted {
    let id: CaptureID
    let text: String
  }

  let id = UUID()
  /// What the field holds: the text, or the owner's edit of it.
  var text = ""
  /// What the store holds for it.
  var stored: Stored?
  /// The last answer that could be used. It stays when a Read of an edited text brings none.
  var reading: TextReading?
  /// The rows, not the field.
  var showsRows = false
  var trouble: Trouble?
  /// The day the owner chose before Read.
  var day: LocalDay?
  /// What stands in a Line field until it is left, and after that only what names no line.
  fileprivate(set) var lineTexts: [TextRowID: String] = [:]
  var writtenAt: Date?
  /// When the stored capture was read; nil while it is not. Its seven days count from here.
  var readAt: Date?
  /// The command an earlier ⌘↩ stored with other values.
  fileprivate var earlier: CommandID?
  /// The save under way or failed. The same text is tried again under its id, so a save that
  /// failed after writing is not stored twice; another text is another capture.
  fileprivate var attempt: Stored?

  /// Something visible: a text of spaces is none (LT4b, author 8).
  fileprivate var isVisible: Bool { text.contains { !$0.isWhitespace } }
  fileprivate var isEdited: Bool { reading.map { isVisible && $0.text != text } ?? false }
  fileprivate var captures: Set<CaptureID> { Set([stored?.id, attempt?.id].compactMap { $0 }) }

  /// The capture this text is stored as, and the one it takes the place of.
  fileprivate mutating func target() -> (id: CaptureID, replacing: CaptureID?) {
    if let stored, stored.text == text { return (stored.id, nil) }
    if let attempt, attempt.text == text { return (attempt.id, stored?.id) }
    let new = Stored(id: .generate(), text: text)
    attempt = new
    return (new.id, stored?.id)
  }

  /// New ids for the rows, and what stands typed in them goes along.
  fileprivate mutating func renewIDs() {
    guard let moved = reading?.renewIDs() else { return }
    lineTexts = Dictionary(
      uniqueKeysWithValues: lineTexts.compactMap { id, text in moved[id].map { ($0, text) } })
  }

  /// The text its rows were read from, as the store holds it.
  fileprivate func asRead() -> LogText? {
    guard let reading, let stored else { return nil }
    var text = LogText()
    text.text = stored.text
    text.stored = stored
    text.reading = reading
    text.showsRows = true
    text.writtenAt = writtenAt
    text.readAt = readAt
    return text
  }

  fileprivate mutating func wasStored(_ saved: Stored, at now: Date) {
    if stored?.id != saved.id { readAt = nil }
    stored = saved
    if attempt?.id == saved.id { attempt = nil }
    writtenAt = writtenAt ?? now
  }
}

extension LogText {
  /// As the store holds it: a read one with its rows, built again from the kept reply.
  fileprivate init(_ capture: Capture) {
    self.init()
    text = capture.text
    stored = Stored(id: capture.id, text: capture.text)
    writtenAt = capture.recordedAt
    readAt = capture.interpretedAt
    guard let kept = TextReading(kept: capture) else { return }
    switch kept.extraction {
    case .success:
      reading = kept
      showsRows = true
    case .failure(let problem): trouble = .reply(problem)
    }
  }
}

/// A text that waits in the list.
struct KeptText: Identifiable, Redacted {
  enum Content {
    case text(LogText)
    /// Its row in the store does not read: it can only be discarded.
    case unreadable(CaptureID)
  }

  let id: UUID
  var content: Content
  /// Until the window closes ⌘Z brings it back; then it is deleted.
  var isDiscarded = false

  var text: LogText? { if case .text(let text) = content { text } else { nil } }
  fileprivate var captures: Set<CaptureID> {
    switch content {
    case .text(let text): text.captures
    case .unreadable(let id): [id]
    }
  }

  fileprivate init(_ text: LogText, isDiscarded: Bool = false) {
    id = text.id
    content = .text(text)
    self.isDiscarded = isDiscarded
  }

  fileprivate init(_ item: CaptureItem) {
    switch item {
    case .read(let capture):
      let text = LogText(capture)
      id = text.id
      content = .text(text)
    case .unreadable(let capture, _):
      id = UUID()
      content = .unreadable(capture)
    }
  }
}

/// One press of Read, seen from off the main actor: a text discarded meanwhile is not sent, nor
/// one for which what goes has changed since the request was built.
private final class ReadCall: Sendable {
  enum Stop { case discarded, choicesChanged }

  let text: UUID
  let saved: LogText.Stored
  let replacing: CaptureID?
  /// The rows of the text before this edit stay, here and in the store, until new ones come.
  let isEdit: Bool
  private let state = Mutex((isWanted: true, stop: Stop?.none))

  init(text: UUID, saved: LogText.Stored, replacing: CaptureID?, isEdit: Bool) {
    self.text = text
    self.saved = saved
    self.replacing = replacing
    self.isEdit = isEdit
  }

  func want(_ wanted: Bool) { state.withLock { $0.isWanted = wanted } }
  /// Why it ended before the call.
  var stop: Stop? { state.withLock { $0.stop } }
  func goesOn(unchanged: Bool = true) -> Bool {
    state.withLock { state in
      if !unchanged { state.stop = .choicesChanged }
      if !state.isWanted { state.stop = .discarded }
      return state.stop == nil
    }
  }
}

/// Log by text's state for one source (`design/screens/log-by-text.md`; LT4b).
@MainActor @Observable
final class LogTextModel {
  /// Why Read is off.
  enum ReadStop: Hashable {
    case reading, nothing
    case tooLong(Int)
    /// The rows of this very text are there, or an edit is out of sight.
    case alreadyRead
  }

  enum Footer: Hashable {
    /// Nothing stored: this many rows need an answer.
    case toAnswer(Int)
    case notStored, earlierListStored, earlierNotUndone
  }

  enum Notice: Hashable {
    case stored(Stored)
    case undoFailed
    /// A text stays in memory only: its save failed on closing or on quitting.
    case notKept
    /// The same of one over the limit, which held a quit.
    case tooLong
  }

  /// What ⌘↩ stored.
  struct Stored: Hashable, Redacted {
    let entries: Int
    let minutes: Int
    let days: [LocalDay]
    let bed: Date?
    let wake: Date?
    let keptTexts: Int
  }

  enum KeptState: Hashable { case notRead, read, failed }

  /// A text only in memory that should be in the store.
  struct Unsaved: Hashable, Redacted {
    let id: UUID
    let text: String
  }

  @ObservationIgnored private weak var feed: SourceFeed?
  @ObservationIgnored var source: LogTextSource?
  /// Tests put a fake in the provider's place; the app sends to the one the press made.
  @ObservationIgnored var provider: @Sendable (any AIProvider) -> any AIProvider = { $0 }
  private(set) var locale = Locale.current
  private(set) var current = LogText()
  private(set) var kept: [KeptText] = []
  private(set) var keptState = KeptState.notRead
  /// Kept texts the store holds beyond the newest it lists.
  private var beyond = 0
  private(set) var footer: Footer?
  private(set) var notice: Notice?
  private(set) var isStoring = false

  /// One call at a time, in the window or out of it.
  private var call: ReadCall?
  @ObservationIgnored private var flow: LogByTextFlow?
  @ObservationIgnored private var reads: Task<Void, Never>?
  /// The mapping file's read at the window's opening, which Read and ⌘↩ wait for.
  @ObservationIgnored private var mapping: Task<Void, Never>?
  private var mappingReads = 0
  /// Texts to delete: out of the window and the list, until the store has done it.
  private var removals: [KeptText] = []
  /// What ⌘Z brings back, the last one first.
  @ObservationIgnored private var discards: [(id: UUID, wasOpen: Bool)] = []
  /// The store's writes, one after the other.
  @ObservationIgnored private var writes: Task<Void, Never>?
  private var writing = 0

  init(feed: SourceFeed) { self.feed = feed }

  // MARK: Reads

  private var overview: Overview? {
    if case .loaded(let overview)? = feed?.state { overview } else { nil }
  }
  private var environment: AppEnvironment? { feed?.environment }
  private var now: Date { feed?.clock.wall() ?? Date() }

  var lines: [Line]? { overview?.workspace.lines }
  var zone: TimeZone { overview?.workspace.timeZone ?? .current }
  /// The open text is being read.
  var isReading: Bool { call?.text == current.id }
  /// The mapping file or the stored hours are being read: ⌘↩ and Read wait.
  var isWaiting: Bool { mappingReads > 0 || feed?.hoursRead == .notReadYet }
  /// How many texts wait, the ones beyond the list too.
  var keptTotal: Int { kept.count { !$0.isDiscarded } + beyond }

  var readStop: ReadStop? {
    if call != nil || isStoring { return .reading }
    guard current.isVisible else { return .nothing }
    let count = current.text.unicodeScalars.count
    guard count <= TextExtraction.maxTextScalars else { return .tooLong(count) }
    if let reading = current.reading, current.showsRows || reading.text == current.text {
      return .alreadyRead
    }
    return nil
  }

  /// An edit he did not read stands behind the rows (owner, 2027-01-01).
  var waitingEdit: Bool { current.showsRows && current.isEdited }

  /// The rows checked at this moment; nil while the field is open.
  var check: TextReadingCheck? {
    guard current.showsRows, let reading = withTypedLines(current) else { return nil }
    return check(reading)
  }

  private func check(_ reading: TextReading) -> TextReadingCheck? {
    guard let context = context() else { return nil }
    // The days it touches are known only from a first check; their stored time is then compared.
    let days = reading.recheck(context, now: now).days
    return reading.recheck(self.context(context, comparedWith: days), now: now)
  }

  private struct ContextKey: Equatable {
    let feed: Int
    let locale: Locale
  }
  @ObservationIgnored private var built: (key: ContextKey, context: TextReadingContext)?

  /// From what the feed holds now, built again only when that changes, never per keystroke.
  private func context() -> TextReadingContext? {
    // Read through the observed properties, so a view that shows it follows their changes.
    guard let overview, let feed else { return nil }
    let rows = feed.timeRows
    let mapping = feed.timeLogMapping.map(AddTimeModel.mappingState) ?? .absent
    let key = ContextKey(feed: feed.revision, locale: locale)
    if let built, built.key == key { return built.context }
    let lines = overview.workspace.lines
    let context = TextReadingContext(
      zone: overview.workspace.timeZone, lines: AssistantInput.lines(of: overview.workspace),
      activities: ActivityLines(
        mapping: mapping, lines: lines, typed: rows,
        phone: overview.logged.entries.filter { $0.source == .atimelogger }),
      categoryNames: TimeWeekScreen.categoryNames(locale), stored: [])
    built = (key, context)
    return context
  }

  /// A day outside what the app reads is not given, so Core names it as not compared.
  private func context(_ base: TextReadingContext, comparedWith days: Set<LocalDay>)
    -> TextReadingContext
  {
    guard let overview, let feed,
      let read = LoggedTime.readDays(workspace: overview.workspace, now: now)
    else { return base }
    let (unread, failed) = (feed.unreadTimeDays, feed.timeReadFailed)
    let stored = days.filter(read.contains).sorted().map { day in
      AddTimeDay(
        day: day, zone: base.zone, entries: overview.logged.entries,
        readState: AddTimeModel.readState(unread: unread, failed: failed, day: day))
    }
    return TextReadingContext(
      zone: base.zone, lines: base.lines, activities: base.activities,
      categoryNames: base.categoryNames, stored: stored)
  }

  /// The day over the rows or the field: the rows' own, else the one he set, else Add time's.
  var shownDay: LocalDay? {
    guard let zone = overview?.workspace.timeZone else { return nil }
    return check?.day ?? current.day ?? AddTimeDraft.defaultDay(now: now, zone: zone)
  }

  // MARK: The window

  /// Reads the mapping file again, and the kept texts. Returns when both have been read.
  func windowOpened(locale: Locale) async {
    self.locale = locale
    notice = nil
    footer = nil
    let reading = readMapping()
    let listing = Task { await readKept() }
    await reading.value
    await listing.value
  }

  /// The count falls inside the task, so a press that waited for it finds it read.
  private func readMapping() -> Task<Void, Never> {
    mappingReads += 1
    let reading = Task {
      await feed?.readTimeLogMapping()
      mappingReads -= 1
    }
    mapping = reading
    return reading
  }

  /// The texts the store holds, beside those in memory, which know more: his corrections, an edit.
  private func readKept() async {
    await writes?.value
    guard let store = environment?.captures else { return }
    let cutoff = now.addingTimeInterval(-Capture.keptAfterReading)
    _ = try? await store.purgeCaptures(interpretedBefore: cutoff)
    guard let open = try? await store.openCaptures(limit: OpenCaptures.maxListed) else {
      keptState = .failed
      return
    }
    func isOver(_ readAt: Date?) -> Bool { readAt.map { $0 < cutoff } ?? false }
    // A purge that failed leaves a text past its days: it is not offered all the same.
    let items = open.items.filter { item in
      if case .read(let capture) = item { !isOver(capture.interpretedAt) } else { true }
    }
    kept = kept.compactMap { waiting in
      guard var text = waiting.text, text.stored != nil, isOver(text.readAt) else {
        return waiting
      }
      // What he wrote since is only here: it stays, the read text it came from is gone.
      guard text.text != text.stored?.text else { return nil }
      text.stored = nil
      text.readAt = nil
      return KeptText(text, isDiscarded: waiting.isDiscarded)
    }
    let known = (kept + removals).reduce(into: current.captures) { $0.formUnion($1.captures) }
    let listed = Set(open.items.map(\.id))
    beyond = max(0, open.total - listed.union(known.filter { !isUnsavedID($0) }).count)
    kept += items.filter { !known.contains($0.id) }.map(KeptText.init)
    sortKept()
    keptState = .read
  }

  /// An id only tried, never known to be stored.
  private func isUnsavedID(_ id: CaptureID) -> Bool {
    let texts = [current] + (kept + removals).compactMap(\.text)
    return texts.contains { $0.attempt?.id == id }
  }

  /// The oldest night first; one that does not read last.
  private func sortKept() {
    kept.sort { ($0.text?.writtenAt ?? .distantFuture) < ($1.text?.writtenAt ?? .distantFuture) }
  }

  /// Keeps an unread text and deletes what was discarded. An edit of a read text waits in memory
  /// (owner, 2027-01-01).
  func windowClosed() {
    setAside()
    sweepDiscarded()
    queueWrites(saves: toSave(edits: false))
  }

  /// The open text goes to the list. An empty field gives the text it held back; with none, it is
  /// no text.
  private func setAside() {
    var text = current
    current = LogText()
    footer = nil
    if !text.isVisible {
      guard let held = text.reading?.text ?? text.stored?.text else { return }
      text.text = held
      text.showsRows = text.reading != nil
    }
    text.writtenAt = text.writtenAt ?? now
    kept.append(KeptText(text))
    sortKept()
  }

  // MARK: The text

  /// The open text may change: no call reads it, and ⌘↩ is not storing it.
  private var isOpen: Bool { !isReading && !isStoring }

  func write(_ text: String) {
    guard isOpen, !current.showsRows else { return }
    current.text = text
  }

  /// Esc in an open field over rows. What he changed waits behind them.
  func showRows() {
    guard isOpen, let reading = current.reading else { return }
    if !current.isVisible { current.text = reading.text }
    current.showsRows = true
  }

  /// ⌥⌘E.
  func editText() {
    guard isOpen else { return }
    current.showsRows = false
    footer = nil
  }

  /// ⌘V in the list, and the empty field under it.
  func startNew(_ text: String = "") {
    guard !isStoring else { return }
    setAside()
    current.text = text
  }

  func choose(_ id: UUID) {
    guard !isStoring, let index = kept.firstIndex(where: { $0.id == id && !$0.isDiscarded }),
      let text = kept[index].text
    else { return }
    kept.remove(at: index)
    setAside()
    current = text
  }

  /// The open text: out of the window now, deleted when it closes.
  func discard() {
    guard !isStoring else { return }
    let id = current.id
    setAside()
    discard(id, wasOpen: true)
  }

  func discard(_ id: UUID) { discard(id, wasOpen: false) }

  private func discard(_ id: UUID, wasOpen: Bool) {
    guard let index = kept.firstIndex(where: { $0.id == id && !$0.isDiscarded }) else { return }
    kept[index].isDiscarded = true
    if call?.text == id { call?.want(false) }
    discards.append((id, wasOpen))
  }

  func undoDiscard() {
    guard !isStoring, let last = discards.popLast(),
      let index = kept.firstIndex(where: { $0.id == last.id })
    else { return }
    kept[index].isDiscarded = false
    if call?.text == last.id { call?.want(true) }
    if last.wasOpen, !current.isVisible, current.reading == nil { choose(last.id) }
  }

  /// ⌘[ ⌘]: within the days the app reads, never past today. His day replaces the text's.
  func step(by delta: Int) {
    guard isOpen, let overview, let day = shownDay?.adding(days: delta),
      LoggedTime.readDays(workspace: overview.workspace, now: now)?.contains(day) == true
    else { return }
    current.day = day
    current.reading?.day = day
    clearRefusal()
  }

  /// Every correction of a row.
  func correct(_ change: (inout TextReading) -> Void) {
    guard isOpen, current.showsRows, var reading = current.reading else { return }
    change(&reading)
    current.reading = reading
    clearRefusal()
  }

  /// One of a row's open answers.
  func answer(_ id: TextRowID, _ answer: LogTextAnswer) {
    correct { reading in
      switch answer {
      case .line(let subject): reading.pick(id, subject: subject)
      case .value(let field, let value): reading.settle(id, field, to: value)
      case .boundary(let boundary): reading.answer(id, boundary: boundary)
      }
    }
    if isOpen { current.lineTexts[id] = nil }
  }

  /// A Line field's text. One that names a line counts as his pick while it stands there, and is
  /// one when the field is left; another names none, and stored without it the row would say what
  /// he did not mean: it blocks ⌘↩.
  func typeLine(_ id: TextRowID, _ text: String) {
    guard isOpen, current.showsRows else { return }
    current.lineTexts[id] = text
    clearRefusal()
  }

  /// The reading with the lines that stand typed: what the rows show and ⌘↩ stores.
  private func withTypedLines(_ text: LogText) -> TextReading? {
    guard var reading = text.reading else { return nil }
    for (id, typed) in text.lineTexts {
      if case .chosen(let subject) = lineChoice(typed) { reading.pick(id, subject: subject) }
    }
    return reading
  }

  private func lineChoice(_ text: String) -> LineChoice {
    AddTimeLineText.choice(text, lines: lines ?? [], locale)
  }

  /// The keyboard left the field: only a text that names no line stays in it.
  func leaveLine(_ id: TextRowID) {
    guard isOpen, let text = current.lineTexts[id] else { return }
    switch lineChoice(text) {
    case .unknown: return
    case .chosen(let subject): current.reading?.pick(id, subject: subject)
    case .fromActivity: break
    }
    current.lineTexts[id] = nil
  }

  /// The rows in words; `typing` is the row whose fields are typed in. After a refused ⌘↩ it
  /// says what it asks all the same.
  func page(typing: TextRowID? = nil) -> LogTextPage? {
    guard let check, let reading = withTypedLines(current), let overview else { return nil }
    return LogTextPage(
      check, of: reading, lineTexts: unknownLines(current), typing: footer == nil ? typing : nil,
      lines: overview.workspace.lines, zone: overview.workspace.timeZone, now: now, locale: locale)
  }

  /// By row, the Line fields' texts that name no line.
  private func unknownLines(_ text: LogText) -> [TextRowID: String] {
    text.lineTexts.filter { if case .unknown = lineChoice($0.value) { true } else { false } }
  }

  /// "Undo the earlier list" stays until it is done.
  private func clearRefusal() {
    switch footer {
    case .toAnswer, .notStored: footer = nil
    case .earlierListStored, .earlierNotUndone, nil: break
    }
  }

  /// The text of this id, wherever it is now.
  private func change(_ id: UUID, _ change: (inout LogText) -> Void) -> Bool {
    if current.id == id {
      change(&current)
      return true
    }
    guard let index = kept.firstIndex(where: { $0.id == id }), var text = kept[index].text else {
      return false
    }
    change(&text)
    kept[index].content = .text(text)
    return true
  }

  private func text(_ id: UUID) -> LogText? {
    current.id == id ? current : kept.first { $0.id == id && !$0.isDiscarded }?.text
  }

  // MARK: Read

  /// One press is one call. Consent, model and effort are the press's; the lines, the names and
  /// the reading's own lookup come from one mapping, read before any of them is (LT4b, author 1).
  func read() {
    guard readStop == nil, let source, let environment else { return }
    let target = current.target()
    let isEdit = current.isEdited
    let call = ReadCall(
      text: current.id, saved: .init(id: target.id, text: current.text),
      replacing: isEdit ? nil : target.replacing, isEdit: isEdit)
    self.call = call
    current.trouble = nil
    notice = nil
    let press = source.assistant.reading(isDemo: source.isDemo)
    let flow = flow ?? LogByTextFlow(store: environment.captures, now: environment.clock.wall)
    self.flow = flow
    reads = Task { await read(call, press, source, flow) }
  }

  private func read(
    _ call: ReadCall, _ press: AssistantReading, _ source: LogTextSource, _ flow: LogByTextFlow
  ) async {
    await mapping?.value
    // An edit taken out of the store again after a Read that failed.
    await writes?.value
    // A file that did not read may have been corrected since: this press looks again.
    if case .failure(let failure)? = feed?.timeLogMapping,
      case .invalid = AddTimeModel.mappingState(.failure(failure))
    {
      await readMapping().value
    }
    guard call.goesOn() else {
      self.call = nil
      return
    }
    guard let input = source.input(locale), let context = context() else {
      self.call = nil
      _ = change(call.text) { $0.trouble = .assistant(.linesUnreadable) }
      return
    }
    var names: [String] = []
    if case .names(let known)? = input.names { names = known }
    let provider = provider
    // Counted in the turn the request's input is taken in, so a later change is seen.
    let choices = source.assistant.choices
    let counted = choices.count
    let outcome = try? await flow.read(
      call.saved.text, capture: call.saved.id, replacing: call.replacing,
      input: LogByTextInput(
        context: context, leftOut: input.leftOut, names: names, effort: press.effort),
      consent: press.consent,
      makeProvider: {
        await press.makeProvider(
          isWanted: { call.goesOn(unchanged: choices.count == counted) }
        ).map(provider)
      })
    self.call = nil
    apply(outcome, of: call, isDemo: source.isDemo)
    // Only what the provider or the key said of this press; a store that failed says nothing of
    // either (LT4b, author 5).
    guard !source.isDemo, call.stop == nil else { return }
    switch outcome {
    case .read: await source.assistant.record(nil, of: press)
    case .failed(let failure): await source.assistant.record(failure, of: press)
    case .busy, nil: break
    }
  }

  private func apply(_ outcome: LogByTextOutcome?, of call: ReadCall, isDemo: Bool) {
    let now = now
    var before: LogText?
    var isUnread = false
    let found = change(call.text) { text in
      // Unless quitting has put the edit in the read text's place meanwhile.
      let staysInMemory = call.isEdit && text.stored?.id != call.saved.id
      switch outcome {
      case nil:
        text.trouble = .notKept
        return
      case .busy: return
      case .failed(let failure):
        switch call.stop {
        case .discarded: break
        case .choicesChanged: text.trouble = .choicesChanged
        case nil: text.trouble = isDemo ? .demo : .assistant(failure)
        }
        isUnread = staysInMemory
      case .read(var reading):
        switch reading.extraction {
        // The rows there were stay, and Read is on again (LT4b, author 3).
        case .failure(let problem):
          text.trouble = .reply(problem)
          isUnread = staysInMemory
        case .success:
          if staysInMemory { before = text.asRead() }
          reading.day = text.day
          text.reading = reading
          text.showsRows = true
          text.earlier = nil
        }
      }
      guard !isUnread else { return }
      text.wasStored(call.saved, at: now)
      if case .read = outcome { text.readAt = now }
    }
    if let before {
      // The new rows are here: the text they replace goes. One that can't be deleted is offered.
      removals.append(KeptText(before))
      queueWrites(saves: [])
    }
    if isUnread { takeOut(call) }
    guard !found else { return }
    // Deleted while it was read: what this press stored goes too.
    var gone = LogText()
    gone.text = call.saved.text
    gone.stored = call.saved
    removals.append(KeptText(gone))
    queueWrites(saves: [])
  }

  // MARK: Writes

  /// An edit whose Read brought no rows leaves the store and waits in memory, as one not read
  /// (owner, 2027-01-01, PR #146 round 1). Unless a save put it in the read text's place first.
  private func takeOut(_ call: ReadCall) {
    let previous = writes
    writing += 1
    writes = Task {
      await previous?.value
      if text(call.text)?.stored?.id != call.saved.id {
        try? await environment?.captures.deleteCapture(call.saved.id)
      }
      writing -= 1
    }
  }

  /// Texts only in memory that should be in the store. Quitting keeps the state he left: an edit
  /// in the open field takes the read text's place, one behind the rows goes (owner, 2027-01-01).
  /// One over the limit is among them, though it can't be kept: it holds a quit too.
  func unsaved(edits: Bool) -> [Unsaved] {
    onlyInMemory(edits: edits).map { Unsaved(id: $0.id, text: $0.text) }
  }

  private func onlyInMemory(edits: Bool) -> [LogText] {
    ([current] + kept.filter { !$0.isDiscarded }.compactMap(\.text)).filter {
      isOnlyInMemory($0, edits: edits)
    }
  }

  private func isOnlyInMemory(_ text: LogText, edits: Bool) -> Bool {
    guard text.isVisible, text.stored?.text != text.text else { return false }
    return text.reading == nil || (edits && !text.showsRows && text.isEdited)
  }

  private func toSave(edits: Bool) -> [LogText] {
    onlyInMemory(edits: edits).filter { TextExtraction.checkText($0.text) == nil }
  }

  var hasWrites: Bool {
    writing > 0 || !removals.isEmpty || kept.contains(where: \.isDiscarded)
      || !unsaved(edits: true).isEmpty
  }

  /// From here on ⌘Z brings none of them back.
  private func sweepDiscarded() {
    removals += kept.filter(\.isDiscarded)
    kept.removeAll(where: \.isDiscarded)
    discards = []
  }

  private func queueWrites(saves texts: [LogText], edits: Bool = false) {
    let saves = texts.map(\.id)
    guard !saves.isEmpty || !removals.isEmpty else { return }
    let previous = writes
    writing += 1
    writes = Task {
      await previous?.value
      for id in saves { await save(id, edits: edits) }
      await deleteDiscarded()
      writing -= 1
    }
  }

  private func save(_ id: UUID, edits: Bool) async {
    guard let store = environment?.captures, var text = text(id),
      isOnlyInMemory(text, edits: edits), TextExtraction.checkText(text.text) == nil
    else { return }
    let target = text.target()
    let saved = LogText.Stored(id: target.id, text: text.text)
    _ = change(id) { $0.attempt = text.attempt }
    let now = now
    do {
      let capture = try Capture.new(id: saved.id, text: saved.text, at: now)
      try await store.saveCapture(capture, replacing: target.replacing)
      _ = change(id) { $0.wasStored(saved, at: now) }
    } catch {
      notice = .notKept
    }
  }

  /// A deletion that fails leaves the text: it is offered again.
  private func deleteDiscarded() async {
    while let next = removals.first {
      var failed = environment == nil
      for id in next.captures {
        do { try await environment?.captures.deleteCapture(id) } catch { failed = true }
      }
      removals.removeAll { $0.id == next.id }
      guard failed else { continue }
      var back = next
      back.isDiscarded = false
      kept.append(back)
      sortKept()
    }
  }

  /// Until the Read under way and every write have ended.
  func settled() async {
    while true {
      let (read, write) = (reads, writes)
      await read?.value
      await write?.value
      if read == reads, write == writes { return }
    }
  }

  /// At quitting: the texts never read, and with `edits` those that take a read text's place.
  func saveForQuit(edits: Bool) async {
    queueWrites(saves: toSave(edits: edits), edits: edits)
    await writes?.value
  }

  /// The quit goes on: what was discarded is deleted.
  func deleteForQuit() async {
    sweepDiscarded()
    queueWrites(saves: [])
    await writes?.value
  }

  /// The quit was held: a text could not be kept in time, or is too long to be.
  func quitWasHeld() {
    notice = toSave(edits: true).isEmpty ? .tooLong : .notKept
  }

  // MARK: Confirm and undo

  /// ⌘↩: the whole list as one command, or nothing. True when it is stored.
  @discardableResult
  func confirm(undoManager: UndoManager?) async -> Bool {
    guard isOpen, current.showsRows, current.reading != nil, let bus = environment?.bus else {
      return false
    }
    isStoring = true
    defer { isStoring = false }
    await mapping?.value
    guard !isWaiting else { return false }
    guard current.earlier == nil else {
      footer = .earlierListStored
      return false
    }
    // The open text stays the open one meanwhile, unless the window closes: then it is in the list.
    let id = current.id
    while let text = text(id), var reading = withTypedLines(text) {
      reading.confirms(text.stored?.id)
      guard let check = check(reading) else { return false }
      let unknown = unknownLines(text)
      let count = check.rows.count { !$0.problems.isEmpty || unknown[$0.id] != nil }
      guard let command = check.command, count == 0 else {
        footer = count > 0 ? .toAnswer(count) : nil
        return false
      }
      switch AddTimeStoreResult(await Self.result { try await bus.run(command) }) {
      case .stored:
        wasConfirmed(text, command, undoManager)
        await feed?.timeChanged()
        return true
      case .earlierListStored:
        _ = change(id) { $0.earlier = command.id }
        footer = .earlierListStored
        return false
      case .earlierListUndone:
        // Undone before: the same list is stored again under new ids (LT2b).
        _ = change(id) { $0.renewIDs() }
      case .notStored:
        footer = .notStored
        // A store that failed may still have written: Time shows what it holds.
        await feed?.timeChanged()
        return false
      }
    }
    return false
  }

  private func wasConfirmed(_ text: LogText, _ command: LogEntries, _ undoManager: UndoManager?) {
    if current.id == text.id { current = LogText() }
    kept.removeAll { $0.id == text.id }
    footer = nil
    let boundaries = command.boundaries.map(\.value)
    notice = .stored(
      Stored(
        entries: command.entries.count,
        minutes: command.entries.reduce(0) { $0 + $1.value.minutes },
        days: Set(command.entries.map(\.value.day) + boundaries.map(\.day)).sorted(),
        bed: boundaries.first { $0.kind == .bed }?.at,
        wake: boundaries.last { $0.kind == .wake }?.at, keptTexts: keptTotal))
    guard let undoManager else { return }
    undoManager.registerUndo(withTarget: self) { model in
      Task { await model.undo(command.id, text) }
    }
    undoManager.setActionName(String(localized: "Add Time"))
  }

  /// "Undo the earlier list": then ⌘↩ stores this one under new ids.
  func undoEarlier() async {
    guard isOpen, let id = current.earlier, let bus = environment?.bus else { return }
    isStoring = true
    defer { isStoring = false }
    let text = current.id
    switch AddTimeUndoResult(await Self.result { try await bus.undo(id) }) {
    case .undone:
      _ = change(text) {
        $0.earlier = nil
        $0.renewIDs()
      }
      footer = nil
    case .notUndone: footer = .earlierNotUndone
    }
    await feed?.timeChanged()
  }

  /// ⌘Z after ⌘↩: the text and its rows are back while the app runs, and no longer in the store
  /// (spec LT4b).
  func undo(_ id: CommandID, _ text: LogText) async {
    guard let bus = environment?.bus else { return }
    guard AddTimeUndoResult(await Self.result { try await bus.undo(id) }) == .undone else {
      notice = .undoFailed
      return
    }
    var back = text
    back.stored = nil
    back.attempt = nil
    back.renewIDs()
    notice = nil
    if !current.isVisible, current.captures.isEmpty, !isStoring {
      current = back
    } else {
      kept.append(KeptText(back))
      sortKept()
    }
    await feed?.timeChanged()
  }

  private static func result(_ run: () async throws -> CommandOutcome) async -> Result<
    CommandOutcome, any Error
  > {
    do { return .success(try await run()) } catch { return .failure(error) }
  }
}
