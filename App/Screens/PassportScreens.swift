import Core
import FamilyControls
import SwiftUI

/// Where the passport's links lead.
enum SettingsRoute: Hashable {
    case settings
    case goOut
    case goal
    case trips
    case newTrip
    case trip(UUID)
    case tags
    case who
    case credits
    case testing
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
        .onAppear(perform: openGoOutIfAsked)
        #if DEBUG
        .onAppear { path = SampleData.route }
        #endif
        .onChange(of: model.goOutRequested) { _, _ in openGoOutIfAsked() }
    }

    private func openGoOutIfAsked() {
        guard model.goOutRequested else { return }
        model.goOutRequested = false
        path = [.goOut]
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
            TripEditor(draft: .standard(selection: model.manualSelection), title: Text("New trip")) { model.saveRegularTrip($0) }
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

/// This month's stamps, the streak and the time back. See design/Passport.dc.html.
private struct PassportScreen: View {
    @Environment(AppModel.self) private var model
    @State private var month: DayKey?

    private var journey: Journey { model.journey }
    private var shownMonth: DayKey { month ?? journey.today.monthStart }

    var body: some View {
        Poster(spacing: 20) {
            HStack(alignment: .center, spacing: 12) {
                Heading(Text(verbatim: monthName(shownMonth)))
                NavigationLink(value: SettingsRoute.settings) {
                    Text("Settings")
                }
                .buttonStyle(LinkButtonStyle())
                .fixedSize()
            }
            HStack(alignment: .top, spacing: 28) {
                Stat(value: Text("^[\(journey.streak.count) day](inflect: true)"), caption: Text("out in a row"))
                Stat(value: Text(verbatim: DurationText.total(model.timeBack)), caption: Text("back since you started"))
            }
            MonthGrid(month: shownMonth)
            MonthSwitcher(month: shownMonth, earliest: journey.earned.first?.day.monthStart ?? journey.today.monthStart, latest: journey.today.monthStart) {
                month = $0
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
            if let out = model.currentOut {
                Button {
                    model.showOut()
                } label: {
                    Text("\(Letters.name(journey.traveler(for: out))) is out until \(out.plannedEnd.formatted(date: .omitted, time: .shortened))")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            if !model.isManualTripRunning {
                NavigationLink(value: SettingsRoute.goOut) {
                    Text("Go out")
                }
                .buttonStyle(PrimaryButtonStyle(background: model.currentOut == nil ? .ink : .white, foreground: model.currentOut == nil ? .white : .ink))
            }
        }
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

private struct MonthSwitcher: View {
    let month: DayKey
    let earliest: DayKey
    let latest: DayKey
    let change: (DayKey) -> Void

    var body: some View {
        let previous = month.adding(days: -1).monthStart
        let next = month.adding(days: 32).monthStart
        if previous >= earliest || month < latest {
            HStack {
                if previous >= earliest {
                    Button { change(previous) } label: { Text("Earlier") }
                        .buttonStyle(LinkButtonStyle())
                }
                if month < latest {
                    Button { change(next) } label: { Text("Later") }
                        .buttonStyle(LinkButtonStyle())
                }
            }
        }
    }
}

/// Every day of a month: its stamp, a rest day, or a dashed ring.
private struct MonthGrid: View {
    @Environment(AppModel.self) private var model
    let month: DayKey

    var body: some View {
        let journey = model.journey
        // Days before the first trip aren't shown, so a first month doesn't open on a row of empty days.
        let first = journey.earned.map(\.day).min() ?? journey.today
        let days = daysIn(month).filter { $0 >= first }
        let rests = Set(journey.streak.restDays)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 12) {
            ForEach(days, id: \.self) { day in
                StampCell(day: day, journey: journey, isRest: rests.contains(day))
                    .frame(height: 88)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
        .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
    }

    private func daysIn(_ month: DayKey) -> [DayKey] {
        var days: [DayKey] = []
        var day = month
        while day.month == month.month {
            days.append(day)
            day = day.adding(days: 1)
        }
        return days
    }
}

struct StampCell: View {
    let day: DayKey
    let journey: Journey
    let isRest: Bool

    var body: some View {
        StampView(art: art, extraTurn: journey.stamps[day]?.by == .traveler ? 12 : 0)
            .frame(width: 86, height: 86)
            .accessibilityElement()
            .accessibilityLabel(label)
    }

    private var art: StampArt {
        if let stamp = journey.stamps[day], stamp.by != .blank, let visit = journey.visit(for: day) {
            return StampArtwork.art(for: visit, journey: journey, line: nil)
        }
        if journey.earnedDays.contains(day) { return .open(day: day.day, earned: true) }
        if isRest { return .rest }
        return .open(day: day.day, earned: false)
    }

    private var label: Text {
        let date = day.start(in: .current)?.formatted(.dateTime.month(.wide).day()) ?? ""
        if let stamp = journey.stamps[day], stamp.by != .blank, let visit = journey.visit(for: day) {
            let name = StampArtwork.name(for: visit, journey: journey)
            if stamp.by == .traveler {
                return Text("\(date), \(name) stamp, stamped by \(Letters.name(journey.traveler(forDay: day)))")
            }
            return Text("\(date), \(name) stamp")
        }
        if journey.earnedDays.contains(day) { return Text("\(date), earned, not stamped") }
        if isRest { return Text("\(date), rest day") }
        return Text("\(date), not stamped")
    }
}

/// How each kind of visit is drawn.
@MainActor
enum StampArtwork {
    static func name(for visit: PlaceVisit, journey: Journey) -> String {
        switch visit.kind {
        case .place, .returnVisit: journey.place(visit.placeID)?.name ?? ""
        case .everyday: Letters.everydayName(visit.placeID)
        }
    }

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

/// Start a trip by hand: 20 minutes, 1 hour or 2 hours.
private struct GoOutScreen: View {
    @Environment(AppModel.self) private var model
    let started: () -> Void

    var body: some View {
        @Bindable var model = model
        Poster {
            Heading("Go out")
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("What closes")
                ChooseAppsButton(selection: $model.manualSelection)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("To get back in early")
                UnlockRulePicker(rule: $model.manualUnlockRule)
            }
            if model.manualUnlockRule == .nfcTag, model.pairedTagCount == 0 {
                Text("No tag is paired yet. Pair one in Settings, under Tags and codes.")
                    .font(.textStrong(16))
            }
            if model.manualUnlockRule == .qrCode, model.pairedCodeCount == 0 {
                Text("No QR code is paired yet. Make one in Settings, under Tags and codes.")
                    .font(.textStrong(16))
            }
        } actions: {
            ForEach(Self.lengths, id: \.minutes) { length in
                Button {
                    if model.startManualTrip(minutes: length.minutes) { started() }
                } label: {
                    Text(length.label)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(AppModel.isEmpty(model.manualSelection))
            }
        }
    }

    private static let lengths: [(minutes: Int, label: LocalizedStringKey)] = [
        (20, "20 minutes"),
        (60, "1 hour"),
        (120, "2 hours"),
    ]
}
