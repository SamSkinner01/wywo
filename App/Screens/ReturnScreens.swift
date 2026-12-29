import AudioToolbox
import Core
import SwiftUI
import UIKit

/// After a trip: the time back and a letter that turns over to show the real place, then the stamp.
/// See design/Letter.dc.html, Postcard.dc.html, Stamp.dc.html, WaltLetter.dc.html and DotLetter.dc.html.
struct ReturnFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pending: Journey.Return
    @State private var page: Page = SampleData.startsOnStamp ? .stamp : .letter

    /// The return's two pages, in order.
    enum Page {
        /// The time back and the letter.
        case letter
        /// Press and hold to stamp the day.
        case stamp
    }

    var body: some View {
        Group {
            switch page {
            case .letter:
                LetterPage(pending: pending) { page = $0 }
            case .stamp:
                StampPage(day: pending.day, length: model.journey.earnedDay(for: pending.day)?.length ?? pending.record.length ?? 0) {
                    model.journey.finishReturn()
                }
            }
        }
        .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing), removal: .opacity))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: page)
    }
}

/// The traveler's colors: Penny on ink, Walt on red, Dot on yellow.
private struct LetterColors {
    let background: Color
    let text: Color
    let heading: Color
    let card: Color
    let buttonBackground: Color
    let buttonText: Color

    init(_ traveler: Traveler) {
        switch traveler {
        case .penny:
            self.init(background: .ink, text: .white, heading: .sun, card: .paper, buttonBackground: .sun, buttonText: .ink)
        case .walt:
            self.init(background: .stampRed, text: .white, heading: .white, card: .white, buttonBackground: .white, buttonText: .ink)
        case .dot:
            self.init(background: .sun, text: .ink, heading: .ink, card: .white, buttonBackground: .ink, buttonText: .white)
        }
    }

    private init(background: Color, text: Color, heading: Color, card: Color, buttonBackground: Color, buttonText: Color) {
        self.background = background
        self.text = text
        self.heading = heading
        self.card = card
        self.buttonBackground = buttonBackground
        self.buttonText = buttonText
    }
}

private struct LetterPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pending: Journey.Return
    let go: (ReturnFlow.Page) -> Void
    @State private var answer: Bool?
    /// Showing the postcard side: the real place.
    @State private var turned = SampleData.startsOnPostcard

    private var journey: Journey { model.journey }
    private var traveler: Traveler { pending.traveler }

    var body: some View {
        let colors = LetterColors(traveler)
        let length = pending.record.length ?? 0
        Poster(background: colors.background) {
            VStack(alignment: .leading, spacing: 4) {
                Text("While you were out, you got")
                    .font(.text(18))
                    .foregroundStyle(colors.text)
                Heading(Text("\(DurationText.back(length)) back"), size: traveler == .penny ? 84 : 62, color: colors.heading)
            }
            .accessibilityElement(children: .combine)
            TurningCard(place: place, frontColor: colors.card, turned: $turned) {
                letterSide(colors: colors)
            }
            .rotationEffect(.degrees(turned ? 1.5 : -1.5))
            .padding(.vertical, 6)
            .task {
                guard SampleData.turnsOverByItself else { return }
                // The demo leaves time to read each side.
                let reading: Double = SampleData.playsReturnByItself ? 1.5 : 0
                try? await Task.sleep(for: .seconds(2 + reading))
                TurningCard<EmptyView>.animate(reduceMotion) { turned = true }
                try? await Task.sleep(for: .seconds(2.5 + reading))
                TurningCard<EmptyView>.animate(reduceMotion) { turned = false }
                guard SampleData.playsReturnByItself else { return }
                try? await Task.sleep(for: .seconds(1.5))
                go(.stamp)
            }
        } actions: {
            Text("\(DurationText.total(model.timeBack)) back since you started.")
                .font(.text(17))
                .foregroundStyle(colors.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if journey.canStamp(pending.day), journey.visit(for: pending.day) != nil, pending.kind != .endedEarly {
                Button("Stamp today") { go(.stamp) }
                    .buttonStyle(PrimaryButtonStyle(background: colors.buttonBackground, foreground: colors.buttonText))
                // The stamp waits in the passport until midnight, so nothing is held up for it.
                Button("Stamp later") { journey.finishReturn() }
                    .buttonStyle(LinkButtonStyle(color: colors.text))
            } else {
                Button("See my passport") { journey.finishReturn() }
                    .buttonStyle(PrimaryButtonStyle(background: colors.buttonBackground, foreground: colors.buttonText))
            }
            // Right after getting back in early, in any way, the trip can be picked up again from here too.
            if pending.kind == .endedEarly,
               let resume = model.resumable(now: .now).first(where: { $0.resumes == pending.id }),
               let trip = model.trip(resume.tripID) {
                ResumeButton(trip: trip, end: resume.end)
                    .buttonStyle(LinkButtonStyle(color: colors.text))
            }
        }
    }

    private func letterSide(colors: LetterColors) -> some View {
        LetterFront(traveler: traveler, visit: visit, place: place, date: dateText, letter: letter) {
            if let question {
                Text(verbatim: question)
                    .font(.letter(21))
                HStack(spacing: 10) {
                    Button("I did") { answer = true }
                        .buttonStyle(OptionButtonStyle(isOn: answer == true, offColor: colors.card))
                        .accessibilityAddTraits(answer == true ? .isSelected : [])
                    Button("Not today") { answer = false }
                        .buttonStyle(OptionButtonStyle(isOn: answer == false, offColor: colors.card))
                        .accessibilityAddTraits(answer == false ? .isSelected : [])
                }
            }
        }
    }

    private var visit: PlaceVisit? {
        if case .firstOfDay(let visit) = pending.kind { visit } else { nil }
    }

    private var place: Place? {
        guard case .firstOfDay(let visit) = pending.kind, visit.kind != .everyday else { return nil }
        return journey.place(visit.placeID)
    }

    private var letter: String {
        switch pending.kind {
        // SPEC §7: the generated letter if one passed, otherwise the written one.
        case .firstOfDay(let visit): pending.letter ?? Letters.letter(for: visit, place: journey.place(visit.placeID), traveler: traveler)
        case .later: Letters.laterLine(traveler)
        case .endedEarly: Letters.earlyLine(traveler)
        }
    }

    private var question: String? {
        guard case .firstOfDay(let visit) = pending.kind else { return nil }
        return Letters.question(goal: journey.goal(for: pending.day.description), dayNumber: visit.number)
    }

    private var dateText: String {
        pending.day.start(in: .current)?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }
}

/// The letter side of a card: who it's from, where and when, the letter, and whatever goes below it.
struct LetterFront<Below: View>: View {
    @Environment(AppModel.self) private var model
    let traveler: Traveler
    let visit: PlaceVisit?
    let place: Place?
    /// The date line, already formatted.
    let date: String
    let letter: String
    /// Shown under the letter, such as the goal question and its answers.
    @ViewBuilder var below: Below

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    traveler == .penny ? Text("From \(Letters.name(traveler))") : Text("From \(Letters.fullName(traveler))")
                    if let place {
                        Text(verbatim: "\(place.name), \(place.country)")
                    }
                    Text(verbatim: date)
                }
                .font(.text(15))
                .frame(maxWidth: .infinity, alignment: .leading)
                corner
            }
            Text(verbatim: letter)
                .font(.letter(21))
                .fixedSize(horizontal: false, vertical: true)
            below
        }
        .foregroundStyle(Color.ink)
        .padding(EdgeInsets(top: 20, leading: 22, bottom: 20, trailing: 22))
    }

    @ViewBuilder
    private var corner: some View {
        if traveler == .penny, let visit {
            StampView(art: StampArtwork.art(for: visit, journey: model.journey, line: nil))
                .frame(width: 74, height: 74)
                .accessibilityHidden(true)
        } else {
            TravelerImage(traveler: traveler)
                .frame(width: 126, height: 94)
                .accessibilityHidden(true)
        }
    }
}

/// A letter that turns over on its vertical axis to show the real place on its back. Both sides take the
/// taller one's height, like a card, with "Turn it over" at the foot of the letter side. Without a place
/// it's just the letter.
struct TurningCard<Front: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The place on the back. Nil: no back, and nothing to turn.
    let place: Place?
    let frontColor: Color
    /// True while the back is showing.
    @Binding var turned: Bool
    /// The letter side.
    @ViewBuilder let front: Front
    @AccessibilityFocusState private var focus: Side?

    private enum Side: Hashable {
        case letter
        case postcard
    }

    /// Runs a change with the card's turn: a spring, or a short ease when Reduce Motion is on.
    static func animate(_ reduceMotion: Bool, _ change: () -> Void) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.6, bounce: 0.15), change)
    }

    var body: some View {
        if let place {
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    front
                    Spacer(minLength: 0)
                    Button("Turn it over to see the real place") { turn(to: true) }
                        .buttonStyle(LinkButtonStyle())
                        .font(.textStrong(16))
                        .padding(EdgeInsets(top: 0, leading: 22, bottom: 20, trailing: 22))
                }
                    .accessibilityElement(children: .contain)
                    .accessibilityFocused($focus, equals: .letter)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(frontColor, in: RoundedRectangle(cornerRadius: 4))
                    .modifier(CardSide(angle: turned ? 180 : 0, isBack: false, reduceMotion: reduceMotion))
                PostcardSide(place: place) { turn(to: false) }
                    .accessibilityElement(children: .contain)
                    .accessibilityFocused($focus, equals: .postcard)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Color.paper, in: RoundedRectangle(cornerRadius: 4))
                    .modifier(CardSide(angle: turned ? 180 : 0, isBack: true, reduceMotion: reduceMotion))
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            front
                .background(frontColor, in: RoundedRectangle(cornerRadius: 4))
        }
    }

    private func turn(to postcard: Bool) {
        Self.animate(reduceMotion) { turned = postcard }
        // VoiceOver moves to the side that's now showing.
        focus = postcard ? .postcard : .letter
    }
}

/// A day's letter again, from its stamp in the passport: the same card, without the question.
struct DayLetterSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let day: DayKey
    @State private var turned = false
    /// True once "Stamp today" was pressed, for a day left with "Stamp later".
    @State private var stamping = false

    var body: some View {
        if stamping {
            StampPage(day: day, length: model.journey.earnedDay(for: day)?.length ?? 0) { dismiss() }
        } else {
            letter
        }
    }

    private var letter: some View {
        let journey = model.journey
        let traveler = journey.traveler(forDay: day)
        let colors = LetterColors(traveler)
        let visit = journey.visit(for: day)
        let place = visit.flatMap { $0.kind == .everyday ? nil : journey.place($0.placeID) }
        return Poster(background: colors.background) {
            Heading(Text(verbatim: longDate), size: 54, color: colors.heading)
            if let visit, let letter = journey.letter(forDay: day) {
                TurningCard(place: place, frontColor: colors.card, turned: $turned) {
                    LetterFront(traveler: traveler, visit: visit, place: place, date: shortDate, letter: letter) {}
                }
                .rotationEffect(.degrees(turned ? 1.5 : -1.5))
                .padding(.vertical, 6)
            }
        } actions: {
            if journey.canStamp(day), visit != nil {
                Button("Stamp today") { stamping = true }
                    .buttonStyle(PrimaryButtonStyle(background: colors.buttonBackground, foreground: colors.buttonText))
                Button("Done") { dismiss() }
                    .buttonStyle(LinkButtonStyle(color: colors.text))
            } else {
                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle(background: colors.buttonBackground, foreground: colors.buttonText))
            }
        }
    }

    private var longDate: String {
        day.start(in: .current)?.formatted(.dateTime.month(.wide).day()) ?? ""
    }

    private var shortDate: String {
        day.start(in: .current)?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }
}

/// The back of the letter: the real place. See design/Postcard.dc.html.
private struct PostcardSide: View {
    let place: Place
    let turnBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PlacePhoto(place: place)
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: place.name)
                    .font(.heading(30, relativeTo: .title))
                    .textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: place.fact)
                    .font(.textStrong(19))
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: place.country)
                    if let photo = place.photo {
                        Text("Photo: \(photo.photographer), \(photo.license)")
                    }
                    Text("Facts and photos from Wikidata, Wikipedia and Wikimedia Commons.")
                }
                .font(.text(14))
                // Inside the card's equal-height stack, text would otherwise be cut to one line.
                .fixedSize(horizontal: false, vertical: true)
                Button("Turn it back over", action: turnBack)
                    .buttonStyle(LinkButtonStyle())
                    .font(.textStrong(16))
            }
            .padding(.horizontal, 8)
        }
        .foregroundStyle(Color.ink)
        .padding(EdgeInsets(top: 12, leading: 12, bottom: 18, trailing: 12))
    }
}

/// One side of a card that turns over on its vertical axis. `angle` runs from 0 (front showing) to 180
/// (back showing); each side shows only while it faces the reader. With Reduce Motion the sides fade
/// instead of turning.
private struct CardSide: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool
    let reduceMotion: Bool

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let facing = isBack ? angle >= 90 : angle < 90
        let opacity = reduceMotion ? (isBack ? angle / 180 : 1 - angle / 180) : (facing ? 1 : 0)
        content
            .rotation3DEffect(.degrees(reduceMotion ? 0 : (isBack ? angle - 180 : angle)), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
            .opacity(opacity)
            .allowsHitTesting(facing)
            .accessibilityHidden(!facing)
    }
}

/// The place's photo if it ships with the app, otherwise its stamp drawing.
struct PlacePhoto: View {
    let place: Place

    var body: some View {
        if let image = UIImage(named: "Photos/\(place.id)") {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipped()
                .accessibilityLabel(Text(verbatim: place.photo?.title ?? place.name))
        } else {
            VectorImage(drawing: VectorDrawing(width: 100, height: 75, shapes: [
                .rect(0, 0, 100, 75, fill: .sun),
                VectorShape.path(Drawings.icon(for: place.drawing), fill: .paper, stroke: .ink, width: 2.4).placed(at: 5, -3, scale: 0.9),
            ]))
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text("A drawing of \(place.name). The photo is coming soon."))
        }
    }
}

/// Press and hold to stamp the day. See design/Stamp.dc.html.
struct StampPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let day: DayKey
    /// How long the trip was out, printed on the stamp.
    let length: TimeInterval
    /// Called by "See my passport" once the day is stamped, or by "Stamp later" before.
    let done: () -> Void
    @State private var stamped = false
    @State private var landed = false

    private var journey: Journey { model.journey }

    var body: some View {
        let count = journey.streak.count
        Poster(spacing: 20) {
            HStack(alignment: .lastTextBaseline, spacing: 14) {
                Text(verbatim: "\(stamped ? count : max(0, count - 1))")
                    .font(.heading(120, relativeTo: .largeTitle))
                    .contentTransition(.numericText())
                Text("days out\nin a row")
                    .font(.heading(38, relativeTo: .title))
                    .textCase(.uppercase)
            }
            .accessibilityElement(children: .combine)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: Metrics.corner).fill(Color.white)
                RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine)
                Text(verbatim: longDate)
                    .font(.textStrong(16))
                    .padding(EdgeInsets(top: 16, leading: 18, bottom: 0, trailing: 18))
                Group {
                    if stamped, let visit = journey.visit(for: day) {
                        StampView(art: StampArtwork.art(for: visit, journey: journey, line: stampLine))
                            .frame(width: 270, height: 270)
                            .scaleEffect(landed || reduceMotion ? 1 : 1.5)
                            .opacity(landed || reduceMotion ? 1 : 0.2)
                            .accessibilityLabel(Text("\(StampArtwork.name(for: visit, journey: journey)) stamp, \(longDate)"))
                    } else {
                        Circle()
                            .strokeBorder(Color.dashed, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                            .frame(width: 210, height: 210)
                            .overlay(Text("Your stamp\ngoes here").font(.text(17)).multilineTextAlignment(.center))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 30)
            }
            .frame(height: 380)
            .offset(y: stamped && !landed && !reduceMotion ? 9 : 0)
            Text(verbatim: stamped ? Letters.stampDone(count: count) : waitingLine)
                .font(.text(18))
                .accessibilityAddTraits(.updatesFrequently)
        } actions: {
            if stamped {
                Button("See my passport", action: done)
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                HoldToStampButton(action: stamp)
                    .disabled(!journey.canStamp(day))
                Button("Stamp later", action: done)
                    .buttonStyle(LinkButtonStyle())
            }
        }
        .task {
            // Sample launches only, to see and record the stamp landing.
            guard SampleData.stampsByItself else { return }
            try? await Task.sleep(for: .seconds(1.5))
            stamp()
            guard SampleData.playsReturnByItself else { return }
            try? await Task.sleep(for: .seconds(3))
            done()
        }
    }

    private func stamp() {
        guard journey.stamp(day, now: .now) else { return }
        if journey.profile.stampThunk { Thunk.play() }
        if reduceMotion {
            stamped = true
            landed = true
        } else {
            withAnimation(.easeOut(duration: 0.12)) { stamped = true }
            withAnimation(.spring(response: 0.24, dampingFraction: 0.55).delay(0.02)) { landed = true }
        }
        UIAccessibility.post(notification: .announcement, argument: Letters.stampDone(count: journey.streak.count))
    }

    private var waitingLine: String {
        guard let visit = journey.visit(for: day) else { return "" }
        return Letters.stampWaiting(journey.traveler(forDay: day), from: StampArtwork.name(for: visit, journey: journey))
    }

    /// "23 DEC · 2 HOURS"
    private var stampLine: String {
        let date = day.start(in: .current)?.formatted(.dateTime.day().month(.abbreviated)) ?? ""
        return "\(date) · \(DurationText.back(length))"
    }

    private var longDate: String {
        day.start(in: .current)?.formatted(.dateTime.weekday(.wide).month(.wide).day()) ?? ""
    }
}

/// Press and hold for 0.7 seconds. Letting go early does nothing. VoiceOver can stamp with one action.
struct HoldToStampButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    /// Called once the hold is complete, or by the VoiceOver action.
    let action: () -> Void
    @State private var pressing = false

    /// How long to hold, in seconds.
    static let holdTime: TimeInterval = 0.7

    var body: some View {
        // Sized by its words, so it never takes over the page; the fill that grows while pressing is drawn behind.
        Text("Press and hold to stamp")
            .font(.textStrong(20))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(alignment: .leading) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Color.stampRed
                        Color.stampRedDeep
                            .frame(width: pressing ? proxy.size.width : 0)
                            .animation(pressing && !reduceMotion ? .linear(duration: Self.holdTime) : nil, value: pressing)
                    }
                }
            }
        .clipShape(RoundedRectangle(cornerRadius: Metrics.corner))
        .opacity(isEnabled ? 1 : 0.5)
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: Self.holdTime, maximumDistance: 40) {
            pressing = false
            action()
        } onPressingChanged: { isPressing in
            pressing = isPressing
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Stamp today"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

/// The stamp's sound and buzz.
enum Thunk {
    private static let sound: SystemSoundID? = {
        guard let url = Bundle.main.url(forResource: "thunk", withExtension: "wav") else { return nil }
        var id: SystemSoundID = 0
        return AudioServicesCreateSystemSoundID(url as CFURL, &id) == noErr ? id : nil
    }()

    /// Plays a heavy haptic and, if its file loaded, the thunk sound.
    @MainActor
    static func play() {
        let haptic = UIImpactFeedbackGenerator(style: .heavy)
        haptic.impactOccurred(intensity: 1)
        if let sound { AudioServicesPlaySystemSound(sound) }
    }
}

/// The traveler stamped a day the user didn't. See design/AutoStamp.dc.html.
struct TravelerStampScreen: View {
    @Environment(AppModel.self) private var model
    let day: DayKey

    private var journey: Journey { model.journey }

    var body: some View {
        let traveler = journey.traveler(forDay: day)
        Poster {
            HStack(alignment: .lastTextBaseline, spacing: 14) {
                Text(verbatim: "\(journey.streak.count)")
                    .font(.heading(120, relativeTo: .largeTitle))
                Text("days out\nin a row")
                    .font(.heading(38, relativeTo: .title))
                    .textCase(.uppercase)
            }
            .accessibilityElement(children: .combine)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: Metrics.corner).fill(Color.white)
                RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine)
                Text(verbatim: day.start(in: .current)?.formatted(.dateTime.weekday(.wide).month(.wide).day()) ?? "")
                    .font(.textStrong(16))
                    .padding(EdgeInsets(top: 16, leading: 18, bottom: 0, trailing: 18))
                if let visit = journey.visit(for: day) {
                    StampView(art: StampArtwork.art(for: visit, journey: journey, line: String(localized: "By \(Letters.name(traveler)) · 12:01")), extraTurn: 19)
                        .frame(width: 256, height: 256)
                        .offset(x: 14, y: 50)
                        .accessibilityLabel(Text("\(StampArtwork.name(for: visit, journey: journey)) stamp, crooked and off center, stamped by \(Letters.name(traveler))"))
                }
                TravelerImage(traveler: traveler)
                    .frame(width: 124, height: 92)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(8)
                    .accessibilityHidden(true)
            }
            .frame(height: 380)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.corner))
            Text(verbatim: Letters.travelerStamped(traveler))
                .font(.letter(20))
        } actions: {
            Button("See my passport") { journey.finishTravelerStamp() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}
