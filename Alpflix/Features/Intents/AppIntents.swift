import AppIntents
import CoreSpotlight
import Foundation
import SwiftUI

// Kestirmeler ve Spotlight (Aşama 9.2). App Intents meta verisi derlemede okunduğu için başlıklar ve
// kestirme cümleleri bu dosyada sabit Türkçe metindir (`L`'ye taşınamaz).

/// Kütüphanedeki bir yapım (Kestirmeler parametresi, Spotlight sonucu).
struct TitleEntity: AppEntity, Identifiable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Yapım"
    static var defaultQuery = TitleQuery()

    /// MediaRef.id: "tv:1399", "movie:27205".
    let id: String
    let title: String
    let year: Int?
    let isSeries: Bool

    var displayRepresentation: DisplayRepresentation {
        let kind = isSeries ? "Dizi" : "Film"
        let subtitle = year.map { "\(kind) · \($0)" } ?? kind
        return DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
    }

    init(_ ref: MediaRef) {
        id = ref.id
        title = ref.title
        year = ref.year
        isSeries = ref.type == .tv
    }
}

struct TitleQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [TitleEntity] {
        await MainActor.run {
            guard let store = LibraryStore.current else { return [] }
            return identifiers.compactMap { store.titles[$0].map { TitleEntity($0.ref) } }
        }
    }

    func entities(matching string: String) async throws -> [TitleEntity] {
        await MainActor.run {
            guard let store = LibraryStore.current else { return [] }
            return IntentSearch.match(Array(store.titles.values.map(\.ref)), query: string).map(TitleEntity.init)
        }
    }

    func suggestedEntities() async throws -> [TitleEntity] {
        await MainActor.run {
            guard let store = LibraryStore.current else { return [] }
            return IntentSearch.suggestions(store).map(TitleEntity.init)
        }
    }
}

/// Kütüphanede ad araması (Türkçe büyük/küçük harf ve aksan duyarsız), öneriler.
enum IntentSearch {
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "ı", with: "i")
    }

    static func match(_ refs: [MediaRef], query: String) -> [MediaRef] {
        let q = fold(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return [] }
        let hits = refs.filter { fold($0.title).contains(q) }
        // Önce adı sorguyla başlayanlar, sonra ada göre.
        return hits.sorted { a, b in
            let pa = fold(a.title).hasPrefix(q), pb = fold(b.title).hasPrefix(q)
            return pa != pb ? pa : a.title.localizedCompare(b.title) == .orderedAscending
        }
    }

    /// Öneriler: izlenen diziler ve izleyeceklerim (en çok 20).
    @MainActor
    static func suggestions(_ store: LibraryStore) -> [MediaRef] {
        var out = store.recentSeries().map(\.0).filter { !$0.title.isEmpty }
        for ref in store.titles(with: .PLAN_TO_WATCH).map(\.ref) where !out.contains(where: { $0.id == ref.id }) { out.append(ref) }
        return Array(out.prefix(20))
    }
}

/// "Sıradaki bölümü oynat": dizi verilmezse en son izlenen; yarım kalan bölüm kaldığı yerden.
struct PlayNextEpisodeIntent: AppIntent {
    static var title: LocalizedStringResource = "Sıradaki bölümü oynat"
    static var description = IntentDescription("Bir dizinin sıradaki bölümünü kaynak kurallarına göre açar; dizi seçilmezse en son izlediğin.")
    static var openAppWhenRun = true

    @Parameter(title: "Dizi")
    var series: TitleEntity?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let store = LibraryStore.current else { return .result(dialog: "Alpflix hazır değil.") }
        let tmdbId = series.flatMap { Int($0.id.split(separator: ":").last ?? "") }
        guard let route = await NextUp.route(store, tmdbId: tmdbId) else {
            return .result(dialog: "Sıradaki bölüm bulunamadı.")
        }
        AppNavigation.shared.open(route)
        return .result(dialog: "\(route.ref.title) açılıyor.")
    }
}

/// "Alpflix'te aç": yapım sayfası. Spotlight sonucuna dokununca da bu çalışır (OpenIntent).
struct OpenTitleIntent: OpenIntent {
    static var title: LocalizedStringResource = "Yapımı aç"
    static var description = IntentDescription("Kütüphanendeki bir film ya da dizinin sayfasını açar.")
    static var openAppWhenRun = true

    @Parameter(title: "Yapım")
    var target: TitleEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        if let ref = LibraryStore.current?.titles[target.id]?.ref { AppNavigation.shared.open(ref) }
        return .result()
    }
}

struct AlpflixShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayNextEpisodeIntent(),
            phrases: [
                "\(.applicationName) ile sıradaki bölümü oynat",
                "\(.applicationName) sıradaki bölüm",
            ],
            shortTitle: "Sıradaki bölüm",
            systemImageName: "play.circle"
        )
        AppShortcut(
            intent: OpenTitleIntent(),
            phrases: ["\(.applicationName) ile \(\.$target) aç"],
            shortTitle: "Yapımı aç",
            systemImageName: "film"
        )
    }
}

/// Sıradaki bölümün kaynak yolu (İzlemeye devam et ile aynı kural).
enum NextUp {
    @MainActor
    static func route(_ store: LibraryStore, tmdbId: Int?) async -> SourcesRoute? {
        // Yarım kalan (dizi verildiyse o dizinin) bölüm ya da film.
        let resume = store.resumeItems().first { p in tmdbId.map { p.ref.type == .tv && p.ref.tmdbId == $0 } ?? true }
        let series = tmdbId ?? store.recentSeries().first?.0.tmdbId
        if let resume, tmdbId != nil || resume.updatedAt >= (store.recentSeries().first?.1 ?? .distantPast) {
            return SourcesRoute(ref: store.titles[resume.ref.id]?.ref ?? resume.ref, imdbId: resume.imdbId, season: resume.season,
                                episode: resume.episode, startMs: resume.positionMs, auto: true)
        }
        guard let series, let detail = try? await TMDBClient.shared.detail(.tv, series) else { return nil }
        let aired = NextEpisode.aired(seasons: detail.regularSeasons, last: detail.lastEpisodeToAir)
        guard let next = NextEpisode.target(aired: aired, watched: store.watchedEpisodes(series)) else { return nil }
        return SourcesRoute(ref: detail.ref(.tv), imdbId: detail.imdb, season: next.season, episode: next.episode, auto: true)
    }
}

/// Spotlight: kütüphanedeki yapımlar aranabilir. iOS 18'de App Intents varlığı olarak (dokununca `OpenTitleIntent`),
/// iOS 17'de Core Spotlight öğesi olarak (dokununca `onContinueUserActivity`).
@available(iOS 18.0, *)
extension TitleEntity: IndexedEntity {}

enum SpotlightIndex {
    static let domain = "com.alpflix.ios.library"

    @MainActor
    static func update(_ store: LibraryStore) async {
        let refs = store.titles.values.map(\.ref).filter { !$0.title.isEmpty }
        if #available(iOS 18.0, *) {
            try? await CSSearchableIndex.default().deleteAllSearchableItems()
            try? await CSSearchableIndex.default().indexAppEntities(refs.map(TitleEntity.init))
        } else {
            let items = refs.map { ref -> CSSearchableItem in
                let attributes = CSSearchableItemAttributeSet(contentType: .content)
                attributes.title = ref.title
                attributes.contentDescription = [ref.type == .tv ? "Dizi" : "Film", ref.year.map(String.init)].compactMap { $0 }.joined(separator: " · ")
                return CSSearchableItem(uniqueIdentifier: ref.id, domainIdentifier: domain, attributeSet: attributes)
            }
            try? await CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domain])
            try? await CSSearchableIndex.default().indexSearchableItems(items)
        }
    }
}
