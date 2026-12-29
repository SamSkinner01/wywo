import Core
import SwiftUI
import VisionKit

/// What the app shows while a trip runs. See design/Main.dc.html.
struct OutScreen: View {
    @Environment(AppModel.self) private var model
    let record: TripRecord

    private var traveler: Traveler { model.journey.traveler(for: record) }

    var body: some View {
        let destination = model.journey.destination(for: record)
        let landmark = landmark(for: destination)
        ScrollView {
            VStack(spacing: 0) {
                // Full width and under the status bar, as in the design: only sky sits up there.
                VectorImage(drawing: Drawings.outScene(traveler: traveler, landmark: landmark))
                    .frame(maxWidth: .infinity)
                    .background(Color.sun)
                    .accessibilityLabel(Text("\(Letters.name(traveler)) setting off along the coast"))
                VStack(alignment: .leading, spacing: 14) {
                    Heading(Text("\(Letters.name(traveler))'s out.\nSo are you."))
                    Text(verbatim: line)
                        .font(.text(18))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(edges: .top)
        .background {
            VStack(spacing: 0) {
                Color.sun.frame(height: 200)
                Color.paper
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(Color.ink)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Button {
                    model.endEarlyRequest = EndEarlyRequest(id: record.tripID)
                } label: {
                    Text("Call \(Letters.name(traveler)) home early")
                }
                .buttonStyle(LinkButtonStyle())
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
            .background(Color.paper)
        }
    }

    private var line: String {
        let time = record.plannedEnd.formatted(date: .omitted, time: .shortened)
        let trip = model.trip(record.tripID)
        let closed = trip.flatMap { SelectionText.summary($0.selection, websites: $0.websites) }
            .map { String(localized: "\($0) closed until \(time).") }
            ?? String(localized: "Closed until \(time).")
        guard let goal = model.journey.goal(for: record.occurrenceID) else { return closed }
        return closed + " " + String(localized: "You said you wanted to \(goal).")
    }

    private func landmark(for visit: PlaceVisit) -> String {
        switch visit.kind {
        case .place, .returnVisit: model.journey.place(visit.placeID)?.drawing ?? "light"
        case .everyday: Letters.everydayDrawing(visit.placeID)
        }
    }
}

/// "Want Penny back early?" Offers only the trip's own way back in, plus the emergency exit.
/// See design/Scan.dc.html.
struct GetBackInScreen: View {
    @Environment(AppModel.self) private var model
    let tripID: UUID
    @State private var scanning = false
    @State private var confirmEmergency = false

    private var traveler: Traveler { model.openRecord(for: tripID).map(model.journey.traveler(for:)) ?? .penny }
    private var trip: TripConfig? { model.trip(tripID) }
    private var rule: UnlockRule { trip?.unlockRule ?? .justTap }

    var body: some View {
        let exits = model.emergencyExitsLeft(now: .now)
        let unlimited = model.unlimitedEmergencyExits
        Poster(background: .ink) {
            Heading(Text("Want \(Letters.name(traveler)) back early?"), color: .white)
            Text(verbatim: line)
                .font(.text(18))
                .foregroundStyle(.white)
            switch rule {
            case .nfcTag:
                VectorImage(drawing: Drawings.tagScene(traveler: traveler))
                    .frame(maxHeight: 300)
                    .accessibilityHidden(true)
                if model.pairedTagCount > 0 {
                    Button("Scan my tag") { Task { await model.endEarlyWithTag(tripID) } }
                        .buttonStyle(OptionButtonStyle(isOn: false, onColor: .white, offColor: .ink, lineColor: .white))
                }
            case .qrCode:
                VectorImage(drawing: Drawings.codeScene)
                    .frame(maxHeight: 300)
                    .accessibilityHidden(true)
                if model.pairedCodeCount > 0 {
                    Button("Scan my code") { scanning = true }
                        .buttonStyle(OptionButtonStyle(isOn: false, onColor: .white, offColor: .ink, lineColor: .white))
                }
            case .justTap:
                Button("Get back in now") { model.endEarly(tripID, method: .justTap) }
                    .buttonStyle(OptionButtonStyle(isOn: false, onColor: .white, offColor: .ink, lineColor: .white))
            case .waitFiveMinutes:
                WaitView(ends: model.waitEnd(for: tripID)) {
                    model.startWait(for: tripID)
                } done: {
                    model.endEarly(tripID, method: .waited)
                }
            }
        } actions: {
            Button("Never mind, stay out") {
                model.cancelWait(for: tripID)
                model.coverClosed(.getBackIn(tripID))
            }
                .buttonStyle(PrimaryButtonStyle(background: .sun, foreground: .ink))
            Button {
                confirmEmergency = true
            } label: {
                if unlimited {
                    Text("Emergency exit, unlimited in developer mode")
                } else {
                    Text("Emergency exit, \(exits) left this month")
                }
            }
            .buttonStyle(LinkButtonStyle(color: .white, underlined: false))
            .disabled(!model.canUseEmergencyExit(now: .now))
        }
        .confirmationDialog(Text("Use an emergency exit?"), isPresented: $confirmEmergency, titleVisibility: .visible) {
            Button("Use an emergency exit", role: .destructive) { model.endEarly(tripID, method: .emergency) }
        } message: {
            if unlimited {
                Text("Developer mode is on, so exits don't run out. This trip ends now, without a stamp.")
            } else {
                Text("You have \(exits) left this month. This trip ends now, without a stamp.")
            }
        }
        .sheet(isPresented: $scanning) {
            ScanCodeSheet(tripID: tripID)
        }
    }

    private var line: String {
        let end = model.openRecord(for: tripID)?.plannedEnd.formatted(date: .omitted, time: .shortened) ?? ""
        let name = trip?.name ?? ""
        let ends = trip?.isManual == false
            ? String(localized: "\(name) ends at \(end).")
            : String(localized: "This trip ends at \(end).")
        let chosen = trip.map(model.chosenKeys(for:)) ?? []
        let how: String = switch rule {
        case .nfcTag: model.pairedTagCount == 0
            ? String(localized: "No tag is paired yet, so only an emergency exit can end it.")
            : chosen.isEmpty
                ? String(localized: "Hold your phone to your tag.")
                : String(localized: "Hold your phone to \(UnlockRuleText.names(chosen)).")
        case .qrCode: model.pairedCodeCount == 0
            ? String(localized: "No QR code is paired yet, so only an emergency exit can end it.")
            : chosen.isEmpty
                ? String(localized: "Scan the QR code you put away.")
                : String(localized: "Scan \(UnlockRuleText.names(chosen)).")
        case .justTap: String(localized: "One tap and you're back.")
        case .waitFiveMinutes: String(localized: "Wait 5 minutes first. Usually the urge passes.")
        }
        return ends + " " + how
    }
}

/// The 5-minute wait. Starts on a tap and keeps counting if the user leaves the app, until "Never mind, stay out".
private struct WaitView: View {
    let ends: Date?
    let start: () -> Void
    let done: () -> Void

    var body: some View {
        if let ends {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = max(0, ends.timeIntervalSince(context.date))
                VStack(alignment: .leading, spacing: 12) {
                    Text(Duration.seconds(left.rounded(.up)).formatted(.time(pattern: .minuteSecond)))
                        .font(.heading(96, relativeTo: .largeTitle))
                        .foregroundStyle(Color.sun)
                        .monospacedDigit()
                        .accessibilityLabel(Text("\(Int(left.rounded(.up) / 60)) minutes and \(Int(left.rounded(.up)) % 60) seconds left"))
                    if left <= 0 {
                        Button("Get back in now", action: done)
                            .buttonStyle(OptionButtonStyle(isOn: false, onColor: .white, offColor: .ink, lineColor: .white))
                    }
                }
            }
        } else {
            Button("Start the 5 minute wait", action: start)
                .buttonStyle(OptionButtonStyle(isOn: false, onColor: .white, offColor: .ink, lineColor: .white))
        }
    }
}

/// The camera, looking for the paired QR code.
private struct ScanCodeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let tripID: UUID
    @State private var refused: UnlockSecret.Verdict?

    var body: some View {
        VStack(spacing: 16) {
            Heading("Scan your code", size: 44)
            if DataScannerViewController.isSupported, DataScannerViewController.isAvailable {
                CodeScanner { payload in
                    let verdict = model.endEarlyWithCode(tripID, payload: payload)
                    if verdict == .accepted { dismiss() } else { refused = verdict }
                }
                .clipShape(RoundedRectangle(cornerRadius: Metrics.corner))
                .accessibilityLabel(Text("Camera"))
                Group {
                    switch refused {
                    case .notForThisTrip: Text("That code doesn't end this trip.")
                    case .notPaired: Text("That's not your paired code.")
                    case .accepted, nil: Text("Point the camera at the code you put away.")
                    }
                }
                .font(.text(17))
            } else {
                Text("The camera isn't available. Check that the app may use it in Settings.")
                    .font(.text(17))
                Spacer()
            }
            Button("Cancel") { dismiss() }
                .buttonStyle(LinkButtonStyle())
        }
        .padding(Metrics.sidePadding)
        .foregroundStyle(Color.ink)
        .background(Color.paper.ignoresSafeArea())
    }
}

/// VisionKit's scanner, for QR codes only. Calls `found` once for each new code it sees.
struct CodeScanner: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let found: (String) -> Void
        private var last: String?

        init(found: @escaping (String) -> Void) {
            self.found = found
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                guard case .barcode(let code) = item, let payload = code.payloadStringValue, payload != last else { continue }
                last = payload
                found(payload)
            }
        }
    }
}
