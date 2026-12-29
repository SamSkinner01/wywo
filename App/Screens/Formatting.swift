import Core
import FamilyControls
import SwiftUI

/// A regular trip's schedule in words.
enum ScheduleText {
    /// "Weekdays", "Every day", "Weekends" or a list such as "Mon, Wed and Fri".
    static func days(_ days: Set<Weekday>) -> String {
        let weekdays = Set((2...6).compactMap(Weekday.init))
        let weekend = Set([1, 7].compactMap(Weekday.init))
        if days == Weekday.all { return String(localized: "Every day") }
        if days == weekdays { return String(localized: "Weekdays") }
        if days == weekend { return String(localized: "Weekends") }
        let calendar = Calendar.current
        let symbols = calendar.shortWeekdaySymbols
        return orderedWeekdays(calendar)
            .filter(days.contains)
            .map { symbols[$0.number - 1] }
            .formatted(.list(type: .and, width: .short))
    }

    /// "9:00 AM to 5:00 PM", in the user's time format.
    static func times(_ schedule: RegularSchedule) -> String {
        let start = date(schedule.start).formatted(date: .omitted, time: .shortened)
        let end = date(schedule.end).formatted(date: .omitted, time: .shortened)
        return String(localized: "\(start) to \(end)")
    }

    /// "Weekdays, 9:00 AM to 5:00 PM"
    static func summary(_ schedule: RegularSchedule) -> String {
        String(localized: "\(days(schedule.days)), \(times(schedule))")
    }

    /// Today at a clock time, for formatting it and for the time wheel.
    static func date(_ time: ClockTime) -> Date {
        Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
    }

    /// A date's time of day, to the minute.
    static func clock(_ date: Date) -> ClockTime {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return ClockTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0) ?? ClockTime(hour: 0, minute: 0)!
    }

    /// Weekdays in the order the user's calendar starts the week.
    static func orderedWeekdays(_ calendar: Calendar) -> [Weekday] {
        (0..<7).compactMap { Weekday((calendar.firstWeekday - 1 + $0) % 7 + 1) }
    }
}

/// Lengths of time in words.
enum DurationText {
    /// "2 hours", "45 minutes", "1 hour, 20 minutes". At least a minute.
    static func back(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide, maximumUnitCount: 2))
    }

    /// Whole hours once there's an hour or more, otherwise minutes: "31 hours", "40 minutes".
    static func total(_ seconds: TimeInterval) -> String {
        if seconds >= 3600 {
            return Duration.seconds(Int(seconds / 3600) * 3600).formatted(.units(allowed: [.hours], width: .wide))
        }
        return Duration.seconds(Int(seconds / 60) * 60).formatted(.units(allowed: [.minutes], width: .wide))
    }
}

/// What a selection closes, in words, such as "4 apps, 2 websites". The app can't read names: chosen apps are
/// opaque tokens.
struct SelectionText {
    /// How many apps, categories and websites are chosen, such as "4 apps, 2 websites", counting websites typed
    /// in too. Nil if none are.
    static func summary(_ selection: FamilyActivitySelection, websites: [String] = []) -> String? {
        let apps = selection.applicationTokens.count
        let categories = selection.categoryTokens.count
        let sites = selection.webDomainTokens.count + websites.count
        guard apps + categories + sites > 0 else { return nil }
        var parts: [String] = []
        if apps > 0 { parts.append(String(AttributedString(localized: "^[\(apps) app](inflect: true)").characters)) }
        if categories > 0 { parts.append(String(AttributedString(localized: "^[\(categories) category](inflect: true)").characters)) }
        if sites > 0 { parts.append(String(AttributedString(localized: "^[\(sites) website](inflect: true)").characters)) }
        return parts.formatted(.list(type: .and, width: .narrow))
    }

    /// "4 apps, 2 websites closed", or "Nothing closed".
    static func closed(_ selection: FamilyActivitySelection, websites: [String] = []) -> String {
        guard let summary = summary(selection, websites: websites) else { return String(localized: "Nothing closed") }
        return String(localized: "\(summary) closed")
    }
}

/// The four ways back in, as the trip editor shows them.
enum UnlockRuleText {
    /// A rule's name, such as "Wait 5 minutes".
    static func title(_ rule: UnlockRule) -> String {
        switch rule {
        case .justTap: String(localized: "Just tap")
        case .waitFiveMinutes: String(localized: "Wait 5 minutes")
        case .nfcTag: String(localized: "Tap an NFC tag")
        case .qrCode: String(localized: "Scan a QR code")
        }
    }

    /// A rule's one-line reason, such as "Usually the urge passes".
    static func subtitle(_ rule: UnlockRule) -> String {
        switch rule {
        case .justTap: String(localized: "No questions asked")
        case .waitFiveMinutes: String(localized: "Usually the urge passes")
        case .nfcTag: String(localized: "Stick it by the front door")
        case .qrCode: String(localized: "Print one and put it somewhere far")
        }
    }

    /// "No tag paired yet": in place of the reason, for a tag or QR code rule with none of its kind paired.
    static func nonePaired(_ rule: UnlockRule) -> String {
        rule == .qrCode ? String(localized: "No QR code paired yet") : String(localized: "No tag paired yet")
    }

    /// "Desk or Front door": the tags or codes a trip chose, by name.
    static func names(_ keys: [PairedKey]) -> String {
        keys.map(\.name).formatted(.list(type: .or))
    }

    /// "Back in with a tag", for the trips list. Names the tags or codes the trip chose, if it chose some.
    static func backIn(_ rule: UnlockRule, chosen: [PairedKey] = []) -> String {
        if !chosen.isEmpty { return String(localized: "Back in with \(names(chosen))") }
        return switch rule {
        case .justTap: String(localized: "Back in with a tap")
        case .waitFiveMinutes: String(localized: "Back in after a 5 minute wait")
        case .nfcTag: String(localized: "Back in with your NFC tag")
        case .qrCode: String(localized: "Back in with your QR code")
        }
    }
}

/// Shows Apple's app picker, asking for Screen Time access first if needed.
struct ChooseAppsButton: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: FamilyActivitySelection
    @State private var showPicker = false

    var body: some View {
        Button {
            Task { if await model.ensureScreenTimeAccess() { showPicker = true } }
        } label: {
            FieldButtonLabel(
                value: Text(verbatim: SelectionText.summary(selection) ?? String(localized: "Apps")),
                action: Text(AppModel.isEmpty(selection) ? "Choose" : "Change")
            )
        }
        .buttonStyle(.plain)
        .familyActivityPicker(isPresented: $showPicker, selection: $selection)
    }
}
