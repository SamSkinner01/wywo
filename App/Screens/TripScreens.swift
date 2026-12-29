import Core
import FamilyControls
import SwiftUI

/// "Regular trips": each with its switch. See design/Trips.dc.html.
struct TripsScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Poster {
            Heading("Regular trips")
            if model.regularTrips.isEmpty {
                Text("No regular trips yet. Add one to go out on a schedule.")
                    .font(.text(17))
            }
            VStack(spacing: 14) {
                ForEach(model.regularTrips) { trip in
                    TripCard(trip: trip)
                }
            }
        } actions: {
            NavigationLink(value: SettingsRoute.newTrip) {
                Text("Add a trip")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }
}

/// A regular trip: tap it to change it (or delete it, at the bottom). The switch in its corner turns it on or off.
private struct TripCard: View {
    @Environment(AppModel.self) private var model
    let trip: TripConfig

    /// The switch, and the space it leaves on its left, sit over the card's top right corner.
    private static let switchWidth: CGFloat = 76

    var body: some View {
        NavigationLink(value: SettingsRoute.trip(trip.id)) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: trip.name)
                        .font(.heading(32, relativeTo: .title))
                        .textCase(.uppercase)
                        .multilineTextAlignment(.leading)
                        .padding(.trailing, Self.switchWidth - 21)
                        .frame(minHeight: 44, alignment: .leading)
                    VStack(alignment: .leading, spacing: 0) {
                        if let schedule = trip.regularSchedule {
                            Text(verbatim: ScheduleText.summary(schedule))
                        }
                        Text(verbatim: SelectionText.closed(trip.selection, websites: trip.websites))
                        Text(verbatim: UnlockRuleText.backIn(trip.unlockRule, chosen: model.chosenKeys(for: trip)))
                        if !model.canUse(trip.unlockRule) {
                            Group {
                                if trip.unlockRule == .qrCode {
                                    Text("No QR code is paired, so only an emergency exit can end it.")
                                } else {
                                    Text("No tag is paired, so only an emergency exit can end it.")
                                }
                            }
                            .font(.textStrong(16))
                        }
                        if model.isRunning(trip.id) {
                            Text("Out now").font(.textStrong(16))
                        }
                    }
                    .font(.text(16))
                    .lineSpacing(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .padding(.top, 44)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Color.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Change this trip"))
        .overlay(alignment: .topTrailing) {
            Toggle(isOn: Binding(get: { trip.isOn }, set: { model.setTrip(trip.id, on: $0) })) {
                EmptyView()
            }
            .toggleStyle(InkToggleStyle())
            .fixedSize()
            .accessibilityLabel(Text(verbatim: trip.name))
        }
        .card(padding: EdgeInsets(top: 12, leading: 14, bottom: 14, trailing: 14))
    }
}

/// Makes or changes a regular trip. See design/Trip.dc.html.
struct TripEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TripDraft
    @State private var confirmDelete = false
    /// The heading. Nil: none.
    let title: Text?
    /// False in setup, where the apps are chosen on the first screen.
    let showsApps: Bool
    /// False in setup, where Tags and codes can't be reached yet.
    let canPair: Bool
    /// Returns true if the draft was saved, so the editor can close.
    let save: (TripDraft) -> Bool

    init(draft: TripDraft, title: Text? = nil, showsApps: Bool = true, canPair: Bool = true, save: @escaping (TripDraft) -> Bool) {
        _draft = State(initialValue: draft)
        self.title = title
        self.showsApps = showsApps
        self.canPair = canPair
        self.save = save
    }

    private var isRunning: Bool { draft.id.map(model.isRunning) ?? false }

    var body: some View {
        Poster(spacing: 18) {
            if let title {
                Heading(title, size: 54)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Name")
                TextField("Work hours", text: $draft.name)
                    .font(.heading(32, relativeTo: .title))
                    .textCase(.uppercase)
                    .textInputAutocapitalization(.words)
                    .fieldBox(minHeight: 56)
                    .onChange(of: draft.name) { _, new in
                        if new.count > 40 { draft.name = String(new.prefix(40)) }
                    }
            }
            if showsApps {
                VStack(alignment: .leading, spacing: 8) {
                    FieldLabel("What closes")
                    ChooseAppsButton(selection: $draft.selection)
                    WebsitesButton(websites: $draft.websites)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Days")
                DayPicker(days: $draft.schedule.days)
            }
            HStack(alignment: .top, spacing: 8) {
                TimeField(label: "Out at", time: $draft.schedule.start)
                TimeField(label: "Back at", time: $draft.schedule.end)
            }
            if draft.schedule.crossesMidnight {
                Text("Ends the next morning.")
                    .font(.text(15))
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("To get back in early")
                UnlockRulePicker(rule: $draft.unlockRule)
            }
            .onChange(of: draft.unlockRule) { draft.unlockKeys = [] }
            // Only worth asking with two or more. With one, a trip takes it, and any paired later.
            let keys = model.pairedKeys(for: draft.unlockRule)
            if keys.count > 1 {
                VStack(alignment: .leading, spacing: 8) {
                    if draft.unlockRule == .nfcTag {
                        FieldLabel("Which tags")
                    } else {
                        FieldLabel("Which codes")
                    }
                    UnlockKeyPicker(keys: keys, chosen: $draft.unlockKeys)
                }
            }
            if isRunning {
                Text("This trip is running. You can change it after it ends.")
                    .font(.textStrong(16))
            }
            if draft.id != nil {
                Button("Delete this trip", role: .destructive) { confirmDelete = true }
                    .buttonStyle(LinkButtonStyle(color: .stampRed))
                    .disabled(isRunning)
                    .confirmationDialog(Text("Delete this trip?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            if let id = draft.id {
                                model.deleteRegularTrip(id)
                                dismiss()
                            }
                        }
                    } message: {
                        Text("It won't run again. What it already earned stays in your passport.")
                    }
            }
        } actions: {
            UnpairedRuleNote(rule: draft.unlockRule, canPair: canPair)
            Button("Save trip") {
                if save(draft) { dismiss() }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isRunning || !model.canUse(draft.unlockRule))
        }
    }
}

/// Above a screen's pinned button, so it's seen without scrolling, when the chosen rule needs a tag or QR code and
/// none is paired: says a trip can't use it yet, with a link to Tags and codes where the screen can go there. The
/// button stays off until another rule is chosen or one is paired.
struct UnpairedRuleNote: View {
    @Environment(AppModel.self) private var model
    let rule: UnlockRule
    /// False in setup, where Tags and codes can't be reached yet.
    var canPair = true

    var body: some View {
        if !model.canUse(rule) {
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    if rule == .qrCode {
                        Text("No QR code is paired yet, so a trip can't use one.")
                    } else {
                        Text("No tag is paired yet, so a trip can't use one.")
                    }
                }
                .font(.textStrong(16))
                .frame(maxWidth: .infinity, alignment: .leading)
                if canPair {
                    NavigationLink(value: SettingsRoute.tags) {
                        if rule == .qrCode { Text("Pair a QR code") } else { Text("Pair a tag") }
                    }
                    .buttonStyle(LinkButtonStyle())
                    .fixedSize()
                } else {
                    Text("You can pair one in Settings once you're set up. For now, pick another way back in.")
                        .font(.text(16))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.bottom, 4)
        }
    }
}

/// Seven round buttons, starting on the user's first weekday.
struct DayPicker: View {
    @Binding var days: Set<Weekday>

    var body: some View {
        let calendar = Calendar.current
        HStack(spacing: 5) {
            ForEach(ScheduleText.orderedWeekdays(calendar), id: \.self) { day in
                let isOn = days.contains(day)
                Button {
                    if isOn { days.remove(day) } else { days.insert(day) }
                } label: {
                    Text(verbatim: calendar.veryShortStandaloneWeekdaySymbols[day.number - 1])
                }
                .buttonStyle(OptionButtonStyle(isOn: isOn, shape: .capsule, minHeight: 44))
                .accessibilityLabel(Text(verbatim: calendar.standaloneWeekdaySymbols[day.number - 1]))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

/// A labelled time field drawn like the other fields, as in the trip editor and "Go out". A tap opens a wheel in a
/// sheet. With VoiceOver, swiping up or down moves it 5 minutes.
struct TimeField: View {
    let label: LocalizedStringKey
    @Binding var time: ClockTime
    @State private var picking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel(label)
            Button {
                picking = true
            } label: {
                HStack(spacing: 8) {
                    Text(verbatim: shown)
                        .font(.text(17))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Color.ink)
                .fieldBox()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(verbatim: shown))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: time = Self.step(time, by: 1)
                case .decrement: time = Self.step(time, by: -1)
                @unknown default: break
                }
            }
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $picking) {
            TimePickerSheet(label: label, time: $time)
        }
    }

    private var shown: String {
        ScheduleText.date(time).formatted(date: .omitted, time: .shortened)
    }

    /// The next or previous whole 5 minutes, around midnight if need be.
    private static func step(_ time: ClockTime, by direction: Int) -> ClockTime {
        let minutes = time.minutesSinceMidnight
        let moved = direction > 0 ? (minutes / 5 + 1) * 5 : ((minutes + 4) / 5 - 1) * 5
        let wrapped = (moved % 1440 + 1440) % 1440
        return ClockTime(hour: wrapped / 60, minute: wrapped % 60)!
    }
}

/// The wheel behind a `TimeField`, in a sheet just tall enough for it.
private struct TimePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let label: LocalizedStringKey
    @Binding var time: ClockTime
    @State private var height: CGFloat = 380

    var body: some View {
        VStack(spacing: 8) {
            Heading(label, size: 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            DatePicker(
                label,
                selection: Binding(get: { ScheduleText.date(time) }, set: { time = ScheduleText.clock($0) }),
                displayedComponents: .hourAndMinute
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            Button("Done") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, Metrics.sidePadding)
        .padding(.top, 28)
        .padding(.bottom, 12)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationBackground(Color.paper)
    }
}

/// Which paired tags or codes end a trip: any of them, the default, or the ones chosen.
struct UnlockKeyPicker: View {
    /// The paired tags, or the paired codes, to choose from.
    let keys: [PairedKey]
    /// Hashes. Empty: any.
    @Binding var chosen: Set<String>

    var body: some View {
        // Ignores chosen keys that were forgotten since, as ending the trip does.
        let live = chosen.intersection(keys.map(\.hash))
        VStack(spacing: 6) {
            option(isOn: live.isEmpty) {
                if keys.first?.kind == .code { Text("Any paired code") } else { Text("Any paired tag") }
            } action: {
                chosen = []
            }
            ForEach(keys) { key in
                option(isOn: live.contains(key.hash)) {
                    Text(verbatim: key.name)
                } action: {
                    chosen = live.symmetricDifference([key.hash])
                }
            }
        }
    }

    private func option(isOn: Bool, @ViewBuilder label: () -> some View, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label().frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(OptionButtonStyle(isOn: isOn))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The four ways back in, each with its one-line reason, or for a tag or QR code with none paired, saying so.
struct UnlockRulePicker: View {
    @Environment(AppModel.self) private var model
    @Binding var rule: UnlockRule
    var onColor: Color = .ink
    var offColor: Color = .white

    var body: some View {
        VStack(spacing: 6) {
            ForEach(UnlockRule.allCases, id: \.self) { option in
                let isOn = rule == option
                Button {
                    rule = option
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: UnlockRuleText.title(option)).font(.textStrong(17))
                        if model.canUse(option) {
                            Text(verbatim: UnlockRuleText.subtitle(option)).font(.text(15))
                        } else {
                            Text(verbatim: UnlockRuleText.nonePaired(option)).font(.textStrong(15))
                        }
                    }
                    .foregroundStyle(isOn ? offColor : onColor)
                    .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .background(isOn ? onColor : offColor, in: RoundedRectangle(cornerRadius: Metrics.corner))
                    .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(onColor, lineWidth: Metrics.line))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
