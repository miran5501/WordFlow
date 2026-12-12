import Foundation
import CryptoKit

struct Portable: Codable {
    var style: Style
    var words: [Word]
    func encoded() throws -> String {
        var copy = self
        copy.style.list = ""
        for i in copy.words.indices {
            copy.words[i].lists = []
            copy.words[i].note = ""
        }
        return try JSONEncoder().encode(copy).base64EncodedString()
    }
    static func install(_ code: String) throws -> String {
        let hash = SHA256.hash(data: Data(code.utf8)).map { String(format: "%02x", $0) }.joined()
        let file = "manual-\(hash).json"
        if try FileManager.default.fileExists(atPath: Disk.url(file).path) { return hash }
        var db = Library()
        if let data = Data(base64Encoded: code), let portable = try? JSONDecoder().decode(Self.self, from: data) {
            db.words = portable.words
            db.profiles["Ana"] = portable.style
        } else {
            db.words = try CSV.parse(code).map { Word(en: $0.english, tr: $0.turkish) }
        }
        guard !db.words.isEmpty else { throw CSV.Issue.empty }
        try db.validate()
        _ = try Disk.update(file: file) { $0 = db }
        return hash
    }
}

struct WidgetAction: Codable {
    var profile: String
    var token: String
    var id: UUID
    var index: Int
    var back: Bool
    var generation: Date
    var file: String { token.isEmpty ? "library.json" : "manual-\(token).json" }

    func apply(_ action: Int, to db: inout Library, continuation: Int? = nil, now: Date = Date()) {
        guard let style = db.profiles[profile], style.start == generation,
              let i = db.words.firstIndex(where: { $0.id == id }) else { return }
        let pool = style.selected(db.words)
        guard let current = pool.firstIndex(where: { $0.id == id }), !pool.isEmpty else { return }
        var state = db.cursors[profile] ?? Cursor()
        state.changed = now
        state.index = current
        state.flipped = back
        state.lockOffset = nil
        if action == 1, let continuation, continuation > 0 {
            state.lockOffset = continuation
            state.lastID = id
            db.cursors[profile] = state
            return
        }
        state.taps += 1
        let step = action == 0 ? -1 : 1
        let next = pool[(current + pool.count + step) % pool.count].id
        if action == 1 { state.flipped.toggle() }
        if action == 6 { db.words[i].favorite.toggle() }
        if (3...5).contains(action) {
            db.record(id, grade: action == 3 ? 3 : (action == 4 ? 0 : 1), now: now)
            if action == 5 { db.words[i].due = now; db.words[i].learned = false }
        }
        if action == 0 || (2...5).contains(action) {
            if action == 2 && state.taps == 2 && state.lastID == id && back && id == db.testID { state.verified = true }
            state.flipped = false
            db.record(next, grade: nil, now: now)
            let updated = style.selected(db.words)
            state.index = updated.firstIndex(where: { $0.id == next }) ?? 0
            state.lastID = updated.first(where: { $0.id == next })?.id ?? updated.first?.id
        } else { state.lastID = id }
        db.cursors[profile] = state
    }
}
