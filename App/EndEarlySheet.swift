import Core
import SwiftUI

/// "Want to get back in early?" Offers the trip's own rule, plus an emergency exit.
struct EndEarlySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let tripID: UUID

    @State private var confirmEmergency = false

    var body: some View {
        NavigationStack {
            List {
                if let trip = model.trip(tripID), let record = model.openRecords.first(where: { $0.tripID == tripID }) {
                    Section {
                        Text(verbatim: trip.name).font(.headline)
                        Text("Back at \(record.plannedEnd, style: .time)")
                    }
                    Section {
                        switch trip.unlockRule {
                        case .nfcTag:
                            Button("Scan my tag") {
                                Task { await model.endEarlyWithTag(tripID) }
                            }
                            .disabled(!model.canUseNFC)
                        case .justTap:
                            Button("Get back in now") { model.endEarly(tripID, method: .justTap) }
                        case .waitFiveMinutes, .qrCode:
                            // Not offered in milestone 0.
                            EmptyView()
                        }
                        Button("Never mind, stay out") { dismiss() }
                    }
                    Section {
                        let left = model.emergencyExitsLeft(now: .now)
                        Button("Emergency exit, \(left) left this month", role: .destructive) {
                            confirmEmergency = true
                        }
                        .disabled(left == 0)
                    } footer: {
                        Text("Emergency exits always work, even without your tag. You get three a month.")
                    }
                } else {
                    Text("This trip has already ended.")
                }
            }
            .navigationTitle("Want to get back in early?")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Use an emergency exit?", isPresented: $confirmEmergency, titleVisibility: .visible) {
                Button("Use an emergency exit", role: .destructive) { model.endEarly(tripID, method: .emergency) }
                Button("Never mind, stay out", role: .cancel) {}
            }
        }
    }
}
