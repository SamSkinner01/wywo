// Made by scripts/build-docs.sh from Core's symbol graph. Don't edit by hand.
window.API = {
"symbols": 342,
"groups": [
{
"file": "Days.swift",
"title": "Days, earning and streaks",
"about": "Local days, which trips earn them, and how long a streak is.",
"types": [
{
"name": "EarnedDay",
"kind": "struct",
"decl": "struct EarnedDay",
"doc": "A day earned by finishing a trip. The first trip to finish that local day earns it.",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 64,
"members": [
{
"name": "day",
"kind": "property",
"decl": "let day: DayKey",
"doc": ""
},
{
"name": "occurrenceID",
"kind": "property",
"decl": "let occurrenceID: String",
"doc": ""
},
{
"name": "tripID",
"kind": "property",
"decl": "let tripID: UUID",
"doc": ""
},
{
"name": "finishedAt",
"kind": "property",
"decl": "let finishedAt: Date",
"doc": ""
},
{
"name": "length",
"kind": "property",
"decl": "let length: TimeInterval",
"doc": ""
}
]
},
{
"name": "Days",
"kind": "enum",
"decl": "enum Days",
"doc": "",
"conforms": [],
"line": 72,
"members": [
{
"name": "calendar(_:inZone:)",
"kind": "type.method",
"decl": "static func calendar(_ calendar: Calendar, inZone timeZoneID: String) -> Calendar",
"doc": "`calendar` moved to another time zone. An unknown identifier keeps the calendar's own zone."
},
{
"name": "day(endingAt:timeZoneID:calendar:)",
"kind": "type.method",
"decl": "static func day(endingAt date: Date, timeZoneID: String, calendar: Calendar) -> DayKey",
"doc": "The day a trip belongs to: the local day it ended, in the time zone where it ended.\nSo a trip that crosses midnight counts for the day it ends, and changing time zones later\nnever moves or removes the day."
},
{
"name": "day(of:calendar:)",
"kind": "type.method",
"decl": "static func day(of record: TripRecord, calendar: Calendar) -> DayKey?",
"doc": "The local day a record's trip ended on, or nil while it's still running."
},
{
"name": "day(headingFor:calendar:)",
"kind": "type.method",
"decl": "static func day(headingFor record: TripRecord, calendar: Calendar) -> DayKey",
"doc": "The local day a trip is heading for: the day of its planned end, in the zone where it ended,\nor the calendar's zone while it runs. A trip that crosses midnight is heading for the next day."
},
{
"name": "earned(_:calendar:)",
"kind": "type.method",
"decl": "static func earned(_ records: [TripRecord], calendar: Calendar) -> [EarnedDay]",
"doc": "One entry per earned day, oldest first. Trips ended early earn nothing."
}
]
},
{
"name": "Streak",
"kind": "struct",
"decl": "struct Streak",
"doc": "The number of earned days in a row.",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 124,
"members": [
{
"name": "init(count:restDays:)",
"kind": "init",
"decl": "init(count: Int, restDays: [DayKey])",
"doc": ""
},
{
"name": "count",
"kind": "property",
"decl": "let count: Int",
"doc": ""
},
{
"name": "restDays",
"kind": "property",
"decl": "let restDays: [DayKey]",
"doc": "Missed days inside the streak that a rest day covered, oldest first."
},
{
"name": "current(earned:today:restDays:firstWeekday:)",
"kind": "type.method",
"decl": "static func current(earned: Set<DayKey>, today: DayKey, restDays: Bool, firstWeekday: Int) -> Streak",
"doc": "The streak as of `today`.\n\nToday doesn't break it before it's over. With `restDays` on, one missed day per calendar week is\ncovered and adds nothing to the count; a second missed day in the same week ends the streak."
}
]
}
]
},
{
"file": "Schedule.swift",
"title": "Clock times and schedules",
"about": "Weekdays, times of day and when a regular trip runs.",
"types": [
{
"name": "ClockTime",
"kind": "struct",
"decl": "struct ClockTime",
"doc": "A wall-clock time of day, such as 22:30.",
"conforms": [
"Comparable",
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 4,
"members": [
{
"name": "init(hour:minute:)",
"kind": "init",
"decl": "init?(hour: Int, minute: Int)",
"doc": "Returns nil unless `hour` is 0...23 and `minute` is 0...59."
},
{
"name": "hour",
"kind": "property",
"decl": "let hour: Int",
"doc": ""
},
{
"name": "minute",
"kind": "property",
"decl": "let minute: Int",
"doc": ""
},
{
"name": "minutesSinceMidnight",
"kind": "property",
"decl": "var minutesSinceMidnight: Int { get }",
"doc": ""
}
]
},
{
"name": "Weekday",
"kind": "struct",
"decl": "struct Weekday",
"doc": "A day of the week, numbered like `Calendar.Component.weekday`: 1 is Sunday, 7 is Saturday.",
"conforms": [
"Comparable",
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 35,
"members": [
{
"name": "all",
"kind": "type.property",
"decl": "static let all: Set<Weekday>",
"doc": ""
},
{
"name": "init(_:)",
"kind": "init",
"decl": "init?(_ number: Int)",
"doc": ""
},
{
"name": "number",
"kind": "property",
"decl": "let number: Int",
"doc": ""
}
]
},
{
"name": "DayKey",
"kind": "struct",
"decl": "struct DayKey",
"doc": "A calendar day in a particular time zone, such as 2026-12-23.",
"conforms": [
"Comparable",
"CustomStringConvertible",
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 62,
"members": [
{
"name": "init(string:)",
"kind": "init",
"decl": "init?(string: String)",
"doc": "Reads \"2026-12-23\". Returns nil for anything else, including days that don't exist."
},
{
"name": "init(year:month:day:)",
"kind": "init",
"decl": "init(year: Int, month: Int, day: Int)",
"doc": ""
},
{
"name": "init(_:calendar:)",
"kind": "init",
"decl": "init(_ date: Date, calendar: Calendar)",
"doc": "The day containing `date`, in the calendar's time zone."
},
{
"name": "isValid",
"kind": "property",
"decl": "var isValid: Bool { get }",
"doc": "False for a day like February 30, which might arrive from a damaged file."
},
{
"name": "weekday",
"kind": "property",
"decl": "var weekday: Weekday { get }",
"doc": ""
},
{
"name": "monthStart",
"kind": "property",
"decl": "var monthStart: DayKey { get }",
"doc": "The first day of this day's month."
},
{
"name": "year",
"kind": "property",
"decl": "let year: Int",
"doc": ""
},
{
"name": "month",
"kind": "property",
"decl": "let month: Int",
"doc": ""
},
{
"name": "day",
"kind": "property",
"decl": "let day: Int",
"doc": ""
},
{
"name": "description",
"kind": "property",
"decl": "var description: String { get }",
"doc": ""
},
{
"name": "adding(days:)",
"kind": "method",
"decl": "func adding(days: Int) -> DayKey",
"doc": ""
},
{
"name": "days(to:)",
"kind": "method",
"decl": "func days(to other: DayKey) -> Int",
"doc": "Whole days from this day to `other`. Negative if `other` is earlier."
},
{
"name": "weekStart(firstWeekday:)",
"kind": "method",
"decl": "func weekStart(firstWeekday: Int) -> DayKey",
"doc": "The first day of the calendar week holding this day, for weeks that start on `firstWeekday`\n(1 is Sunday, 2 is Monday, as in `Calendar.firstWeekday`)."
},
{
"name": "start(in:)",
"kind": "method",
"decl": "func start(in calendar: Calendar) -> Date?",
"doc": "Start of this day in `calendar`'s time zone."
}
]
},
{
"name": "Occurrence",
"kind": "struct",
"decl": "struct Occurrence",
"doc": "One concrete run of a regular trip.",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 89,
"members": [
{
"name": "startDay",
"kind": "property",
"decl": "let startDay: DayKey",
"doc": "The local day the occurrence starts on. A trip that crosses midnight starts on the earlier day."
},
{
"name": "start",
"kind": "property",
"decl": "let start: Date",
"doc": ""
},
{
"name": "end",
"kind": "property",
"decl": "let end: Date",
"doc": ""
}
]
},
{
"name": "RegularSchedule",
"kind": "struct",
"decl": "struct RegularSchedule",
"doc": "When a regular trip runs: chosen weekdays, from `start` to `end` local time.\nIf `end` is at or before `start` on the clock, the trip crosses midnight and ends the next day.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 98,
"members": [
{
"name": "minimumMinutes",
"kind": "type.property",
"decl": "static let minimumMinutes: Int",
"doc": "Shortest trip allowed by the spec."
},
{
"name": "init(days:start:end:)",
"kind": "init",
"decl": "init(days: Set<Weekday>, start: ClockTime, end: ClockTime)",
"doc": ""
},
{
"name": "days",
"kind": "property",
"decl": "var days: Set<Weekday>",
"doc": ""
},
{
"name": "start",
"kind": "property",
"decl": "var start: ClockTime",
"doc": ""
},
{
"name": "end",
"kind": "property",
"decl": "var end: ClockTime",
"doc": ""
},
{
"name": "crossesMidnight",
"kind": "property",
"decl": "var crossesMidnight: Bool { get }",
"doc": ""
},
{
"name": "nominalMinutes",
"kind": "property",
"decl": "var nominalMinutes: Int { get }",
"doc": "Length on the clock face. Daylight saving changes can make a real occurrence an hour longer or shorter."
},
{
"name": "problems",
"kind": "property",
"decl": "var problems: [Problem] { get }",
"doc": ""
},
{
"name": "occurrence(startingOnDayOf:calendar:)",
"kind": "method",
"decl": "func occurrence(startingOnDayOf day: Date, calendar: Calendar) -> Occurrence?",
"doc": "The occurrence that starts on the day containing `day`, whether or not that weekday is chosen."
},
{
"name": "occurrence(inProgressAt:calendar:earlyTolerance:)",
"kind": "method",
"decl": "func occurrence(inProgressAt instant: Date, calendar: Calendar, earlyTolerance: TimeInterval = 120) -> Occurrence?",
"doc": "The occurrence under way at `instant` on a chosen weekday, or nil.\n\n`earlyTolerance` accepts an instant slightly before the scheduled start, because the system may call\nthe monitor a little early. A trip that crossed midnight is found from the previous day."
}
]
},
{
"name": "RegularSchedule.Problem",
"kind": "enum",
"decl": "enum Problem",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 120,
"members": [
{
"name": "RegularSchedule.Problem.noDays",
"kind": "enum.case",
"decl": "case noDays",
"doc": ""
},
{
"name": "RegularSchedule.Problem.startEqualsEnd",
"kind": "enum.case",
"decl": "case startEqualsEnd",
"doc": ""
},
{
"name": "RegularSchedule.Problem.tooShort",
"kind": "enum.case",
"decl": "case tooShort",
"doc": ""
}
]
}
]
},
{
"file": "HandTrip.swift",
"title": "Trips started by hand",
"about": "When a trip from Go out ends.",
"types": [
{
"name": "HandTrip",
"kind": "enum",
"decl": "enum HandTrip",
"doc": "A trip started by hand from \"Go out\", which runs until a time the user picks.",
"conforms": [],
"line": 4,
"members": [
{
"name": "end(backAt:after:calendar:)",
"kind": "type.method",
"decl": "static func end(backAt: ClockTime, after now: Date, calendar: Calendar) -> Date?",
"doc": "When it ends: the next time the clock shows `backAt` after `now`, in `calendar`'s time zone. Later today if\nthat's still ahead, otherwise tomorrow. A time skipped by a clock change moves to the next one that exists."
},
{
"name": "suggestedBackAt(now:calendar:)",
"kind": "type.method",
"decl": "static func suggestedBackAt(now: Date, calendar: Calendar) -> ClockTime",
"doc": "What \"Back at\" starts on: an hour from now, rounded up to the next 5 minutes."
}
]
}
]
},
{
"file": "TripEvent.swift",
"title": "The trip log",
"about": "The append-only events and the trip runs derived from them.",
"types": [
{
"name": "UnlockRule",
"kind": "enum",
"decl": "enum UnlockRule",
"doc": "How a trip may be ended before its time. Chosen per trip.",
"conforms": [
"CaseIterable",
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 4,
"members": [
{
"name": "UnlockRule.justTap",
"kind": "enum.case",
"decl": "case justTap",
"doc": ""
},
{
"name": "UnlockRule.waitFiveMinutes",
"kind": "enum.case",
"decl": "case waitFiveMinutes",
"doc": ""
},
{
"name": "UnlockRule.nfcTag",
"kind": "enum.case",
"decl": "case nfcTag",
"doc": ""
},
{
"name": "UnlockRule.qrCode",
"kind": "enum.case",
"decl": "case qrCode",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
},
{
"name": "allows(_:)",
"kind": "method",
"decl": "func allows(_ method: EndMethod) -> Bool",
"doc": "Each trip has one rule. An emergency exit is always allowed (its monthly limit is checked separately)."
}
]
},
{
"name": "EndMethod",
"kind": "enum",
"decl": "enum EndMethod",
"doc": "How a trip was actually ended early.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 22,
"members": [
{
"name": "EndMethod.justTap",
"kind": "enum.case",
"decl": "case justTap",
"doc": ""
},
{
"name": "EndMethod.waited",
"kind": "enum.case",
"decl": "case waited",
"doc": ""
},
{
"name": "EndMethod.nfcTag",
"kind": "enum.case",
"decl": "case nfcTag",
"doc": ""
},
{
"name": "EndMethod.qrCode",
"kind": "enum.case",
"decl": "case qrCode",
"doc": ""
},
{
"name": "EndMethod.emergency",
"kind": "enum.case",
"decl": "case emergency",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "EventWriter",
"kind": "enum",
"decl": "enum EventWriter",
"doc": "Which process wrote an event. Kept for diagnosing missed starts and ends.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 31,
"members": [
{
"name": "EventWriter.app",
"kind": "enum.case",
"decl": "case app",
"doc": ""
},
{
"name": "EventWriter.monitor",
"kind": "enum.case",
"decl": "case monitor",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "TripEvent",
"kind": "struct",
"decl": "struct TripEvent",
"doc": "One entry in the append-only trip log. Totals and streaks are derived from these, never stored alone.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Identifiable",
"Sendable"
],
"line": 37,
"members": [
{
"name": "init(id:kind:tripID:occurrenceID:at:timeZoneID:plannedEnd:method:writer:)",
"kind": "init",
"decl": "init(id: UUID = UUID(), kind: Kind, tripID: UUID, occurrenceID: String, at: Date, timeZoneID: String, plannedEnd: Date? = nil, method: EndMethod? = nil, writer: EventWriter)",
"doc": ""
},
{
"name": "id",
"kind": "property",
"decl": "let id: UUID",
"doc": ""
},
{
"name": "kind",
"kind": "property",
"decl": "let kind: Kind",
"doc": ""
},
{
"name": "tripID",
"kind": "property",
"decl": "let tripID: UUID",
"doc": ""
},
{
"name": "occurrenceID",
"kind": "property",
"decl": "let occurrenceID: String",
"doc": "Identifies one run of a trip. See `OccurrenceID`."
},
{
"name": "at",
"kind": "property",
"decl": "let at: Date",
"doc": ""
},
{
"name": "timeZoneID",
"kind": "property",
"decl": "let timeZoneID: String",
"doc": "The time zone the phone was in when this was written. A day belongs to the zone where the trip ended."
},
{
"name": "plannedEnd",
"kind": "property",
"decl": "let plannedEnd: Date?",
"doc": "Set on `started`: when the trip is due to end."
},
{
"name": "method",
"kind": "property",
"decl": "let method: EndMethod?",
"doc": "Set on `endedEarly`."
},
{
"name": "writer",
"kind": "property",
"decl": "let writer: EventWriter",
"doc": ""
},
{
"name": "isWellFormed",
"kind": "property",
"decl": "var isWellFormed: Bool { get }",
"doc": "Basic checks applied to every event read from disk."
}
]
},
{
"name": "TripEvent.Kind",
"kind": "enum",
"decl": "enum Kind",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 38,
"members": [
{
"name": "TripEvent.Kind.started",
"kind": "enum.case",
"decl": "case started",
"doc": ""
},
{
"name": "TripEvent.Kind.endedEarly",
"kind": "enum.case",
"decl": "case endedEarly",
"doc": ""
},
{
"name": "TripEvent.Kind.finished",
"kind": "enum.case",
"decl": "case finished",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "OccurrenceID",
"kind": "enum",
"decl": "enum OccurrenceID",
"doc": "Builds the identifier for one run of a trip.",
"conforms": [],
"line": 93,
"members": [
{
"name": "maximumLength",
"kind": "type.property",
"decl": "static let maximumLength: Int",
"doc": ""
},
{
"name": "manual(tripID:)",
"kind": "type.method",
"decl": "static func manual(tripID: UUID) -> String",
"doc": "A trip started by hand runs once, so its trip ID is enough."
},
{
"name": "regular(tripID:startDay:)",
"kind": "type.method",
"decl": "static func regular(tripID: UUID, startDay: DayKey) -> String",
"doc": "A regular trip runs once per chosen day, named by the local day it starts on."
}
]
},
{
"name": "TripRecord",
"kind": "struct",
"decl": "struct TripRecord",
"doc": "One run of a trip, as derived from the log.",
"conforms": [
"Equatable",
"Hashable",
"Identifiable",
"Sendable"
],
"line": 108,
"members": [
{
"name": "id",
"kind": "property",
"decl": "var id: String { get }",
"doc": ""
},
{
"name": "occurrenceID",
"kind": "property",
"decl": "let occurrenceID: String",
"doc": ""
},
{
"name": "tripID",
"kind": "property",
"decl": "let tripID: UUID",
"doc": ""
},
{
"name": "start",
"kind": "property",
"decl": "let start: Date",
"doc": ""
},
{
"name": "plannedEnd",
"kind": "property",
"decl": "let plannedEnd: Date",
"doc": ""
},
{
"name": "outcome",
"kind": "property",
"decl": "let outcome: Outcome",
"doc": ""
},
{
"name": "endedAt",
"kind": "property",
"decl": "var endedAt: Date? { get }",
"doc": ""
},
{
"name": "length",
"kind": "property",
"decl": "var length: TimeInterval? { get }",
"doc": "Time away for a trip that has ended. Never negative, even if the clock moved backward."
}
]
},
{
"name": "TripRecord.Outcome",
"kind": "enum",
"decl": "enum Outcome",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 109,
"members": [
{
"name": "TripRecord.Outcome.inProgress",
"kind": "enum.case",
"decl": "case inProgress",
"doc": ""
},
{
"name": "TripRecord.Outcome.finished(at:timeZoneID:)",
"kind": "enum.case",
"decl": "case finished(at: Date, timeZoneID: String)",
"doc": ""
},
{
"name": "TripRecord.Outcome.endedEarly(at:timeZoneID:method:)",
"kind": "enum.case",
"decl": "case endedEarly(at: Date, timeZoneID: String, method: EndMethod)",
"doc": ""
}
]
},
{
"name": "TripLog",
"kind": "enum",
"decl": "enum TripLog",
"doc": "",
"conforms": [],
"line": 135,
"members": [
{
"name": "records(from:)",
"kind": "type.method",
"decl": "static func records(from events: [TripEvent]) -> [TripRecord]",
"doc": "Folds the log into one record per occurrence.\n\nThe app and the monitor may both write the same fact, so duplicates are expected:\nthe earliest `started` wins, and the earliest end after it wins.\nAn end with no start is ignored. Malformed events are dropped."
},
{
"name": "timeBack(_:)",
"kind": "type.method",
"decl": "static func timeBack(_ records: [TripRecord]) -> TimeInterval",
"doc": "Total length of every trip that has ended, early or not."
}
]
},
{
"name": "EmergencyExits",
"kind": "enum",
"decl": "enum EmergencyExits",
"doc": "Emergency exits: always offered, limited per calendar month.",
"conforms": [],
"line": 183,
"members": [
{
"name": "perMonth",
"kind": "type.property",
"decl": "static let perMonth: Int",
"doc": ""
},
{
"name": "remaining(_:now:calendar:)",
"kind": "type.method",
"decl": "static func remaining(_ records: [TripRecord], now: Date, calendar: Calendar) -> Int",
"doc": "Exits left in the month containing `now`, in the calendar's time zone."
}
]
}
]
},
{
"file": "EventLog.swift",
"title": "The log on disk",
"about": "One JSON file per event, safe for several processes to write.",
"types": [
{
"name": "EventLog",
"kind": "struct",
"decl": "struct EventLog",
"doc": "The trip log on disk: one small JSON file per event in a shared directory.\n\nSeveral processes write (the app and the monitor extension), so nothing is ever edited in place.\nEach event gets its own file, written atomically, which makes appends safe without locks.",
"conforms": [
"Sendable"
],
"line": 7,
"members": [
{
"name": "init(directory:writingOptions:)",
"kind": "init",
"decl": "init(directory: URL, writingOptions: Data.WritingOptions = [])",
"doc": "- Parameter writingOptions: extra options such as a file protection class. `.atomic` is always added."
},
{
"name": "directory",
"kind": "property",
"decl": "let directory: URL",
"doc": ""
},
{
"name": "append(_:)",
"kind": "method",
"decl": "func append(_ event: TripEvent) throws",
"doc": ""
},
{
"name": "readAll()",
"kind": "method",
"decl": "func readAll() -> ReadResult",
"doc": "Reads every event. Files that are unreadable, malformed or oversized are skipped, never trusted."
}
]
},
{
"name": "EventLog.ReadResult",
"kind": "struct",
"decl": "struct ReadResult",
"doc": "",
"conforms": [
"Sendable"
],
"line": 23,
"members": [
{
"name": "events",
"kind": "property",
"decl": "let events: [TripEvent]",
"doc": ""
},
{
"name": "skipped",
"kind": "property",
"decl": "let skipped: Int",
"doc": "Files that couldn't be read or failed validation. They are left alone."
}
]
}
]
},
{
"file": "TripRun.swift",
"title": "Starting and ending runs",
"about": "The pure decisions the app and the monitor share.",
"types": [
{
"name": "TripRunState",
"kind": "struct",
"decl": "struct TripRunState",
"doc": "The latest run of one trip, kept in a small file so the monitor extension can act\nwithout reading the whole log. The log stays the truth; this only makes starts and ends idempotent.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 5,
"members": [
{
"name": "init(occurrenceID:phase:startedAt:plannedEnd:)",
"kind": "init",
"decl": "init(occurrenceID: String, phase: Phase, startedAt: Date, plannedEnd: Date)",
"doc": ""
},
{
"name": "occurrenceID",
"kind": "property",
"decl": "var occurrenceID: String",
"doc": ""
},
{
"name": "phase",
"kind": "property",
"decl": "var phase: Phase",
"doc": ""
},
{
"name": "startedAt",
"kind": "property",
"decl": "var startedAt: Date",
"doc": ""
},
{
"name": "plannedEnd",
"kind": "property",
"decl": "var plannedEnd: Date",
"doc": ""
}
]
},
{
"name": "TripRunState.Phase",
"kind": "enum",
"decl": "enum Phase",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 6,
"members": [
{
"name": "TripRunState.Phase.open",
"kind": "enum.case",
"decl": "case open",
"doc": ""
},
{
"name": "TripRunState.Phase.closed",
"kind": "enum.case",
"decl": "case closed",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "TripRunMachine",
"kind": "enum",
"decl": "enum TripRunMachine",
"doc": "Decisions for the start and end of a trip's interval. Pure, so both the app and the monitor agree.",
"conforms": [],
"line": 25,
"members": [
{
"name": "onStart(current:occurrenceID:)",
"kind": "type.method",
"decl": "static func onStart(current: TripRunState?, occurrenceID: String) -> StartDecision",
"doc": ""
},
{
"name": "onEnd(current:now:)",
"kind": "type.method",
"decl": "static func onEnd(current: TripRunState?, now: Date) -> EndDecision",
"doc": "The end time is the earlier of now and the planned end, so a late callback never adds time."
},
{
"name": "isOverdue(_:now:grace:)",
"kind": "type.method",
"decl": "static func isOverdue(_ state: TripRunState, now: Date, grace: TimeInterval = 120) -> Bool",
"doc": "Runs whose planned end has passed by more than `grace` and are still open: the monitor missed them."
}
]
},
{
"name": "TripRunMachine.StartDecision",
"kind": "enum",
"decl": "enum StartDecision",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 26,
"members": [
{
"name": "TripRunMachine.StartDecision.begin(finishingPrevious:)",
"kind": "enum.case",
"decl": "case begin(finishingPrevious: TripRunState?)",
"doc": "Apply the block and write a `started` event. If `finishingPrevious` is set,\nan earlier run was never closed: write its `finished` event first, at that run's planned end."
},
{
"name": "TripRunMachine.StartDecision.reapply",
"kind": "enum.case",
"decl": "case reapply",
"doc": "Already running: apply the block again, write nothing."
},
{
"name": "TripRunMachine.StartDecision.ignore",
"kind": "enum.case",
"decl": "case ignore",
"doc": "This run already ended (early or on time). Do nothing, so an ended trip never restarts."
}
]
},
{
"name": "TripRunMachine.EndDecision",
"kind": "enum",
"decl": "enum EndDecision",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 44,
"members": [
{
"name": "TripRunMachine.EndDecision.finish(occurrenceID:at:)",
"kind": "enum.case",
"decl": "case finish(occurrenceID: String, at: Date)",
"doc": "Write `finished` for this run at `at`."
},
{
"name": "TripRunMachine.EndDecision.nothing",
"kind": "enum.case",
"decl": "case nothing",
"doc": "Nothing is open: the trip ended early, or never started on this day."
}
]
},
{
"name": "TripKey",
"kind": "enum",
"decl": "enum TripKey",
"doc": "Names for DeviceActivity activities and ManagedSettings stores.\n\nEach trip has its own activity, named so the monitor can tell a regular trip from one started by hand.\nStores are limited (50 per process), so only regular trips get their own store. Trips started by hand\nrun one at a time and share a single store, instead of leaving a new store behind every time.",
"conforms": [],
"line": 68,
"members": [
{
"name": "manualStoreName",
"kind": "type.property",
"decl": "static let manualStoreName: String",
"doc": ""
},
{
"name": "activityName(for:kind:)",
"kind": "type.method",
"decl": "static func activityName(for tripID: UUID, kind: Kind) -> String",
"doc": ""
},
{
"name": "parse(activityName:)",
"kind": "type.method",
"decl": "static func parse(activityName name: String) -> (tripID: UUID, kind: Kind)?",
"doc": ""
},
{
"name": "storeName(for:kind:)",
"kind": "type.method",
"decl": "static func storeName(for tripID: UUID, kind: Kind) -> String",
"doc": ""
}
]
},
{
"name": "TripKey.Kind",
"kind": "enum",
"decl": "enum Kind",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 69,
"members": [
{
"name": "TripKey.Kind.regular",
"kind": "enum.case",
"decl": "case regular",
"doc": ""
},
{
"name": "TripKey.Kind.manual",
"kind": "enum.case",
"decl": "case manual",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
}
]
},
{
"file": "UnlockSecret.swift",
"title": "Getting back in early",
"about": "Unlock rules, tag and code tokens, and which ones end a trip.",
"types": [
{
"name": "UnlockSecret",
"kind": "enum",
"decl": "enum UnlockSecret",
"doc": "The random token written to a paired NFC tag (and later a QR code). Only its hash is stored.",
"conforms": [],
"line": 5,
"members": [
{
"name": "tokenLength",
"kind": "type.property",
"decl": "static let tokenLength: Int",
"doc": ""
},
{
"name": "nfcRecordType",
"kind": "type.property",
"decl": "static let nfcRecordType: String",
"doc": "The NFC Forum external record type our tags carry."
},
{
"name": "qrPrefix",
"kind": "type.property",
"decl": "static let qrPrefix: String",
"doc": "What a paired QR code says: our prefix and the token in URL-safe base64, without padding."
},
{
"name": "makeToken(using:)",
"kind": "type.method",
"decl": "static func makeToken<G>(using generator: inout G) -> Data where G : RandomNumberGenerator",
"doc": ""
},
{
"name": "makeToken()",
"kind": "type.method",
"decl": "static func makeToken() -> Data",
"doc": ""
},
{
"name": "hash(_:)",
"kind": "type.method",
"decl": "static func hash(_ token: Data) -> String",
"doc": "Lowercase hex SHA-256 of the token."
},
{
"name": "qrPayload(_:)",
"kind": "type.method",
"decl": "static func qrPayload(_ token: Data) -> String",
"doc": ""
},
{
"name": "token(fromQRPayload:)",
"kind": "type.method",
"decl": "static func token(fromQRPayload payload: String) -> Data?",
"doc": "The token in a scanned QR code, or nil if it isn't one of ours."
},
{
"name": "matches(_:storedHashes:)",
"kind": "type.method",
"decl": "static func matches(_ token: Data, storedHashes: Set<String>) -> Bool",
"doc": "True if the token is the right length and its hash is one of `storedHashes`."
},
{
"name": "accepted(paired:chosen:)",
"kind": "type.method",
"decl": "static func accepted(paired: Set<String>, chosen: Set<String>?) -> Set<String>",
"doc": "The paired tags or codes that end a trip: the ones it chose, or any if it chose none.\nA trip whose chosen ones were all forgotten takes any again, so it's never left with only emergency exits."
},
{
"name": "verdict(for:paired:chosen:)",
"kind": "type.method",
"decl": "static func verdict(for token: Data, paired: Set<String>, chosen: Set<String>?) -> Verdict",
"doc": ""
}
]
},
{
"name": "UnlockSecret.Verdict",
"kind": "enum",
"decl": "enum Verdict",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 61,
"members": [
{
"name": "UnlockSecret.Verdict.accepted",
"kind": "enum.case",
"decl": "case accepted",
"doc": ""
},
{
"name": "UnlockSecret.Verdict.notForThisTrip",
"kind": "enum.case",
"decl": "case notForThisTrip",
"doc": "Paired, but this trip chose others."
},
{
"name": "UnlockSecret.Verdict.notPaired",
"kind": "enum.case",
"decl": "case notPaired",
"doc": ""
}
]
}
]
},
{
"file": "Stamps.swift",
"title": "Stamps",
"about": "Stamp records, catch-up stamps and how a stamp looks.",
"types": [
{
"name": "StampRecord",
"kind": "struct",
"decl": "struct StampRecord",
"doc": "What happened to an earned day's stamp.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 4,
"members": [
{
"name": "init(day:by:at:)",
"kind": "init",
"decl": "init(day: DayKey, by: By, at: Date)",
"doc": ""
},
{
"name": "day",
"kind": "property",
"decl": "let day: DayKey",
"doc": ""
},
{
"name": "by",
"kind": "property",
"decl": "let by: By",
"doc": ""
},
{
"name": "at",
"kind": "property",
"decl": "let at: Date",
"doc": ""
}
]
},
{
"name": "StampRecord.By",
"kind": "enum",
"decl": "enum By",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 5,
"members": [
{
"name": "StampRecord.By.user",
"kind": "enum.case",
"decl": "case user",
"doc": "Pressed by the user."
},
{
"name": "StampRecord.By.traveler",
"kind": "enum.case",
"decl": "case traveler",
"doc": "The traveler stamped it at 12:01 AM, because the user didn't."
},
{
"name": "StampRecord.By.blank",
"kind": "enum.case",
"decl": "case blank",
"doc": "\"Stamp for me\" was off: the day stays earned but blank."
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "Stamping",
"kind": "enum",
"decl": "enum Stamping",
"doc": "",
"conforms": [],
"line": 25,
"members": [
{
"name": "resolve(_:)",
"kind": "type.method",
"decl": "static func resolve(_ records: [StampRecord]) -> [DayKey : StampRecord]",
"doc": "One record per day. A user stamp wins; otherwise the earliest record does."
},
{
"name": "canStamp(_:earned:stamps:today:)",
"kind": "type.method",
"decl": "static func canStamp(_ day: DayKey, earned: Set<DayKey>, stamps: [DayKey : StampRecord], today: DayKey) -> Bool",
"doc": "The user can press the stamp for an earned day until it's over: no record yet, and not before today."
},
{
"name": "catchUp(earned:stamps:today:stampForMe:now:)",
"kind": "type.method",
"decl": "static func catchUp(earned: [DayKey], stamps: [DayKey : StampRecord], today: DayKey, stampForMe: Bool, now: Date) -> [StampRecord]",
"doc": "Records for earned days before `today` that nobody stamped. No background work is needed:\nthis runs whenever the app opens, however long it's been."
}
]
},
{
"name": "StampDesign",
"kind": "struct",
"decl": "struct StampDesign",
"doc": "A stamp's look, drawn from parts and seeded by place and user, so a stamp always looks the same.\nSee `design/Maker.dc.html` in the handoff.",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 62,
"members": [
{
"name": "frameCount",
"kind": "type.property",
"decl": "static let frameCount: Int",
"doc": ""
},
{
"name": "detailCount",
"kind": "type.property",
"decl": "static let detailCount: Int",
"doc": ""
},
{
"name": "maximumTurn",
"kind": "type.property",
"decl": "static let maximumTurn: Int",
"doc": ""
},
{
"name": "init(frame:ink:solid:detail:turn:)",
"kind": "init",
"decl": "init(frame: Int, ink: Ink, solid: Bool, detail: Int, turn: Int)",
"doc": ""
},
{
"name": "frame",
"kind": "property",
"decl": "let frame: Int",
"doc": "Index into the frame shapes: round, box, hexagon, oval, arch, ticket."
},
{
"name": "ink",
"kind": "property",
"decl": "let ink: Ink",
"doc": ""
},
{
"name": "solid",
"kind": "property",
"decl": "let solid: Bool",
"doc": "Filled with the ink, with the drawing knocked out. Yellow stamps are always filled."
},
{
"name": "detail",
"kind": "property",
"decl": "let detail: Int",
"doc": "Index into the detail lines: none, a rule, a dotted rule, a dotted ring, dashes."
},
{
"name": "turn",
"kind": "property",
"decl": "let turn: Int",
"doc": "Degrees, -8...8."
},
{
"name": "make(placeID:userSeed:)",
"kind": "type.method",
"decl": "static func make(placeID: String, userSeed: UInt64) -> StampDesign",
"doc": ""
}
]
},
{
"name": "StampDesign.Ink",
"kind": "enum",
"decl": "enum Ink",
"doc": "",
"conforms": [
"CaseIterable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 63,
"members": [
{
"name": "StampDesign.Ink.blue",
"kind": "enum.case",
"decl": "case blue",
"doc": ""
},
{
"name": "StampDesign.Ink.red",
"kind": "enum.case",
"decl": "case red",
"doc": ""
},
{
"name": "StampDesign.Ink.yellow",
"kind": "enum.case",
"decl": "case yellow",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: Int)",
"doc": ""
}
]
}
]
},
{
"file": "Morning.swift",
"title": "The morning notice",
"about": "When the 8:00 AM \"stamped yesterday\" notice fires.",
"types": [
{
"name": "MorningNotice",
"kind": "enum",
"decl": "enum MorningNotice",
"doc": "The notice that tells the user their traveler stamped yesterday. Scheduled when a trip finishes,\nfor 8:00 AM the next day, and cancelled if the user stamps.",
"conforms": [],
"line": 5,
"members": [
{
"name": "hour",
"kind": "type.property",
"decl": "static let hour: Int",
"doc": ""
},
{
"name": "identifier(for:)",
"kind": "type.method",
"decl": "static func identifier(for day: DayKey) -> String",
"doc": "One notice per earned day, so scheduling twice replaces instead of doubling."
},
{
"name": "fireDate(forEarned:calendar:busy:)",
"kind": "type.method",
"decl": "static func fireDate(forEarned day: DayKey, calendar: Calendar, busy: [DateInterval]) -> Date?",
"doc": "8:00 AM on the day after `day`, in `calendar`'s time zone. If that's inside a trip,\nthe end of that trip instead (and so on, if trips run back to back)."
},
{
"name": "busyIntervals(_:forEarned:calendar:)",
"kind": "type.method",
"decl": "static func busyIntervals(_ schedules: [RegularSchedule], forEarned day: DayKey, calendar: Calendar) -> [DateInterval]",
"doc": "Runs of the regular schedules that could hold the notice for `day`: every occurrence that starts\non the day itself or the one after, on a chosen weekday."
}
]
}
]
},
{
"file": "PassportCalendar.swift",
"title": "The passport calendar",
"about": "Which months the passport shows, laid out in weeks.",
"types": [
{
"name": "PassportCalendar",
"kind": "enum",
"decl": "enum PassportCalendar",
"doc": "Which months the passport shows, and how a month is laid out: every day of it, in calendar weeks.",
"conforms": [],
"line": 2,
"members": [
{
"name": "months(from:today:)",
"kind": "type.method",
"decl": "static func months(from start: DayKey, today: DayKey) -> [DayKey]",
"doc": "The first day of every month from `start`'s (the day the user started) through today's, oldest first."
},
{
"name": "weeks(in:firstWeekday:)",
"kind": "type.method",
"decl": "static func weeks(in month: DayKey, firstWeekday: Int) -> [[DayKey?]]",
"doc": "Every day of `month` in calendar weeks, 7 to a row starting on `firstWeekday` (1 is Sunday, 2 is Monday,\nas in `Calendar.firstWeekday`). Nil before the month's first day and after its last."
}
]
}
]
},
{
"file": "Places.swift",
"title": "Places",
"about": "The catalog, each user's order, and which place a day brings.",
"types": [
{
"name": "Traveler",
"kind": "enum",
"decl": "enum Traveler",
"doc": "Penny, Walt or Dot.",
"conforms": [
"CaseIterable",
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 4,
"members": [
{
"name": "Traveler.penny",
"kind": "enum.case",
"decl": "case penny",
"doc": ""
},
{
"name": "Traveler.walt",
"kind": "enum.case",
"decl": "case walt",
"doc": ""
},
{
"name": "Traveler.dot",
"kind": "enum.case",
"decl": "case dot",
"doc": ""
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "Place",
"kind": "struct",
"decl": "struct Place",
"doc": "One place from `places.json`. Read-only data that ships with the app.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Identifiable",
"Sendable"
],
"line": 11,
"members": [
{
"name": "id",
"kind": "property",
"decl": "let id: String",
"doc": ""
},
{
"name": "name",
"kind": "property",
"decl": "let name: String",
"doc": ""
},
{
"name": "country",
"kind": "property",
"decl": "let country: String",
"doc": ""
},
{
"name": "status",
"kind": "property",
"decl": "let status: String",
"doc": "\"ready\", \"check_photo\" or \"incomplete\". Only ready places may appear."
},
{
"name": "drawing",
"kind": "property",
"decl": "let drawing: String",
"doc": "Which stamp drawing to use, such as \"light\" or \"book\"."
},
{
"name": "fact",
"kind": "property",
"decl": "let fact: String",
"doc": ""
},
{
"name": "factSource",
"kind": "property",
"decl": "let factSource: Source?",
"doc": ""
},
{
"name": "photo",
"kind": "property",
"decl": "let photo: Photo?",
"doc": ""
},
{
"name": "letters",
"kind": "property",
"decl": "let letters: Letters",
"doc": ""
},
{
"name": "isReady",
"kind": "property",
"decl": "var isReady: Bool { get }",
"doc": ""
},
{
"name": "isWellFormed",
"kind": "property",
"decl": "var isWellFormed: Bool { get }",
"doc": "Length and content checks. Data ships with the app, but a bad edit shouldn't reach the screen."
},
{
"name": "letter(from:)",
"kind": "method",
"decl": "func letter(from traveler: Traveler) -> String?",
"doc": "The written letter from a traveler, if there is one."
}
]
},
{
"name": "Place.Source",
"kind": "struct",
"decl": "struct Source",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 12,
"members": [
{
"name": "label",
"kind": "property",
"decl": "let label: String",
"doc": ""
},
{
"name": "url",
"kind": "property",
"decl": "let url: String",
"doc": ""
}
]
},
{
"name": "Place.Photo",
"kind": "struct",
"decl": "struct Photo",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 17,
"members": [
{
"name": "title",
"kind": "property",
"decl": "let title: String",
"doc": ""
},
{
"name": "pageUrl",
"kind": "property",
"decl": "let pageUrl: String",
"doc": ""
},
{
"name": "photographer",
"kind": "property",
"decl": "let photographer: String",
"doc": ""
},
{
"name": "license",
"kind": "property",
"decl": "let license: String",
"doc": ""
}
]
},
{
"name": "Place.Letters",
"kind": "struct",
"decl": "struct Letters",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 24,
"members": [
{
"name": "penny",
"kind": "property",
"decl": "let penny: String?",
"doc": ""
},
{
"name": "walt",
"kind": "property",
"decl": "let walt: String?",
"doc": ""
},
{
"name": "dot",
"kind": "property",
"decl": "let dot: String?",
"doc": ""
}
]
},
{
"name": "PlaceCatalog",
"kind": "struct",
"decl": "struct PlaceCatalog",
"doc": "",
"conforms": [
"Sendable"
],
"line": 66,
"members": [
{
"name": "init(places:)",
"kind": "init",
"decl": "init(places: [Place])",
"doc": ""
},
{
"name": "init(json:)",
"kind": "init",
"decl": "init(json: Data) throws",
"doc": "Reads `places.json`. Duplicate IDs keep the first."
},
{
"name": "places",
"kind": "property",
"decl": "let places: [Place]",
"doc": ""
},
{
"name": "ready",
"kind": "property",
"decl": "var ready: [Place] { get }",
"doc": ""
},
{
"name": "place(_:)",
"kind": "method",
"decl": "func place(_ id: String) -> Place?",
"doc": ""
}
]
},
{
"name": "PlaceVisit",
"kind": "struct",
"decl": "struct PlaceVisit",
"doc": "Which place each earned day brings back.",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"Sendable"
],
"line": 103,
"members": [
{
"name": "init(day:placeID:kind:number:)",
"kind": "init",
"decl": "init(day: DayKey, placeID: String, kind: Kind, number: Int)",
"doc": ""
},
{
"name": "day",
"kind": "property",
"decl": "let day: DayKey",
"doc": ""
},
{
"name": "placeID",
"kind": "property",
"decl": "let placeID: String",
"doc": "A place ID, or one of `Itinerary.everyday` for everyday stamps."
},
{
"name": "kind",
"kind": "property",
"decl": "let kind: Kind",
"doc": ""
},
{
"name": "number",
"kind": "property",
"decl": "let number: Int",
"doc": "Which earned day this is, counting from 1."
}
]
},
{
"name": "PlaceVisit.Kind",
"kind": "enum",
"decl": "enum Kind",
"doc": "",
"conforms": [
"Decodable",
"Encodable",
"Equatable",
"Hashable",
"RawRepresentable",
"Sendable"
],
"line": 104,
"members": [
{
"name": "PlaceVisit.Kind.place",
"kind": "enum.case",
"decl": "case place",
"doc": "A new place from the user's order."
},
{
"name": "PlaceVisit.Kind.returnVisit",
"kind": "enum.case",
"decl": "case returnVisit",
"doc": "The one place that returns, once, on day 100."
},
{
"name": "PlaceVisit.Kind.everyday",
"kind": "enum.case",
"decl": "case everyday",
"doc": "After the places run out: a café, a park bench or a post office."
},
{
"name": "init(rawValue:)",
"kind": "init",
"decl": "init?(rawValue: String)",
"doc": ""
}
]
},
{
"name": "Itinerary",
"kind": "enum",
"decl": "enum Itinerary",
"doc": "",
"conforms": [],
"line": 128,
"members": [
{
"name": "returnVisitNumber",
"kind": "type.property",
"decl": "static let returnVisitNumber: Int",
"doc": ""
},
{
"name": "everyday",
"kind": "type.property",
"decl": "static let everyday: [String]",
"doc": ""
},
{
"name": "extend(_:with:seed:)",
"kind": "type.method",
"decl": "static func extend(_ order: [String], with ids: [String], seed: UInt64) -> [String]",
"doc": "The saved order with any new place IDs added at the end, shuffled with `seed`.\nPlaces already in the order never move, so the order is made once and kept."
},
{
"name": "nextVisit(for:order:ready:visits:)",
"kind": "type.method",
"decl": "static func nextVisit(for day: DayKey, order: [String], ready: Set<String>, visits: [PlaceVisit]) -> PlaceVisit",
"doc": "What the next earned day brings back, given the visits so far.\n\nEvery ready place is used once, in the user's order. Day 100 returns to the first place, once.\nAfter that, everyday stamps take turns; the app says more places are coming."
},
{
"name": "upcoming(order:ready:visits:count:)",
"kind": "type.method",
"decl": "static func upcoming(order: [String], ready: Set<String>, visits: [PlaceVisit], count: Int) -> [String]",
"doc": "The next `count` places in the user's order that haven't been visited yet, soonest first.\nLetters for them are written ahead."
},
{
"name": "assign(earned:order:ready:visits:)",
"kind": "type.method",
"decl": "static func assign(earned: [DayKey], order: [String], ready: Set<String>, visits: [PlaceVisit]) -> [PlaceVisit]",
"doc": "Visits for earned days that don't have one yet, oldest first. A place, once assigned, never changes."
},
{
"name": "resolve(_:)",
"kind": "type.method",
"decl": "static func resolve(_ visits: [PlaceVisit]) -> [PlaceVisit]",
"doc": "One visit per day. If two were saved for the same day (two processes at once), the lower number wins."
}
]
}
]
},
{
"file": "Travelers.swift",
"title": "Travelers",
"about": "Penny, Walt and Dot, and who goes out on a trip.",
"types": [
{
"name": "Travelers",
"kind": "enum",
"decl": "enum Travelers",
"doc": "Who goes out. Nobody chooses: each trip gets Penny, Walt or Dot at random. The pick is seeded by\nthe trip, so every screen that asks, now or later, gets the same answer without anything saved, and\nit doesn't change if the trip ends early or another trip earns the day first.",
"conforms": [],
"line": 6,
"members": [
{
"name": "pick(from:key:seed:)",
"kind": "type.method",
"decl": "static func pick(from candidates: Set<Traveler>, key: String, seed: UInt64) -> Traveler",
"doc": "One of `candidates`, the same every time for this key and seed. Any of the three if none are given."
},
{
"name": "forTrip(_:seed:)",
"kind": "type.method",
"decl": "static func forTrip(_ occurrenceID: String, seed: UInt64) -> Traveler",
"doc": "Who goes out on a trip, running or ended. Any of the three, whether or not they've written a letter\nfor the place the trip brings; the app has a short line for those they haven't."
}
]
}
]
},
{
"file": "Seeded.swift",
"title": "Seeded randomness",
"about": "Stable random numbers, so looks and picks never change.",
"types": [
{
"name": "SplitMix64",
"kind": "struct",
"decl": "struct SplitMix64",
"doc": "Small, stable random numbers for things that must look the same every time, such as a stamp's parts\nor a user's place order. Swift's own shuffling may change between versions, so these don't use it.",
"conforms": [
"RandomNumberGenerator",
"Sendable"
],
"line": 3,
"members": [
{
"name": "init(seed:)",
"kind": "init",
"decl": "init(seed: UInt64)",
"doc": ""
},
{
"name": "next()",
"kind": "method",
"decl": "mutating func next() -> UInt64",
"doc": ""
},
{
"name": "next()",
"kind": "method",
"decl": "mutating func next<T>() -> T where T : FixedWidthInteger, T : UnsignedInteger",
"doc": ""
},
{
"name": "next(upperBound:)",
"kind": "method",
"decl": "mutating func next<T>(upperBound: T) -> T where T : FixedWidthInteger, T : UnsignedInteger",
"doc": ""
},
{
"name": "next()",
"kind": "method",
"decl": "mutating func next() -> UInt64",
"doc": ""
},
{
"name": "next(below:)",
"kind": "method",
"decl": "mutating func next(below bound: Int) -> Int",
"doc": "A number in 0..<bound, from the top bits so it stays even across the range."
},
{
"name": "unit()",
"kind": "method",
"decl": "mutating func unit() -> Double",
"doc": "A number in 0..<1."
}
]
},
{
"name": "Seeded",
"kind": "enum",
"decl": "enum Seeded",
"doc": "",
"conforms": [],
"line": 30,
"members": [
{
"name": "hash(_:)",
"kind": "type.method",
"decl": "static func hash(_ text: String) -> UInt64",
"doc": "64-bit FNV-1a of the text's UTF-8 bytes."
},
{
"name": "element(of:key:seed:)",
"kind": "type.method",
"decl": "static func element<T>(of items: [T], key: String, seed: UInt64) -> T?",
"doc": "One of `items`, the same every time for this key and seed. Nil if there are none."
},
{
"name": "shuffled(_:seed:)",
"kind": "type.method",
"decl": "static func shuffled<T>(_ items: [T], seed: UInt64) -> [T]",
"doc": "Fisher-Yates with `SplitMix64`, so the same seed always gives the same order."
}
]
}
]
},
{
"file": "LetterPrompt.swift",
"title": "Letter prompts",
"about": "What an on-device model is asked to write.",
"types": [
{
"name": "LetterPrompt",
"kind": "struct",
"decl": "struct LetterPrompt",
"doc": "What the model is told to write one traveler's letter from one place: the traveler's voice, up to 5\nwritten examples, and the place's one checked fact (SPEC §7). The time back is never in it.\nEnglish only, like the app so far.",
"conforms": [
"Equatable",
"Sendable"
],
"line": 6,
"members": [
{
"name": "exampleCount",
"kind": "type.property",
"decl": "static let exampleCount: Int",
"doc": ""
},
{
"name": "init(traveler:place:catalog:)",
"kind": "init",
"decl": "init(traveler: Traveler, place: Place, catalog: PlaceCatalog)",
"doc": ""
},
{
"name": "instructions",
"kind": "property",
"decl": "let instructions: String",
"doc": ""
},
{
"name": "prompt",
"kind": "property",
"decl": "let prompt: String",
"doc": ""
},
{
"name": "examples",
"kind": "property",
"decl": "let examples: [String]",
"doc": "The written letters shown to the model. A generated letter mustn't copy one."
}
]
}
]
},
{
"file": "LetterMaker.swift",
"title": "Making letters",
"about": "Asking a model, tidying and checking, with retries.",
"types": [
{
"name": "LetterModel",
"kind": "protocol",
"decl": "protocol LetterModel : Sendable",
"doc": "A language model that writes text. The app wraps Apple's on-device model; tests use fakes.",
"conforms": [
"Sendable"
],
"line": 4,
"members": []
},
{
"name": "LetterMaker",
"kind": "enum",
"decl": "enum LetterMaker",
"doc": "Asks a model for a letter, tidies it and checks it, a few times if needed.",
"conforms": [],
"line": 9,
"members": [
{
"name": "attempts",
"kind": "type.property",
"decl": "static let attempts: Int",
"doc": ""
},
{
"name": "make(_:context:model:placesIn:)",
"kind": "type.method",
"decl": "static func make(_ prompt: LetterPrompt, context: LetterCheck.Context, model: (any LetterModel)?, placesIn: @Sendable (String) -> [String] = { _ in [] }) async -> Outcome",
"doc": "- Parameters:\n  - context: the place and the letters not to repeat. The prompt's examples are added to them.\n  - placesIn: finds place names in a letter, if the app has a tagger for that."
},
{
"name": "choose(generated:written:)",
"kind": "type.method",
"decl": "static func choose(generated: String?, written: String?) -> String?",
"doc": "SPEC §7's order: a generated letter that passed, otherwise the written one."
}
]
},
{
"name": "LetterMaker.Rejection",
"kind": "struct",
"decl": "struct Rejection",
"doc": "A letter the checks turned down, and why.",
"conforms": [
"Equatable",
"Sendable"
],
"line": 13,
"members": [
{
"name": "letter",
"kind": "property",
"decl": "let letter: String",
"doc": ""
},
{
"name": "problems",
"kind": "property",
"decl": "let problems: [LetterCheck.Problem]",
"doc": ""
}
]
},
{
"name": "LetterMaker.Outcome",
"kind": "enum",
"decl": "enum Outcome",
"doc": "",
"conforms": [
"Equatable",
"Sendable"
],
"line": 18,
"members": [
{
"name": "LetterMaker.Outcome.made(_:)",
"kind": "enum.case",
"decl": "case made(String)",
"doc": "A letter that passed every check."
},
{
"name": "LetterMaker.Outcome.rejected(_:)",
"kind": "enum.case",
"decl": "case rejected([Rejection])",
"doc": "Every attempt broke a rule, in order."
},
{
"name": "LetterMaker.Outcome.failed",
"kind": "enum.case",
"decl": "case failed",
"doc": "The model failed every time, for example because the device got busy."
},
{
"name": "LetterMaker.Outcome.noModel",
"kind": "enum.case",
"decl": "case noModel",
"doc": "No model on this device, or it's switched off."
},
{
"name": "letter",
"kind": "property",
"decl": "var letter: String? { get }",
"doc": ""
}
]
}
]
},
{
"file": "LetterCheck.swift",
"title": "Checking letters",
"about": "The rules a generated letter must pass.",
"types": [
{
"name": "LetterCheck",
"kind": "enum",
"decl": "enum LetterCheck",
"doc": "SPEC §7's checks for a generated letter: over 160 characters, a number that isn't in the fact,\nanother place's name, a close repeat of a recent letter, or nothing at all. A letter with any problem\nisn't shown; the written one is.",
"conforms": [],
"line": 6,
"members": [
{
"name": "maximumLength",
"kind": "type.property",
"decl": "static let maximumLength: Int",
"doc": ""
},
{
"name": "recentKept",
"kind": "type.property",
"decl": "static let recentKept: Int",
"doc": "How many used letters a new one is compared with."
},
{
"name": "tidy(_:signatures:)",
"kind": "type.method",
"decl": "static func tidy(_ reply: String, signatures: [String] = [\"Penny\", \"Walt\", \"Dot\"]) -> String",
"doc": "The model's reply as a letter: one line, without wrapping quotes, a \"Penny's postcard from Ronda:\"\nlabel or a greeting in front, or a signature at the end."
},
{
"name": "problems(in:context:)",
"kind": "type.method",
"decl": "static func problems(in letter: String, context: Context) -> [Problem]",
"doc": ""
}
]
},
{
"name": "LetterCheck.Problem",
"kind": "enum",
"decl": "enum Problem",
"doc": "",
"conforms": [
"CustomStringConvertible",
"Equatable",
"Hashable",
"Sendable"
],
"line": 13,
"members": [
{
"name": "LetterCheck.Problem.empty",
"kind": "enum.case",
"decl": "case empty",
"doc": ""
},
{
"name": "LetterCheck.Problem.tooLong(characters:)",
"kind": "enum.case",
"decl": "case tooLong(characters: Int)",
"doc": ""
},
{
"name": "LetterCheck.Problem.numberNotInFact(_:)",
"kind": "enum.case",
"decl": "case numberNotInFact(String)",
"doc": ""
},
{
"name": "LetterCheck.Problem.claimNotInFact(_:)",
"kind": "enum.case",
"decl": "case claimNotInFact(String)",
"doc": "Weather or a record (\"cold\", \"tallest\") the fact doesn't give: a fact the data doesn't have."
},
{
"name": "LetterCheck.Problem.namesAnotherPlace(_:)",
"kind": "enum.case",
"decl": "case namesAnotherPlace(String)",
"doc": ""
},
{
"name": "LetterCheck.Problem.namesTraveler(_:)",
"kind": "enum.case",
"decl": "case namesTraveler(String)",
"doc": "A traveler's name: a letter is written as the traveler, in the first person, and unsigned."
},
{
"name": "LetterCheck.Problem.leftover",
"kind": "enum.case",
"decl": "case leftover",
"doc": "Something meant for the model, not the friend: a blank such as \"[Friend's name]\", markup,\na list, or a \"Postcard from…\" title copied from the prompt."
},
{
"name": "LetterCheck.Problem.repeats(_:)",
"kind": "enum.case",
"decl": "case repeats(String)",
"doc": ""
},
{
"name": "description",
"kind": "property",
"decl": "var description: String { get }",
"doc": ""
}
]
},
{
"name": "LetterCheck.Context",
"kind": "struct",
"decl": "struct Context",
"doc": "",
"conforms": [
"Sendable"
],
"line": 41,
"members": [
{
"name": "init(fact:placeName:country:otherPlaces:taggedPlaces:earlier:travelers:)",
"kind": "init",
"decl": "init(fact: String, placeName: String, country: String, otherPlaces: [String], taggedPlaces: [String] = [], earlier: [String] = [], travelers: [String] = [\"Penny\", \"Walt\", \"Dot\"])",
"doc": ""
},
{
"name": "init(place:catalog:recent:)",
"kind": "init",
"decl": "init(place: Place, catalog: PlaceCatalog, recent: [String])",
"doc": "The checks for a letter from `place`: every other place in the catalog, by name and country."
},
{
"name": "fact",
"kind": "property",
"decl": "var fact: String",
"doc": ""
},
{
"name": "placeName",
"kind": "property",
"decl": "var placeName: String",
"doc": ""
},
{
"name": "country",
"kind": "property",
"decl": "var country: String",
"doc": ""
},
{
"name": "otherPlaces",
"kind": "property",
"decl": "var otherPlaces: [String]",
"doc": "Names and countries of every other place."
},
{
"name": "taggedPlaces",
"kind": "property",
"decl": "var taggedPlaces: [String]",
"doc": "Place names a language tagger found in the letter, if one ran."
},
{
"name": "earlier",
"kind": "property",
"decl": "var earlier: [String]",
"doc": "Letters it mustn't closely repeat: the last 20 used, and the prompt's examples."
},
{
"name": "travelers",
"kind": "property",
"decl": "var travelers: [String]",
"doc": "The travelers' names."
}
]
}
]
},
{
"file": "GoalText.swift",
"title": "Goals in sentences",
"about": "How a typed goal reads mid-sentence.",
"types": [
{
"name": "GoalText",
"kind": "enum",
"decl": "enum GoalText",
"doc": "A goal as it reads in the middle of a sentence: \"You said you wanted to sleep better.\" The keyboard\ncapitalizes the first letter, so \"Sleep better\" is what usually gets saved.",
"conforms": [],
"line": 5,
"members": [
{
"name": "inSentence(_:)",
"kind": "type.method",
"decl": "static func inSentence(_ goal: String) -> String",
"doc": ""
}
]
}
]
},
{
"file": "SVGPath.swift",
"title": "SVG paths",
"about": "Reads the designs' path data so drawings ship as they are.",
"types": [
{
"name": "Point2",
"kind": "struct",
"decl": "struct Point2",
"doc": "",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 3,
"members": [
{
"name": "init(_:_:)",
"kind": "init",
"decl": "init(_ x: Double, _ y: Double)",
"doc": ""
},
{
"name": "x",
"kind": "property",
"decl": "var x: Double",
"doc": ""
},
{
"name": "y",
"kind": "property",
"decl": "var y: Double",
"doc": ""
}
]
},
{
"name": "PathCommand",
"kind": "enum",
"decl": "enum PathCommand",
"doc": "A path step in absolute coordinates. Arcs and shorthand curves are turned into these.",
"conforms": [
"Equatable",
"Hashable",
"Sendable"
],
"line": 14,
"members": [
{
"name": "PathCommand.move(_:)",
"kind": "enum.case",
"decl": "case move(Point2)",
"doc": ""
},
{
"name": "PathCommand.line(_:)",
"kind": "enum.case",
"decl": "case line(Point2)",
"doc": ""
},
{
"name": "PathCommand.quad(control:to:)",
"kind": "enum.case",
"decl": "case quad(control: Point2, to: Point2)",
"doc": ""
},
{
"name": "PathCommand.cubic(control1:control2:to:)",
"kind": "enum.case",
"decl": "case cubic(control1: Point2, control2: Point2, to: Point2)",
"doc": ""
},
{
"name": "PathCommand.close",
"kind": "enum.case",
"decl": "case close",
"doc": ""
}
]
},
{
"name": "SVGPath",
"kind": "enum",
"decl": "enum SVGPath",
"doc": "Reads SVG path data, such as `M44 58L46.5 34H53.5Z`, so the designs' drawings can be used as they are.",
"conforms": [],
"line": 23,
"members": [
{
"name": "parse(_:)",
"kind": "type.method",
"decl": "static func parse(_ text: String) -> [PathCommand]?",
"doc": "Nil if the text isn't valid path data."
}
]
}
]
}
]
};
