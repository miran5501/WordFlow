import Foundation

struct Deck: Codable {
    var id = UUID()
    var cards: [Card]
    static let sample = Deck(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, cards: Card.samples)
}

enum Store {
    static let group: URL? = {
        #if GROUP_PROBE
        // Re-signing can change the identifier. Only try groups for this project.
        let base = "group.dev.eserm.wordflow"
        var names = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url) {
            let raw = String(decoding: data, as: UTF8.self)
            names += raw.components(separatedBy: "<string>").dropFirst().compactMap {
                String($0.prefix(while: { $0 != "<" }))
            }.filter { $0.contains(base) }
        }
        for name in names + [base] where name.hasPrefix("group.") && name.contains(base) {
            if let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: name) {
                return root
            }
        }
        #endif
        return nil
    }()

    static func file(_ name: String) throws -> URL {
        if let group { return group.appendingPathComponent(name) }
        return try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                           appropriateFor: nil, create: true).appendingPathComponent(name)
    }

    static func read<T: Decodable>(_ name: String, fallback: T) throws -> T {
        let url = try file(name)
        do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: url)) }
        catch let e as CocoaError where e.code == .fileReadNoSuchFile { return fallback }
    }

    static func write<T: Encodable>(_ value: T, to name: String) throws {
        try JSONEncoder().encode(value).write(to: file(name), options: .atomic)
    }

    static func deck() throws -> Deck {
        let deck = try read("deck.json", fallback: Deck.sample)
        guard !deck.cards.isEmpty else { throw CSV.Issue.empty }
        return deck
    }

    struct Progress: Codable {
        var deck: UUID
        var position = Position()
        var taps = 0
    }

    static func progress(_ deck: Deck) throws -> Progress {
        let initial = Progress(deck: deck.id)
        let saved = try read("progress.json", fallback: initial)
        return saved.deck == deck.id && deck.cards.indices.contains(saved.position.index) ? saved : initial
    }
}
