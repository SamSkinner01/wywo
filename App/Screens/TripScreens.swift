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

private struct TripCard: View {
    @Environment(AppModel.self) private var model
    let trip: TripConfig
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: Binding(get: { trip.isOn }, set: { model.setTrip(trip.id, on: $0) })) {
                NavigationLink(value: SettingsRoute.trip(trip.id)) {
                    Text(verbatim: trip.name)
                        .font(.heading(32, relativeTo: .title))
                        .textCase(.uppercase)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Change this trip"))
            }
            .toggleStyle(InkToggleStyle())
            VStack(alignment: .leading, spacing: 0) {
                if let schedule = trip.regularSchedule {
                    Text(verbatim: ScheduleText.summary(schedule))
                }
                Text(verbatim: SelectionText.closed(trip.selection))
                Text(verbatim: UnlockRuleText.backIn(trip.unlockRule, chosen: model.chosenKeys(for: trip)))
                if model.isRunning(trip.id) {
                    Text("Out now").font(.textStrong(16))
                }
            }
            .font(.text(16))
            .lineSpacing(3)
            // The name opens the editor too, but nothing shows it can be tapped.
            let running = model.isRunning(trip.id)
            HStack(spacing: 20) {
                NavigationLink(value: SettingsRoute.trip(trip.id)) {
                    Text("Change")
                }
                .buttonStyle(LinkButtonStyle())
                .fixedSize()
                .accessibilityLabel(Text("Change \(trip.name)"))
                Button { confirmDelete = true } label: { Text("Delete") }
                    .buttonStyle(LinkButtonStyle(color: .stampRed))
                    .fixedSize()
                    .disabled(running)
                    .opacity(running ? 0.35 : 1)
                    .accessibilityLabel(Text("Delete \(trip.name)"))
                Spacer()
            }
        }
        .card(padding: EdgeInsets(top: 12, leading: 14, bottom: 6, trailing: 14))
        .confirmationDialog(Text("Delete \(trip.name)?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { model.deleteRegularTrip(trip.id) }
        } message: {
            Text("It won't run again. What it already earned stays in your passport.")
        }
    }
}

/// Makes or changes a regular trip. See design/Trip.dc.html.
struct TripEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TripDraft
    @State private var confirmDelete = false
    let title: Text?
    let showsApps: Bool
    /// Returns true if the draft was saved, so the editor can close.
    let save: (TripDraft) -> Bool

    init(draft: TripDraft, title: Text? = nil, showsApps: Bool = true, save: @escaping (TripDraft) -> Bool) {
        _draft = State(initialValue: draft)
        self.title = title
        self.showsApps = showsApps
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
            Button("Save trip") {
                if save(draft) { dismiss() }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isRunning)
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

private struct TimeField: View {
    let label: LocalizedStringKey
    @Binding var time: ClockTime

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel(label)
            DatePicker(
                label,
                selection: Binding(get: { ScheduleText.date(time) }, set: { time = ScheduleText.clock($0) }),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .font(.text(17))
            .fieldBox()
        }
        .frame(maxWidth: .infinity)
    }
}

/// Which paired tags or codes end a trip: any of them, the default, or the ones chosen.
struct UnlockKeyPicker: View {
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

/// The four ways back in, each with its one-line reason.
struct UnlockRulePicker: View {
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
                        Text(verbatim: UnlockRuleText.subtitle(option)).font(.text(15))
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
