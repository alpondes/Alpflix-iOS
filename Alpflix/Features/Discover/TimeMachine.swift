import MapKit
import SwiftUI

/// Zaman makinesi hesapları (Android `TimeMachine` ile aynı; testli).
enum TimeMachine {
    /// TMDB'de anlamlı veri bu yıldan sonra başlar.
    static let firstYear = 1920

    static func years(currentYear: Int) -> ClosedRange<Int> { firstYear...(currentYear + 1) }

    static func clampYear(_ year: Int, currentYear: Int) -> Int { min(max(year, firstYear), currentYear + 1) }

    /// Onlu yıllar ve her birinin varsayılan yılı (on yılın ortası, bugünü geçmez).
    static func decades(currentYear: Int) -> [(start: Int, year: Int)] {
        stride(from: firstYear, through: currentYear, by: 10).map { (start: $0, year: min($0 + 5, currentYear)) }
    }

    /// Ayın ilk ve son günü ("yyyy-MM-dd").
    static func monthRange(year: Int, month: Int) -> (from: String, to: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let first = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return (String(format: "%04d-%02d-01", year, month), String(format: "%04d-%02d-%02d", year, month, days))
    }

    /// İki listeyi sırayla karıştırır (biri biterse diğeri devam eder).
    static func interleave<T>(_ a: [T], _ b: [T]) -> [T] {
        var out: [T] = []
        for i in 0..<max(a.count, b.count) {
            if i < a.count { out.append(a[i]) }
            if i < b.count { out.append(b[i]) }
        }
        return out
    }
}

/// Keşfet araçlarının tür süzgeci.
enum ToolMedia: String, CaseIterable, Identifiable {
    case all, movie, tv
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return L.all
        case .movie: return L.movies
        case .tv: return L.series
        }
    }
    var type: MediaType? { self == .all ? nil : (self == .movie ? .movie : .tv) }
}

/// Zaman makinesi (Android ile aynı): seçilen yılın her ayında çıkan film ve diziler; on yıl kısayolları.
struct TimeMachineView: View {
    private static let currentYear = Calendar.current.component(.year, from: Date())
    @State private var year = TimeMachineView.currentYear - 10
    @State private var media: ToolMedia = .all

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button { year = TimeMachine.clampYear(year - 1, currentYear: Self.currentYear) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel(L.timeMachinePrevious)
                    Spacer()
                    Text(String(year)).font(Theme.display(40)).foregroundStyle(Theme.text).monospacedDigit()
                    Spacer()
                    Button { year = TimeMachine.clampYear(year + 1, currentYear: Self.currentYear) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel(L.timeMachineNext)
                }
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, Theme.gutter)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TimeMachine.decades(currentYear: Self.currentYear), id: \.start) { d in
                            chip(L.timeMachineDecade(d.start), selected: year / 10 * 10 == d.start) { year = d.year }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
                Picker("", selection: $media) { ForEach(ToolMedia.allCases) { Text($0.label).tag($0) } }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Theme.gutter)
                ForEach(1...12, id: \.self) { month in
                    MonthRow(year: year, month: month, media: media).id("\(year)-\(month)-\(media.rawValue)")
                }
            }
            .padding(.vertical, 12)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.timeMachineTitle)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.body(14))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(selected ? Theme.accent : Theme.surfaceHigh, in: Capsule())
                .foregroundStyle(selected ? Theme.onAccent : Theme.text)
        }
        .buttonStyle(.plain)
    }

    private struct MonthRow: View {
        let year: Int
        let month: Int
        let media: ToolMedia
        @State private var items: [MediaRef]?
        @State private var failed = false

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: WrappedText.monthName(month)).padding(.horizontal, Theme.gutter)
                if let items {
                    if items.isEmpty {
                        Text(L.timeMachineEmptyMonth).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(items) { ref in
                                    NavigationLink(value: ref) { PosterCard(ref: ref, subtitle: ref.year.map(String.init)) }.buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, Theme.gutter)
                        }
                    }
                } else if failed {
                    MessageView(text: L.loadFailed) { Task { await load() } }
                } else {
                    ProgressView().tint(Theme.accent).padding(.horizontal, Theme.gutter).frame(height: 60)
                }
            }
            .task { await load() }
        }

        private func load() async {
            failed = false
            let range = TimeMachine.monthRange(year: year, month: month)
            let today = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
            do {
                async let movies: [MediaRef] = media == .tv ? [] : TMDBClient.shared.releasedBetween(.movie, from: range.from, to: range.to, today: today)
                async let series: [MediaRef] = media == .movie ? [] : TMDBClient.shared.releasedBetween(.tv, from: range.from, to: range.to, today: today)
                items = TimeMachine.interleave(try await movies, try await series)
            } catch {
                failed = true
            }
        }
    }
}

/// Dönem makinesi (Android `StoryEras` ile aynı): hikâyesi o dönemde geçen yapımlar (TMDB konu etiketleri).
struct StoryEra: Identifiable, Hashable {
    let key: String
    let keywords: [String]
    var id: String { key }
}

enum StoryEras {
    static let all: [StoryEra] = [
        StoryEra(key: "prehistory", keywords: ["prehistoric", "caveman"]),
        StoryEra(key: "ancient_egypt", keywords: ["ancient egypt"]),
        StoryEra(key: "ancient_greece", keywords: ["ancient greece"]),
        StoryEra(key: "ancient_rome", keywords: ["ancient rome", "roman empire"]),
        StoryEra(key: "vikings", keywords: ["vikings (norsemen)", "viking"]),
        StoryEra(key: "middle_ages", keywords: ["middle ages", "medieval"]),
        StoryEra(key: "feudal_japan", keywords: ["feudal japan", "samurai"]),
        StoryEra(key: "ottoman", keywords: ["ottoman empire"]),
        StoryEra(key: "renaissance", keywords: ["renaissance"]),
        StoryEra(key: "eighteenth", keywords: ["18th century"]),
        StoryEra(key: "victorian", keywords: ["victorian england", "19th century"]),
        StoryEra(key: "wild_west", keywords: ["wild west"]),
        StoryEra(key: "civil_war", keywords: ["american civil war"]),
        StoryEra(key: "ww1", keywords: ["world war i"]),
        StoryEra(key: "twenties", keywords: ["1920s"]),
        StoryEra(key: "thirties", keywords: ["1930s", "great depression"]),
        StoryEra(key: "ww2", keywords: ["world war ii"]),
        StoryEra(key: "fifties", keywords: ["1950s"]),
        StoryEra(key: "sixties", keywords: ["1960s"]),
        StoryEra(key: "cold_war", keywords: ["cold war"]),
        StoryEra(key: "seventies", keywords: ["1970s"]),
        StoryEra(key: "eighties", keywords: ["1980s"]),
        StoryEra(key: "nineties", keywords: ["1990s"]),
        StoryEra(key: "near_future", keywords: ["near future"]),
        StoryEra(key: "dystopia", keywords: ["dystopia"]),
        StoryEra(key: "far_future", keywords: ["distant future", "space colony"]),
    ]
}

struct EraMachineView: View {
    @State private var selected = "twenties"
    @State private var media: ToolMedia = .all
    @State private var items: [MediaRef]?
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L.storyEraHint).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(StoryEras.all) { era in
                                Button { selected = era.key } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(L.storyEraNames[era.key]?.name ?? era.key).font(Theme.body(14).weight(.semibold))
                                        Text(L.storyEraNames[era.key]?.span ?? "").font(Theme.mono(11)).opacity(0.75)
                                    }
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .background(selected == era.key ? Theme.accent : Theme.surfaceHigh, in: RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(selected == era.key ? Theme.onAccent : Theme.text)
                                }
                                .buttonStyle(.plain)
                                .id(era.key)
                            }
                        }
                        .padding(.horizontal, Theme.gutter)
                    }
                    .onAppear { proxy.scrollTo(selected, anchor: .center) }
                }
                Picker("", selection: $media) { ForEach(ToolMedia.allCases) { Text($0.label).tag($0) } }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Theme.gutter)
                if let items {
                    if items.isEmpty {
                        Text(L.timeMachineEmptyMonth).font(Theme.body(14)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
                    }
                    PosterGrid(items: items, trailerPreviews: true).padding(.horizontal, Theme.gutter)
                } else if failed {
                    MessageView(text: L.loadFailed) { Task { await load() } }
                } else {
                    ProgressView().tint(Theme.accent).frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            .padding(.vertical, 12)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.storyEraTitle)
        .task(id: "\(selected)-\(media.rawValue)") { await load() }
    }

    private func load() async {
        items = nil
        failed = false
        guard let era = StoryEras.all.first(where: { $0.key == selected }) else { return }
        do {
            items = try await TMDBClient.shared.keywordTitles(era.keywords, type: media.type)
        } catch {
            failed = true
        }
    }
}

/// Dünya haritası (MapKit): ülkeye dokun ya da listeden seç; o ülkenin popüler ve yeni film/dizileri (Android ile aynı).
struct WorldMapView: View {
    @State private var countries: [(code: String, name: String)] = []
    @State private var selected: String?
    @State private var rows: [String: [MediaRef]] = [:]
    @State private var loading = false
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30, longitude: 20),
        span: MKCoordinateSpan(latitudeDelta: 110, longitudeDelta: 170)
    ))

    private var selectedName: String? {
        selected.flatMap { code in countries.first { $0.code == code }?.name ?? code }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L.worldMapHint).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
                MapReader { proxy in
                    Map(position: $camera, interactionModes: [.pan, .zoom])
                        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                        .onTapGesture { point in
                            guard let coordinate = proxy.convert(point, from: .local) else { return }
                            Task { await pick(coordinate) }
                        }
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius))
                .overlay(GlassBorder())
                .padding(.horizontal, Theme.gutter)
                .accessibilityLabel(L.worldMapDescription)
                Menu {
                    ForEach(countries, id: \.code) { c in
                        Button(c.name) { select(c.code) }
                    }
                } label: {
                    Label(selectedName ?? L.worldMapPick, systemImage: "globe")
                        .font(Theme.body(15).weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Theme.surfaceHigh, in: Capsule())
                        .foregroundStyle(Theme.text)
                }
                .padding(.horizontal, Theme.gutter)
                if loading {
                    ProgressView().tint(Theme.accent).frame(maxWidth: .infinity)
                } else if selected != nil {
                    if rows.values.allSatisfy(\.isEmpty) {
                        Text(L.worldMapEmpty).font(Theme.body(14)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
                    }
                    MediaRow(title: L.worldMapPopularMovies, items: rows["pm"] ?? [])
                    MediaRow(title: L.worldMapPopularSeries, items: rows["ps"] ?? [])
                    MediaRow(title: L.worldMapNewMovies, items: rows["nm"] ?? [])
                    MediaRow(title: L.worldMapNewSeries, items: rows["ns"] ?? [])
                }
            }
            .padding(.vertical, 12)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.worldMapTitle)
        .task { countries = (try? await TMDBClient.shared.countries()) ?? [] }
    }

    private func pick(_ coordinate: CLLocationCoordinate2D) async {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        guard let code = try? await CLGeocoder().reverseGeocodeLocation(location).first?.isoCountryCode else { return }
        select(code)
    }

    private func select(_ code: String) {
        selected = code
        Task {
            loading = true
            defer { loading = false }
            let recent = Calendar.current.component(.year, from: Date()) - 1
            async let pm = TMDBClient.shared.countryTitles(code, type: .movie, fromYear: nil)
            async let ps = TMDBClient.shared.countryTitles(code, type: .tv, fromYear: nil)
            async let nm = TMDBClient.shared.countryTitles(code, type: .movie, fromYear: recent)
            async let ns = TMDBClient.shared.countryTitles(code, type: .tv, fromYear: recent)
            rows = [
                "pm": (try? await pm) ?? [],
                "ps": (try? await ps) ?? [],
                "nm": (try? await nm) ?? [],
                "ns": (try? await ns) ?? [],
            ]
        }
    }
}
