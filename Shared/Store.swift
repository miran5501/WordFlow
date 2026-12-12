import Foundation

struct Deck: Codable {
    var id = UUID()
    var created: Date? = Date()
    var cards: [Card]
    static let sample = Deck(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, created: nil, cards: Card.samples)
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

    #if SWIFT_PACKAGE
    static let testRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    #endif

    static func file(_ name: String) throws -> URL {
        #if SWIFT_PACKAGE
        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        return testRoot.appendingPathComponent(name)
        #else
        if let group { return group.appendingPathComponent(name) }
        return try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                           appropriateFor: nil, create: true).appendingPathComponent(name)
        #endif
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
        var changed: Date?
        var flippedFirst: Bool?
        var completedProbe: Bool?

        mutating func record(next: Bool, count: Int) {
            if taps == 0 { flippedFirst = !next && position.index == 0 && !position.reverse }
            if taps == 1 {
                completedProbe = flippedFirst == true && next && count > 1 && position.index == 0 && position.reverse
            }
            if next { position.next(count: count) }
            else { position.reverse.toggle() }
            changed = Date()
            taps += 1
        }
    }

    static func progressFile(_ key: String) -> String {
        key.isEmpty ? "progress.json" : "progress-\(key).json"
    }

    static func progress(_ deck: Deck, key: String = "") throws -> Progress {
        let initial = Progress(deck: deck.id)
        let saved = try read(progressFile(key), fallback: initial)
        return saved.deck == deck.id && deck.cards.indices.contains(saved.position.index) ? saved : initial
    }
}
