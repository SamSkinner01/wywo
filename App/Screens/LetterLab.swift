import Core
import SwiftUI

/// Settings → For testing → Generated letters. Writes letters on demand for the by-hand check in the
/// build plan: read 50, count the ones you'd ship. Nothing here is saved or shown on a return.
struct LetterLab: View {
    @Environment(AppModel.self) private var model
    @State private var results: [Result] = []
    @State private var queue: [(Place, Traveler)] = []
    @State private var writing = false

    /// One try at a letter for a place and traveler.
    struct Result: Identifiable {
        let id = UUID()
        let place: Place
        let traveler: Traveler
        /// The letter, or why none passed.
        let outcome: LetterMaker.Outcome
    }

    private var catalog: PlaceCatalog { model.journey.catalog }
    private var made: Int { results.filter { $0.outcome.letter != nil }.count }

    var body: some View {
        List {
            Section {
                Text(verbatim: statusText)
                Button {
                    write(10)
                } label: {
                    Text("Write 10 letters")
                }
                .disabled(writing || LetterWriter.model() == nil)
                if writing {
                    ProgressView()
                        .accessibilityLabel(Text("Writing"))
                }
                if !results.isEmpty {
                    Text("\(made) of \(results.count) passed. The others would show the written letter.")
                }
            } footer: {
                Text("Every place and traveler comes up once before any repeats. These letters aren't saved or shown on a return.")
            }
            ForEach(results.reversed()) { result in
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(Letters.name(result.traveler)) in \(result.place.name)")
                        .font(.headline)
                    outcome(result)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .navigationTitle(Text("Generated letters"))
    }

    @ViewBuilder
    private func outcome(_ result: Result) -> some View {
        switch result.outcome {
        case .made(let letter):
            Text(verbatim: letter)
        case .rejected(let attempts):
            Text("Every try broke a rule:")
                .foregroundStyle(.secondary)
            ForEach(Array(attempts.enumerated()), id: \.offset) { _, attempt in
                Text(verbatim: attempt.letter.isEmpty ? "—" : attempt.letter)
                    .font(.callout)
                Text(verbatim: attempt.problems.map(\.description).joined(separator: "; "))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        case .failed:
            Text("The model didn't answer.")
                .foregroundStyle(.secondary)
        case .noModel:
            Text("No model on this phone.")
                .foregroundStyle(.secondary)
        }
    }

    private var statusText: String {
        switch LetterWriter.status {
        case .off: String(localized: "Generated letters are off in this build.")
        case .ready: String(localized: "The on-device model is ready.")
        case .unavailable(let reason): String(localized: "The on-device model isn't available: \(reason).")
        }
    }

    private func write(_ count: Int) {
        guard let letterModel = LetterWriter.model() else { return }
        writing = true
        Task {
            for _ in 0..<count {
                if queue.isEmpty {
                    queue = catalog.ready.flatMap { place in Traveler.allCases.map { (place, $0) } }.shuffled()
                }
                guard !queue.isEmpty else { break }
                let (place, traveler) = queue.removeFirst()
                let recent = results.compactMap(\.outcome.letter)
                let prompt = LetterPrompt(traveler: traveler, place: place, catalog: catalog)
                let context = LetterCheck.Context(place: place, catalog: catalog, recent: recent)
                let outcome = await LetterMaker.make(prompt, context: context, model: letterModel) { PlaceTagger.places(in: $0) }
                results.append(Result(place: place, traveler: traveler, outcome: outcome))
            }
            writing = false
        }
    }
}
