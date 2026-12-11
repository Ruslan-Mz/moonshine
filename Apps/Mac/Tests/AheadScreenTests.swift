import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5), not the bundled copy.
private let aheadSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

private struct NotLoaded: Error {}

/// Demo through the model, its settings in `names`' language with the deadline tag mode on, so
/// both tags are read in that language (U-5, critic findings 3 and 4).
@MainActor private func demo(_ names: TagNames) async throws -> (AppModel, CountingSettings) {
  let settings = CountingSettings(nil)
  settings.storedRule = DeadlineRule(mode: .dueDateAndTag, tag: "", fallback: names.deadline)
  settings.storedMilestone = MilestoneRule(tag: "", fallback: names.milestone)
  let environment = try AppEnvironment.demo(snapshot: aheadSnapshot)
  let model = AppModel(isTestHost: true, settings: settings) {
    $0 == .demo ? environment : nil
  }
  await model.load()
  return (model, settings)
}

@MainActor private func overview(_ model: AppModel) throws -> Overview {
  guard case .loaded(let overview) = model.state else { throw NotLoaded() }
  return overview
}

/// 🤖 AI/ML, the line of `Workshop 2026` (`design/demo-data.md`).
private func aiml(_ overview: Overview) throws -> LineDetailScreen {
  let project = try #require(overview.workspace.projects.first { $0.title == "Workshop 2026" })
  guard case .line(let id) = project.line else { throw NotLoaded() }
  return try #require(LineDetailScreen(overview, line: id, workbook: .none))
}

/// Line detail's Ahead through the app (U-5, `design/screens/line-detail.md` § Ahead).
@Suite(.serialized) struct AheadScreenTests {
  static let english = Locale(identifier: "en")
  static let russian = Locale(identifier: "ru")

  // MARK: Demo, in both languages

  @MainActor @Test(arguments: [TagNames.english, TagNames.russian])
  func demoShowsTheWorkshopMilestoneInEitherLanguage(_ names: TagNames) async throws {
    let (model, _) = try await demo(names)
    let overview = try overview(model)
    #expect(overview.milestoneRule.tag == names.milestone)
    #expect(overview.deadlineRule.tag == names.deadline)
    let ahead = try aiml(overview).ahead
    let milestone = try #require(ahead.milestones.first)
    #expect(ahead.milestones.count == 1)
    #expect(milestone.title == "Workshop 2026")
    // Demo's now is Thursday 1 October; the workshop is Friday 16 October.
    #expect(milestone.daysLeft == 15)
    #expect(!milestone.isUrgent)
    #expect(milestone.steps.map(\.title) == ["Submit workshop abstract"])
    #expect(milestone.done == 0)
    #expect(ahead.nearest == milestone)
    #expect(ahead.next.count <= Overview.nextShown)
    #expect(!ahead.next.contains { $0.title == "Submit workshop abstract" })
    // Today's two deadlines stay amber in tag mode in either language (critic finding 4).
    #expect(overview.today().items.filter(\.isUrgent).count == 2)
  }

  @Test func theScreenCarriesCoresAhead() throws {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let calendar = Calendar.iso8601(in: zone)
    let now = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 12))!
    let day = { (offset: Int) in now.addingTimeInterval(Double(offset) * 86_400) }
    let violin = Line(
      id: .generate(), refs: [], key: "violin", name: "Violin", emoji: "🎻", block: "Creative",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    let tag = Tag(id: .generate(), refs: [], name: "milestone", parentID: nil, isMeta: false)
    func task(
      _ title: String, parent: TaskItemID? = nil, due: Date? = nil, planned: Date? = nil,
      tags: [TagID] = [], completed: Date? = nil
    ) -> TaskItem {
      TaskItem(
        id: .generate(), refs: [], title: title, projectID: nil, parentTaskID: parent,
        tagIDs: tags, status: completed == nil ? .available : .completed, flagged: false,
        plannedAt: planned, deferUntil: nil, dueAt: due, effectivePlannedAt: planned,
        effectiveDeferUntil: nil, effectiveDueAt: due, estimateMinutes: nil,
        completedAt: completed, modifiedAt: nil, occurrenceOf: nil, line: .line(violin.id))
    }
    let recital = task("Recital", due: day(-3), tags: [tag.id])
    let hall = task("Hall", parent: recital.id, due: day(-5), completed: day(-6))
    let poster = task("Poster", planned: day(2))
    let overview = Overview(
      workspace: Workspace(
        timeZone: zone, lines: [violin], tasks: [recital, hall, poster], tags: [tag]),
      now: now)
    let ahead = try #require(LineDetailScreen(overview, line: violin.id, workbook: .none)).ahead
    #expect(
      ahead.milestones == [
        .init(
          id: .task(recital.id), title: "Recital", due: day(-3), daysLeft: -3, isUrgent: true,
          steps: [.init(id: hall.id, title: "Hall", due: day(-5), isDone: true)])
      ])
    #expect(ahead.milestones.first?.done == 1)
    #expect(ahead.next == [.init(id: poster.id, title: "Poster", date: day(2), kind: .planned)])
    #expect(ahead.nearest?.title == "Recital")
    #expect(!ahead.isEmpty)
  }

  /// PR #94 round 1, decision 3: the header's milestone may be one Ahead leaves out.
  @Test func theHeaderCarriesAFarMilestone() throws {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let calendar = Calendar.iso8601(in: zone)
    let now = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 12))!
    let violin = Line(
      id: .generate(), refs: [], key: "violin", name: "Violin", emoji: "🎻", block: "Creative",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    let tag = Tag(id: .generate(), refs: [], name: "milestone", parentID: nil, isMeta: false)
    let due = now.addingTimeInterval(90 * 86_400)
    let album = TaskItem(
      id: .generate(), refs: [], title: "Album", projectID: nil, parentTaskID: nil,
      tagIDs: [tag.id], status: .available, flagged: false, plannedAt: nil, deferUntil: nil,
      dueAt: due, effectivePlannedAt: nil, effectiveDeferUntil: nil, effectiveDueAt: due,
      estimateMinutes: nil, completedAt: nil, modifiedAt: nil, occurrenceOf: nil,
      line: .line(violin.id))
    let overview = Overview(
      workspace: Workspace(timeZone: zone, lines: [violin], tasks: [album], tags: [tag]),
      now: now)
    let ahead = try #require(LineDetailScreen(overview, line: violin.id, workbook: .none)).ahead
    #expect(ahead.milestones.isEmpty)
    #expect(ahead.nearest?.title == "Album")
    #expect(ahead.nearest?.daysLeft == 90)
  }

  // MARK: Words (rule 8: neutral, never "missed" or "overdue")

  @Test func theWordsAreNeutralInEnglish() {
    let cases: [(Int, String)] = [
      (0, "today"), (1, "tomorrow"), (2, "in 2 days"), (5, "in 5 days"), (21, "in 21 days"),
      (70, "in 70 days"), (-1, "was due yesterday"), (-2, "was due 2 days ago"),
      (-21, "was due 21 days ago"),
    ]
    for (days, words) in cases {
      #expect(LineDetailFormat.aheadWords(days, locale: Self.english) == words)
    }
  }

  @Test func theWordsAreNeutralInRussian() {
    let cases: [(Int, String)] = [
      (0, "сегодня"), (1, "завтра"), (2, "через 2 дня"), (5, "через 5 дней"),
      (21, "через 21 день"), (-1, "срок был вчера"), (-3, "срок был 3 дня назад"),
      (-5, "срок был 5 дней назад"), (-21, "срок был 21 день назад"),
    ]
    for (days, words) in cases {
      #expect(LineDetailFormat.aheadWords(days, locale: Self.russian) == words)
    }
  }

  @Test func aDayOfAnotherYearShowsItsYear() {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let calendar = Calendar.iso8601(in: zone)
    let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
    let soon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12))!
    let next = calendar.date(from: DateComponents(year: 2027, month: 1, day: 5, hour: 12))!
    let format = { (date: Date) in
      LineDetailFormat.aheadDay(date, today: today, timeZone: zone, locale: Self.english)
    }
    #expect(!format(soon).isEmpty)
    #expect(!format(soon).contains("2026"))
    #expect(format(next).contains("2027"))
  }

  // MARK: Settings (critic finding 1; owner, 2026-12-10, answer 5)

  /// PR #94 round 1: the app's tag names follow the first localization the system chose.
  @Test func theAppsTagNamesFollowItsLanguage() {
    #expect(AppModel.tagNames(["ru"]) == .russian)
    #expect(AppModel.tagNames(["ru-RU", "en"]) == .russian)
    #expect(AppModel.tagNames(["en", "ru"]) == .english)
    #expect(AppModel.tagNames([]) == .english)
  }

  @Test func theTagsDefaultToTheLanguagesNamesAndAStoredNameIsKept() {
    let storage = RecordingStorage()
    let app = StandardSettings(storage: storage, isTestHost: false, names: .russian)
    #expect(app.milestoneRule == MilestoneRule(tag: "", fallback: "веха"))
    #expect(app.deadlineRule.tag == "срок")
    // A name saved before U-5 stays as saved, whatever the language.
    storage.set("deadline", forKey: "deadlineTag")
    #expect(app.deadlineRule.tag == "deadline")
    #expect(app.deadlineRule.typed == "deadline")
    app.setMilestoneRule(MilestoneRule(tag: " Goal ", fallback: "веха"))
    #expect(storage.string(forKey: "milestoneTag") == "Goal")
    #expect(app.milestoneRule.tag == "Goal")
    app.setMilestoneRule(MilestoneRule(tag: "", fallback: "веха"))
    #expect(storage.string(forKey: "milestoneTag") == "")
    #expect(app.milestoneRule.tag == "веха")
  }

  @Test func theTestHostReadsAndWritesNoTag() throws {
    try #require(AppModel.isTestHost)
    let storage = RecordingStorage()
    let host = StandardSettings(storage: storage, names: .russian)
    #expect(host.milestoneRule == MilestoneRule(tag: "", fallback: "веха"))
    #expect(host.deadlineRule == DeadlineRule(mode: .allDueDates, tag: "", fallback: "срок"))
    host.setMilestoneRule(MilestoneRule(tag: "Goal", fallback: "веха"))
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
  }

  /// Finding 1's scenario: clearing a typed name equal to the default is a change, and a mode
  /// switch with an untouched field stores no name.
  @MainActor @Test func clearingATypedDefaultNameStoresNoName() async throws {
    let settings = CountingSettings(nil)
    settings.storedRule = DeadlineRule(mode: .dueDateAndTag, tag: "срок", fallback: "срок")
    let model = AppModel(isTestHost: false, settings: settings) { _ in nil }
    #expect(model.commitDeadlineTag("срок") == "срок")
    #expect(settings.ruleWrites.isEmpty)
    #expect(model.commitDeadlineTag("") == "")
    #expect(settings.ruleWrites == [DeadlineRule(mode: .dueDateAndTag, tag: "", fallback: "срок")])
    #expect(model.deadlineRule.tag == "срок")

    let untouched = CountingSettings(nil)
    untouched.storedRule = DeadlineRule(mode: .allDueDates, tag: "", fallback: "срок")
    let other = AppModel(isTestHost: false, settings: untouched) { _ in nil }
    // The picker's path: the draft is the typed name, empty here.
    other.setDeadlineRule(
      DeadlineRule(mode: .dueDateAndTag, tag: "", fallback: other.deadlineRule.fallback))
    #expect(untouched.ruleWrites.map(\.typed) == [""])
    #expect(other.deadlineRule.tag == "срок")
  }

  /// The milestone tag commits through the model and rebuilds what is shown, without an import.
  @MainActor @Test func aCommittedMilestoneTagRebuildsWithoutAnImport() async throws {
    let (model, settings) = try await demo(.english)
    let outcomes = model.importOutcomes
    // An untouched, empty field writes nothing; a typed name, even the default's, is stored.
    #expect(model.commitMilestoneTag("  ") == "")
    #expect(settings.milestoneWrites.isEmpty)
    #expect(model.commitMilestoneTag(" Goal ") == "Goal")
    #expect(settings.milestoneWrites == [MilestoneRule(tag: "Goal", fallback: "milestone")])
    #expect(model.commitMilestoneTag("Goal") == "Goal")
    #expect(settings.milestoneWrites.count == 1)
    let goal = try overview(model)
    #expect(goal.milestoneRule.tag == "Goal")
    #expect(try aiml(goal).ahead.milestones.isEmpty)
    #expect(model.importOutcomes == outcomes)
    #expect(model.commitMilestoneTag("") == "")
    #expect(try aiml(try overview(model)).ahead.milestones.map(\.title) == ["Workshop 2026"])
  }

  @MainActor @Test func theMilestoneCaptionSaysWhenNoTagHasTheName() async throws {
    let (model, _) = try await demo(.russian)
    let workspace = try overview(model).workspace
    let veha = MilestoneRule(tag: "", fallback: "веха")
    #expect(MilestoneTagLine(rule: veha, workspace: workspace) == nil)
    let typo = MilestoneRule(tag: "Milestne", fallback: "веха")
    #expect(MilestoneTagLine(rule: typo, workspace: workspace) == .notFound("Milestne"))
    #expect(MilestoneTagLine(rule: typo, workspace: nil) == nil)
  }
}
