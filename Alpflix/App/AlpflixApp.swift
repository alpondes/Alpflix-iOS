import AVFoundation
import CoreSpotlight
import CoreText
import SwiftUI

@main
struct AlpflixApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var profiles: ProfileStore
    @State private var store: LibraryStore

    init() {
        // Mac'te (13 inç) yazılar, simgeler ve boşluklar büyük (kullanıcı isteği).
        Theme.scale = Platform.isMac ? 1.25 : 1
        let profiles = ProfileStore()
        _profiles = State(initialValue: profiles)
        let store = LibraryStore(fileName: profiles.active.fileName)
        _store = State(initialValue: store)
        LibraryStore.current = store
        // Sessiz düğmesi açıkken de ses gelsin; resim içinde resim ve arka planda ses için.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        let background = UIColor(red: 0x0B / 255, green: 0x0B / 255, blue: 0x0D / 255, alpha: 1)
        let text = UIColor(red: 0xED / 255, green: 0xED / 255, blue: 0xEF / 255, alpha: 1)
        // iOS 26'da özel görünüm başlıkları hiç çizdirmiyordu (2.1): orada sistemin cam çubuğu, yalnız metin rengi.
        if #available(iOS 26.0, *) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.foregroundColor: text]
            UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: text]
        } else {
            let nav = UINavigationBarAppearance()
            nav.configureWithOpaqueBackground()
            nav.backgroundColor = background
            nav.shadowColor = .clear
            nav.largeTitleTextAttributes = [.foregroundColor: text, .font: Self.geist(size: Theme.s(32), weight: .bold)]
            nav.titleTextAttributes = [.foregroundColor: text, .font: Self.geist(size: Theme.s(17), weight: .semibold)]
            UINavigationBar.appearance().standardAppearance = nav
            UINavigationBar.appearance().scrollEdgeAppearance = nav
        }
        // iOS 26'da sekme çubuğu sistemin yüzen cam çubuğu (2.0); öncesinde yarı saydam koyu çubuk.
        if #unavailable(iOS 26.0) {
            let tab = UITabBarAppearance()
            tab.configureWithDefaultBackground()
            tab.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
            tab.backgroundColor = UIColor(red: 0x16 / 255, green: 0x16 / 255, blue: 0x1A / 255, alpha: 0.9)
            UITabBar.appearance().standardAppearance = tab
            UITabBar.appearance().scrollEdgeAppearance = tab
        }
    }

    /// Geist, istenen kalınlıkta; yoksa sistem yazı tipi.
    private static func geist(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let name: String
        switch weight {
        case .black, .heavy: name = "Geist-Black"
        case .bold: name = "Geist-Bold"
        case .semibold: name = "Geist-SemiBold"
        case .medium: name = "Geist-Medium"
        default: name = "Geist-Regular"
        }
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(profiles)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .commands { AlpflixCommands() }
        // Arka plan yenilemesi (9.3): bildirimler ve widget uygulama açılmadan tazelenir.
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BackgroundRefresh.run()
        }
    }
}

/// Oynatıcı açıkken yatay kilit.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock: UIInterfaceOrientationMask = .all

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        AppDelegate.orientationLock
    }

    /// Arka plan indirmesi bitti/ilerledi: iOS uygulamayı uyandırır; oturum yeniden kurulup olaylar alınır.
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        guard identifier == DownloadStore.sessionIdentifier else {
            completionHandler()
            return
        }
        DownloadStore.backgroundCompletion = completionHandler
        _ = DownloadStore.shared
    }

    static func setOrientation(_ mask: UIInterfaceOrientationMask) {
        orientationLock = mask
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
        scene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
    }
}

/// Kaynak listesine gidiş: yapım, bölüm ve (devam ediliyorsa) başlangıç konumu.
/// Platformlar sayfası. Değer tabanlı rota: oradan açılan yapım sayfası aynı yığına eklenir
/// (görünüm tabanlı bağlantıdan değer tabanlı geçiş SwiftUI'da sayfayı geri attırıyordu).
struct PlatformsRoute: Hashable {
    /// Açılacak bölüm (panodan gelince).
    var tab: PlatformTab? = nil
}

/// Kütüphane > İndirilenler.
struct DownloadsRoute: Hashable {}

/// Kişi sayfası.
/// Keşif araçları (3.6): zaman makinesi, dönem makinesi, dünya haritası.
enum DiscoverTool: Hashable {
    case shorts
}

struct PersonRoute: Hashable, Identifiable {
    let id: Int
}

/// Kütüphane alt sayfaları.
enum LibraryRoute: Hashable {
    case lists, list(UUID), following, calendar, stats, hidden, homeLayout, traktImport, downloads, sync, sourceRules, gazette, news, profiles
}

struct SourcesRoute: Hashable {
    let ref: MediaRef
    let imdbId: String?
    let season: Int?
    let episode: Int?
    var episodeTitle: String? = nil
    var startMs: Int64 = 0
    /// Oynatma niyetiyle açıldı (Oynat, İzlemeye devam): kurallara uyan kaynak kendiliğinden oynar (Aşama 7.1).
    var auto: Bool = false

    /// Aynı yer, kendiliğinden seçmeden (Kaynak seç).
    var manual: SourcesRoute {
        var copy = self
        copy.auto = false
        return copy
    }
}

struct RootView: View {
    private var alerts = AppAlert.shared
    @Environment(ProfileStore.self) private var profiles
    @Environment(LibraryStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    private var nav = AppNavigation.shared
    private var finishWatcher = SeriesFinishWatcher.shared

    var body: some View {
        Group {
            if profiles.unlocked {
                tabs
            } else {
                ProfileGate()
            }
        }
        // Wi-Fi eşitlemesi yalnız uygulama ön plandayken çalışır.
        .onAppear {
            LanSyncEngine.shared.configure(store: store, profiles: profiles)
            CloudSyncEngine.shared.configure(store: store, profiles: profiles)
            if nav.debugWrapped != nil { AppNavigation.addSampleEvents(to: store) }
            // Simülatör denetimi: İzlemeye devam et'te örnek bir bölüm (gezinme testleri).
            if ProcessInfo.processInfo.arguments.contains("-alpflixSampleContinue") {
                let sample = MediaRef(tmdbId: 1396, type: .tv, title: "Breaking Bad", posterPath: nil, backdropPath: nil, year: 2008)
                store.saveProgress(sample, imdbId: "tt0903747", season: 1, episode: 1, positionMs: 600_000, durationMs: 3_480_000)
            }
        }
        // Veri kaybına yol açabilecek hatalar (Aşama 4).
        .alert(L.errorTitle, isPresented: Binding(get: { alerts.message != nil }, set: { if !$0 { alerts.message = nil } })) {
            Button(L.ok, role: .cancel) {}
        } message: {
            Text(alerts.message ?? "")
        }
        .onOpenURL { openLink($0) }
        // Spotlight (9.2): iOS 17'de Core Spotlight sonucu; kütüphane değişince dizin yenilenir.
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String, let ref = store.titles[id]?.ref { nav.open(ref) }
        }
        .task(id: store.titles.count) { await SpotlightIndex.update(store) }
        .onChange(of: scenePhase, initial: true) { _, phase in
            LanSyncEngine.shared.setActive(phase == .active)
            if phase == .active { CloudSyncEngine.shared.refresh() }
            if phase == .background { BackgroundRefresh.schedule() }
        }
        // Dizi bitiş kartı (7.7): son bölüm izlenince, oynatıcı kapandıktan sonra bir kez.
        .onChange(of: store.events.count) { _, _ in finishWatcher.check(store) }
        .fullScreenCover(item: Binding(
            get: { finishWatcher.presented.map(FinishCardID.init) },
            set: { if $0 == nil { finishWatcher.dismiss() } }
        )) { card in
            SeriesFinishView(tmdbId: card.id).environment(store)
        }
        // Simülatör denetimi: örnek izlemelerle Wrapped (yalnız "-alpflixWrapped" ile).
        .fullScreenCover(item: Binding(get: { nav.debugWrapped }, set: { nav.debugWrapped = $0 })) { period in
            WrappedView(period: period).environment(store)
        }
        // Simülatör denetimi: örnek videoyla oynatıcı (yalnız "-alpflixPlay" ile).
        .fullScreenCover(item: Binding(get: { nav.debugPlay }, set: { nav.debugPlay = $0 })) { request in
            PlayerView(request: request).environment(store)
        }
    }

    /// Seçili sekmeye yeniden basınca (Mac kenar çubuğu, iPad, iPhone) o sekmenin yığını köke döner; kökteki sayfa
    /// (ör. Ana Sayfa) canlı kaldığı için kaydırma yeri korunur (3.37).
    private var selection: Binding<Int> {
        Binding(get: { nav.selection }, set: { nav.select($0) })
    }

    private var homePath: Binding<NavigationPath> {
        Binding(get: { nav.homePath }, set: { nav.homePath = $0 })
    }

    private func path(_ tab: Int) -> Binding<NavigationPath> {
        Binding(get: { nav.paths[tab] ?? NavigationPath() }, set: { nav.paths[tab] = $0 })
    }

    /// Widget'a dokunuldu (8.1): yapım sayfası Ana Sayfa'da açılır.
    private func openLink(_ url: URL) {
        guard let link = WidgetLink.parse(url) else { return }
        let ref = store.titles["\(link.type.rawValue):\(link.tmdbId)"]?.ref
            ?? MediaRef(tmdbId: link.tmdbId, type: link.type, title: "", posterPath: nil, backdropPath: nil, year: nil)
        nav.open(ref)
    }

    /// iOS 18+: geniş pencerede (iPad, Mac) kenar çubuğuna dönüşebilen sekmeler; iPhone'da alt çubuk aynı kalır.
    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: selection) {
                // Alptrack'teki gibi gruplu kenar çubuğu (iPad, Mac); iPhone'da alt çubuk aynı.
                TabSection(L.sidebarBrowse) {
                    Tab(L.tabHome, systemImage: "house", value: 0) { stack(HomeView(), path: homePath) }
                    Tab(L.tabDiscover, systemImage: "safari", value: 1) { stack(DiscoverView(), path: path(1)) }
                    Tab(L.tabSearch, systemImage: "magnifyingglass", value: 2) { stack(SearchView(), path: path(2)) }
                }
                TabSection(L.sidebarYou) {
                    Tab(L.tabLibrary, systemImage: "rectangle.stack", value: 3) { stack(LibraryView(), path: path(3)) }
                    Tab(L.tabSettings, systemImage: "gearshape", value: 4) { stack(SettingsView(), path: path(4)) }
                }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else {
            TabView(selection: selection) {
                stack(HomeView(), path: homePath).tabItem { Label(L.tabHome, systemImage: "house") }.tag(0)
                tab(DiscoverView(), L.tabDiscover, "safari", 1).tag(1)
                tab(SearchView(), L.tabSearch, "magnifyingglass", 2).tag(2)
                tab(LibraryView(), L.tabLibrary, "rectangle.stack", 3).tag(3)
                tab(SettingsView(), L.tabSettings, "gearshape", 4).tag(4)
            }
        }
    }

    private func tab<V: View>(_ content: V, _ title: String, _ icon: String, _ index: Int) -> some View {
        stack(content, path: path(index)).tabItem { Label(title, systemImage: icon) }
    }

    /// Sekme yığını; Ana Sayfa'nınki widget bağlantıları için yol tutar (8.1).
    @ViewBuilder
    private func stack<V: View>(_ content: V, path: Binding<NavigationPath>? = nil) -> some View {
        if let path {
            NavigationStack(path: path) { content.background(AmbientBackground()).modifier(AppDestinations()) }
        } else {
            NavigationStack { content.background(AmbientBackground()).modifier(AppDestinations()) }
        }
    }
}

/// Bütün sekmelerin ortak gezinme hedefleri. Sayfa yalnız değerle açılır (`NavigationLink(value:)` ya da yola ekleme):
/// `NavigationLink { Görünüm }` ve `navigationDestination(item:)` yolun dışında kalır, sonra açılan sayfa onun ALTINA girer
/// (eski ekran görünür, yenisi ancak geri çıkınca; 3.38.1).
struct AppDestinations: ViewModifier {
    func body(content: Content) -> some View {
        content
            .navigationDestination(for: MediaRef.self) { DetailView(ref: $0) }
            .navigationDestination(for: SourcesRoute.self) { SourcesView(route: $0) }
            .navigationDestination(for: PlatformsRoute.self) { PlatformsView(initialTab: $0.tab) }
            .navigationDestination(for: DownloadsRoute.self) { _ in DownloadsView() }
            .navigationDestination(for: PersonRoute.self) { PersonView(personId: $0.id) }
            .navigationDestination(for: RowGridRoute.self) { RowGridView(title: $0.title, items: $0.items) }
            .navigationDestination(for: NewsTarget.self) { $0.destination }
            .navigationDestination(for: DiscoverTool.self) { tool in
                switch tool {
                case .shorts: ShortsView()
                }
            }
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .lists: ListsView()
                case .list(let id): ListDetailView(listId: id)
                case .following: FollowingView()
                case .calendar: CalendarView()
                case .stats: StatsView()
                case .hidden: HiddenTitlesView()
                case .homeLayout: HomeLayoutView()
                case .traktImport: TraktImportView()
                case .downloads: DownloadsView()
                case .sync: SyncView()
                case .sourceRules: SourceRulesView()
                case .news: NewsView()
                case .gazette: GazetteView()
                case .profiles: ProfilesView()
                }
            }
    }
}

/// Dizi bitiş kartı sunumu için kimlik.
struct FinishCardID: Identifiable {
    let id: Int
}
