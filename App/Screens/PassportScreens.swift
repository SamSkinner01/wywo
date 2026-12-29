import Core
import FamilyControls
import SwiftUI

/// Where the passport's links lead.
enum SettingsRoute: Hashable {
    /// Settings.
    case settings
    /// "Go out", to start a trip by hand.
    case goOut
    /// Your goals.
    case goal
    /// Regular trips.
    case trips
    /// A new regular trip.
    case newTrip
    /// A regular trip's editor, by the trip's ID.
    case trip(UUID)
    /// Tags and codes.
    case tags
    /// Who goes out.
    case who
    /// Credits.
    case credits
    /// For testing: what's registered with the system, and the event log.
    case testing
    /// Generated letters, under For testing.
    case letters
}

/// The home screen and everything reached from it.
struct PassportFlow: View {
    @Environment(AppModel.self) private var model
    @State private var path: [SettingsRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            PassportScreen()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: SettingsRoute.self) { route in
                    destination(route)
                }
        }
        .tint(.ink)
        #if DEBUG
        .onAppear { path = SampleData.route }
        #endif
        // "Show me around" from Settings starts over the passport.
        .onChange(of: model.tour != nil) { _, touring in if touring { path.removeAll() } }
    }

    @ViewBuilder
    private func destination(_ route: SettingsRoute) -> some View {
        switch route {
        case .settings:
            SettingsScreen(done: { path.removeAll() })
        case .goOut:
            GoOutScreen(started: { path.removeAll() })
        case .goal:
            GoalScreen()
        case .trips:
            TripsScreen()
        case .newTrip:
            TripEditor(draft: .standard(selection: model.manualSelection, websites: model.manualWebsites), title: Text("New trip")) { model.saveRegularTrip($0) }
        case .trip(let id):
            if let trip = model.trip(id), let draft = TripDraft(trip: trip) {
                TripEditor(draft: draft) { model.saveRegularTrip($0) }
            }
        case .tags:
            TagsScreen()
        case .who:
            SettingsWhoScreen()
        case .credits:
            CreditsScreen()
        case .testing:
            EventLogView()
        case .letters:
            LetterLab()
        }
    }
}

/// "Resume Work hours until 5:00 PM": picks a regular trip up again after it ended early. Styled by the screen.
struct ResumeButton: View {
    @Environment(AppModel.self) private var model
    let trip: TripConfig
    let end: Date

    var body: some View {
        Button {
            model.resume(trip.id)
        } label: {
            Text("Resume \(trip.name) until \(end.formatted(date: .omitted, time: .shortened))")
        }
    }
}

/// This month's stamps, the streak and the time back. See design/Passport.dc.html.
private struct PassportScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var month: DayKey?
    /// The day whose letter is open, from a tap on its stamp.
    @State private var openDay: OpenDay?

    private struct OpenDay: Identifiable {
        let day: DayKey
        var id: DayKey { day }
    }

    private var journey: Journey { model.journey }
    private var shownMonth: DayKey { month ?? journey.today.monthStart }

    var body: some View {
        ScrollViewReader { scroller in
            passport
                // While "Show me around" shows, VoiceOver reads only its card.
                .accessibilityHidden(model.tour != nil)
                .overlayPreferenceValue(TourTargetsKey.self) { targets in
                    if let tour = model.tour {
                        TourOverlay(tour: tour, targets: targets)
                    }
                }
                .onChange(of: model.tour) { _, tour in
                    guard case .step(let index)? = tour, let target = TourStep.all[index].target else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { scroller.scrollTo(target, anchor: .center) }
                }
        }
        .sheet(item: $openDay) { open in
            DayLetterSheet(day: open.day)
        }
        .onAppear {
            if let back = SampleData.openDayOnLaunch { openDay = OpenDay(day: journey.today.adding(days: -back)) }
            if let back = SampleData.monthsBackOnLaunch { month = journey.today.monthStart.adding(days: -1 - 31 * (back - 1)).monthStart }
            #if DEBUG
            if let tour = SampleData.tourOnLaunch { model.tour = tour }
            #endif
            model.offerTourIfNew()
        }
        // A return or the "out" screen comes first; the offer waits until they close.
        .onChange(of: model.cover == nil) { _, clear in if clear { model.offerTourIfNew() } }
    }

    private var passport: some View {
        Poster(spacing: 20) {
            HStack(alignment: .center, spacing: 4) {
                // One line: long months shrink a little to leave room for the two icons.
                Heading(Text(verbatim: monthName(shownMonth)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityActions {
                        if let earlier = neighbor(-1) {
                            Button { show(earlier) } label: { Text("Earlier month") }
                        }
                        if let later = neighbor(1) {
                            Button { show(later) } label: { Text("Later month") }
                        }
                    }
                HeaderIcon(systemName: "calendar", label: Text("Regular trips"), route: .trips)
                    .tourTarget(.trips)
                HeaderIcon(systemName: "gearshape", label: Text("Settings"), route: .settings)
                    .tourTarget(.settings)
            }
            HStack(alignment: .top, spacing: 28) {
                Stat(value: Text("^[\(journey.streak.count) day](inflect: true)"), caption: Text("out in a row"))
                Stat(value: Text(verbatim: DurationText.total(model.timeBack)), caption: Text("back since you started"))
            }
            .tourTarget(.stats)
            MonthPager(selection: Binding(get: { shownMonth }, set: { month = $0 }), months: months) { day in
                openDay = OpenDay(day: day)
            }
            .tourTarget(.calendar)
            if journey.canStamp(journey.today), shownMonth == journey.today.monthStart {
                Text("Today's stamp is waiting. Tap today to press it.")
                    .font(.text(16))
            }
            if let rest = journey.streak.restDays.last(where: { $0.monthStart == shownMonth }) {
                Text("You rested on the \(ordinal(rest.day)). Rest days don't break the streak.")
                    .font(.text(16))
            }
            if journey.placesUsedUp {
                Text("Penny, Walt and Dot have been everywhere we have so far. More places are coming.")
                    .font(.text(16))
            }
            if model.access == .lost {
                Text("Screen Time access was turned off, so trips can't close apps. Turn it back on in Settings to keep going.")
                    .font(.textStrong(16))
            }
        } actions: {
            // Never shown during a trip: the "out" screen covers the passport until it ends.
            // After a regular trip ends early, picking it up again comes first, until its scheduled end.
            if let resume = model.resumable(now: .now).first, let trip = model.trip(resume.tripID) {
                ResumeButton(trip: trip, end: resume.end)
                    .buttonStyle(PrimaryButtonStyle())
                NavigationLink(value: SettingsRoute.goOut) {
                    Text("Go out")
                }
                .buttonStyle(LinkButtonStyle())
                .tourTarget(.goOut)
            } else {
                NavigationLink(value: SettingsRoute.goOut) {
                    Text("Go out")
                }
                .buttonStyle(PrimaryButtonStyle())
                .tourTarget(.goOut)
            }
        }
    }

    /// The month before or after the one shown, if there is one.
    private func neighbor(_ step: Int) -> DayKey? {
        guard let index = months.firstIndex(of: shownMonth), months.indices.contains(index + step) else { return nil }
        return months[index + step]
    }

    /// For VoiceOver, which can't swipe the months: moves, then says which month it is.
    private func show(_ newMonth: DayKey) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { month = newMonth }
        AccessibilityNotification.Announcement(monthName(newMonth)).post()
    }

    /// Every month from the first trip's to this one, like a calendar.
    private var months: [DayKey] {
        PassportCalendar.months(from: journey.startDay, today: journey.today)
    }

    private func monthName(_ month: DayKey) -> String {
        guard let date = month.start(in: .current) else { return "" }
        let sameYear = month.year == journey.today.year
        return date.formatted(sameYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }

    private func ordinal(_ day: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: day)) ?? "\(day)"
    }
}

private struct Stat: View {
    let value: Text
    let caption: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            value.font(.heading(34, relativeTo: .title))
            caption.font(.text(16))
        }
        .accessibilityElement(children: .combine)
    }
}

/// An icon in the passport's header that opens one of its screens.
private struct HeaderIcon: View {
    let systemName: String
    let label: Text
    let route: SettingsRoute

    var body: some View {
        NavigationLink(value: route) {
            Image(systemName: systemName)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The months side by side, a page each, swiped like a calendar. A page runs to the screen's edges, so a strip
/// of the month beside this one shows in the margin: that strip is the only sign there's more to swipe to.
/// In the first month there's none.
private struct MonthPager: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: DayKey
    let months: [DayKey]
    let open: (DayKey) -> Void

    /// The space between months, wide enough to keep them apart while swiping.
    private static let gap: CGFloat = 16
    /// A month's margin from the screen's edges. What's left of it past `gap` is the strip of the next month.
    private static let margin: CGFloat = Metrics.sidePadding + 4

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Self.gap) {
                ForEach(months, id: \.self) { month in
                    page(month).containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
        .scrollPosition(id: Binding(get: { selection }, set: { if let month = $0 { selection = month } }))
        .defaultScrollAnchor(.trailing)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .safeAreaPadding(.horizontal, Self.margin)
        // As tall as the month shown: some months need six weeks, some four or five.
        .frame(height: model.monthHeight(selection))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: selection)
        // Out to the screen's edges, past the page's side margins.
        .padding(.horizontal, -Metrics.sidePadding)
    }

    /// Only the month in view takes taps on its stamps. The strip of a month beside it moves to that month.
    /// VoiceOver uses the month name's actions instead, so it skips months not in view.
    private func page(_ month: DayKey) -> some View {
        let shown = month == selection
        return MonthGrid(month: month, open: open)
            .allowsHitTesting(shown)
            .overlay {
                if !shown {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { selection = month }
                        }
                }
            }
            .accessibilityHidden(!shown)
    }
}

/// Every day of a month: its stamp, a rest day, or a dashed ring.
/// A month as a calendar: the days of the week across the top, a row per week, every day under its weekday with
/// its number above its stamp or an empty ring.
private struct MonthGrid: View {
    @Environment(AppModel.self) private var model
    let month: DayKey
    let open: (DayKey) -> Void

    /// A little wider than a seventh of the grid: the drawings leave a margin, so stamps don't touch.
    static let stampSize: CGFloat = 52
    static let numberHeight: CGFloat = 20
    static let cellHeight = numberHeight + 2 + stampSize
    static let rowSpacing: CGFloat = 6
    static let headerHeight: CGFloat = 18
    static let padding = EdgeInsets(top: 10, leading: 3, bottom: 12, trailing: 3)

    /// The height of a month with this many weeks.
    static func height(weeks: Int) -> CGFloat {
        let rows = CGFloat(max(1, weeks))
        return headerHeight + rowSpacing + rows * cellHeight + (rows - 1) * rowSpacing
            + padding.top + padding.bottom + 2 * Metrics.thickLine
    }

    /// "S M T W T F S", starting on the user's first weekday.
    static var weekdaySymbols: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = max(0, min(symbols.count - 1, calendar.firstWeekday - 1))
        return Array(symbols[first...] + symbols[..<first])
    }

    var body: some View {
        let journey = model.journey
        let rests = Set(journey.streak.restDays)
        let weeks = model.passportWeeks(in: month)
        Grid(horizontalSpacing: 1, verticalSpacing: Self.rowSpacing) {
            GridRow {
                ForEach(Array(Self.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(verbatim: symbol)
                        .font(.textStrong(13))
                        .foregroundStyle(Color.muted)
                        .frame(maxWidth: .infinity, minHeight: Self.headerHeight)
                }
            }
            // Each day's own label says its weekday.
            .accessibilityHidden(true)
            ForEach(weeks.indices, id: \.self) { row in
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        if let day = weeks[row][column] {
                            StampCell(
                                day: day, journey: journey, isRest: rests.contains(day), isToday: day == journey.today,
                                open: journey.visit(for: day) == nil ? nil : { open(day) }
                            )
                        } else {
                            Color.clear.frame(height: Self.cellHeight)
                        }
                    }
                }
            }
        }
        .padding(Self.padding)
        .frame(height: Self.height(weeks: weeks.count), alignment: .top)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
        .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
    }
}

extension AppModel {
    /// A month of the passport in calendar weeks. See `PassportCalendar`.
    func passportWeeks(in month: DayKey) -> [[DayKey?]] {
        PassportCalendar.weeks(in: month, firstWeekday: Calendar.current.firstWeekday)
    }

    fileprivate func monthHeight(_ month: DayKey) -> CGFloat {
        MonthGrid.height(weeks: passportWeeks(in: month).count)
    }
}

/// One day: its number, and under it its stamp, a rest day or an empty ring.
struct StampCell: View {
    let day: DayKey
    let journey: Journey
    /// A missed day the streak's rest day covers.
    let isRest: Bool
    var isToday = false
    /// Opens the day's letter. Nil for days without one.
    var open: (() -> Void)?

    /// Before the user started: just a faint number, so a late start doesn't look like a month of missed days.
    private var beforeStart: Bool { day < journey.startDay }

    var body: some View {
        let cell = VStack(spacing: 2) {
            Text(verbatim: day.day.formatted())
                .font(.textStrong(13))
                .foregroundStyle(isToday ? Color.white : beforeStart ? Color.faint : Color.ink)
                .frame(minWidth: MonthGrid.numberHeight + 6, minHeight: MonthGrid.numberHeight)
                .background { if isToday { Capsule().fill(Color.ink) } }
            if beforeStart {
                Color.clear.frame(width: MonthGrid.stampSize, height: MonthGrid.stampSize)
            } else {
                StampView(art: art, extraTurn: journey.stamps[day]?.by == .traveler ? 12 : 0)
                    .frame(width: MonthGrid.stampSize, height: MonthGrid.stampSize)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        if let open {
            Button(action: open) { cell }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
                .accessibilityHint(journey.canStamp(day) ? Text("Shows that day's letter, and the stamp to press.") : Text("Shows that day's letter."))
        } else {
            cell
                .accessibilityElement()
                .accessibilityLabel(label)
        }
    }

    private var art: StampArt {
        if let stamp = journey.stamps[day], stamp.by != .blank, let visit = journey.visit(for: day) {
            return StampArtwork.art(for: visit, journey: journey, line: nil)
        }
        if journey.earnedDays.contains(day) { return .open(day: nil, earned: true) }
        if isRest { return .rest }
        return .open(day: nil, earned: false)
    }

    private var label: Text {
        let date = day.start(in: .current)?.formatted(.dateTime.weekday(.wide).month(.wide).day()) ?? ""
        if let stamp = journey.stamps[day], stamp.by != .blank, let visit = journey.visit(for: day) {
            let name = StampArtwork.name(for: visit, journey: journey)
            if stamp.by == .traveler {
                return Text("\(date), \(name) stamp, stamped by \(Letters.name(journey.traveler(forDay: day)))")
            }
            return Text("\(date), \(name) stamp")
        }
        if journey.earnedDays.contains(day) { return Text("\(date), earned, not stamped") }
        if isRest { return Text("\(date), rest day") }
        if beforeStart { return Text("\(date), before you started") }
        // Days still to come weren't missed.
        if day > journey.today { return Text(verbatim: date) }
        return Text("\(date), not stamped")
    }
}

/// How each kind of visit is drawn.
@MainActor
enum StampArtwork {
    /// The name on a visit's stamp: its place's, or the everyday place's.
    static func name(for visit: PlaceVisit, journey: Journey) -> String {
        switch visit.kind {
        case .place, .returnVisit: journey.place(visit.placeID)?.name ?? ""
        case .everyday: Letters.everydayName(visit.placeID)
        }
    }

    /// A visit's stamp, with `line` under its name if given. A return visit is a solid yellow stamp titled
    /// "Return visit", with the place's name under it unless `line` replaces it.
    static func art(for visit: PlaceVisit, journey: Journey, line: String?) -> StampArt {
        let seed = journey.profile.seed
        switch visit.kind {
        case .place:
            let place = journey.place(visit.placeID)
            return .stamp(design: StampDesign.make(placeID: visit.placeID, userSeed: seed), drawing: place?.drawing ?? "light", name: place?.name ?? "", line: line)
        case .returnVisit:
            // The return visit is gold: a solid yellow stamp.
            let base = StampDesign.make(placeID: visit.placeID + "#return", userSeed: seed)
            let gold = StampDesign(frame: base.frame, ink: .yellow, solid: true, detail: base.detail, turn: base.turn)
            let place = journey.place(visit.placeID)
            return .stamp(design: gold, drawing: place?.drawing ?? "light", name: String(localized: "Return visit"), line: line ?? place?.name)
        case .everyday:
            return .stamp(
                design: StampDesign.make(placeID: "\(visit.placeID)@\(visit.day)", userSeed: seed),
                drawing: Letters.everydayDrawing(visit.placeID),
                name: Letters.everydayName(visit.placeID),
                line: line
            )
        }
    }
}

/// Start a trip by hand, until a time the user picks.
private struct GoOutScreen: View {
    @Environment(AppModel.self) private var model
    let started: () -> Void
    @State private var backAt = HandTrip.suggestedBackAt(now: .now, calendar: .current)

    var body: some View {
        @Bindable var model = model
        Poster {
            Heading("Go out")
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("What closes")
                ChooseAppsButton(selection: $model.manualSelection)
                WebsitesButton(websites: $model.manualWebsites)
            }
            VStack(alignment: .leading, spacing: 8) {
                TimeField(label: "Back at", time: $backAt)
                // Kept current while the screen is open.
                TimelineView(.everyMinute) { context in
                    let length = length(from: context.date)
                    Group {
                        if length >= Self.shortest {
                            Text("That's \(DurationText.back(length)) from now.")
                        } else {
                            Text("A trip is at least 20 minutes.")
                        }
                    }
                    .font(.text(16))
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("To get back in early")
                UnlockRulePicker(rule: $model.manualUnlockRule)
            }
        } actions: {
            UnpairedRuleNote(rule: model.manualUnlockRule)
            Button {
                Task {
                    // The first trip asks to send notifications, which the blocked screen's button needs.
                    await model.requestNotifications()
                    if let end = HandTrip.end(backAt: backAt, after: .now, calendar: .current),
                       model.startManualTrip(until: end) {
                        started()
                    }
                }
            } label: {
                Text("Go out")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(AppModel.isEmpty(model.manualSelection, websites: model.manualWebsites) || !model.canUse(model.manualUnlockRule))
        }
    }

    private static let shortest = TimeInterval(RegularSchedule.minimumMinutes * 60)

    /// How long a trip started at `now` would run.
    private func length(from now: Date) -> TimeInterval {
        HandTrip.end(backAt: backAt, after: now, calendar: .current).map { $0.timeIntervalSince(now) } ?? 0
    }
}
