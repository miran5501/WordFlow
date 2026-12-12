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
}
