import Core
import FamilyControls
import SwiftUI

/// Milestone 0: a plain screen to prove blocking works. No design yet.
struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                if model.access == .notYet || model.access == .lost { AccessSection() }
                OutNowSection()
                GoOutSection()
                RegularTripsSection()
                TagsSection()
                NotificationsSection()
                TestingSection()
            }
            .navigationTitle(Text(verbatim: AppInfo.displayName))
            .sheet(item: $model.endEarlyRequest) { request in
                EndEarlySheet(tripID: request.id)
            }
            .alert(
                Text(verbatim: model.message?.text ?? ""),
                isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })
            ) {
                Button("OK") {}
            }
        }
    }
}

private struct TestingSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Section {
            NavigationLink("Event log") { EventLogView() }
            if #available(iOS 26.5, *) {
                Toggle("Blocked screen button opens the app", isOn: $model.shieldButtonOpensApp)
            }
        } header: {
            Text("For testing")
        } footer: {
            if #available(iOS 26.5, *) {
                Text("Off: the button sends a notification instead, as on iOS 26.4 and earlier.")
            }
        }
    }
}

private struct AccessSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if model.access == .lost {
                Text("Screen Time access was turned off, so trips can't close apps. Turn it back on to keep going.")
            } else {
                Text("Trips need Screen Time access to close apps.")
            }
            Button("Turn on Screen Time access") {
                Task { _ = await model.ensureScreenTimeAccess() }
            }
        }
    }
}

private struct OutNowSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section("Out now") {
            if model.openRecords.isEmpty {
                Text("Nothing is closed right now.")
                    .foregroundStyle(.secondary)
            }
            ForEach(model.openRecords) { record in
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: model.trip(record.tripID)?.name ?? "")
                        .font(.headline)
                    Text("Back at \(record.plannedEnd, style: .time)")
                    if record.plannedEnd > .now {
                        Text(timerInterval: Date.now...record.plannedEnd, countsDown: true)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Button("Get back in early") {
                        model.endEarlyRequest = EndEarlyRequest(id: record.tripID)
                    }
                    .buttonStyle(.borderless)
                    .padding(.top, 4)
                }
            }
        }
        Section("Time back") {
            Text(Duration.seconds(model.timeBack).formatted(.units(allowed: [.hours, .minutes], width: .wide)))
        }
    }
}

private struct GoOutSection: View {
    @Environment(AppModel.self) private var model
    @State private var showPicker = false

    var body: some View {
        @Bindable var model = model
        Section {
            Button {
                Task { if await model.ensureScreenTimeAccess() { showPicker = true } }
            } label: {
                SelectionSummary(selection: model.manualSelection)
            }
            Picker("To get back in early", selection: $model.manualUnlockRule) {
                UnlockRuleLabels()
            }
            ForEach(GoOutSection.lengths, id: \.minutes) { length in
                Button(length.label) { model.startManualTrip(minutes: length.minutes) }
                    .disabled(model.isManualTripRunning || AppModel.isEmpty(model.manualSelection))
            }
        } header: {
            Text("Go out now")
        }
        .familyActivityPicker(isPresented: $showPicker, selection: $model.manualSelection)
    }

    private static let lengths: [(minutes: Int, label: LocalizedStringKey)] = [
        (20, "20 minutes"),
        (60, "1 hour"),
        (120, "2 hours"),
    ]
}

/// The ways back in that milestone 0 offers. Waiting and QR codes come in milestone 2.
struct UnlockRuleLabels: View {
    var body: some View {
        Text("Just tap").tag(UnlockRule.justTap)
        Text("Tap an NFC tag").tag(UnlockRule.nfcTag)
    }
}

struct SelectionSummary: View {
    let selection: FamilyActivitySelection

    var body: some View {
        if AppModel.isEmpty(selection) {
            Text("Choose apps and websites")
        } else {
            let apps = selection.applicationTokens.count
            let categories = selection.categoryTokens.count
            let sites = selection.webDomainTokens.count
            Text("^[\(apps) app](inflect: true), ^[\(categories) category](inflect: true), ^[\(sites) website](inflect: true)")
        }
    }
}

private struct RegularTripsSection: View {
    @Environment(AppModel.self) private var model
    @State private var showForm = false

    var body: some View {
        Section {
            ForEach(model.regularTrips) { trip in
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: trip.name).font(.headline)
                    if let schedule = trip.regularSchedule {
                        Text(ScheduleText.days(schedule.days))
                        Text(ScheduleText.times(schedule))
                    }
                    Text(trip.unlockRule == .nfcTag ? "Back in with a tag" : "Back in with a tap")
                        .foregroundStyle(.secondary)
                }
                .swipeActions {
                    if !model.isRunning(trip.id) {
                        Button("Delete", role: .destructive) { model.deleteRegularTrip(trip.id) }
                    }
                }
            }
            Button("Add a trip") { showForm = true }
        } header: {
            Text("Regular trips")
        } footer: {
            Text("A trip can't be deleted while it's running.")
        }
        .sheet(isPresented: $showForm) { RegularTripForm() }
    }
}

private struct TagsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            Text("^[\(model.pairedTagCount) tag](inflect: true) paired")
            Button("Pair a new tag") { Task { await model.pairTag() } }
                .disabled(!model.canUseNFC)
            if model.pairedTagCount > 0 {
                Button("Forget all tags", role: .destructive) { model.forgetAllTags() }
            }
        } header: {
            Text("Tags")
        } footer: {
            Text("Pairing writes a random code made by this app onto the tag. Your phone keeps only a fingerprint of it.")
        }
    }
}

private struct NotificationsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            switch model.notificationStatus {
            case .authorized, .provisional, .ephemeral:
                Text("Notifications are on.")
            case .denied:
                Text("Notifications are off. Turn them on in Settings.")
            default:
                Button("Allow notifications") { Task { await model.requestNotifications() } }
            }
        } header: {
            Text("Notifications")
        } footer: {
            Text("The blocked screen's “Get back in early” button reaches the app through a notification.")
        }
    }
}

enum ScheduleText {
    static func days(_ days: Set<Weekday>) -> String {
        let calendar = Calendar.current
        let symbols = calendar.shortWeekdaySymbols
        return orderedWeekdays(calendar)
            .filter(days.contains)
            .map { symbols[$0.number - 1] }
            .formatted(.list(type: .and, width: .short))
    }

    static func times(_ schedule: RegularSchedule) -> String {
        let start = date(schedule.start).formatted(date: .omitted, time: .shortened)
        let end = date(schedule.end).formatted(date: .omitted, time: .shortened)
        return schedule.crossesMidnight
            ? String(localized: "\(start) to \(end) the next day")
            : String(localized: "\(start) to \(end)")
    }

    static func date(_ time: ClockTime) -> Date {
        Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
    }

    /// Weekdays in the order the user's calendar starts the week.
    static func orderedWeekdays(_ calendar: Calendar) -> [Weekday] {
        (0..<7).compactMap { Weekday((calendar.firstWeekday - 1 + $0) % 7 + 1) }
    }
}
