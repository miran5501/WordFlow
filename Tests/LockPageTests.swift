import XCTest
@testable import FlowCore

final class LockPageTests: XCTestCase {
    func testShortAndLong() {
        let short = LockPage.make("Identify", offset: 0, rows: 2) { $0.count <= 9 }
        XCTAssertEqual(short.lines, ["Identify"])
        XCTAssertNil(short.next)
        let text = "Belirlemek, tespit etmek, açığa çıkarmak, karşılaştırılabilirlik"
        var offset = 0
        var parts = ""
        repeat {
            let page = LockPage.make(text, offset: offset, rows: 2) { $0.count <= 9 }
            XCTAssertLessThanOrEqual(page.lines.count, 2)
            XCTAssertTrue(page.lines.allSatisfy { $0.count <= 9 })
            parts += page.lines.joined().replacingOccurrences(of: "…", with: "")
            guard let next = page.next else { break }
            guard next > offset else { return XCTFail("Sayfa ilerlemedi") }
            offset = next
        } while offset < text.count
        XCTAssertEqual(parts.filter { !$0.isWhitespace }, text.filter { !$0.isWhitespace })
    }

    func testContinueAndAdvance() throws {
        var db = Library()
        db.words = [Word(en: "A", tr: "Uzun anlam"), Word(en: "B", tr: "İkinci")]
        let style = try XCTUnwrap(db.profiles["Ana"])
        let action = WidgetAction(profile: "Ana", token: "", id: db.words[0].id, index: 0, back: true, generation: style.start)
        action.apply(1, to: &db, continuation: 5)
        XCTAssertEqual(db.cursors["Ana"]?.lockOffset, 5)
        XCTAssertEqual(db.cursors["Ana"]?.flipped, true)
        XCTAssertEqual(db.cursors["Ana"]?.taps, 0)
        action.apply(2, to: &db)
        XCTAssertNil(db.cursors["Ana"]?.lockOffset)
        XCTAssertEqual(db.cursors["Ana"]?.index, 1)
        XCTAssertEqual(db.cursors["Ana"]?.flipped, false)
    }
}
