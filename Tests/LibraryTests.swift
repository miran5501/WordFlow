import XCTest
@testable import FlowCore

final class LibraryTests: XCTestCase {
    func testTransfer() throws {
        let text = "\u{feff}turkish;english;example_en;example_tr\r\n\"İçermek, kapsamak\";Involve;\"A \"\"quote\"\"\nB\";Örnek\r\nEksik;;;\n"
        let result = try Table(text).preview()
        XCTAssertEqual(result.errors, [3])
        let word = try XCTUnwrap(result.words.first)
        XCTAssertEqual(word.en, "Involve")
        XCTAssertEqual(word.example, "A \"quote\"\nB")
        for format in 0...2 {
            let file = try Table.export([word], format: format)
            let rows = try Table(String(decoding: file, as: UTF8.self)).preview()
            XCTAssertEqual(rows.words.first?.tr, word.tr)
            XCTAssertEqual(rows.words.first?.example, word.example)
        }
        let anki = try Table("#separator:tab\n#html:false\nGo\tGit\n").preview()
        XCTAssertEqual(anki.words.first?.tr, "Git")
        XCTAssertThrowsError(try Table("Go,\"a"))
    }

    func testMappingAndDuplicates() throws {
        var table = try Table("Ön,Arka\nGit,Go")
        table.header = true
        table.mapping = [1,0,-1,-1,-1,-1,-1]
        let items = try table.preview().words
        var db = Library()
        db.merge(items, list: "Başlangıç", policy: 0)
        db.record(db.words[0].id, grade: 2)
        db.merge(items, list: "Başlangıç", policy: 0)
        XCTAssertEqual(db.words.count, 1)
        db.merge([Word(en: " go ", tr: "Gitmek")], list: "Başlangıç", policy: 1)
        XCTAssertEqual(db.words[0].right, 1)
        XCTAssertEqual(db.words[0].tr, "Gitmek")
        db.merge(items, list: "Başlangıç", policy: 2)
        XCTAssertEqual(db.words.count, 2)
        db.rename("Başlangıç", to: "Deneme")
        XCTAssertTrue(db.words.allSatisfy { $0.lists == ["Deneme"] })
    }

    func testReview() {
        let now = Date()
        var word = Word(en: "Include", tr: "İçermek, kapsamak")
        XCTAssertTrue(word.accepts("  İÇERMEK ", reverse: false))
        XCTAssertTrue(word.accepts("KAPSAMAK", reverse: false))
        XCTAssertTrue(word.accepts("INCLUDE", reverse: true))
        word.review(0, at: now)
        XCTAssertEqual(word.due, now.addingTimeInterval(600))
        XCTAssertEqual(word.wrong, 1)
        word.review(1, at: now)
        XCTAssertEqual(word.interval, 1)
        word.review(2, at: now)
        XCTAssertEqual(word.interval, 2)
        word.review(3, at: now)
        XCTAssertTrue(word.learned)
        XCTAssertEqual(word.interval, 6)
        word.review(0, at: now)
        XCTAssertFalse(word.learned)
    }

    func testOrdering() {
        var words = (1...2000).map { Word(en: "w\($0)", tr: "a") }
        words[10].learned = true
        words[22].favorite = true
        let style = Style(order: 1, hideLearned: true)
        let ids = style.selected(words).map(\.id)
        XCTAssertEqual(Set(ids).count, 1999)
        XCTAssertEqual(ids, style.selected(words).map(\.id))
        XCTAssertEqual(Style(order: 6).selected(words).first?.id, words[22].id)
        XCTAssertEqual(Style(mode: 3).resolved(words[0], index: 0, compact: true), 0)
    }

    func testSharedProgressAndBackup() throws {
        defer { try? FileManager.default.removeItem(at: Store.testRoot) }
        let db = try Disk.update()
        let profile = try XCTUnwrap(db.profiles["Ana"])
        let first = db.words[0].id
        var a = WidgetAction(profile: "Ana", token: "", id: first, index: 0, back: false, generation: profile.start)
        _ = try Disk.update { $0.testID = first; a.apply(1, to: &$0) }
        a.back = true
        _ = try Disk.update { a.apply(2, to: &$0) }
        let result = try Disk.update()
        XCTAssertEqual(result.cursors["Ana"]?.verified, true)
        XCTAssertEqual(result.cursors["Ana"]?.lastID, db.words[1].id)
        let backup = try JSONEncoder().encode(result)
        let restored = try JSONDecoder().decode(Library.self, from: backup)
        try restored.validate()
        XCTAssertEqual(restored.words.map(\.id), db.words.map(\.id))
        var broken = restored
        broken.words.append(db.words[0])
        XCTAssertThrowsError(try broken.validate())
        let code = try Portable(style: profile, words: db.words).encoded()
        let key = try Portable.install(code)
        let copy = try Disk.update(file: "manual-\(key).json")
        XCTAssertEqual(copy.words.count, db.words.count)
    }

    func testMigrationRollbackAndDelete() throws {
        defer { try? FileManager.default.removeItem(at: Store.testRoot) }
        var legacy = Library()
        legacy.words = [Word(en: "Hello", tr: "Merhaba"),Word(en: "Goodbye", tr: "Hoşça kal")]
        try Store.write(legacy, to: "library.json")
        let initial = try Disk.update()
        XCTAssertEqual(initial.words.map(\.en), ["Hello","Goodbye"])
        XCTAssertThrowsError(try Disk.update { db in
            db.words.removeAll()
            throw FlowError("İptal")
        })
        XCTAssertEqual(try Disk.update().words.count, 2)
        _ = try Disk.update { db in
            db.words.removeFirst()
            db.words[0].note = "Deneme"
        }
        _ = try Disk.update(file: "separate.json")
        let reopened = try Disk.update()
        XCTAssertEqual(reopened.words.count, 1)
        XCTAssertEqual(reopened.words.first?.note, "Deneme")
        XCTAssertEqual(reopened.words.first?.id, legacy.words.last?.id)
    }

    func testAllWidgetActionsAndFilters() throws {
        var db = Library()
        db.words = [Word(en: "Welcome", tr: "Hoş geldin"),Word(en: "Goodbye", tr: "Hoşça kal")]
        let style = try XCTUnwrap(db.profiles["Ana"])
        let action = WidgetAction(profile: "Ana", token: "", id: db.words[0].id, index: 0, back: false, generation: style.start)
        let payload = try JSONEncoder().encode(action)
        let a = try JSONDecoder().decode(WidgetAction.self,from: payload)
        a.apply(6, to: &db)
        XCTAssertTrue(db.words[0].favorite)
        a.apply(3, to: &db)
        XCTAssertTrue(db.words[0].learned)
        a.apply(4, to: &db)
        XCTAssertEqual(db.words[0].wrong,1)
        a.apply(5, to: &db)
        XCTAssertEqual(Style(order: 7).selected(db.words).count,1)
        a.apply(0, to: &db)
        XCTAssertEqual(db.cursors["Ana"]?.index,1)
    }
}
