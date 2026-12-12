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

    func testImportAndWidgetStorage() throws {
        defer { try? FileManager.default.removeItem(at: Store.testRoot) }
        let deck = Deck(cards: try CSV.parse("Harbor,Liman\nRiver,Nehir"))
        try Store.write(deck, to: "deck.json")
        let loaded = try Store.deck()
        XCTAssertEqual(loaded.cards, deck.cards)
        var progress = try Store.progress(loaded)
        progress.record(next: false, count: 2)
        progress.record(next: true, count: 2)
        try Store.write(progress, to: Store.progressFile(""))
        let result = try Store.progress(loaded)
        XCTAssertEqual(result.completedProbe, true)
        XCTAssertEqual(result.taps, 2)
        XCTAssertEqual(result.position.index, 1)
        XCTAssertEqual(try Store.progress(loaded, key: "other").taps, 0)
        XCTAssertEqual(try Store.progress(Deck(cards: loaded.cards)).taps, 0)
        try Data("broken".utf8).write(to: Store.file("deck.json"))
        XCTAssertThrowsError(try Store.deck())
    }

    func testWrongSequence() {
        var progress = Store.Progress(deck: UUID())
        progress.record(next: true, count: 2)
        progress.record(next: false, count: 2)
        XCTAssertEqual(progress.completedProbe, false)
    }

    func testTimedCards() {
        let start = Position(index: 1, reverse: true)
        XCTAssertTrue(start.advanced(by: 0, count: 3).reverse)
        XCTAssertEqual(start.advanced(by: 5, count: 3).index, 0)
        XCTAssertFalse(start.advanced(by: 3, count: 3).reverse)
    }
}
