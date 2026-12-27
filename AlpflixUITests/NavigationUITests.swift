import XCTest

/// Gezinme (3.38.1): açılan sayfa en üstte görünmeli, eski sayfa üstünde kalmamalı. Simülatör denetiminde çalışır
/// (içerik için TMDB anahtarı gerekir; TestFlight'tan önceki testlerde yok).
final class NavigationUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = ["-alpflixSampleContinue", "1"]) {
        app.launchArguments = ["-alpflixTab", "0"] + extra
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
        launch()
        let poster = element("row.poster")
        XCTAssertTrue(poster.waitForExistence(timeout: 60), "Ana sayfa afişleri gelmedi")
        poster.tap()
        playOpensSources()
    }

    func testTumundenKaynaklara() {
        launch()
        let all = element("row.all")
        XCTAssertTrue(all.waitForExistence(timeout: 60), "Tümü düğmesi gelmedi")
        all.tap()
        let poster = element("grid.poster")
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "Tümü sayfası açılmadı")
        poster.tap()
        playOpensSources()
    }

    /// Wrapped: her slaytta üst satır ve yazılar ekranın içinde (afişli zemin sayfayı genişletip kesiyordu; 3.38.2).
    func testWrappedEkrandanTasmaz() {
        launch(["-alpflixWrapped", "1"])
        let close = element("wrapped.close")
        XCTAssertTrue(close.waitForExistence(timeout: 60), "Wrapped açılmadı")
        // Adlar ve afişler TMDB'den gelsin; sonra baştan başla.
        sleep(12)
        let screen = app.windows.firstMatch.frame
        XCTAssertGreaterThan(element("wrapped").staticTexts.count, 0, "Wrapped yazıları bulunamadı")
        let period = element("wrapped.period")
        let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.6))
        for _ in 0..<4 { left.tap(); usleep(200_000) }
        for slide in 1...10 {
            sleep(3)
            shot("wrapped-\(slide)")
            XCTAssertGreaterThanOrEqual(period.frame.minX, 0, "Slayt \(slide): dönem adı solda kesik")
            XCTAssertLessThanOrEqual(close.frame.maxX, screen.maxX, "Slayt \(slide): kapat düğmesi ekran dışında")
            // Yalnız Wrapped'in yazıları: altta duran ana sayfanın yana kayan satırları ekran dışına çıkabilir.
            for text in element("wrapped").staticTexts.allElementsBoundByIndex where text.exists {
                let f = text.frame
                XCTAssertTrue(f.minX >= -1 && f.maxX <= screen.maxX + 1, "Slayt \(slide): \(text.label) taşıyor (\(f))")
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.6)).tap()
        }
    }

    func testDevamEtDetaylarindanKaynaklara() {
        launch()
        let card = element("continue.card")
        XCTAssertTrue(card.waitForExistence(timeout: 60), "İzlemeye devam et kartı gelmedi")
        card.press(forDuration: 1.2)
        let details = element("continue.details")
        XCTAssertTrue(details.waitForExistence(timeout: 10), "Kartın menüsü açılmadı")
        details.tap()
        playOpensSources()
    }
}
