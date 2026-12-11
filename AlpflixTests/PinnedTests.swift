import Foundation
import Testing
@testable import Alpflix

/// Ana sayfaya sabitlenenler (Aşama 8.8).
struct PinnedTests {
    private let a = MediaRef(tmdbId: 1, type: .tv, title: "A", posterPath: nil, backdropPath: nil, year: nil)
    private let b = MediaRef(tmdbId: 2, type: .movie, title: "B", posterPath: nil, backdropPath: nil, year: nil)

    @Test func oldDataHasNoPins() throws {
        let data = try JSONDecoder().decode(AppData.self, from: Data(#"{"homeOrder": ["trending"]}"#.utf8))
        #expect(data.pinned.isEmpty)
        #expect(data.homeOrder == ["trending"])
    }

    @Test func newRowsTakeDefaultPlace() {
        // Önceki sürümde kaydedilmiş tam sıra (Sabitlenenler yok): en üste girer, kullanıcının sırası korunur.
        let old = HomeRow.allCases.filter { $0 != .pinned }.reversed().map(\.rawValue)
        let rows = LibraryStore.homeRows(saved: Array(old))
        #expect(rows == [.pinned] + old.compactMap(HomeRow.init(rawValue:)))
        #expect(LibraryStore.homeRows(saved: []) == HomeRow.allCases)
        // Kullanıcı taşıdıysa yerinde kalır.
        let moved = HomeRow.allCases.filter { $0 != .pinned }.map(\.rawValue) + ["pinned"]
        #expect(LibraryStore.homeRows(saved: moved).last == .pinned)
    }

    @Test @MainActor func togglesAndPersists() throws {
        let name = "test-\(UUID().uuidString).json"
        defer { try? FileManager.default.removeItem(at: LibraryStore.fileURL(name)) }
        let store = LibraryStore(fileName: name)
        store.togglePin(a)
        store.togglePin(b)
        #expect(store.pinned.map(\.id) == [b.id, a.id])
        #expect(store.isPinned(a))
        store.togglePin(a)
        #expect(!store.isPinned(a))
        #expect(store.data.pinned.map(\.id) == [b.id])
    }
}
