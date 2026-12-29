import Core
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit
import VisionKit

/// The settings list: goals, tags and codes, who goes out, the three switches, "Show me around", credits, links to
/// the support page and the privacy policy, and For testing in debug builds and TestFlight uploads. Rows for Screen Time
/// access and notifications appear only while they're off.
///
/// See design/Settings.dc.html. Regular trips moved to the passport (supervisor, 2026-12-23). Friends and
/// strangers' postcards come after version 1 (docs/plans/v1.md).
struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    /// Called by "Done", to go back to the passport.
    let done: () -> Void

    private var profile: Profile { model.journey.profile }

    var body: some View {
        Poster {
            Heading("Settings")
            VStack(spacing: 0) {
                row(.goal, title: Text("Your goals"), detail: goalsDetail)
                RowDivider()
                row(.tags, title: Text("Tags and codes"), detail: tagsDetail)
                RowDivider()
                row(.who, title: Text("Who goes out"), detail: Text("Penny, Walt or Dot, at random"))
                RowDivider()
                SettingSwitch(
                    title: Text("Rest days"),
                    detail: Text("Miss one day a week, keep your streak"),
                    isOn: Binding(get: { profile.restDays }, set: { model.journey.setRestDays($0) })
                )
                RowDivider()
                SettingSwitch(
                    title: Text("Stamp thunk"),
                    detail: Text("Sound and buzz"),
                    isOn: Binding(get: { profile.stampThunk }, set: { model.journey.setStampThunk($0) })
                )
                RowDivider()
                SettingSwitch(
                    title: Text("Stamp for me"),
                    detail: Text("At 12:01 AM, if I forget"),
                    isOn: Binding(get: { profile.stampForMe }, set: { model.journey.setStampForMe($0) })
                )
                RowDivider()
                if model.access != .granted {
                    Button {
                        Task { _ = await model.ensureScreenTimeAccess() }
                    } label: {
                        SettingsRowLabel(title: Text("Screen Time access"), detail: Text("Off. Trips need it to close apps. Tap to turn it on."))
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                }
                if model.notificationStatus == .denied {
                    Button {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
                    } label: {
                        SettingsRowLabel(title: Text("Notifications"), detail: Text("Off. The blocked screen's button and the morning note need them."))
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                }
                Button {
                    model.startTour()
                } label: {
                    SettingsRowLabel(title: Text("Show me around"), detail: Text("What's what, on the passport"))
                }
                .buttonStyle(.plain)
                RowDivider()
                row(.credits, title: Text("Credits"), detail: Text("Photos, facts and fonts"))
                RowDivider()
                // App Review asks for a way to reach us, and the privacy policy, inside the app.
                Link(destination: Website.support) {
                    SettingsRowLabel(title: Text("Help and support"), detail: Text(verbatim: "support@whileyouwereout.app"), symbol: "arrow.up.right")
                }
                .buttonStyle(.plain)
                RowDivider()
                Link(destination: Website.privacy) {
                    SettingsRowLabel(title: Text("Privacy policy"), detail: Text("What stays on your phone"), symbol: "arrow.up.right")
                }
                .buttonStyle(.plain)
                RowDivider()
                // Debug builds and TestFlight uploads only; never the build App Review sees. See checkForTesting().
                if model.showsTesting {
                    row(.testing, title: Text("For testing"), detail: Text("Event log, schedules and generated letters"))
                    RowDivider()
                }
            }
            Text("Facts and photos from Wikidata, Wikipedia and Wikimedia Commons.")
                .font(.text(14))
        } actions: {
            Button("Done", action: done)
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func row(_ route: SettingsRoute, title: Text, detail: Text?) -> some View {
        NavigationLink(value: route) {
            SettingsRowLabel(title: title, detail: detail)
        }
        .buttonStyle(.plain)
    }

    private var goalsDetail: Text {
        let goals = profile.goals
        return goals.isEmpty ? Text("None yet") : Text(verbatim: goals.formatted(.list(type: .and, width: .narrow)).capitalizedFirst)
    }

    private var tagsDetail: Text {
        let tags = model.pairedTagCount
        let codes = model.pairedCodeCount
        if tags == 0, codes == 0 { return Text("None paired") }
        return Text("^[\(tags) tag](inflect: true), ^[\(codes) QR code](inflect: true)")
    }
}

private struct SettingSwitch: View {
    let title: Text
    let detail: Text
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                title.font(.textStrong(17))
                detail.font(.text(15))
            }
        }
        .toggleStyle(InkToggleStyle())
        .foregroundStyle(Color.ink)
        .padding(.vertical, 6)
        .frame(minHeight: 56)
    }
}

/// Change the goals.
struct GoalScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var goals = [""]

    var body: some View {
        Poster {
            Heading("Your goals")
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("I want to")
                GoalsEditor(goals: $goals)
                Text("Up to three, all optional. Whoever's out asks about one now and then.")
                    .font(.text(16))
                GoalIdeas(goals: $goals)
                    .padding(.top, 6)
            }
        } actions: {
            Button("Save") {
                model.journey.setGoals(goals)
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .onAppear {
            let saved = model.journey.profile.goals
            goals = saved.isEmpty ? [""] : saved
        }
    }
}

/// "Who goes out when you do?", reached from settings, with a Done button.
struct SettingsWhoScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TravelersScreen {
            Button("Done") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}

/// Pair an NFC tag or make a QR code. Pairing is refused while a trip that uses it is running,
/// so a new tag can't become a way back in.
struct TagsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var newCode: NewCode?
    @State private var scanningCode = false
    /// A code paired in the sheet, to name once the sheet has closed.
    @State private var justPaired: PairedKey?
    @State private var naming: PairedKey?
    @State private var name = ""
    @State private var forgetting: PairedKey?

    /// A QR code just made, not paired yet.
    struct NewCode: Identifiable {
        let id = UUID()
        /// The new random token the code carries.
        let token: Data
    }

    private func running(_ rule: UnlockRule) -> Bool {
        model.openRecords.contains { model.trip($0.tripID)?.unlockRule == rule }
    }

    var body: some View {
        Poster {
            Heading("Tags and codes")
            Text("A tag gets a random code from this app. A QR code can be one this app makes or one you already have. Your phone keeps only a fingerprint of each, never what's on it.")
                .font(.text(17))
            VStack(alignment: .leading, spacing: 10) {
                FieldLabel("NFC tags")
                Text("^[\(model.pairedTagCount) tag](inflect: true) paired. A trip that uses tags takes any of them, unless you choose some for it.")
                    .font(.text(16))
                ForEach(model.pairedTags) { key in
                    row(key, locked: running(.nfcTag))
                }
                Button("Pair a tag") {
                    Task { if let key = await model.pairTag() { name(key) } }
                }
                .buttonStyle(OptionButtonStyle(isOn: false))
                .disabled(!model.canUseNFC || running(.nfcTag))
                if !model.canUseNFC {
                    Text("This phone can't read NFC tags.").font(.text(15))
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                FieldLabel("QR codes")
                Text("^[\(model.pairedCodeCount) code](inflect: true) paired. Make one to print, or scan one you already have, and put it somewhere far. A trip that uses codes takes any of them, unless you choose some for it.")
                    .font(.text(16))
                ForEach(model.pairedCodes) { key in
                    row(key, locked: running(.qrCode))
                }
                Button("Make a QR code") { newCode = NewCode(token: UnlockSecret.makeToken()) }
                    .buttonStyle(OptionButtonStyle(isOn: false))
                    .disabled(running(.qrCode))
                Button("Scan one you have") { scanningCode = true }
                    .buttonStyle(OptionButtonStyle(isOn: false))
                    .disabled(running(.qrCode))
            }
            if running(.nfcTag) || running(.qrCode) {
                Text("A trip that uses these is running. You can pair or forget them after it ends.")
                    .font(.textStrong(16))
            }
        }
        .alert(naming?.kind == .code ? Text("Name this code") : Text("Name this tag"),
               isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } }),
               presenting: naming) { key in
            TextField(text: $name) {
                if key.kind == .code { Text("Fridge") } else { Text("Front door") }
            }
            Button("Save") { model.rename(key, to: name) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("You'll see it when you choose which ones end a trip.")
        }
        .confirmationDialog(Text("Forget \(forgetting?.name ?? "")?"),
                            isPresented: Binding(get: { forgetting != nil }, set: { if !$0 { forgetting = nil } }),
                            titleVisibility: .visible, presenting: forgetting) { key in
            Button("Forget it", role: .destructive) { model.forget(key) }
        } message: { key in
            Text(verbatim: forgetNote(key))
        }
        .sheet(item: $newCode, onDismiss: {
            if let key = justPaired { name(key) }
            justPaired = nil
        }) { code in
            NewCodeSheet(token: code.token) { justPaired = $0 }
        }
        .sheet(isPresented: $scanningCode, onDismiss: {
            if let key = justPaired { name(key) }
            justPaired = nil
        }) {
            PairScannedCodeSheet { justPaired = $0 }
        }
    }

    private func name(_ key: PairedKey) {
        name = key.name
        naming = key
    }

    private func row(_ key: PairedKey, locked: Bool) -> some View {
        HStack(spacing: 16) {
            Text(verbatim: key.name)
                .font(.textStrong(17))
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { name(key) } label: { Text("Rename") }
                .buttonStyle(LinkButtonStyle())
                .fixedSize()
                .accessibilityLabel(Text("Rename \(key.name)"))
            Button {
                // Forgetting the last one a switched-on trip needs is refused, and the model says why.
                if model.tripsNeedingLast(key).isEmpty { forgetting = key } else { model.forget(key) }
            } label: {
                Text("Forget")
            }
                .buttonStyle(LinkButtonStyle(color: .stampRed))
                .fixedSize()
                .disabled(locked)
                .opacity(locked ? 0.35 : 1)
                .accessibilityLabel(Text("Forget \(key.name)"))
        }
    }

    /// Says what forgetting does to trips that chose only this one.
    private func forgetNote(_ key: PairedKey) -> String {
        let trips = model.tripsChoosingOnly(key).map(\.name)
        guard !trips.isEmpty else { return String(localized: "It won't end any trip after this.") }
        let list = trips.formatted(.list(type: .and))
        return key.kind == .tag
            ? String(localized: "\(list) will take any paired tag after this.")
            : String(localized: "\(list) will take any paired code after this.")
    }
}

/// The camera, to pair a QR code the user already has, such as one on a poster, a box or an appliance.
private struct PairScannedCodeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Called with the code once it's paired, so it can be named.
    let paired: (PairedKey) -> Void
    @State private var already: PairedKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Heading("Scan a QR code", size: 44)
            if DataScannerViewController.isSupported, DataScannerViewController.isAvailable {
                CodeScanner { payload in
                    if let key = model.pairedCode(forScanned: payload) {
                        already = key
                    } else if let key = model.pairScannedCode(payload) {
                        paired(key)
                        dismiss()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Metrics.corner))
                .accessibilityLabel(Text("Camera"))
                Group {
                    if let already {
                        Text("That one's paired already, as \(already.name).")
                    } else {
                        Text("Point the camera at a QR code you have, somewhere far from where you use your phone. Any copy of the same code works too.")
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
                .frame(maxWidth: .infinity)
        }
        .padding(Metrics.sidePadding)
        .foregroundStyle(Color.ink)
        .background(Color.paper.ignoresSafeArea())
    }
}

/// Shows a new QR code to print, save or share. It's paired once the user says they've kept it.
private struct NewCodeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let token: Data
    /// Called with the new code once it's paired, so it can be named.
    let paired: (PairedKey) -> Void

    var body: some View {
        let image = QRCodeImage.make(UnlockSecret.qrPayload(token))
        Poster {
            Heading("Your QR code", size: 54)
            if let image {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 260)
                    .padding(16)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text("Your QR code"))
            }
            Text("Print it or save it, then put it somewhere far, like the car or the garden shed. Scanning it ends a trip that uses a QR code.")
                .font(.text(17))
            if let image {
                ShareLink(
                    item: Image(uiImage: image),
                    preview: SharePreview(Text("QR code"), image: Image(uiImage: image))
                ) {
                    Text("Print, save or share")
                }
                .buttonStyle(OptionButtonStyle(isOn: false))
            }
        } actions: {
            Button("I've kept it, pair it") {
                if let key = model.pairCode(token: token) { paired(key) }
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("Cancel") { dismiss() }
                .buttonStyle(LinkButtonStyle())
        }
    }
}

/// Draws QR codes.
enum QRCodeImage {
    /// A QR code for this text, at medium error correction and scaled up 12 times. Nil if Core Image can't make one.
    static func make(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// Who made the photos, facts and fonts.
struct CreditsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var license: FontLicense?

    /// A font's license, shown in a sheet.
    struct FontLicense: Identifiable {
        /// The font's name, such as `InstrumentSans`.
        let id: String
        /// The license's full text.
        let text: String
    }

    var body: some View {
        Poster {
            Heading("Credits")
            Text("Facts and photos from Wikidata, Wikipedia and Wikimedia Commons.")
                .font(.text(17))
            VStack(alignment: .leading, spacing: 14) {
                FieldLabel("Places")
                ForEach(model.journey.catalog.ready) { place in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: place.name).font(.textStrong(16))
                        // Only photos the app ships. The rest are credited once they're added.
                        if let photo = place.photo, UIImage(named: "Photos/\(place.id)") != nil {
                            Text("Photo: \(photo.photographer), \(photo.license)").font(.text(15))
                            if let url = URL(string: photo.pageUrl) {
                                Link(destination: url) { Text("Photo page") }.font(.text(15)).underline()
                            }
                        }
                        if let source = place.factSource, let url = URL(string: source.url) {
                            Link(destination: url) { Text("Fact: \(source.label)") }.font(.text(15)).underline()
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Fonts")
                Text("Big Shoulders Display, Instrument Sans and Shantell Sans, under the SIL Open Font License 1.1.")
                    .font(.text(15))
                ForEach(["BigShouldersDisplay", "InstrumentSans", "ShantellSans"], id: \.self) { name in
                    Button(name) {
                        if let url = Bundle.main.url(forResource: "\(name)-OFL", withExtension: "txt"),
                           let text = try? String(contentsOf: url, encoding: .utf8) {
                            license = FontLicense(id: name, text: text)
                        }
                    }
                    .buttonStyle(LinkButtonStyle())
                }
            }
        }
        .sheet(item: $license) { license in
            ScrollView {
                Text(verbatim: license.text)
                    .font(.system(.footnote, design: .monospaced))
                    .padding()
            }
        }
    }
}

/// Small text helpers.
extension String {
    /// "Learn guitar" from "learn guitar".
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
