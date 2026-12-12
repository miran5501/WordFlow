import Foundation

// Offsets count grapheme clusters, so page turns also work for composed Turkish letters.
struct LockPage {
    let lines: [String]
    let next: Int?

    static func make(_ text: String, offset: Int, rows: Int, fits: (String) -> Bool) -> LockPage {
        let characters = Array(text)
        var start = characters.indices.contains(offset) ? offset : 0
        var lines = [String]()
        for row in 0..<max(1, rows) {
            guard start < characters.count else { break }
            let last = row + 1 >= rows
            var end = start
            var boundary: Int?
            while end < characters.count {
                let candidate = String(characters[start...end])
                if !fits(candidate) { break }
                if characters[end].isWhitespace { boundary = end + 1 }
                end += 1
            }
            if end < characters.count {
                if last {
                    while end > start + 1 && !fits(String(characters[start..<end]) + "…") { end -= 1 }
                }
                if let split = boundary, split <= end, split > start, !characters[end].isWhitespace {
                    end = split
                }
            }
            end = max(start + 1, end)
            let line = String(characters[start..<end]).clean
            start = end
            while start < characters.count && characters[start].isWhitespace { start += 1 }
            lines.append(line + (last && start < characters.count ? "…" : ""))
        }
        return LockPage(lines: lines, next: start < characters.count ? start : nil)
    }
}
