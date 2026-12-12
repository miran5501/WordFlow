import Foundation

struct Table {
    static let keys = ["english","turkish","example_en","example_tr","type","level","note"]
    static let labels = ["İngilizce","Türkçe","İngilizce örnek","Türkçe örnek","Tür","Seviye","Not"]
    static let aliases = [["english","en","word","front","ingilizce","kelime"],["turkish","tr","meaning","back","türkçe","anlam"],["example_en","example","örnek"],["example_tr","translation","çeviri"],["type","kind","tür"],["level","seviye"],["note","not"]]
    var rows: [[String]] = []
    var header = false
    var mapping = Array(0..<7)
    var width: Int { rows.first?.count ?? 0 }

    init(_ text: String, separator: Character? = nil) throws {
        var source = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        if source.first == "\u{feff}" { source.removeFirst() }
        if source.clean.hasPrefix("[") || source.clean.hasPrefix("{") {
            let json = try JSONSerialization.jsonObject(with: Data(source.utf8))
            guard let items = (json as? [[String:Any]]) ?? (json as? [String:Any])?["words"] as? [[String:Any]], !items.isEmpty else { throw FlowError("JSON bir kelime dizisi içermeli.") }
            let keys = Set(items.flatMap { $0.keys }).sorted()
            rows = [keys] + items.map { item in keys.map { key in
                if let list = item[key] as? [String] { return list.joined(separator: "\n") }
                return item[key] as? String ?? ""
            } }
            header = true
        } else {
            while source.hasPrefix("#"), let n = source.firstIndex(of: "\n") { source.removeSubrange(...n) }
            let first = String(source.prefix { $0 != "\n" })
            var inside = false
            var candidates: [Character] = []
            for character in first {
                if character == "\"" { inside.toggle() }
                if !inside && ",;\t".contains(character) { candidates.append(character) }
            }
            let delimiter = separator ?? (candidates.contains("\t") ? "\t" : candidates.first ?? ",")
            var fields = [String](), field = ""
            var quoted = false, closed = false
            for c in source + "\n" {
                if quoted {
                    if c == "\"" { quoted = false; closed = true } else { field.append(c) }
                } else if c == delimiter || c == "\n" {
                    fields.append(field.clean)
                    field = ""
                    closed = false
                    if c == "\n" {
                        if fields != [""] { rows.append(fields) }
                        fields = []
                    }
                } else if c == "\"" {
                    if closed { field.append(c) }
                    else if !field.isEmpty { throw CSV.Issue.invalid(rows.count + 1) }
                    quoted = true
                    closed = false
                } else {
                    guard !closed else { throw CSV.Issue.invalid(rows.count + 1) }
                    field.append(c)
                }
            }
            if quoted { throw CSV.Issue.invalid(rows.count + 1) }
        }
        guard let top = rows.first else { throw CSV.Issue.empty }
        let names = top.map { $0.lowercased(with: Locale(identifier: "tr_TR")).replacingOccurrences(of: "ı", with: "i") }
        let matches = Self.aliases.map { options in names.firstIndex { options.contains($0) } ?? -1 }
        header = header || (matches[0] >= 0 && matches[1] >= 0)
        mapping = header ? matches : (0..<7).map { $0 < top.count ? $0 : -1 }
    }

    func preview() throws -> (words: [Word], errors: [Int]) {
        guard mapping.count == 7, mapping[0] >= 0, mapping[1] >= 0,
              Set(mapping.filter { $0 >= 0 }).count == mapping.filter({ $0 >= 0 }).count else {
            throw FlowError("Zorunlu alanları farklı sütunlarla eşleştirin.")
        }
        var words = [Word](), errors = [Int]()
        for (i,row) in rows.enumerated() where !header || i > 0 {
            let f = mapping.map { row.indices.contains($0) ? row[$0].clean : "" }
            guard !f[0].isEmpty, !f[1].isEmpty, row.count <= width else { errors.append(i+1); continue }
            words.append(Word(en: f[0], tr: f[1], example: f[2], translation: f[3], kind: f[4], level: f[5], note: f[6]))
        }
        return (words, errors)
    }

    static func export(_ words: [Word], format: Int) throws -> Data {
        let values = words.map { [$0.en,$0.tr,$0.example,$0.translation,$0.kind,$0.level,$0.note] }
        if format == 2 {
            return try JSONSerialization.data(withJSONObject: values.map { Dictionary(uniqueKeysWithValues: zip(keys,$0)) }, options: [.prettyPrinted,.sortedKeys])
        }
        let text = ([keys] + values).map { row in
            row.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: format == 0 ? "," : "\t")
        }.joined(separator: "\r\n")
        return Data(("\u{feff}" + text).utf8)
    }
}

extension Library {
    mutating func merge(_ incoming: [Word], list: String, policy: Int) {
        var index = Dictionary(words.enumerated().map { ($0.element.en.normalized, $0.offset) }, uniquingKeysWith: { a,_ in a })
        for var w in incoming {
            let key = w.en.normalized
            if let i = index[key], policy != 2 {
                if policy == 1 {
                    words[i].tr = w.tr
                    if !w.example.isEmpty { words[i].example = w.example }
                    if !w.translation.isEmpty { words[i].translation = w.translation }
                    if !w.kind.isEmpty { words[i].kind = w.kind }
                    if !w.level.isEmpty { words[i].level = w.level }
                    if !w.note.isEmpty { words[i].note = w.note }
                    words[i].lists.insert(list)
                }
            } else {
                w.id = UUID()
                w.lists = [list]
                index[key] = words.count
                words.append(w)
            }
        }
    }
}
