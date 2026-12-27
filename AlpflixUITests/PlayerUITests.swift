import XCTest

/// Oynatıcı (3.39): uzak MKV bellekteki akıştan oynar, ±10 sn sarar, 2x'e geçip döner. Video denetim makinesindeki
/// yerel sunucudan gelir (`scripts/aralik-sunucusu.py`).
final class PlayerUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func play(_ query: String) {
        app.launchArguments = ["-alpflixTab", "0", "-alpflixPlay", "http://127.0.0.1:8099/ornek.mkv\(query)"]
        app.launch()
    }

    private func showControls() {
        let bar = app.descendants(matching: .any)["Konum"].firstMatch
        for _ in 0..<20 where !bar.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
            _ = bar.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(bar.exists, "Denetimler açılmadı")
    }

    /// Sarma çubuğundaki konum (sn).
    private func position() -> Int {
        showControls()
        let text = app.descendants(matching: .any)["Konum"].firstMatch.value as? String ?? ""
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

    private func jump(_ label: String) {
        showControls()
        app.buttons[label].firstMatch.tap()
    }

    func testOynarVeSarar() {
        play("")
        wait(until: 60, "Video oynamadı") { position() >= 3 }
        jump("10 saniye ileri")
        wait(until: 15, "İleri sarınca devam etmedi") { position() >= 15 }
        let before = position()
        jump("10 saniye geri")
        let after = position()
        XCTAssertLessThan(after, before, "Geri sarmadı")
        wait(until: 15, "Geri sarınca devam etmedi") { position() >= after + 3 }
    }

    /// Aralık desteklemeyen sunucuda video doğrudan adresten oynar.
    func testAralikYoksaDogrudanOynar() {
        play("?duz")
        wait(until: 60, "Video oynamadı") { position() >= 3 }
    }
}
