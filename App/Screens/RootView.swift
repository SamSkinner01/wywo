import SwiftUI

/// The passport from the first launch on, with the trip screens shown over it when they're due. There's no setup:
/// "Show me around" is offered over the passport instead (supervisor, 2026-12-29).
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if !model.hasSharedFiles {
                StorageMissingView()
            } else {
                PassportFlow()
                    .fullScreenCover(item: Binding(get: { model.cover }, set: { _ in })) { cover in
                        CoverView(cover: cover)
                            .messageAlert()
                    }
            }
        }
        .messageAlert()
        .tint(.ink)
    }
}

/// One full-screen view at a time. Each closes through the model, never by swiping.
private struct CoverView: View {
    @Environment(AppModel.self) private var model
    let cover: Cover

    var body: some View {
        switch cover {
        case .getBackIn(let tripID):
            GetBackInScreen(tripID: tripID)
        case .returnTrip:
            if let pending = model.journey.pendingReturn {
                ReturnFlow(pending: pending)
            }
        case .travelerStamp(let day):
            TravelerStampScreen(day: day)
        case .out:
            if let record = model.currentOut {
                OutScreen(record: record)
            }
        }
    }
}

private struct StorageMissingView: View {
    var body: some View {
        Poster {
            Heading("Something's missing", size: 54)
            Text("This build can't reach its shared storage. Check the App Group setup.")
                .font(.text(18))
        }
    }
}

extension View {
    /// Shows the model's message, if any, as an alert.
    func messageAlert() -> some View {
        modifier(MessageAlert())
    }
}

private struct MessageAlert: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.alert(
            Text(verbatim: model.message?.text ?? ""),
            isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })
        ) {
            Button("OK") {}
        }
    }
}
