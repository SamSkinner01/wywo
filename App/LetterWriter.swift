import Core
import Foundation
import NaturalLanguage
import Observation
import os

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Letters written ahead by Apple's on-device model (SPEC §7), while the app is open, never at the moment
/// of return. A return takes the one made for its place and traveler; without one it uses the written
/// letter. Kept in the app's own container: no extension needs them.
@MainActor
@Observable
final class LetterWriter {
    /// Off for version 1 (supervisor, 2026-12-23): every place letter is written ahead and read by the
    /// supervisor instead. Turning it on brings back letters written on the phone.
    static let enabled = false

    /// What the testing screen says about the model.
    enum Status: Equatable {
        case off
        case ready
        case unavailable(String)
    }

    private(set) var isWriting = false

    @ObservationIgnored private var store: LetterStore
    /// Places and travelers whose letters broke the rules every time. Not tried again until the app restarts.
    @ObservationIgnored private var gaveUp: Set<String> = []
    @ObservationIgnored private let url: URL?

    init() {
        let folder = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        url = folder?.appending(path: "letters.json")
        store = url.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(LetterStore.self, from: $0) }?.checked() ?? LetterStore()
    }

    static var status: Status {
        guard enabled else { return .off }
        #if canImport(FoundationModels)
        if #available(iOS 26, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return .ready
            case .unavailable(let reason): return .unavailable(String(describing: reason))
            }
        }
        #endif
        return .unavailable("needs iOS 26")
    }

    /// The model, if this device has it and generated letters are on.
    static func model() -> (any LetterModel)? {
        guard status == .ready else { return nil }
        #if canImport(FoundationModels)
        if #available(iOS 26, *) { return OnDeviceModel() }
        #endif
        return nil
    }

    /// The generated letter for a day's place, if one was made ahead. Taken once: asking again for the
    /// same day gives the same letter.
    func letter(for day: DayKey, place: Place, traveler: Traveler) -> String? {
        // Letters saved while it was on aren't shown either.
        guard Self.enabled else { return nil }
        if let claimed = store.claimed[day.description] { return claimed }
        let key = Self.key(place.id, traveler)
        guard let made = store.ahead[key], made.fact == place.fact else { return nil }
        store.ahead[key] = nil
        store.claimed[day.description] = made.letter
        store.recent = Array((store.recent + [made.letter]).suffix(LetterCheck.recentKept))
        store.trim()
        save()
        return made.letter
    }

    /// The generated letter a day already used, if any. Doesn't take a new one.
    func claimedLetter(for day: DayKey) -> String? {
        Self.enabled ? store.claimed[day.description] : nil
    }

    /// Writes letters for these places, for all three travelers, one at a time. Whoever goes out is only
    /// known when the trip starts. Does nothing while it's already writing, or without a model.
    func fillAhead(_ places: [Place], catalog: PlaceCatalog) {
        guard !isWriting, let model = Self.model() else { return }
        let wanted = places.flatMap { place in Traveler.allCases.map { (place, $0) } }.filter { place, traveler in
            let key = Self.key(place.id, traveler)
            return store.ahead[key]?.fact != place.fact && !gaveUp.contains(key)
        }
        guard !wanted.isEmpty else { return }
        isWriting = true
        Task {
            for (place, traveler) in wanted {
                let key = Self.key(place.id, traveler)
                let prompt = LetterPrompt(traveler: traveler, place: place, catalog: catalog)
                let context = LetterCheck.Context(place: place, catalog: catalog, recent: store.recent + store.ahead.values.map(\.letter))
                let outcome = await LetterMaker.make(prompt, context: context, model: model) { PlaceTagger.places(in: $0) }
                switch outcome {
                case .made(let letter):
                    store.ahead[key] = LetterStore.Made(fact: place.fact, letter: letter)
                    save()
                case .rejected:
                    gaveUp.insert(key)
                    Log.letters.info("No letter passed for \(key, privacy: .public)")
                case .failed, .noModel:
                    Log.letters.info("The model didn't answer for \(key, privacy: .public)")
                }
            }
            isWriting = false
        }
    }

    private static func key(_ placeID: String, _ traveler: Traveler) -> String {
        "\(placeID)#\(traveler.rawValue)"
    }

    private func save() {
        guard let url, let data = try? JSONEncoder().encode(store) else { return }
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            Log.letters.error("Couldn't save letters: \(error.localizedDescription, privacy: .public)")
        }
    }
}

/// What `LetterWriter` keeps between launches.
struct LetterStore: Codable {
    struct Made: Codable {
        /// The fact it was written from. If an update changes the fact, the letter is dropped.
        var fact: String
        var letter: String
    }

    /// Letters ready for a place and traveler, keyed "placeID#traveler".
    var ahead: [String: Made] = [:]
    /// Letters already used, by day, so a return shows the same one each time.
    var claimed: [String: String] = [:]
    /// The last letters used, which a new one mustn't repeat.
    var recent: [String] = []

    static let claimedKept = 60

    mutating func trim() {
        if claimed.count > Self.claimedKept {
            for day in claimed.keys.sorted().dropLast(Self.claimedKept) { claimed[day] = nil }
        }
        recent = Array(recent.suffix(LetterCheck.recentKept))
    }

    /// The file is ours, but a bad one shouldn't reach the screen.
    func checked() -> LetterStore {
        func fits(_ letter: String) -> Bool { !letter.isEmpty && letter.count <= LetterCheck.maximumLength }
        var store = self
        store.ahead = ahead.filter { fits($0.value.letter) }
        store.claimed = claimed.filter { DayKey(string: $0.key) != nil && fits($0.value) }
        store.recent = recent.filter(fits)
        store.trim()
        return store
    }
}

#if canImport(FoundationModels)
/// Apple's on-device model.
@available(iOS 26, *)
struct OnDeviceModel: LetterModel {
    func write(instructions: String, prompt: String) async throws -> String {
        let session = LanguageModelSession(model: .default, instructions: instructions)
        let options = GenerationOptions(temperature: 0.7, maximumResponseTokens: 120)
        return try await session.respond(to: prompt, options: options).content
    }
}
#endif

/// Place names in a letter, found by Apple's language tagger.
enum PlaceTagger {
    static func places(in text: String) -> [String] {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        var found: [String] = []
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .joinNames]
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType, options: options) { tag, range in
            if tag == .placeName { found.append(String(text[range])) }
            return true
        }
        return found
    }
}
