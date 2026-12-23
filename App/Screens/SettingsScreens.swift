import Core
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// See design/Settings.dc.html. Friends and strangers' postcards come in milestones 5 and 6.
struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    let done: () -> Void

    private var profile: Profile { model.journey.profile }

    var body: some View {
        Poster {
            Heading("Settings")
            VStack(spacing: 0) {
                row(.goal, title: Text("Your goal"), detail: profile.goal.isEmpty ? Text("None yet") : Text(verbatim: profile.goal.capitalizedFirst))
                RowDivider()
                row(.trips, title: Text("Regular trips"), detail: tripsDetail)
                RowDivider()
                row(.tags, title: Text("Tags and codes"), detail: tagsDetail)
                RowDivider()
                row(.who, title: Text("Who goes out"), detail: Text(verbatim: Letters.fullName(profile.traveler)))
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
                row(.credits, title: Text("Credits"), detail: Text("Photos, facts and fonts"))
                RowDivider()
                row(.testing, title: Text("For testing"), detail: Text("Event log and schedules"))
                RowDivider()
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

    private var tripsDetail: Text {
        let names = model.regularTrips.map(\.name)
        return names.isEmpty ? Text("None yet") : Text(verbatim: names.formatted(.list(type: .and, width: .narrow)))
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

/// Change the goal.
struct GoalScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var goal = ""

    var body: some View {
        Poster {
            Heading("Your goal")
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("I want to")
                GoalField(goal: $goal)
                Text("It's optional. Your traveler asks about it now and then.")
                    .font(.text(16))
            }
        } actions: {
            Button("Save") {
                model.journey.setGoal(goal)
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .onAppear { goal = model.journey.profile.goal }
    }
}

struct SettingsWhoScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var traveler: Traveler = .penny

    var body: some View {
        WhoScreen(traveler: $traveler) {
            Button("Done") {
                model.journey.setTraveler(traveler)
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .onAppear { traveler = model.journey.profile.traveler }
    }
}

/// Pair an NFC tag or make a QR code. Pairing is refused while a trip that uses it is running,
/// so a new tag can't become a way back in.
struct TagsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var newCode: NewCode?
    @State private var confirmForgetTags = false
    @State private var confirmForgetCodes = false

    struct NewCode: Identifiable {
        let id = UUID()
        let token: Data
    }

    private func running(_ rule: UnlockRule) -> Bool {
        model.openRecords.contains { model.trip($0.tripID)?.unlockRule == rule }
    }

    var body: some View {
        Poster {
            Heading("Tags and codes")
            Text("A tag or code holds a random code made by this app. Your phone keeps only a fingerprint of it.")
                .font(.text(17))
            VStack(alignment: .leading, spacing: 10) {
                FieldLabel("NFC tags")
                Text("^[\(model.pairedTagCount) tag](inflect: true) paired. Any paired tag ends a trip that uses one.")
                    .font(.text(16))
                Button("Pair a tag") { Task { await model.pairTag() } }
                    .buttonStyle(OptionButtonStyle(isOn: false))
                    .disabled(!model.canUseNFC || running(.nfcTag))
                if !model.canUseNFC {
                    Text("This phone can't read NFC tags.").font(.text(15))
                }
                if model.pairedTagCount > 0 {
                    Button("Forget all tags") { confirmForgetTags = true }
                        .buttonStyle(LinkButtonStyle(color: .stampRed))
                        .disabled(running(.nfcTag))
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                FieldLabel("QR codes")
                Text("^[\(model.pairedCodeCount) code](inflect: true) paired. Print one and put it somewhere far.")
                    .font(.text(16))
                Button("Make a QR code") { newCode = NewCode(token: UnlockSecret.makeToken()) }
                    .buttonStyle(OptionButtonStyle(isOn: false))
                    .disabled(running(.qrCode))
                if model.pairedCodeCount > 0 {
                    Button("Forget all codes") { confirmForgetCodes = true }
                        .buttonStyle(LinkButtonStyle(color: .stampRed))
                        .disabled(running(.qrCode))
                }
            }
            if running(.nfcTag) || running(.qrCode) {
                Text("A trip that uses these is running. You can change them after it ends.")
                    .font(.textStrong(16))
            }
        }
        .confirmationDialog(Text("Forget all tags?"), isPresented: $confirmForgetTags, titleVisibility: .visible) {
            Button("Forget all tags", role: .destructive) { model.forgetAllTags() }
        }
        .confirmationDialog(Text("Forget all codes?"), isPresented: $confirmForgetCodes, titleVisibility: .visible) {
            Button("Forget all codes", role: .destructive) { model.forgetAllCodes() }
        }
        .sheet(item: $newCode) { code in
            NewCodeSheet(token: code.token)
        }
    }
}

/// Shows a new QR code to print, save or share. It's paired once the user says they've kept it.
private struct NewCodeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let token: Data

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
                model.pairCode(token: token)
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("Cancel") { dismiss() }
                .buttonStyle(LinkButtonStyle())
        }
    }
}

enum QRCodeImage {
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

    struct FontLicense: Identifiable {
        let id: String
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

extension String {
    /// "Learn guitar" from "learn guitar".
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
