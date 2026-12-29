import Core
import SwiftUI

/// "Show me around", while it's showing. Offered once, on the first launch, and from Settings any time.
///
/// It points at the real passport: each step dims the screen except the part it's about, with a card that says
/// what that part does. There's no setup (supervisor, 2026-12-29), so the tour ends with the goals, all optional.
enum Tour: Hashable {
    /// "New here?", with Show me around and Skip.
    case offer
    /// A step of ``TourStep/all``, by index.
    case step(Int)
    /// The last card: up to three goals, all optional.
    case goals
}

/// The parts of the passport the tour points at. Each is marked with `tourTarget(_:)`.
enum TourTarget: Hashable {
    /// The month's calendar of stamps.
    case calendar
    /// Days in a row and time back.
    case stats
    /// The Go out button.
    case goOut
    /// The regular trips icon.
    case trips
    /// The settings icon.
    case settings
}

/// One step of "Show me around": what it points at, if anything, and what it says.
struct TourStep {
    /// What to light up. Nil for a step about the app as a whole, shown mid-screen.
    let target: TourTarget?
    /// The card's heading.
    let title: LocalizedStringResource
    /// What it does, in a sentence or two.
    let text: LocalizedStringResource
    /// Where the target is, for VoiceOver, which can't see the light.
    let place: LocalizedStringResource?
    /// Shows Penny, Walt and Dot on the card.
    var showsTravelers = false

    /// The steps, in order. The goals come after the last one.
    static let all: [TourStep] = [
        TourStep(
            target: .calendar, title: "Your passport",
            text: "Every day you go out earns a stamp here. Tap a stamp to read that day's letter. Swipe for other months.",
            place: "The calendar, in the middle of the screen."
        ),
        TourStep(
            target: .stats, title: "Days in a row",
            text: "How many days in a row you've been out. One missed day a week doesn't break it. Next to it, all the time you've had back.",
            place: "Under the month's name."
        ),
        TourStep(
            target: .goOut, title: "Go out",
            text: "Pick apps and websites, and when you'll be back. They stay closed until then.",
            place: "The button at the bottom."
        ),
        TourStep(
            target: .trips, title: "Regular trips",
            text: "Work hours, bedtime, Sunday mornings. They start and end on their own.",
            place: "The calendar icon, top right."
        ),
        TourStep(
            target: nil, title: "Getting back early",
            text: "Each trip has its own way back in: a tap, a 5-minute wait, an NFC tag or a QR code. Three emergency exits a month end any trip.",
            place: nil
        ),
        TourStep(
            target: nil, title: "Who goes out",
            text: "Penny, Walt or Dot goes somewhere real while you're out. When you're back: a letter, a postcard, and a stamp to press.",
            place: nil, showsTravelers: true
        ),
        TourStep(
            target: .settings, title: "Settings",
            text: "Pair tags and QR codes, change your goals, or see this tour again.",
            place: "The gear, top right."
        ),
    ]
}

/// Where each ``TourTarget`` is, for the tour's overlay.
struct TourTargetsKey: PreferenceKey {
    static let defaultValue: [TourTarget: Anchor<CGRect>] = [:]

    static func reduce(value: inout [TourTarget: Anchor<CGRect>], nextValue: () -> [TourTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks the part of the passport that a step of "Show me around" points at, and lets the passport scroll to it.
    func tourTarget(_ target: TourTarget) -> some View {
        anchorPreference(key: TourTargetsKey.self, value: .bounds) { [target: $0] }
            .id(target)
    }
}

/// Dims the passport except the step's target, with the step's card beside it. Over the whole screen, so nothing
/// under it can be tapped. For VoiceOver it's the only thing on screen, and each card says where its target is.
struct TourOverlay: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var titleFocused: Bool
    @State private var cardHeight: CGFloat = 0
    let tour: Tour
    let targets: [TourTarget: Anchor<CGRect>]

    private var step: TourStep? {
        if case .step(let index) = tour, TourStep.all.indices.contains(index) { TourStep.all[index] } else { nil }
    }

    var body: some View {
        GeometryReader { proxy in
            let hole = step?.target.flatMap { targets[$0] }.map { proxy[$0].insetBy(dx: -8, dy: -8) }
            ZStack(alignment: .top) {
                Spotlight(hole: hole)
                    .fill(Color.inkDeep.opacity(0.72), style: FillStyle(eoFill: true))
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
                if let hole {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.sun, lineWidth: 3)
                        .frame(width: hole.width, height: hole.height)
                        .position(x: hole.midX, y: hole.midY)
                        .accessibilityHidden(true)
                }
                card
                    .environment(\.tourCardMaxHeight, max(120, proxy.size.height - 24))
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 20)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
                    .offset(y: cardTop(hole: hole, in: proxy))
                    .opacity(cardHeight > 0 ? 1 : 0)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
        // Inside the safe area, so cards stay clear of the status bar and shrink above the keyboard. The dimming
        // reaches past it on its own.
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: tour)
        .onAppear { titleFocused = true }
        .onChange(of: tour) { titleFocused = true }
    }

    /// Below the target if the card fits there, else above it. A target too tall for either, like the calendar,
    /// gets the card at the edge with more room, so it covers as little of the target as it can. With no target,
    /// mid-screen.
    private func cardTop(hole: CGRect?, in proxy: GeometryProxy) -> CGFloat {
        let top: CGFloat = 12
        let bottom = proxy.size.height - 12
        guard let hole else { return max(top, (proxy.size.height - cardHeight) / 2) }
        if hole.maxY + 12 + cardHeight <= bottom { return hole.maxY + 12 }
        if hole.minY - 12 - cardHeight >= top { return hole.minY - 12 - cardHeight }
        return hole.minY - top >= bottom - hole.maxY ? top : max(top, bottom - cardHeight)
    }

    @ViewBuilder
    private var card: some View {
        switch tour {
        case .offer:
            TourCard {
                Heading("New here?", size: 40)
                    .accessibilityFocused($titleFocused)
                Text("A quick look at what's what on this screen. About a minute.")
                    .font(.text(17))
            } actions: {
                Button("Show me around") { model.startTour() }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Skip") { model.endTour() }
                    .buttonStyle(LinkButtonStyle())
            }
        case .step(let index):
            if let step {
                TourCard {
                    Text("\(index + 1) of \(TourStep.all.count)")
                        .font(.textStrong(14))
                    Heading(Text(step.title), size: 34)
                        .accessibilityFocused($titleFocused)
                    if step.showsTravelers {
                        HStack(spacing: 10) {
                            ForEach(Traveler.allCases, id: \.self) { traveler in
                                TravelerImage(traveler: traveler)
                                    .frame(width: 72, height: 54)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Text(step.text)
                        .font(.text(17))
                        .accessibilityLabel(step.place.map { Text($0) + Text(verbatim: " ") + Text(step.text) } ?? Text(step.text))
                } actions: {
                    Button("Next") { model.nextTourStep() }
                        .buttonStyle(PrimaryButtonStyle())
                    Button("Skip") { model.endTour() }
                        .buttonStyle(LinkButtonStyle())
                }
            }
        case .goals:
            TourGoalsCard(titleFocused: $titleFocused)
        }
    }
}

/// The light on the passport: the whole screen, less the target's rounded hole. Filled even-odd. It reaches well
/// past its frame, which stops at the safe area, so the status bar and home indicator dim too.
private struct Spotlight: Shape {
    var hole: CGRect?

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -400, dy: -400))
        if let hole { path.addRoundedRect(in: hole, cornerSize: CGSize(width: 12, height: 12)) }
        return path
    }
}

extension EnvironmentValues {
    /// The tallest a tour card may be: the screen less its margins, and less the keyboard while it's up.
    @Entry var tourCardMaxHeight: CGFloat = .infinity
}

/// A tour card: paper, an ink border, the words, then its buttons. As tall as its words, up to
/// ``SwiftUICore/EnvironmentValues/tourCardMaxHeight``, and it scrolls beyond that. Always in a scroll view,
/// so a goal box keeps its focus when the keyboard shrinks the card.
private struct TourCard<Content: View, Actions: View>: View {
    @Environment(\.tourCardMaxHeight) private var maxHeight
    @State private var contentHeight: CGFloat = 0
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        ScrollView {
            stack
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(contentHeight, maxHeight))
        .background(Color.paper, in: RoundedRectangle(cornerRadius: Metrics.corner))
        .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var stack: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 4) {
                actions
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }
}

/// The tour's last card: "Anything you'd rather be doing?", with the goal boxes and ideas. Done saves them.
private struct TourGoalsCard: View {
    @Environment(AppModel.self) private var model
    @State private var goals: [String] = [""]
    var titleFocused: AccessibilityFocusState<Bool>.Binding

    var body: some View {
        TourCard {
            Heading("Anything you'd rather be doing?", size: 34)
                .accessibilityFocused(titleFocused)
            Text("Up to three, all optional. Whoever's out asks about one now and then. You can change them in Settings.")
                .font(.text(17))
            GoalsEditor(goals: $goals)
            GoalIdeas(goals: $goals)
        } actions: {
            Button("Done") {
                model.journey.setGoals(goals)
                model.endTour()
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("Skip") { model.endTour() }
                .buttonStyle(LinkButtonStyle())
        }
        .onAppear {
            let saved = model.journey.profile.goals
            goals = saved.isEmpty ? [""] : saved
        }
    }
}
