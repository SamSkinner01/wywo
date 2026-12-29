import Core
import SwiftUI

/// Suggestions under the goal boxes: each fills the first empty box. In Settings and at the end of "Show me around".
struct GoalIdeas: View {
    @Binding var goals: [String]

    private let ideas: [LocalizedStringResource] = ["learn guitar", "sleep better", "be there at dinner", "finish my essay"]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Stuck? Start with one of these and change it.")
                .font(.text(16))
            FlowLayout(spacing: 8) {
                ForEach(ideas, id: \.key) { idea in
                    Button(String(localized: idea)) { GoalsEditor.add(String(localized: idea), to: &goals) }
                        .buttonStyle(ChipButtonStyle())
                        .disabled(!GoalsEditor.canAdd(to: goals))
                }
            }
        }
    }
}

/// One "I want to" box, in letter handwriting.
struct GoalField: View {
    @Binding var goal: String
    var placeholder: LocalizedStringKey = "Write anything you like"

    var body: some View {
        TextField(placeholder, text: $goal, axis: .vertical)
            // It follows "I want to", so it starts mid-sentence.
            .textInputAutocapitalization(.never)
            .font(.letter(21))
            .lineLimit(1...3)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 56, alignment: .topLeading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
            .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
            .onChange(of: goal) { _, new in
                if new.count > Profile.goalLimit { goal = String(new.prefix(Profile.goalLimit)) }
            }
    }
}

/// Up to three "I want to" boxes. Always shows at least one, which may be empty.
struct GoalsEditor: View {
    @Binding var goals: [String]
    @FocusState private var focused: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(goals.indices, id: \.self) { index in
                GoalField(goal: goal(at: index), placeholder: index == 0 ? "Write anything you like" : "And another")
                    .focused($focused, equals: index)
                    .overlay(alignment: .topTrailing) {
                        if goals.count > 1 {
                            Button {
                                remove(at: index)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 14, weight: .bold))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .foregroundStyle(Color.ink)
                            .accessibilityLabel(Text("Remove this goal"))
                        }
                    }
            }
            if Self.canAdd(to: goals), !(goals.last ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button("Add another goal") {
                    goals.append("")
                    focused = goals.count - 1
                }
                .buttonStyle(LinkButtonStyle())
            }
        }
        .onAppear {
            if goals.isEmpty { goals = [""] }
        }
    }

    /// Room for one more, or an empty box to fill.
    static func canAdd(to goals: [String]) -> Bool {
        goals.count < Profile.goalsKept || goals.contains { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// Puts a suggestion in the first empty box, or a new one.
    static func add(_ goal: String, to goals: inout [String]) {
        if let empty = goals.firstIndex(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            goals[empty] = goal
        } else if goals.count < Profile.goalsKept {
            goals.append(goal)
        }
    }

    /// Safe while a box is being removed: SwiftUI may still ask for an index that's gone.
    private func goal(at index: Int) -> Binding<String> {
        Binding(
            get: { index < goals.count ? goals[index] : "" },
            set: { if index < goals.count { goals[index] = $0 } }
        )
    }

    private func remove(at index: Int) {
        guard index < goals.count else { return }
        focused = nil
        goals.remove(at: index)
        if goals.isEmpty { goals = [""] }
    }
}

/// "Who goes out when you do?" Nobody chooses: one of the three goes, each time. Reached from Settings.
struct TravelersScreen<Actions: View>: View {
    /// The buttons at the bottom.
    @ViewBuilder var actions: Actions

    var body: some View {
        Poster(background: .sun) {
            Heading("Who goes out when you do?", size: 54)
            Text("One of these three, each time. You'll find out who when you go.")
                .font(.text(18))
            VStack(spacing: 12) {
                ForEach(Traveler.allCases, id: \.self) { traveler in
                    HStack(alignment: .center, spacing: 14) {
                        TravelerImage(traveler: traveler)
                            .frame(width: 96, height: 72)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: Letters.name(traveler))
                                .font(.heading(28, relativeTo: .title2))
                                .textCase(.uppercase)
                            Text(verbatim: Letters.blurb(traveler))
                                .font(.letter(18))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .card(padding: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 16))
                    .accessibilityElement(children: .combine)
                }
            }
        } actions: {
            actions
        }
    }
}

/// Lays out views in rows, wrapping like text. For the goal suggestions.
struct FlowLayout: Layout {
    /// The space between views in a row, and between rows.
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
