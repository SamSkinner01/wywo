import Core
import SwiftUI

/// The websites a trip closes that were typed in by hand. Shows them, and opens ``WebsitesSheet`` to change them.
///
/// Apple's picker only lists websites Safari has already reported, so this is how most websites get added.
struct WebsitesButton: View {
    @Binding var websites: [String]
    @State private var showSheet = false

    var body: some View {
        Button { showSheet = true } label: {
            FieldButtonLabel(
                value: Text(verbatim: WebsitesText.summary(websites) ?? String(localized: "Websites")),
                action: Text(websites.isEmpty ? "Add" : "Change")
            )
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showSheet) {
            WebsitesSheet(websites: $websites)
        }
        .onAppear { if SampleData.opensWebsites { showSheet = true } }
    }
}

/// Type websites to close, such as youtube.com, and remove them. Apple's web filter blocks them while the trip runs.
struct WebsitesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var websites: [String]
    @State private var typed = ""
    @State private var problem: Websites.Addition?
    @FocusState private var typing: Bool

    var body: some View {
        Poster(spacing: 18) {
            Heading("Websites", size: 54)
            Text("Type a website to close while you're out, like youtube.com.")
                .font(.text(17))
            HStack(spacing: 8) {
                TextField("youtube.com", text: $typed)
                    .font(.text(17))
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($typing)
                    .onSubmit { _ = add() }
                    .onChange(of: typed) { problem = nil }
                    .accessibilityLabel(Text("Website to add"))
                    .fieldBox()
                Button("Add") { _ = add() }
                    .buttonStyle(ChipButtonStyle())
                    .disabled(typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let problem {
                Text(verbatim: WebsitesText.problem(problem))
                    .font(.textStrong(16))
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if !websites.isEmpty {
                VStack(spacing: 8) {
                    ForEach(websites, id: \.self) { site in
                        HStack(spacing: 12) {
                            Text(verbatim: site)
                                .font(.text(17))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                websites.removeAll { $0 == site }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Remove \(site)"))
                        }
                        .foregroundStyle(Color.ink)
                        .fieldBox()
                    }
                }
                Text("\(websites.count) of \(Websites.maximum)")
                    .font(.text(15))
            }
            Text("These get Safari's own blocked page, not ours. Private browsing is off while you're out.")
                .font(.text(16))
        } actions: {
            Button("Done") {
                // Something typed but not added yet is added now, unless it can't be.
                if typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || add() { dismiss() }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .tint(.ink)
        .onAppear { typing = websites.isEmpty }
    }

    /// Adds what's typed. Returns false, and says why, if it can't.
    private func add() -> Bool {
        let addition = Websites.add(typed, to: websites)
        if case .added(let list) = addition {
            websites = list
            typed = ""
            problem = nil
            return true
        }
        problem = addition
        return false
    }
}

/// Typed websites, in words.
enum WebsitesText {
    /// "youtube.com", "youtube.com and reddit.com", or "youtube.com and 3 more". Nil if there are none.
    static func summary(_ websites: [String]) -> String? {
        guard let first = websites.first else { return nil }
        if websites.count <= 2 { return websites.formatted(.list(type: .and)) }
        return String(localized: "\(first) and \(websites.count - 1) more")
    }

    /// Why a website couldn't be added.
    static func problem(_ addition: Websites.Addition) -> String {
        switch addition {
        case .added: ""
        case .notADomain: String(localized: "That doesn't look like a website. Try one like youtube.com.")
        case .alreadyThere: String(localized: "That one's on the list already.")
        case .full: String(localized: "A trip can close up to \(Websites.maximum) typed websites.")
        }
    }
}
