import Core
import FamilyControls
import SwiftUI

/// Adds a regular trip. Editing a trip comes in milestone 2.
struct RegularTripForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var selection = FamilyActivitySelection()
    @State private var showPicker = false
    @State private var days: Set<Weekday> = Set((2...6).compactMap(Weekday.init))
    @State private var start = ScheduleText.date(ClockTime(hour: 9, minute: 0)!)
    @State private var end = ScheduleText.date(ClockTime(hour: 17, minute: 0)!)
    @State private var unlockRule = UnlockRule.justTap

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, like Work hours", text: $name)
                Section("What closes") {
                    Button {
                        Task { if await model.ensureScreenTimeAccess() { showPicker = true } }
                    } label: {
                        SelectionSummary(selection: selection)
                    }
                }
                Section("Days") {
                    let calendar = Calendar.current
                    ForEach(ScheduleText.orderedWeekdays(calendar), id: \.self) { day in
                        Toggle(calendar.weekdaySymbols[day.number - 1], isOn: binding(for: day))
                    }
                }
                Section {
                    DatePicker("Out at", selection: $start, displayedComponents: .hourAndMinute)
                    DatePicker("Back at", selection: $end, displayedComponents: .hourAndMinute)
                } footer: {
                    if schedule.crossesMidnight {
                        Text("Ends the next day.")
                    }
                }
                Section("To get back in early") {
                    Picker("To get back in early", selection: $unlockRule) {
                        UnlockRuleLabels()
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            .navigationTitle("Add a trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save trip") {
                        if model.addRegularTrip(name: name, schedule: schedule, selection: selection, unlockRule: unlockRule) {
                            dismiss()
                        }
                    }
                }
            }
            .familyActivityPicker(isPresented: $showPicker, selection: $selection)
        }
    }

    private var schedule: RegularSchedule {
        RegularSchedule(days: days, start: clockTime(start), end: clockTime(end))
    }

    private func clockTime(_ date: Date) -> ClockTime {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return ClockTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0) ?? ClockTime(hour: 0, minute: 0)!
    }

    private func binding(for day: Weekday) -> Binding<Bool> {
        Binding(
            get: { days.contains(day) },
            set: { isOn in
                if isOn { days.insert(day) } else { days.remove(day) }
            }
        )
    }
}
