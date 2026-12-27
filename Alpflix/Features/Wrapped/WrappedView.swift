import SwiftUI
import UIKit

/// Wrapped verisi: izleme kayıtlarından özet; eksik süre/tür bilgisi ve kişiler TMDB'den (önbellekli).
@MainActor
@Observable
final class WrappedModel {
    var recap: Recap?
    /// Paylaşım kartının görseli (afişler önceden indirilir; ImageRenderer beklemez).
    var shareImage: UIImage?
    @ObservationIgnored private var extraRefs: [String: MediaRef] = [:]
    @ObservationIgnored private var people: [String: TitlePeople] = [:]

    static let maxTitles = 40

    func load(store: LibraryStore, period: RecapPeriod) async {
        let calendar = Calendar.current
        let events = store.events.map { RecapEvent(type: $0.type, tmdbId: $0.tmdbId, season: $0.season, episode: $0.episode, at: $0.watchedAt) }
        recap = build(store, events, period, calendar)
        // Süre ve tür bilgisi eksik yapımlar (İstatistikler ile aynı kural; en çok 80).
        var missing: [(MediaType, Int)] = []
        var seen = Set<String>()
        for e in events.reversed() where period.contains(e.at, calendar: calendar) {
            if store.facts(e.key) == nil, seen.insert(e.key).inserted { missing.append((e.type, e.tmdbId)) }
        }
        for (type, id) in missing.prefix(80) {
            guard let d = try? await TMDBClient.shared.detail(type, id) else { continue }
            store.setFacts("\(type.rawValue):\(id)", TitleFacts.of(d, type))
        }
        if !missing.isEmpty { recap = build(store, events, period, calendar) }
        // Kişiler: en çok izlenen 40 yapım.
        let refs = Array((recap?.titleRefs ?? []).prefix(Self.maxTitles))
        let loaded: [(String, TitlePeople, MediaRef)?] = await refs.concurrentMap(limit: 6) { ref in
            guard ref.tmdbId > 0, let d = try? await TMDBClient.shared.detail(ref.type, ref.tmdbId) else { return nil }
            let cast = (d.credits?.cast ?? []).prefix(Recaps.castPerTitle).map { TitlePeople.Person(id: $0.id, name: $0.name, profilePath: $0.profilePath) }
            let makers: [TMDBCrewMember] = ref.type == .tv ? (d.createdBy ?? []) : (d.credits?.crew ?? []).filter { $0.job == "Director" }
            let people = TitlePeople(cast: Array(cast), makers: makers.map { TitlePeople.Person(id: $0.id, name: $0.name, profilePath: $0.profilePath) })
            return (ref.id, people, d.ref(ref.type))
        }
        for case let (key, ppl, ref)? in loaded {
            people[key] = ppl
            extraRefs[key] = ref
        }
        recap = build(store, events, period, calendar)
    }

    private func build(_ store: LibraryStore, _ events: [RecapEvent], _ period: RecapPeriod, _ calendar: Calendar) -> Recap {
        Recaps.build(
            events: events,
            period: period,
            calendar: calendar,
            title: { key in
                if let ref = store.titles[key]?.ref, !ref.title.isEmpty { return ref }
                return self.extraRefs[key]
            },
            facts: { store.facts($0) },
            people: people
        )
    }

    /// Paylaşım kartı: afiş yelpazesi indirilip kart görsele çevrilir (1080×1920).
    func renderShare(period: RecapPeriod) async {
        guard let recap, shareImage == nil else { return }
        let fan = Array((recap.topShows.isEmpty ? recap.movieList : recap.topShows).prefix(3))
        var posters: [UIImage?] = []
        for t in fan {
            guard let url = TMDBImage.poster(t.ref.posterPath, size: "w500") else { posters.append(nil); continue }
            if let cached = ImageMemory.cache.object(forKey: url as NSURL) {
                posters.append(cached)
            } else if let data = try? await HTTP.data(url, timeout: 20), let image = UIImage(data: data) {
                ImageMemory.cache.setObject(image, forKey: url as NSURL)
                posters.append(image)
            } else {
                posters.append(nil)
            }
        }
        let renderer = ImageRenderer(content: WrappedShareCard(recap: recap, period: period, posters: posters).frame(width: 360, height: 640))
        renderer.scale = 3
        shareImage = renderer.uiImage
    }
}

/// Wrapped hikâyesi (3.0, kullanıcı kararı: Alptrack'teki gibi; Android 8.0 ile aynı slaytlar). Bu ekranda tasarım
/// kuralına istisna: bulanık afiş zemini, renk geçişleri ve sayma animasyonu. Hareketi azalt açıksa animasyon yok.
struct WrappedView: View {
    let period: RecapPeriod
    @Environment(LibraryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var model = WrappedModel()
    @State private var index = 0
    @State private var paused = false
    @State private var progress: Double = 0
    @State private var held = false
    @State private var holdTask: Task<Void, Never>?

    private static let slideSeconds = 6.0

    var body: some View {
        ZStack {
            Color(red: 0.02, green: 0.02, blue: 0.025).ignoresSafeArea()
            if let recap = model.recap {
                if recap.isEmpty {
                    VStack(spacing: 16) {
                        Text(L.wrappedEmpty).font(Theme.body(18)).foregroundStyle(WrappedStyle.white).multilineTextAlignment(.center)
                        Button(L.playerClose) { dismiss() }.foregroundStyle(WrappedStyle.white)
                    }
                    .padding(32)
                } else {
                    story(recap)
                }
            } else {
                ProgressView().tint(WrappedStyle.white)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wrapped")
        .task { await model.load(store: store, period: period) }
        .statusBarHidden()
        .onKeyPress(.escape) { dismiss(); return .handled }
        .onKeyPress(.rightArrow) { go(1, count: slides(model.recap).count); return .handled }
        .onKeyPress(.leftArrow) { go(-1, count: slides(model.recap).count); return .handled }
        .onKeyPress(.space) { paused.toggle(); return .handled }
    }

    private func slides(_ recap: Recap?) -> [WrappedSlide] {
        guard let recap else { return [] }
        return WrappedSlide.list(recap)
    }

    private func go(_ delta: Int, count: Int) {
        let next = min(max(index + delta, 0), max(count - 1, 0))
        if next != index {
            index = next
            progress = 0
        }
    }

    private func story(_ recap: Recap) -> some View {
        let list = WrappedSlide.list(recap)
        let current = list[min(index, list.count - 1)]
        let last = index >= list.count - 1
        return GeometryReader { geo in
            let width = min(geo.size.width, geo.size.height * 9 / 16 + 120)
            ZStack(alignment: .top) {
                WrappedSlideView(slide: current, recap: recap, period: period, model: model)
                    .frame(width: width, height: geo.size.height)
                    .id(current)
                    .transition(.opacity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in
                                guard !last, holdTask == nil else { return }
                                held = false
                                holdTask = Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(220))
                                    if Task.isCancelled { return }
                                    held = true
                                    paused = true
                                }
                            }
                            .onEnded { value in
                                holdTask?.cancel()
                                holdTask = nil
                                guard !last else { return }
                                if held {
                                    paused = false
                                    held = false
                                } else {
                                    go(value.location.x < geo.size.width / 3 ? -1 : 1, count: list.count)
                                }
                            }
                    )
                controls(count: list.count, last: last)
                if last {
                    VStack {
                        Spacer()
                        HStack {
                            Button(L.wrappedBack) { go(-1, count: list.count) }
                                .font(Theme.body(13))
                                .foregroundStyle(WrappedStyle.white.opacity(0.7))
                                .padding(16)
                            Spacer()
                        }
                    }
                }
            }
            .frame(width: width, height: geo.size.height)
            .frame(maxWidth: .infinity)
        }
        .task(id: index) {
            guard index < list.count - 1 else { return }
            let step = 1.0 / 60
            while progress < 1 {
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled { return }
                if !paused { progress = min(1, progress + step / Self.slideSeconds) }
            }
            withAnimation(.easeOut(duration: 0.35)) { go(1, count: list.count) }
        }
    }

    private func controls(count: Int, last: Bool) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(0..<count, id: \.self) { i in
                    GeometryReader { bar in
                        ZStack(alignment: .leading) {
                            Capsule().fill(WrappedStyle.white.opacity(0.25))
                            Capsule().fill(WrappedStyle.white)
                                .frame(width: bar.size.width * (i < index ? 1 : (i == index ? (last ? 1 : progress) : 0)))
                        }
                    }
                    .frame(height: 3)
                }
            }
            HStack {
                Text(WrappedText.periodLabel(period)).font(Theme.body(12).weight(.semibold)).foregroundStyle(WrappedStyle.white.opacity(0.8))
                    .accessibilityIdentifier("wrapped.period")
                Spacer()
                if !last {
                    Button { paused.toggle() } label: {
                        Image(systemName: paused ? "play.fill" : "pause.fill").font(.system(size: Theme.s(16))).frame(width: 36, height: 36)
                    }
                    .accessibilityLabel(paused ? L.wrappedResume : L.wrappedPause)
                }
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: Theme.s(17), weight: .semibold)).frame(width: 36, height: 36)
                }
                .accessibilityLabel(L.playerClose)
                .accessibilityIdentifier("wrapped.close")
            }
            .foregroundStyle(WrappedStyle.white)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 24)
        .background(LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom))
    }
}

enum WrappedStyle {
    static let white = Color(red: 0xF4 / 255, green: 0xF4 / 255, blue: 0xF6 / 255)
    static let red = Color(red: 1, green: 0x4D / 255, blue: 0x5A / 255)
    static let violet = Color(red: 0xB0 / 255, green: 0x7C / 255, blue: 1)
    static let amber = Color(red: 1, green: 0xB3 / 255, blue: 0x47 / 255)
    static let gradient = LinearGradient(colors: [Color(red: 1, green: 0x6B / 255, blue: 0x7A / 255), violet], startPoint: .leading, endPoint: .trailing)

    static func hex(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}

/// Metin yardımcıları (ay adları, sayı biçimi, karşılaştırma).
enum WrappedText {
    static let locale = Locale(identifier: "tr_TR")

    static func monthName(_ month: Int) -> String {
        let f = DateFormatter()
        f.locale = locale
        let names = f.standaloneMonthSymbols ?? []
        let name = names.indices.contains(month - 1) ? names[month - 1] : "\(month)"
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    static func weekdayName(_ weekday: Int, short: Bool = false) -> String {
        // 1 = Pazartesi … 7 = Pazar; DateFormatter haftası Pazar'la başlar.
        let f = DateFormatter()
        f.locale = locale
        let names = (short ? f.shortStandaloneWeekdaySymbols : f.standaloneWeekdaySymbols) ?? []
        let i = weekday % 7
        let name = names.indices.contains(i) ? names[i] : "\(weekday)"
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    static func number(_ value: Int) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func periodLabel(_ period: RecapPeriod) -> String {
        if let year = period.year, let month = period.month { return "\(monthName(month)) \(year)" }
        if let year = period.year { return "\(year)" }
        return L.wrappedAllTime
    }

    static func comparison(_ minutes: Int) -> String {
        switch Recaps.comparison(minutes: minutes) {
        case .days(let tenths):
            let f = NumberFormatter()
            f.locale = locale
            f.maximumFractionDigits = 1
            return L.wrappedCmpDays(f.string(from: NSNumber(value: Double(tenths) / 10)) ?? "\(tenths / 10)")
        case .flights(let n): return L.wrappedCmpFlights(n)
        case .trains(let n): return L.wrappedCmpTrains(n)
        case .halves(let n): return L.wrappedCmpHalves(n)
        case .start: return L.wrappedCmpStart
        }
    }

    /// Büyük sayı ve birimi: saat ya da (bir saatten azsa) dakika.
    static func bigTime(_ minutes: Int) -> (value: Int, unit: String) {
        minutes >= 60 ? (minutes / 60, L.wrappedUnitHours) : (minutes, L.wrappedUnitMinutes)
    }
}
