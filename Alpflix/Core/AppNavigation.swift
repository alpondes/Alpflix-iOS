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

    /// Ana Sayfa yığını (widget bağlantısıyla yapım sayfası açmak için; 8.1).
    var homePath = NavigationPath()

    func open(_ ref: MediaRef) {
        selection = 0
        homePath = NavigationPath([ref])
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
            Button(L.tabHome) { AppNavigation.shared.selection = 0 }.keyboardShortcut("1", modifiers: .command)
            Button(L.tabDiscover) { AppNavigation.shared.selection = 1 }.keyboardShortcut("2", modifiers: .command)
            Button(L.tabSearch) { AppNavigation.shared.selection = 2 }.keyboardShortcut("3", modifiers: .command)
            Button(L.tabLibrary) { AppNavigation.shared.selection = 3 }.keyboardShortcut("4", modifiers: .command)
            Button(L.tabSettings) { AppNavigation.shared.selection = 4 }.keyboardShortcut("5", modifiers: .command)
            Divider()
            Button(L.menuFind) { AppNavigation.shared.showSearch() }.keyboardShortcut("f", modifiers: .command)
        }
        CommandGroup(replacing: .appSettings) {
            Button(L.menuSettings) { AppNavigation.shared.selection = 4 }.keyboardShortcut(",", modifiers: .command)
        }
    }
}
