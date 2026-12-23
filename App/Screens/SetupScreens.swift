import Core
import FamilyControls
import SwiftUI

/// First-time setup: why, what, when, then who. See design/Setup.dc.html and Who.dc.html.
struct SetupFlow: View {
    @Environment(AppModel.self) private var model
    @State private var goal = ""
    @State private var selection = FamilyActivitySelection()
    @State private var mode: AppModel.StartMode = .onASchedule
    @State private var draft = TripDraft.standard()
    @State private var traveler: Traveler = .penny
    @State private var path: [Step] = []
    @State private var finishing = false

    enum Step: Hashable {
        case schedule
        case who
    }

    var body: some View {
        NavigationStack(path: $path) {
            SetupScreen(goal: $goal, selection: $selection, mode: $mode, draft: draft) {
                path.append(.schedule)
            } next: {
                if AppModel.isEmpty(selection) {
                    model.message = Message(text: String(localized: "Choose at least one app or website."))
                } else {
                    path.append(.who)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Step.self) { step in
                switch step {
                case .schedule:
                    TripEditor(draft: draft, title: Text("Your trip"), showsApps: false) { saved in
                        draft = saved
                        path.removeLast()
                        return true
                    }
                case .who:
                    WhoScreen(traveler: $traveler) {
                        Button {
                            Task { await finish() }
                        } label: {
                            Text("Send \(Letters.name(traveler)) out")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(finishing)
                    }
                }
            }
        }
        .tint(.ink)
        .onAppear {
            if AppModel.isEmpty(selection) { selection = model.manualSelection }
        }
    }

    private func finish() async {
        finishing = true
        defer { finishing = false }
        let done = await model.finishSetup(goal: goal, traveler: traveler, mode: mode, selection: selection, draft: draft)
        if done, mode == .whenISaySo { model.goOutRequested = true }
    }
}

private struct SetupScreen: View {
    @Binding var goal: String
    @Binding var selection: FamilyActivitySelection
    @Binding var mode: AppModel.StartMode
    let draft: TripDraft
    let changeSchedule: () -> Void
    let next: () -> Void

    private let ideas: [LocalizedStringResource] = ["learn guitar", "sleep better", "be there at dinner", "finish my essay"]

    var body: some View {
        Poster {
            Heading("Why get off your phone?", size: 54)
                .padding(.top, 24)
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("I want to")
                GoalField(goal: $goal)
                Text("Stuck? Start with one of these and change it.")
                    .font(.text(16))
                    .padding(.top, 6)
                FlowLayout(spacing: 8) {
                    ForEach(ideas, id: \.key) { idea in
                        Button(String(localized: idea)) { goal = String(localized: idea) }
                            .buttonStyle(ChipButtonStyle())
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("What keeps pulling you back?")
                ChooseAppsButton(selection: $selection)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("When do you want to go out?")
                HStack(spacing: 8) {
                    Button("When I say so") { mode = .whenISaySo }
                        .buttonStyle(OptionButtonStyle(isOn: mode == .whenISaySo))
                        .accessibilityAddTraits(mode == .whenISaySo ? .isSelected : [])
                    Button("On a schedule") { mode = .onASchedule }
                        .buttonStyle(OptionButtonStyle(isOn: mode == .onASchedule))
                        .accessibilityAddTraits(mode == .onASchedule ? .isSelected : [])
                }
                if mode == .onASchedule {
                    Button(action: changeSchedule) {
                        FieldButtonLabel(value: Text(verbatim: ScheduleText.summary(draft.schedule)), action: Text("Change"))
                    }
                    .buttonStyle(.plain)
                }
            }
        } actions: {
            Button("Next", action: next)
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}

/// The "I want to" box, in letter handwriting.
struct GoalField: View {
    @Binding var goal: String

    var body: some View {
        TextField("Write anything you like", text: $goal, axis: .vertical)
            .font(.letter(21))
            .lineLimit(2...4)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 84, alignment: .topLeading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
            .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
            .onChange(of: goal) { _, new in
                if new.count > Profile.goalLimit { goal = String(new.prefix(Profile.goalLimit)) }
            }
    }
}

/// "Who goes out when you do?" Used in setup and in settings.
struct WhoScreen<Actions: View>: View {
    @Binding var traveler: Traveler
    @ViewBuilder var actions: Actions

    var body: some View {
        Poster(background: .sun) {
            Heading("Who goes out when you do?", size: 54)
            VStack(spacing: 18) {
                TravelerImage(traveler: traveler)
                    .frame(maxWidth: 294, maxHeight: 219)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: Letters.name(traveler))
                        .font(.heading(32, relativeTo: .title))
                        .textCase(.uppercase)
                    Text(verbatim: Letters.blurb(traveler))
                        .font(.letter(19))
                }
                .frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
                .card(padding: EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18))
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 10) {
                ForEach(Traveler.allCases, id: \.self) { option in
                    Button {
                        traveler = option
                    } label: {
                        VStack(spacing: 6) {
                            TravelerImage(traveler: option)
                                .frame(width: 78, height: 58)
                                .accessibilityHidden(true)
                            Text(verbatim: Letters.name(option))
                                .font(.textStrong(16))
                        }
                        .frame(maxWidth: .infinity, minHeight: 104)
                        .background(traveler == option ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: Metrics.corner))
                        .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(traveler == option ? .isSelected : [])
                }
            }
        } actions: {
            actions
        }
    }
}

/// Lays out views in rows, wrapping like text. For the goal suggestions.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width, !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}
