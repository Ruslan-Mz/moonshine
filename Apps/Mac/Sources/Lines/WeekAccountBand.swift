import MoonShineCore
import SwiftUI

/// Where the band's pieces stand, in points (`design/components.md` § WeekAccount, PR #127): one
/// scale in minutes over the width, which shrinks so a plan or a week past 168 h still fits.
struct WeekAccountLayout: Equatable {
  enum Kind: Hashable {
    case sleep
    case line(LineID)
    /// The lines no longer in the budget note.
    case removed
    case lifeOps
    case leaks
    case notMapped
    case notTracked
  }

  struct Segment: Hashable {
    let kind: Kind
    let x: CGFloat
    let width: CGFloat
    let minutes: Int
    /// The first piece of a tier after another: a wider gap before it.
    let startsTier: Bool
  }

  /// A budget's graduation under the plan line.
  struct Mark: Hashable {
    let line: LineID
    let x: CGFloat
    let minutes: Int
    /// The last budget of its tier: a longer graduation.
    let endsTier: Bool
  }

  let width: CGFloat
  /// Points per minute.
  let scale: CGFloat
  /// The end of the week, 168 h.
  let wall: CGFloat
  /// The plan line's ticks: after sleep and after the budgets.
  let sleepEnd: CGFloat
  let budgetsEnd: CGFloat
  let marks: [Mark]
  /// Empty with no hours.
  let segments: [Segment]
  /// Where the week's hours end; so far's rest of the week is `track` up to the wall.
  let weekEnd: CGFloat

  init(_ account: WeekAccount, width: CGFloat) {
    let width = max(width, 1)
    let plan = account.plan
    let sleep = plan.sleep?.minutes ?? 0
    var parts: [(Kind, Int, LineTier.Kind?)] = []
    if let week = account.week {
      parts.append((.sleep, week.sleep, nil))
      for piece in week.lines {
        parts.append((piece.line.map(Kind.line) ?? .removed, piece.minutes, piece.tier))
      }
      parts += [
        (.lifeOps, week.lifeOps, nil), (.leaks, week.leaks, nil),
        (.notMapped, week.notMapped, nil), (.notTracked, week.notTracked, nil),
      ]
    }
    let weekMinutes = parts.reduce(0) { $0 + $1.1 }
    let span = max(WeekAccount.weekMinutes, sleep + plan.total, weekMinutes)
    let scale = width / CGFloat(span)
    self.width = width
    self.scale = scale
    wall = CGFloat(WeekAccount.weekMinutes) * scale
    sleepEnd = CGFloat(sleep) * scale
    budgetsEnd = CGFloat(sleep + plan.total) * scale

    var marks: [Mark] = []
    var at = sleep
    for (index, budget) in plan.budgets.enumerated() {
      at += budget.minutes
      let next = plan.budgets.indices.contains(index + 1) ? plan.budgets[index + 1].tier : nil
      marks.append(
        Mark(
          line: budget.line, x: CGFloat(at) * scale, minutes: budget.minutes,
          endsTier: next != budget.tier))
    }
    self.marks = marks

    var segments: [Segment] = []
    var start = 0
    var tier: LineTier.Kind?
    for (kind, minutes, pieceTier) in parts where minutes > 0 {
      let startsTier: Bool
      switch kind {
      case .line, .removed: startsTier = tier != nil && tier != pieceTier
      default: startsTier = false
      }
      if case .line = kind { tier = pieceTier } else if kind == .removed { tier = nil }
      segments.append(
        Segment(
          kind: kind, x: CGFloat(start) * scale, width: CGFloat(minutes) * scale,
          minutes: minutes, startsTier: startsTier))
      start += minutes
    }
    self.segments = segments
    weekEnd = CGFloat(start) * scale
  }

  /// The x of the first segment of `kinds`, for the labels under the week.
  func start(of kinds: (Kind) -> Bool) -> CGFloat? {
    segments.first { kinds($0.kind) }?.x
  }
}

/// `lines-2.md` § 1 The week, above today's table (L-1): `Plan` over `Average` on one scale of 168
/// hours. The table's chosen line shows its piece and its graduation in `accent`; a click on a
/// piece chooses its line. Only the band's numbers, no judgement of the plan (CLAUDE.md rule 8).
struct WeekAccountBand: View {
  let account: WeekAccount
  /// Names for the tooltips, by line.
  let names: [LineID: String]
  let budgetNote: NoteID?
  let unreadable: Bool
  let timeZone: TimeZone
  let chosen: LineID?
  let choose: (LineID) -> Void
  @Environment(\.locale) private var locale
  @Environment(\.openTarget) private var openTarget

  static let labelWidth: CGFloat = 112
  private static let planLine: CGFloat = 24
  private static let weekTop: CGFloat = 40
  private static let weekHeight: CGFloat = 18

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .top, spacing: 12) {
        captions
        GeometryReader { proxy in
          let layout = WeekAccountLayout(account, width: proxy.size.width - wallLabelWidth)
          ZStack(alignment: .topLeading) {
            drawing(layout)
            labels(layout)
            hits(layout)
          }
        }
        .frame(height: 80)
      }
      if let week = account.week {
        let parts = WeekAccountWords.parts(week, locale)
        if !parts.isEmpty {
          Text(verbatim: parts).font(.callout).foregroundStyle(.secondary)
            .padding(.leading, Self.labelWidth + 12)
        }
      }
      if unreadable {
        Text("Stored hours can't be read — totals may be short")
          .font(.callout).foregroundStyle(.secondary)
          .padding(.leading, Self.labelWidth + 12)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.band)
  }

  /// Room after the wall for `168 h` and `in parallel …`.
  private var wallLabelWidth: CGFloat { (account.week?.inParallel ?? 0) > 0 ? 150 : 48 }

  private var captions: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("Plan").fontWeight(.semibold)
        .accessibilityLabel(Text(verbatim: WeekAccountWords.planSentence(account.plan, locale)))
      if let budgetNote {
        Button("Budget note") { openTarget(.note(budgetNote)) }
          .buttonStyle(.link)
          .keyboardShortcut(.return, modifiers: .command)
          .help(Text("Open budget note"))
      } else {
        Text("Budget note not known yet").foregroundStyle(.secondary)
      }
      Spacer(minLength: 6)
      if account.week != nil {
        Text(verbatim: WeekAccountWords.mode(account.mode, locale)).fontWeight(.semibold)
          .accessibilityLabel(
            Text(
              verbatim: WeekAccountWords.weekSentence(account, timeZone: timeZone, locale) ?? ""))
        if let weeks = WeekAccountWords.weeks(account.mode, timeZone: timeZone, locale) {
          Text(verbatim: weeks).foregroundStyle(.secondary)
        }
      }
    }
    .font(.callout)
    .frame(width: Self.labelWidth, height: 80, alignment: .topLeading)
  }

  private func drawing(_ layout: WeekAccountLayout) -> some View {
    Canvas { context, _ in
      let line = Self.planLine
      // The plan: solid to the budgets' end, dotted to the week's end.
      var solid = Path()
      solid.move(to: CGPoint(x: 0, y: line))
      solid.addLine(to: CGPoint(x: layout.budgetsEnd, y: line))
      context.stroke(solid, with: .style(.secondary), lineWidth: 1)
      if layout.budgetsEnd < layout.wall {
        var dotted = Path()
        dotted.move(to: CGPoint(x: layout.budgetsEnd, y: line))
        dotted.addLine(to: CGPoint(x: layout.wall, y: line))
        context.stroke(
          dotted, with: .style(.secondary), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
      }
      for x in [0, layout.sleepEnd, layout.budgetsEnd] {
        context.fill(
          Path(CGRect(x: max(x - 1, 0), y: line - 5.5, width: 2, height: 11)),
          with: .style(.secondary))
      }
      for mark in layout.marks {
        let height: CGFloat = mark.endsTier ? 6 : 4
        let chosen = mark.line == chosen
        context.fill(
          Path(
            CGRect(
              x: mark.x - (chosen ? 1.5 : 0.5), y: line, width: chosen ? 3 : 1,
              height: height + (chosen ? 2 : 0))),
          with: chosen ? .color(.accentColor) : .style(.tertiary))
      }
      // The week.
      let top = Self.weekTop
      if case .soFar = account.mode, layout.weekEnd < layout.wall {
        context.fill(
          Path(
            CGRect(
              x: layout.weekEnd, y: top, width: layout.wall - layout.weekEnd,
              height: Self.weekHeight)), with: .color(Tokens.track))
      }
      for segment in layout.segments {
        let gap: CGFloat = segment.startsTier ? 3 : 1
        let rect = CGRect(
          x: segment.x + (segment.x > 0 ? gap : 0), y: top,
          width: max(segment.width - (segment.x > 0 ? gap : 0), 0.5), height: Self.weekHeight)
        switch segment.kind {
        case .notTracked: Self.hatch(rect, in: &context)
        case .line(let id) where id == chosen: context.fill(Path(rect), with: .color(.accentColor))
        case .line, .removed: context.fill(Path(rect), with: .color(Tokens.hoursMark))
        case .sleep, .lifeOps, .leaks, .notMapped:
          context.fill(Path(rect), with: .color(Tokens.loadSegment))
        }
      }
      // The end of the week, through both rows.
      let wallHeight = top + Self.weekHeight - line + 14
      context.fill(
        Path(CGRect(x: layout.wall - 1, y: line - 10, width: 2, height: wallHeight)),
        with: .style(.secondary))
    }
    .accessibilityHidden(true)
  }

  private static func hatch(_ rect: CGRect, in context: inout GraphicsContext) {
    context.stroke(Path(rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(Tokens.hatch), lineWidth: 1)
    var lines = Path()
    var x = rect.minX - rect.height
    while x < rect.maxX {
      lines.move(to: CGPoint(x: x, y: rect.maxY))
      lines.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
      x += 5
    }
    var clipped = context
    clipped.clip(to: Path(rect))
    clipped.stroke(lines, with: .color(Tokens.hatch), lineWidth: 1)
  }

  /// Over the plan and under the week, in one regular style (`components.md` sets the numbers
  /// semibold; not yet here).
  private func labels(_ layout: WeekAccountLayout) -> some View {
    let plan = account.plan
    return ZStack(alignment: .topLeading) {
      if let sleep = plan.sleep {
        label(
          WeekAccountWords.joined(
            [WeekAccountWords.sleep(sleep.minutes, locale), WeekAccountWords.asSlept(locale)],
            locale),
          x: 0, width: max(layout.sleepEnd - 4, 40), y: 0)
      }
      label(
        WeekAccountWords.budgets(plan, locale), x: layout.sleepEnd + 4,
        width: max(layout.budgetsEnd - layout.sleepEnd - 8, 60), y: 0)
      label(
        WeekAccountWords.left(plan, locale), x: min(layout.budgetsEnd, layout.wall) + 4,
        width: max(abs(layout.wall - layout.budgetsEnd) + 140, 120), y: 0)
      if let week = account.week {
        let under = Self.weekTop + Self.weekHeight + 3
        if week.sleep > 0, let x = layout.start(of: { $0 == .sleep }) {
          label(WeekAccountWords.sleep(week.sleep, locale), x: x, width: 120, y: under)
        }
        if let x = layout.start(of: { if case .line = $0 { true } else { $0 == .removed } }) {
          label(WeekAccountWords.lines(week.linesTotal, locale), x: x + 4, width: 160, y: under)
        }
        if let x = layout.start(of: { [.lifeOps, .leaks, .notMapped, .notTracked].contains($0) }) {
          label(
            WeekAccountWords.everythingElse(week.everythingElse, locale), x: x + 4, width: 200,
            y: under)
        }
        let wallWords =
          week.inParallel > 0
          ? WeekAccountWords.joined(
            [WeekAccountWords.wall(locale), WeekAccountWords.inParallel(week.inParallel, locale)],
            locale)
          : WeekAccountWords.wall(locale)
        label(wallWords, x: max(layout.wall, layout.weekEnd) + 6, width: 150, y: Self.weekTop)
      }
    }
    .font(.callout)
    .accessibilityHidden(true)
  }

  private func label(_ text: String, x: CGFloat, width: CGFloat, y: CGFloat) -> some View {
    Text(verbatim: text).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail)
      .frame(width: width, alignment: .leading)
      .offset(x: x, y: y)
  }

  /// Tooltips and clicks, not taken from the `Canvas`: a rectangle for each piece and
  /// graduation, hidden from VoiceOver, which reads the two sentences.
  private func hits(_ layout: WeekAccountLayout) -> some View {
    ZStack(alignment: .topLeading) {
      ForEach(layout.marks, id: \.self) { mark in
        Color.clear.contentShape(Rectangle())
          .frame(width: 6, height: 12)
          .help(Text(verbatim: graduation(mark)))
          .offset(x: mark.x - 3, y: Self.planLine)
      }
      ForEach(layout.segments, id: \.self) { segment in
        Color.clear.contentShape(Rectangle())
          .frame(width: max(segment.width, 1), height: Self.weekHeight)
          .help(Text(verbatim: tooltip(segment)))
          .onTapGesture {
            if case .line(let id) = segment.kind { choose(id) }
          }
          .offset(x: segment.x, y: Self.weekTop)
      }
    }
    .accessibilityHidden(true)
  }

  private func tooltip(_ segment: WeekAccountLayout.Segment) -> String {
    switch segment.kind {
    case .line(let id): WeekAccountWords.piece(names[id], segment.minutes, locale)
    case .removed: WeekAccountWords.piece(nil, segment.minutes, locale)
    case .sleep: WeekAccountWords.sleep(segment.minutes, locale)
    case .lifeOps: named(TodayFormat.localized("Life ops", locale), segment.minutes)
    case .leaks: named(TodayFormat.localized("Leaks", locale), segment.minutes)
    case .notMapped: named(TodayFormat.localized("Not mapped", locale), segment.minutes)
    case .notTracked: WeekAccountWords.notTracked(account.mode, locale)
    }
  }

  private func graduation(_ mark: WeekAccountLayout.Mark) -> String {
    WeekAccountWords.graduation(names[mark.line] ?? "", mark.minutes, locale)
  }

  private func named(_ name: String, _ minutes: Int) -> String {
    WeekAccountWords.joined([name, WeekAccountWords.length(minutes, locale)], locale)
  }
}
