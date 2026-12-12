import XCTest
@testable import FlowCore

final class CoreTests: XCTestCase {
    func testQuoted() throws {
        let rows = try CSV.parse("\u{FEFF}english,turkish,x\r\nGo,\"Git, \"\"çık\"\"\nşimdi\",x\r\n")
        XCTAssertEqual(rows, [Card(english: "Go", turkish: "Git, \"çık\"\nşimdi")])
    }

    func testSeparators() throws {
        for sep: Character in [";", "\t"] {
            XCTAssertEqual(try CSV.parse("a\(sep)b", separator: sep).first?.turkish, "b")
        }
    }

    func testRejected() {
        for input in ["", "a,", ",b", "a,\"b", "a,\"b\"c", "english,turkish"] {
            XCTAssertThrowsError(try CSV.parse(input))
        }
    }

    func testCycle() {
        var p = Position(index: 0, reverse: true)
        for expected in [1, 2, 0] {
            p.next(count: 3)
            XCTAssertEqual(p.index, expected)
            XCTAssertFalse(p.reverse)
        }
        p.next(count: 0)
        XCTAssertEqual(p.index, 0)
    }

    func testSafeImport() throws {
        XCTAssertThrowsError(try CSV.parse("Identify,Belirlemek, tespit etmek"))
        XCTAssertThrowsError(try CSV.parse("english,turkish\nGo,Git,çık"))
        let cards = Card.samples + [Card(english: "Hi", turkish: "Merhaba \"Ali\"\nSelam")]
        XCTAssertEqual(try CSV.parse(CSV.encode(cards)), cards)
    }

    func testTimedCards() {
        let start = Position(index: 1, reverse: true)
        XCTAssertTrue(start.advanced(by: 0, count: 3).reverse)
        XCTAssertEqual(start.advanced(by: 5, count: 3).index, 0)
        XCTAssertFalse(start.advanced(by: 3, count: 3).reverse)
    }
}
