import Foundation

struct Card: Codable, Equatable {
    let english: String
    let turkish: String
    static let samples = [Card(english: "Identify", turkish: "Belirlemek, tespit etmek"),
                          Card(english: "Occur", turkish: "Meydana gelmek")]
}

struct Position: Codable {
    var index = 0
    var reverse = false

    mutating func next(count: Int) {
        index = count > 0 ? (index + 1) % count : 0
        reverse = false
    }
}

enum CSV {
    enum Issue: LocalizedError, Equatable {
        case invalid(Int)
        case empty
        var errorDescription: String? {
            switch self {
            case .invalid(let n): return "\(n). kayıtta iki alanı kontrol edin. Virgüllü anlamları çift tırnak içine alın."
            case .empty: return "En az bir kelime girin."
            }
        }
    }

    static func encode(_ cards: [Card]) -> String {
        cards.map { card in
            [card.english, card.turkish].map {
                "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }.joined(separator: ",")
        }.joined(separator: "\n")
    }

    // Only an explicit header can declare extra columns.

    static func parse(_ input: String, separator: Character = ",") throws -> [Card] {
        var source = input.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        if source.first == "\u{FEFF}" { source.removeFirst() }
        var rows = [Card]()
        var fields = [String]()
        var field = ""
        var quoted = false
        var closed = false
        var record = 1
        var first = true
        var columns = 2
        for c in source + "\n" {
            if quoted {
                if c == "\"" { quoted = false; closed = true }
                else { field.append(c) }
            } else if c == separator || c == "\n" {
                fields.append(field.trimmingCharacters(in: .whitespacesAndNewlines))
                field = ""
                closed = false
                if c == separator { continue }
                defer { record += 1; fields = [] }
                if fields == [""] { continue }
                guard fields.count >= 2, !fields[0].isEmpty, !fields[1].isEmpty else {
                    throw Issue.invalid(record)
                }
                let header = first && fields[0].lowercased() == "english" && fields[1].lowercased() == "turkish"
                first = false
                if header { columns = fields.count; continue }
                guard fields.count <= columns else { throw Issue.invalid(record) }
                rows.append(Card(english: fields[0], turkish: fields[1]))
            } else if c == "\"" {
                if closed { field.append(c) }
                else if !field.isEmpty { throw Issue.invalid(record) }
                quoted = true
                closed = false
            } else {
                guard !closed else { throw Issue.invalid(record) }
                field.append(c)
            }
        }
        if quoted { throw Issue.invalid(record) }
        guard !rows.isEmpty else { throw Issue.empty }
        return rows
    }
}

extension Position {
    func advanced(by steps: Int, count: Int) -> Position {
        guard count > 0, steps > 0 else { return self }
        return Position(index: (index + steps % count) % count, reverse: false)
    }
}
