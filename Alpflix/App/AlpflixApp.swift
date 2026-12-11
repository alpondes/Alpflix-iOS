import AVFoundation
import CoreText
import SwiftUI

@main
struct AlpflixApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var profiles: ProfileStore
    @State private var store: LibraryStore

    init() {
        let profiles = ProfileStore()
        _profiles = State(initialValue: profiles)
        _store = State(initialValue: LibraryStore(fileName: profiles.active.fileName))
        // Sessiz düğmesi açıkken de ses gelsin; resim içinde resim ve arka planda ses için.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        let background = UIColor(red: 0x12 / 255, green: 0x10 / 255, blue: 0x14 / 255, alpha: 1)
        let text = UIColor(red: 0xED / 255, green: 0xE8 / 255, blue: 0xE3 / 255, alpha: 1)
        // iOS 26'da özel görünüm başlıkları hiç çizdirmiyordu (2.1): orada sistemin cam çubuğu, yalnız metin rengi.
        if #available(iOS 26.0, *) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.foregroundColor: text]
            UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: text]
        } else {
            let nav = UINavigationBarAppearance()
            nav.configureWithOpaqueBackground()
            nav.backgroundColor = background
            nav.shadowColor = .clear
            nav.largeTitleTextAttributes = [.foregroundColor: text, .font: Self.archivo(size: 32, weight: 700)]
            nav.titleTextAttributes = [.foregroundColor: text, .font: Self.archivo(size: 17, weight: 650)]
            UINavigationBar.appearance().standardAppearance = nav
            UINavigationBar.appearance().scrollEdgeAppearance = nav
        }
        // iOS 26'da sekme çubuğu sistemin yüzen cam çubuğu (2.0); öncesinde yarı saydam koyu çubuk.
        if #unavailable(iOS 26.0) {
            let tab = UITabBarAppearance()
            tab.configureWithDefaultBackground()
            tab.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
            tab.backgroundColor = UIColor(red: 0x19 / 255, green: 0x16 / 255, blue: 0x1B / 255, alpha: 0.72)
            UITabBar.appearance().standardAppearance = tab
            UITabBar.appearance().scrollEdgeAppearance = tab
        }
    }

    /// Archivo değişken yazı tipi, istenen kalınlıkta ("wght" ekseni); yoksa sistemin kalını.
    private static func archivo(size: CGFloat, weight: CGFloat) -> UIFont {
        guard let base = UIFont(name: "Archivo", size: size) else { return .boldSystemFont(ofSize: size) }
        let wght = 0x77676874 // 'wght'
        let variation = UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = base.fontDescriptor.addingAttributes([variation: [wght: weight]])
        return UIFont(descriptor: descriptor, size: size)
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
struct PersonRoute: Hashable {
    let id: Int
}

/// Kütüphane alt sayfaları.
enum LibraryRoute: Hashable {
    case lists, list(UUID), following, calendar, stats, hidden, homeLayout, traktImport, downloads, sync, sourceRules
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

    var body: some View {
        Group {
            if profiles.unlocked {
                tabs
            } else {
                ProfileGate()
            }
        }
        // Wi-Fi eşitlemesi yalnız uygulama ön plandayken çalışır.
        .onAppear { LanSyncEngine.shared.configure(store: store, profiles: profiles) }
        // Veri kaybına yol açabilecek hatalar (Aşama 4).
        .alert(L.errorTitle, isPresented: Binding(get: { alerts.message != nil }, set: { if !$0 { alerts.message = nil } })) {
            Button(L.ok, role: .cancel) {}
        } message: {
            Text(alerts.message ?? "")
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            LanSyncEngine.shared.setActive(phase == .active)
        }
    }

    private var selection: Binding<Int> {
        Binding(get: { nav.selection }, set: { nav.selection = $0 })
    }

    /// iOS 18+: geniş pencerede (iPad, Mac) kenar çubuğuna dönüşebilen sekmeler; iPhone'da alt çubuk aynı kalır.
    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: selection) {
                Tab(L.tabHome, systemImage: "house", value: 0) { stack(HomeView()) }
                Tab(L.tabDiscover, systemImage: "safari", value: 1) { stack(DiscoverView()) }
                Tab(L.tabSearch, systemImage: "magnifyingglass", value: 2) { stack(SearchView()) }
                Tab(L.tabLibrary, systemImage: "rectangle.stack", value: 3) { stack(LibraryView()) }
                Tab(L.tabSettings, systemImage: "gearshape", value: 4) { stack(SettingsView()) }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else {
            TabView(selection: selection) {
                tab(HomeView(), L.tabHome, "house").tag(0)
                tab(DiscoverView(), L.tabDiscover, "safari").tag(1)
                tab(SearchView(), L.tabSearch, "magnifyingglass").tag(2)
                tab(LibraryView(), L.tabLibrary, "rectangle.stack").tag(3)
                tab(SettingsView(), L.tabSettings, "gearshape").tag(4)
            }
        }
    }

    private func tab<V: View>(_ content: V, _ title: String, _ icon: String) -> some View {
        stack(content).tabItem { Label(title, systemImage: icon) }
    }

    private func stack<V: View>(_ content: V) -> some View {
        NavigationStack {
            content
                .background(Theme.background.ignoresSafeArea())
                .navigationDestination(for: MediaRef.self) { DetailView(ref: $0) }
                .navigationDestination(for: SourcesRoute.self) { SourcesView(route: $0) }
                .navigationDestination(for: PlatformsRoute.self) { PlatformsView(initialTab: $0.tab) }
                .navigationDestination(for: DownloadsRoute.self) { _ in DownloadsView() }
                .navigationDestination(for: PersonRoute.self) { PersonView(personId: $0.id) }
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
                    }
                }
        }
    }
}
