import XCTest

/// Gezinme (3.38.1): açılan sayfa en üstte görünmeli, eski sayfa üstünde kalmamalı. Simülatör denetiminde çalışır
/// (içerik için TMDB anahtarı gerekir; TestFlight'tan önceki testlerde yok).
final class NavigationUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-alpflixTab", "0", "-alpflixSampleContinue", "1"]
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func shot(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Yapım sayfasında Oynat: kaynaklar en üstte açılır, geri dönünce yapım sayfası.
    private func playOpensSources() {
        let play = element("detail.play")
        XCTAssertTrue(play.waitForExistence(timeout: 40), "Yapım sayfası açılmadı")
        play.tap()
        let opened = element("sources").waitForExistence(timeout: 15)
        shot("oynat")
        XCTAssertTrue(opened, "Oynat'a basınca kaynaklar yerine eski sayfa göründü")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(element("detail.play").waitForExistence(timeout: 15), "Kaynaklardan geri dönünce yapım sayfası gelmedi")
    }

    func testAfistenKaynaklara() {
        let poster = element("row.poster")
        XCTAssertTrue(poster.waitForExistence(timeout: 60), "Ana sayfa afişleri gelmedi")
        poster.tap()
        playOpensSources()
    }

    func testTumundenKaynaklara() {
        let all = element("row.all")
        XCTAssertTrue(all.waitForExistence(timeout: 60), "Tümü düğmesi gelmedi")
        all.tap()
        let poster = element("grid.poster")
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "Tümü sayfası açılmadı")
        poster.tap()
        playOpensSources()
    }

    func testDevamEtDetaylarindanKaynaklara() {
        let card = element("continue.card")
        XCTAssertTrue(card.waitForExistence(timeout: 60), "İzlemeye devam et kartı gelmedi")
        card.press(forDuration: 1.2)
        let details = element("continue.details")
        XCTAssertTrue(details.waitForExistence(timeout: 10), "Kartın menüsü açılmadı")
        details.tap()
        playOpensSources()
    }
}
