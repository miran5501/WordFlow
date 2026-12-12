import XCTest

final class Smoke: XCTestCase {
    @MainActor
    func testLibraryAndStudy() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
        let quick = app.buttons["Hızlı çalış"]
        XCTAssertTrue(quick.waitForExistence(timeout: 25))
        quick.tap()
        let grade = app.buttons["Bildim"]
        XCTAssertTrue(grade.waitForExistence(timeout: 10))
        if !grade.isHittable { app.swipeUp() }
        grade.tap()
        app.buttons["Kapat"].firstMatch.tap()
        for name in ["Kelimeler","Çalış","Widget","Ayarlar","Ana Sayfa"] {
            let tab = app.tabBars.buttons[name].firstMatch
            XCTAssertTrue(tab.waitForExistence(timeout: 10), name)
            tab.tap()
            XCTAssertTrue(app.navigationBars[name == "Ana Sayfa" ? "WordFlow" : name].firstMatch.waitForExistence(timeout: 8), name)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Devam et"].firstMatch.waitForExistence(timeout: 15))
        app.buttons["Devam et"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["2 / 4"].firstMatch.waitForExistence(timeout: 10))
    }
}
