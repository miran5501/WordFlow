import Foundation
import Darwin

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var normalized: String {
        split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").lowercased()
    }
    var lines: [String] { components(separatedBy: "\n").map(\.clean).filter { !$0.isEmpty } }
}

struct Word: Codable, Identifiable {
    var id = UUID()
    var en = "", tr = "", example = "", translation = "", kind = "", level = "", note = ""
    var lists: Set<String> = []
    var favorite = false, learned = false
    var shown = 0, right = 0, wrong = 0, interval = 0
    var created = Date()
    var last: Date?, due: Date?
    var meanings: [String] { tr.components(separatedBy: CharacterSet(charactersIn: ",;\n|")).map(\.clean).filter { !$0.isEmpty } }
    var ready: Bool { due.map { $0 <= Date() } ?? false }
    var hasExample: Bool { !example.clean.isEmpty && !translation.clean.isEmpty }
    func accepts(_ input: String, reverse: Bool) -> Bool {
        let locale = Locale(identifier: reverse ? "en_US" : "tr_TR")
        func key(_ s: String) -> String { s.lowercased(with: locale).normalized }
        return !input.clean.isEmpty && (reverse ? [en] : meanings + [tr]).contains {
            key($0) == key(input) || $0.normalized == input.normalized
        }
    }

    mutating func review(_ grade: Int, at now: Date) {
        last = now
        if grade == 0 {
            wrong += 1
            interval = 0
            learned = false
            due = now.addingTimeInterval(600)
        } else {
            right += 1
            let days = min(36500, max(interval, 0))
            switch grade {
            case 1: interval = max(1, days + days / 5)
            case 2: interval = max(2, days * 2)
            default: interval = max(4, days * 3)
            }
            learned = grade == 3 || interval >= 6
            due = Calendar.current.date(byAdding: .day, value: interval, to: now)
        }
    }
}

struct Day: Codable {
    var studied: Set<UUID> = [], learned: Set<UUID> = []
    var right = 0, wrong = 0
    var seconds = 0
}

struct Style: Codable {
    static let modes = ["Kelime ve anlam", "İngilizce → Türkçe", "Türkçe → İngilizce", "Tüm alanlar", "Kelime ve cümleyi çevir", "Anlam → örnekler", "İngilizce cümle", "Türkçe cümle", "Yalnız İngilizce", "Karışık"]
    static let orders = ["Eklenme", "Rastgele", "Alfabetik", "En az gösterilen", "Öğrenilmemiş", "Yanlış bilinen", "Favoriler", "Tekrar zamanı"]
    static let times = [0,5,10,15,30,45,60,120,240,360,720,1440]
    static let controls = ["Önceki","Çevir","Sonraki","Öğrendim","Bilemedim","Tekrar","Favori"]
    static let icons = ["chevron.left","arrow.triangle.2.circlepath","chevron.right","checkmark","xmark","clock.arrow.circlepath","star"]
    var list = ""
    var mode = 1, order = 0, minutes = 0
    var mixed: Set<Int> = [0,1,2,4,5]
    var buttons: Set<Int> = [1,2]
    var counter = true, hideLearned = false, bold = true, examples = true
    var size = 22.0, alignment = 0, theme = 0
    var background = "#113A42", foreground = "#FFFFFF", english = "#99F6E4", turkish = "#FFF3D6"
    var seed = UInt64.random(in: 1...UInt64.max)
    var start = Date()

    func selected(_ words: [Word]) -> [Word] {
        let filtered = words.filter { w in
            guard (list.isEmpty || w.lists.contains(list)) && !(hideLearned && w.learned) else { return false }
            switch order {
            case 4: return !w.learned
            case 5: return w.wrong > 0
            case 6: return w.favorite
            case 7: return w.ready
            default: return true
            }
        }
        switch order {
        case 1:
            var rng = StableRandom(state: seed)
            return filtered.shuffled(using: &rng)
        case 2: return filtered.sorted { $0.en.localizedCaseInsensitiveCompare($1.en) == .orderedAscending }
        case 3: return filtered.sorted { $0.shown < $1.shown }
        case 7: return filtered.sorted { ($0.due ?? .distantPast) < ($1.due ?? .distantPast) }
        default: return filtered
        }
    }

    func resolved(_ word: Word, index: Int, compact: Bool) -> Int {
        let choices = mixed.sorted().filter { (0...8).contains($0) }
        let actual = mode == 9 ? (choices.isEmpty ? 1 : choices[index % choices.count]) : mode
        if actual > 2 && (compact || !examples || !word.hasExample) {
            return [3,5].contains(actual) ? 0 : (actual == 7 ? 2 : 1)
        }
        return actual
    }
}

struct StableRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}

struct Cursor: Codable {
    var index = 0, taps = 0
    var flipped = false
    var changed = Date()
    var lastID: UUID?
    var verified = false
}

struct Session: Codable {
    var ids: [UUID]
    var type: Int
    var reverse: Bool
    var style: Style
    var index = 0
    var scores: [UUID:Int] = [:]
    var mistakes: Set<UUID> = []
    var finished = false
}

struct Library: Codable {
    var version = 1
    var words: [Word] = []
    var lists = ["Başlangıç"]
    var profiles = ["Ana":Style()]
    var cursors: [String:Cursor] = [:]
    var history: [Date:Day] = [:]
    var session: Session?
    var testID: UUID?
    var revision = UUID()

    static func initial() throws -> Library {
        let deck = try Store.deck()
        var db = Library()
        db.words = deck.cards.map { Word(en: $0.english, tr: $0.turkish, lists: ["Başlangıç"]) }
        if deck.id == Deck.sample.id {
            db.words[0].example = "We need to identify the problem."
            db.words[0].translation = "Sorunu belirlememiz gerekiyor."
            db.words[1].example = "Errors may occur unexpectedly."
            db.words[1].translation = "Hatalar beklenmedik şekilde meydana gelebilir."
            db.words += [
                Word(en: "Involve", tr: "İçermek, kapsamak", example: "The project involves several teams.", translation: "Proje birkaç ekibi kapsıyor.", lists: ["Başlangıç"]),
                Word(en: "Explore", tr: "Keşfetmek", example: "Let's explore the coast.", translation: "Kıyıyı keşfedelim.", lists: ["Başlangıç"])
            ]
        }
        let old = try Store.progress(deck)
        db.cursors["Ana"] = Cursor(index: old.position.index, taps: old.taps, flipped: old.position.reverse)
        return db
    }

    mutating func record(_ id: UUID, grade: Int?, now: Date = Date()) {
        guard let i = words.firstIndex(where: { $0.id == id }) else { return }
        let day = Calendar.current.startOfDay(for: now)
        history[day, default: Day()].studied.insert(id)
        if let grade {
            let was = words[i].learned
            words[i].review(grade, at: now)
            if grade == 0 { history[day, default: Day()].wrong += 1 }
            else { history[day, default: Day()].right += 1 }
            if !was && words[i].learned { history[day, default: Day()].learned.insert(id) }
        } else { words[i].shown += 1 }
    }

    mutating func rename(_ old: String, to new: String?) {
        lists.removeAll { $0 == old }
        if let new { lists.append(new) }
        for i in words.indices where words[i].lists.contains(old) {
            words[i].lists.remove(old)
            if let new { words[i].lists.insert(new) }
        }
        for name in Array(profiles.keys) where profiles[name]?.list == old {
            profiles[name]?.list = new ?? ""
        }
    }

    func validate() throws {
        let ids = Set(words.map(\.id))
        guard version == 1, ids.count == words.count, !lists.isEmpty, Set(lists).count == lists.count,
              lists.allSatisfy({ !$0.clean.isEmpty }), profiles["Ana"] != nil,
              words.allSatisfy({ !$0.en.clean.isEmpty && !$0.tr.clean.isEmpty && $0.lists.isSubset(of: Set(lists)) }),
              profiles.values.allSatisfy({ (0...9).contains($0.mode) && (0...7).contains($0.order) && Style.times.contains($0.minutes) && (12...40).contains($0.size) }),
              cursors.values.allSatisfy({ $0.index >= 0 && $0.taps >= 0 }) else { throw FlowError("Yedek geçersiz veya farklı bir sürüme ait.") }
        if let s = session {
            guard (0...4).contains(s.type), s.ids.indices.contains(s.index), Set(s.ids).count == s.ids.count else { throw FlowError("Oturum kaydı geçersiz.") }
        }
    }
}

struct FlowError: LocalizedError {
    let message: String
    init(_ text: String) { message = text }
    var errorDescription: String? { message }
}

// Both targets serialize read-modify-write operations on a separate, stable lock file.
enum Disk {
    static func update(file: String = "library.json", _ edit: ((inout Library) throws -> Void)? = nil) throws -> Library {
        let url = try Store.file(file)
        let fd = open(try Store.file("library.lock").path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { throw FlowError("Kayıt kilidi açılamadı.") }
        defer { close(fd) }
        guard flock(fd, LOCK_EX) == 0 else { throw FlowError("Kayıt şu an kullanımda.") }
        defer { flock(fd, LOCK_UN) }
        let exists = FileManager.default.fileExists(atPath: url.path)
        var db = try exists ? JSONDecoder().decode(Library.self, from: Data(contentsOf: url)) : Library.initial()
        if let edit { try edit(&db); db.revision = UUID() }
        if !exists || edit != nil { try Store.write(db, to: file) }
        return db
    }
}
