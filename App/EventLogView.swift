import Core
import SwiftUI

/// Every event in the shared log, newest first. For checking starts and ends by hand.
struct EventLogView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.skippedEventFiles > 0 {
                Text("Skipped ^[\(model.skippedEventFiles) file](inflect: true) that couldn't be read.")
                    .foregroundStyle(.secondary)
            }
            ForEach(model.events) { event in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: Self.title(event)).font(.headline)
                    Text(verbatim: model.trip(event.tripID)?.name ?? event.tripID.uuidString)
                    Text(verbatim: Self.details(event))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .navigationTitle("Event log")
        .refreshable { model.refresh(catchUp: true) }
    }

    // Raw diagnostics for the supervisor, so they're not translated.
    private static func title(_ event: TripEvent) -> String {
        let method = event.method.map { " (\($0.rawValue))" } ?? ""
        return "\(event.kind.rawValue)\(method) by \(event.writer.rawValue)"
    }

    private static func details(_ event: TripEvent) -> String {
        let zone = TimeZone(identifier: event.timeZoneID) ?? .current
        var style = Date.ISO8601FormatStyle(timeZone: zone)
        style = style.year().month().day().time(includingFractionalSeconds: false).timeZone(separator: .omitted)
        var lines = ["at \(event.at.formatted(style)) \(event.timeZoneID)", "run \(event.occurrenceID)"]
        if let plannedEnd = event.plannedEnd {
            lines.append("planned end \(plannedEnd.formatted(style))")
        }
        return lines.joined(separator: "\n")
    }
}
