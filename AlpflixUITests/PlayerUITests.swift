import XCTest

/// Oynatıcı (3.39): uzak MKV bellekteki akıştan oynar, ±10 sn sarar, 2x'e geçip döner. Video denetim makinesindeki
/// yerel sunucudan gelir (`scripts/aralik-sunucusu.py`).
final class PlayerUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func play(_ query: String) {
        app.launchArguments = ["-alpflixTab", "0", "-alpflixDenetimlerAcik", "1", "-alpflixPlay", "http://127.0.0.1:8099/ornek.mkv\(query)"]
        app.launch()
    }

    /// Sarma çubuğundaki konum (sn). Denetimler bu testte gizlenmez (`-alpflixDenetimlerAcik`): yavaş makinede dokunuş ve
    /// okuma, 4 sn'lik gizlenme süresinden uzun sürebiliyor.
    private func position() -> Int {
        let bar = app.descendants(matching: .any)["Konum"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 60), "Denetimler görünmedi (video başlamadı)")
        let text = bar.value as? String ?? ""
        return text.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
    }

    private func wait(until limit: TimeInterval, _ message: String, _ done: () -> Bool) {
        let end = Date().addingTimeInterval(limit)
        while Date() < end {
            if done() { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
        XCTFail(message)
    }

    /// Düğmeye basar; konumun, arada geçen süre dışında ne kadar değiştiğini verir (sn).
    private func jump(_ label: String) -> Double {
        let before = position()
        let start = Date()
        app.buttons[label].firstMatch.tap()
        let after = position()
        return Double(after - before) - Date().timeIntervalSince(start)
    }

    func testOynarVeSarar() {
        play("")
        wait(until: 60, "Video oynamadı") { position() >= 3 }
        XCTAssertGreaterThan(jump("10 saniye ileri"), 4, "İleri sarmadı")
        let forward = position()
        wait(until: 20, "İleri sarınca devam etmedi") { position() >= forward + 3 }
        XCTAssertLessThan(jump("10 saniye geri"), -6, "Geri sarmadı")
        let back = position()
        wait(until: 20, "Geri sarınca devam etmedi") { position() >= back + 3 }
        // Basılı tutunca 2x, bırakınca devam.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).press(forDuration: 3)
        let boosted = position()
        wait(until: 20, "2x'ten sonra devam etmedi") { position() >= boosted + 3 }
        // Oynarken kapatınca donmaz.
        app.buttons["Kapat"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["Konum"].firstMatch.waitForNonExistence(timeout: 20), "Oynatıcı kapanmadı")
    }

    /// Aralık desteklemeyen sunucuda video doğrudan adresten oynar.
    func testAralikYoksaDogrudanOynar() {
        play("?duz")
        wait(until: 60, "Video oynamadı") { position() >= 3 }
    }
}
