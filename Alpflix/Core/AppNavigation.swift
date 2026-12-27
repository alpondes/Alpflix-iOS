import Observation
import SwiftUI

/// Seçili sekme ve arama isteği (Aşama 6): Mac menü komutları ve ⌘ kısayolları da buradan sekme değiştirir.
@MainActor
@Observable
final class AppNavigation {
    static let shared = AppNavigation()

    /// 0 Ana Sayfa, 1 Keşfet, 2 Ara, 3 Kütüphane, 4 Ayarlar. Simülatör denetimi "-alpflixTab 2" ile başlatabilir.
    var selection: Int = {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-alpflixTab"), i + 1 < args.count, let tab = Int(args[i + 1]) { return tab }
        return 0
    }()

    /// Ana Sayfa yığını (widget bağlantısıyla yapım sayfası açmak için; 8.1). Simülatör denetimi
    /// "-alpflixOpen movie:771" ile yapım sayfasını açık başlatabilir.
    var homePath: NavigationPath = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-alpflixOpen"), i + 1 < args.count else { return NavigationPath() }
        // Simülatör denetimi: "stats", "calendar" gibi kütüphane sayfaları da (3.36).
        switch args[i + 1] {
        case "stats": return NavigationPath([LibraryRoute.stats])
        case "calendar": return NavigationPath([LibraryRoute.calendar])
        case "lists": return NavigationPath([LibraryRoute.lists])
        case "news": return NavigationPath([LibraryRoute.news])
        default: break
        }
        let parts = args[i + 1].split(separator: ":")
        guard parts.count == 2, let type = MediaType(rawValue: String(parts[0])), let id = Int(parts[1]) else { return NavigationPath() }
        return NavigationPath([MediaRef(tmdbId: id, type: type, title: "", posterPath: nil, backdropPath: nil, year: nil)])
    }()

    /// Diğer sekmelerin yığınları (1–4; Ana Sayfa `homePath`).
    var paths: [Int: NavigationPath] = [:]

    /// Sekme seçimi: zaten seçili sekmeye basılırsa yığını köke döner (3.37).
    func select(_ tab: Int) {
        if tab == selection {
            if tab == 0 { homePath = NavigationPath() } else { paths[tab] = NavigationPath() }
        }
        selection = tab
    }

    func open(_ ref: MediaRef) {
        selection = 0
        homePath = NavigationPath([ref])
    }

    /// Simülatör denetimi: "-alpflixPlay <adres>" ile oynatıcı örnek videoyla açılır (oynatıcı ekran görüntüsü için).
    var debugPlay: PlayRequest? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-alpflixPlay"), i + 1 < args.count, let url = URL(string: args[i + 1]) else { return nil }
        let ref = MediaRef(tmdbId: 1396, type: .tv, title: "Breaking Bad", posterPath: nil, backdropPath: nil, year: 2008)
        return PlayRequest(ref: ref, imdbId: "tt0903747", season: 1, episode: 1, episodeTitle: "Pilot", url: url, bingeGroup: nil, startMs: 0)
    }()

    /// Simülatör denetimi: "-alpflixDenetimlerAcik" ile oynatıcı düğmeleri kendiliğinden gizlenmez.
    static let keepControls = ProcessInfo.processInfo.arguments.contains("-alpflixDenetimlerAcik")

    /// Simülatör denetimi: "-alpflixWrapped" örnek izlemelerle Wrapped'i açar (taşma denetimi; 3.38.2).
    var debugWrapped: RecapPeriod? = ProcessInfo.processInfo.arguments.contains("-alpflixWrapped") ? RecapPeriod() : nil

    /// Wrapped denetimi için örnek izlemeler (adlar ve afişler TMDB'den gelir).
    static func addSampleEvents(to store: LibraryStore) {
        func ref(_ id: Int, _ type: MediaType) -> MediaRef {
            MediaRef(tmdbId: id, type: type, title: "", posterPath: nil, backdropPath: nil, year: nil)
        }
        let now = Date()
        for (i, id) in [1396, 1399, 66732].enumerated() {
            let episodes = (1...(6 - i)).map { EpisodeRef(season: 1, episode: $0) }
            store.markEpisodes(ref(id, .tv), episodes, imdbId: nil, at: now.addingTimeInterval(-Double(i) * 86_400))
        }
        for (i, id) in [671, 603, 27205, 157336].enumerated() {
            store.setWatched(ref(id, .movie), watched: true, at: now.addingTimeInterval(-Double(i) * 86_400))
        }
    }

    /// Kestirmeden sıradaki bölüm (9.2): yapım sayfası ve üstünde kaynaklar (kurallara uyan kendiliğinden oynar).
    func open(_ route: SourcesRoute) {
        selection = 0
        var path = NavigationPath()
        path.append(route.ref)
        path.append(route)
        homePath = path
    }

    /// ⌘F: arama sekmesine geçilir ve arama alanı odaklanır (her istekte artar).
    var searchRequest = 0

    func showSearch() {
        selection = 2
        searchRequest += 1
    }
}

/// Mac menü çubuğu (iPad'de klavye kısayolları listesi): Git menüsü, ⌘1–5 sekmeler, ⌘F arama, ⌘, ayarlar.
struct AlpflixCommands: Commands {
    var body: some Commands {
        CommandMenu(L.menuGo) {
            Button(L.tabHome) { AppNavigation.shared.select(0) }.keyboardShortcut("1", modifiers: .command)
            Button(L.tabDiscover) { AppNavigation.shared.select(1) }.keyboardShortcut("2", modifiers: .command)
            Button(L.tabSearch) { AppNavigation.shared.select(2) }.keyboardShortcut("3", modifiers: .command)
            Button(L.tabLibrary) { AppNavigation.shared.select(3) }.keyboardShortcut("4", modifiers: .command)
            Button(L.tabSettings) { AppNavigation.shared.select(4) }.keyboardShortcut("5", modifiers: .command)
            Divider()
            Button(L.menuFind) { AppNavigation.shared.showSearch() }.keyboardShortcut("f", modifiers: .command)
        }
        CommandGroup(replacing: .appSettings) {
            Button(L.menuSettings) { AppNavigation.shared.selection = 4 }.keyboardShortcut(",", modifiers: .command)
        }
    }
}
