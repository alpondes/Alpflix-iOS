import Foundation
import Testing
@testable import Alpflix

/// Kullanıcı verisinin kodlanması ve çözülmesi: eski dosyalar kayıpsız açılır.
struct StoreTests {
    @Test func appDataGidipGelir() throws {
        var data = AppData()
        let ref = MediaRef(tmdbId: 1399, type: .tv, title: "Game of Thrones", posterPath: nil, backdropPath: nil, year: 2011)
        data.titles[ref.id] = TrackedTitle(ref: ref, imdbId: "tt0944947", status: .WATCHING, addedAt: Date(timeIntervalSince1970: 1_700_000_000))
        data.homeOrder = ["trending"]
        data.syncAddonAt["https://example.org"] = 42
        let decoded = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(data))
        #expect(decoded == data)
    }

    @Test func eksikVeBilinmeyenAlanlar() throws {
        // Eski sürümün dosyası: yeni alanlar yok, bilinmeyen alan var, bir alan bozuk.
        let json = Data(#"{"titles":{},"events":[],"homeOrder":"bozuk","gelecekAlan":1}"#.utf8)
        let decoded = try JSONDecoder().decode(AppData.self, from: json)
        #expect(decoded.homeOrder.isEmpty)
        #expect(decoded.syncAddonRemovals.isEmpty)
        #expect(decoded == AppData())
    }

    @Test @MainActor func libraryStoreDosyayiOkur() throws {
        let name = "test-\(UUID().uuidString).json"
        var data = AppData()
        data.homeHidden = ["seasonal"]
        try JSONEncoder().encode(data).write(to: LibraryStore.fileURL(name))
        defer { try? FileManager.default.removeItem(at: LibraryStore.fileURL(name)) }
        let store = LibraryStore(fileName: name)
        #expect(store.homeHidden == ["seasonal"])
        #expect(store.data == data)
    }
}
