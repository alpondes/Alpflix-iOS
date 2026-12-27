import SwiftUI

/// Wrapped slaytları (Alptrack sırası); verisi olmayanlar atlanır.
enum WrappedSlide: Hashable {
    case intro, time, top, top5, marathon, rhythm, genre, actor, movies, share

    static func list(_ r: Recap) -> [WrappedSlide] {
        var out: [WrappedSlide] = [.intro, .time]
        if !r.topShows.isEmpty { out.append(.top) }
        if r.topShows.count > 1 { out.append(.top5) }
        if (r.marathon?.episodes ?? 0) >= 2 { out.append(.marathon) }
        if r.busiestWeekday != nil { out.append(.rhythm) }
        if !r.topGenres.isEmpty { out.append(.genre) }
        if !r.actors.isEmpty { out.append(.actor) }
        if !r.movieList.isEmpty { out.append(.movies) }
        out.append(.share)
        return out
    }
}

struct WrappedSlideView: View {
    let slide: WrappedSlide
    let recap: Recap
    let period: RecapPeriod
    let model: WrappedModel

    private let white = WrappedStyle.white

    var body: some View {
        switch slide {
        case .intro: intro
        case .time: time
        case .top: top
        case .top5: top5
        case .marathon: marathon
        case .rhythm: rhythm
        case .genre: genre
        case .actor: actor
        case .movies: movies
        case .share: share
        }
    }

    private var scopeIsMonth: Bool { period.isMonth }

    // MARK: Slaytlar

    private var intro: some View {
        ZStack(alignment: .bottomLeading) {
            WrappedBackdrop(from: 0x1B0B3A, to: 0x5A0614)
            PosterWall(posters: recap.posters).opacity(0.4)
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.4), location: 0.5), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                Kicker(text: L.wrappedKicker).rise()
                Text(headline).font(Theme.display(60)).tracking(-1.8).foregroundStyle(white).padding(.top, 12).rise(0.15)
                if let year = period.year, period.isMonth {
                    Text("\(year)").font(.custom("Geist", size: 60).weight(.light)).foregroundStyle(white.opacity(0.4)).rise(0.2)
                }
                Text(period.isMonth ? L.wrappedIntroMonth : (period.year != nil ? L.wrappedIntroYear : L.wrappedIntroAll))
                    .font(Theme.body(18)).foregroundStyle(white.opacity(0.8)).frame(maxWidth: 300, alignment: .leading)
                    .padding(.top, 20).rise(0.35)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 64)
        }
    }

    private var headline: String {
        if let month = period.month, period.year != nil { return WrappedText.monthName(month) }
        if let year = period.year { return "\(year)" }
        return L.wrappedAllTime
    }

    private var time: some View {
        let big = WrappedText.bigTime(recap.minutes)
        return ZStack(alignment: .leading) {
            WrappedBackdrop(from: 0x3A0512, to: 0x14053A)
            VStack(alignment: .leading, spacing: 0) {
                Kicker(text: period.isAllTime ? L.wrappedTimeKickerAll : L.wrappedTimeKicker(scopeIsMonth ? L.wrappedScopeMonth : L.wrappedScopeYear)).rise()
                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    CountUp(target: big.value)
                        .font(.custom("Geist Mono", size: 96).weight(.semibold))
                        .tracking(-4)
                        .foregroundStyle(white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(big.unit).font(Theme.title(30)).foregroundStyle(WrappedStyle.gradient).lineLimit(1).fixedSize()
                }
                .padding(.top, 16)
                Text(WrappedText.comparison(recap.minutes)).font(Theme.body(20)).foregroundStyle(white.opacity(0.85))
                    .frame(maxWidth: 300, alignment: .leading).padding(.top, 24).rise(0.6)
                HStack(spacing: 12) {
                    StatPill(value: recap.episodes, label: L.wrappedPillEpisodes)
                    StatPill(value: recap.movies, label: L.wrappedPillMovies)
                    StatPill(value: recap.newShows, label: L.wrappedPillNewShows)
                }
                .padding(.top, 40).rise(0.85)
            }
            .padding(32)
        }
    }

    @ViewBuilder
    private var top: some View {
        if let t = recap.topShows.first {
            ZStack {
                WrappedBackdrop(from: 0x0B1A3A, to: 0x3A0B2A, poster: t.ref.posterPath)
                VStack(spacing: 0) {
                    Kicker(text: scopeIsMonth ? L.wrappedTopMonth : (period.year != nil ? L.wrappedTopYear : L.wrappedTopAll)).rise()
                    WrappedPoster(path: t.ref.posterPath, title: t.ref.title).frame(width: 208).popIn().padding(.top, 24)
                    Text(t.ref.title).font(Theme.display(30)).tracking(-0.9).foregroundStyle(white).multilineTextAlignment(.center).padding(.top, 28).rise(0.45)
                    Text(L.wrappedEpisodes(t.count) + " · " + durationText(minutes: t.minutes)).font(Theme.body(16)).foregroundStyle(white.opacity(0.75)).padding(.top, 8).rise(0.6)
                }
                .padding(32)
            }
        }
    }

    private var top5: some View {
        ZStack(alignment: .leading) {
            WrappedBackdrop(from: 0x081C18, to: 0x1A0B3A, poster: recap.topShows.dropFirst().first?.ref.posterPath)
            VStack(alignment: .leading, spacing: 12) {
                Kicker(text: L.wrappedTop5Kicker).rise()
                Text(L.wrappedTop5Title(min(5, recap.topShows.count))).font(Theme.display(40)).tracking(-1.2).foregroundStyle(white).padding(.bottom, 12).rise(0.1)
                ForEach(Array(recap.topShows.prefix(5).enumerated()), id: \.element.id) { i, t in
                    HStack(spacing: 12) {
                        Text("\(i + 1)").font(Theme.display(24)).foregroundStyle(i == 0 ? WrappedStyle.red : white.opacity(0.4)).frame(width: 32)
                        WrappedPoster(path: t.ref.posterPath, title: t.ref.title, radius: 8).frame(width: 44)
                        Text(t.ref.title).font(Theme.body(16).weight(.semibold)).foregroundStyle(white).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(t.count)").font(Theme.mono(14)).foregroundStyle(white.opacity(0.6))
                    }
                    .padding(8)
                    .padding(.trailing, 8)
                    .background(white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(white.opacity(0.1), lineWidth: 1))
                    .slideIn(0.25 + Double(i) * 0.12)
                }
            }
            .padding(28)
        }
    }

    @ViewBuilder
    private var marathon: some View {
        if let m = recap.marathon {
            let day = Calendar.current.dateComponents([.day, .month, .weekday], from: m.day)
            ZStack(alignment: .leading) {
                WrappedBackdrop(from: 0x3A1405, to: 0x3A0520, poster: m.posterPath)
                VStack(alignment: .leading, spacing: 0) {
                    Label { Kicker(text: L.wrappedMarathonKicker) } icon: { Image(systemName: "flame.fill").font(.system(size: Theme.s(11))).foregroundStyle(white.opacity(0.7)) }.rise()
                    Text("\(day.day ?? 0)").font(Theme.display(76)).foregroundStyle(white).padding(.top, 16).rise(0.15)
                    Text(WrappedText.monthName(day.month ?? 1) + " · " + WrappedText.weekdayName(((day.weekday ?? 1) + 5) % 7 + 1))
                        .font(Theme.title(28)).foregroundStyle(white.opacity(0.8)).rise(0.25)
                    HStack(spacing: 16) {
                        WrappedPoster(path: m.posterPath, title: m.title, radius: 12).frame(width: 80)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(m.episodes)").font(Theme.display(52)).foregroundStyle(WrappedStyle.amber)
                            Text(L.wrappedMarathonBody(m.title)).font(Theme.body(15)).foregroundStyle(white.opacity(0.75))
                        }
                    }
                    .padding(.top, 32).rise(0.45)
                }
                .padding(32)
            }
        }
    }

    @ViewBuilder
    private var rhythm: some View {
        if let busiest = recap.busiestWeekday {
            let maxCount = max(1, recap.weekdayCounts.max() ?? 1)
            ZStack(alignment: .leading) {
                WrappedBackdrop(from: 0x05203A, to: 0x1A053A)
                VStack(alignment: .leading, spacing: 0) {
                    Kicker(text: L.wrappedRhythmKicker).rise()
                    Text(WrappedText.weekdayName(busiest)).font(Theme.display(48)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(WrappedStyle.gradient).padding(.top, 12).rise(0.15)
                    Text(L.wrappedRhythmBody).font(Theme.body(16)).foregroundStyle(white.opacity(0.7)).rise(0.25)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(0..<7, id: \.self) { i in
                            VStack(spacing: 6) {
                                GrowBar(fraction: Double(recap.weekdayCounts[i]) / Double(maxCount) * 0.85, delay: 0.35 + Double(i) * 0.07, highlighted: i + 1 == busiest)
                                Text(WrappedText.weekdayName(i + 1, short: true)).font(Theme.body(11)).foregroundStyle(white.opacity(0.6))
                            }
                        }
                    }
                    .frame(height: 160)
                    .padding(.top, 32)
                    Text(L.wrappedStreak(recap.longestStreak)).font(Theme.body(18).weight(.semibold)).foregroundStyle(white).padding(.top, 28).rise(0.9)
                    Text(L.wrappedActiveDays(recap.activeDays)).font(Theme.body(14)).foregroundStyle(white.opacity(0.6)).rise(1.0)
                }
                .padding(32)
            }
        }
    }

    @ViewBuilder
    private var genre: some View {
        if let first = recap.topGenres.first {
            let total = max(1, recap.topGenres.reduce(0) { $0 + $1.minutes })
            ZStack(alignment: .leading) {
                WrappedBackdrop(from: 0x2A0B3A, to: 0x0B2A3A)
                VStack(alignment: .leading, spacing: 0) {
                    Kicker(text: L.wrappedGenreKicker).rise()
                    Text(first.name).font(Theme.display(48)).lineLimit(2).minimumScaleFactor(0.6).foregroundStyle(WrappedStyle.gradient).padding(.top, 12).rise(0.15)
                    Text(L.wrappedGenreBody).font(Theme.body(16)).foregroundStyle(white.opacity(0.7)).padding(.top, 8).rise(0.25)
                    VStack(spacing: 16) {
                        ForEach(Array(recap.topGenres.prefix(4).enumerated()), id: \.offset) { i, g in
                            let pct = Int((Double(g.minutes) * 100 / Double(total)).rounded())
                            VStack(spacing: 6) {
                                HStack {
                                    Text(g.name).font(Theme.body(14).weight(.medium)).foregroundStyle(white)
                                    Spacer()
                                    Text("%\(pct)").font(Theme.mono(14)).foregroundStyle(white.opacity(0.6))
                                }
                                GrowLine(fraction: Double(pct) / 100, delay: 0.35 + Double(i) * 0.12)
                            }
                        }
                    }
                    .padding(.top, 32)
                }
                .padding(32)
            }
        }
    }

    @ViewBuilder
    private var actor: some View {
        if let a = recap.actors.first {
            ZStack {
                WrappedBackdrop(from: 0x3A2A05, to: 0x3A0B14)
                VStack(spacing: 0) {
                    Kicker(text: scopeIsMonth ? L.wrappedActorMonth : (period.year != nil ? L.wrappedActorYear : L.wrappedActorAll)).rise()
                    ProfileCircle(path: a.profilePath, size: 176, ring: 4).popIn(rotation: 0).padding(.top, 24)
                    Text(a.name).font(Theme.display(30)).foregroundStyle(white).multilineTextAlignment(.center).padding(.top, 24).rise(0.4)
                    Text(a.roles.prefix(3).joined(separator: " · ")).font(Theme.body(14)).foregroundStyle(white.opacity(0.7))
                        .multilineTextAlignment(.center).frame(maxWidth: 300).padding(.top, 4).rise(0.5)
                    let more = recap.actors.dropFirst().prefix(3)
                    if !more.isEmpty {
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(Array(more)) { p in
                                VStack(spacing: 6) {
                                    ProfileCircle(path: p.profilePath, size: 56, ring: 1)
                                    Text(p.name).font(Theme.body(11)).foregroundStyle(white.opacity(0.7)).multilineTextAlignment(.center).lineLimit(2)
                                }
                                .frame(width: 64)
                            }
                        }
                        .padding(.top, 32).rise(0.7)
                    }
                }
                .padding(32)
            }
        }
    }

    private var movies: some View {
        ZStack(alignment: .leading) {
            WrappedBackdrop(from: 0x05203A, to: 0x200530, poster: recap.movieList.first?.ref.posterPath)
            VStack(alignment: .leading, spacing: 0) {
                Kicker(text: L.wrappedMoviesKicker).rise()
                Text(L.wrappedMoviesCount(recap.movies)).font(Theme.display(40)).foregroundStyle(white).padding(.top, 8).padding(.bottom, 24).rise(0.1)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    ForEach(Array(recap.movieList.prefix(9).enumerated()), id: \.element.id) { i, m in
                        WrappedPoster(path: m.ref.posterPath, title: m.ref.title, radius: 12)
                            .popIn(delay: 0.2 + Double(i) * 0.07, rotation: i % 2 == 1 ? 3 : -3)
                    }
                }
            }
            .padding(28)
        }
    }

    private var share: some View {
        ZStack {
            WrappedBackdrop(from: 0x0D0A1A, to: 0x14060C)
            VStack(spacing: 16) {
                Kicker(text: L.wrappedShareKicker).rise()
                if let image = model.shareImage {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .rise(0.15)
                    ShareLink(item: Image(uiImage: image), preview: SharePreview(WrappedText.periodLabel(period), image: Image(uiImage: image))) {
                        Label(L.wrappedShare, systemImage: "square.and.arrow.up")
                            .font(Theme.body(15).weight(.semibold))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 11)
                            .background(white, in: Capsule())
                            .foregroundStyle(Color(red: 0x0B / 255, green: 0x0B / 255, blue: 0x0D / 255))
                    }
                } else {
                    Spacer()
                    ProgressView().tint(white)
                    Spacer()
                }
            }
            .padding(.top, 72)
            .padding(.bottom, 56)
            .padding(.horizontal, 24)
        }
        .task { await model.renderShare(period: period) }
    }
}

// MARK: Parçalar

struct WrappedBackdrop: View {
    let from: UInt32
    let to: UInt32
    var poster: String?

    /// Görsel `overlay` içinde: dikey ekranı dolduran afiş ekrandan geniştir, yerleşime girerse bütün slaydı (ve
    /// üstteki düğmeleri) ekran dışına taşırır (3.38.2).
    var body: some View {
        Color.clear
            .overlay { layers }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }

    private var layers: some View {
        ZStack {
            LinearGradient(colors: [WrappedStyle.hex(from), WrappedStyle.hex(to)], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let url = TMDBImage.poster(poster, size: "w500") {
                RemoteImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.clear
                }
                .scaleEffect(1.25)
                .blur(radius: 48)
                .opacity(0.5)
                .saturation(1.5)
            }
            LinearGradient(stops: [.init(color: .black.opacity(0.2), location: 0), .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.7), location: 1)], startPoint: .top, endPoint: .bottom)
        }
    }
}

struct Kicker: View {
    let text: String

    var body: some View {
        Text(text.uppercaseTr)
            .font(Theme.body(11).weight(.bold))
            .tracking(3.3)
            .foregroundStyle(WrappedStyle.white.opacity(0.7))
    }
}

struct WrappedPoster: View {
    let path: String?
    let title: String
    var radius: CGFloat = 16

    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(WrappedStyle.white.opacity(0.1))
            .aspectRatio(2 / 3, contentMode: .fit)
            .overlay {
                RemoteImage(url: TMDBImage.poster(path, size: "w500")) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Text(String(title.prefix(1))).font(Theme.display(32)).foregroundStyle(WrappedStyle.white.opacity(0.7))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(WrappedStyle.white.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
    }
}

struct ProfileCircle: View {
    let path: String?
    let size: CGFloat
    let ring: CGFloat

    var body: some View {
        Circle()
            .fill(WrappedStyle.white.opacity(0.1))
            .frame(width: size, height: size)
            .overlay {
                RemoteImage(url: TMDBImage.profile(path)) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.clear
                }
            }
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(WrappedStyle.white.opacity(0.2), lineWidth: ring))
    }
}

struct StatPill: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(WrappedText.number(value)).font(.custom("Geist Mono", size: 24).weight(.semibold)).foregroundStyle(WrappedStyle.white)
            Text(label).font(Theme.body(12)).foregroundStyle(WrappedStyle.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(WrappedStyle.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(WrappedStyle.white.opacity(0.1), lineWidth: 1))
    }
}

/// Yavaşça kayan afiş duvarı (giriş).
struct PosterWall: View {
    let posters: [String]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        let list: [String?] = posters.isEmpty ? [nil] : posters
        VStack(spacing: 12) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { col in
                        WrappedPoster(path: list[(row * 3 + col) % list.count], title: "", radius: 12)
                            .offset(y: drift ? -40 : 40)
                    }
                }
            }
        }
        .padding(12)
        .rotationEffect(.degrees(-6))
        .scaleEffect(1.25)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 9)) { drift = true }
        }
    }
}

/// Sayarak artan sayı (1,4 sn, yavaşlayarak).
struct CountUp: View {
    let target: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        Text(WrappedText.number(shown))
            .monospacedDigit()
            .task(id: target) {
                if reduceMotion {
                    shown = target
                    return
                }
                let steps = 42
                for i in 1...steps {
                    try? await Task.sleep(for: .milliseconds(33))
                    if Task.isCancelled { return }
                    let p = Double(i) / Double(steps)
                    shown = Int((Double(target) * (1 - pow(1 - p, 3))).rounded())
                }
            }
    }
}

struct GrowBar: View {
    let fraction: Double
    let delay: Double
    let highlighted: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            VStack {
                Spacer(minLength: 0)
                UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8)
                    .fill(highlighted
                          ? AnyShapeStyle(LinearGradient(colors: [WrappedStyle.red, WrappedStyle.violet], startPoint: .top, endPoint: .bottom))
                          : AnyShapeStyle(WrappedStyle.white.opacity(0.2)))
                    .frame(height: max(3, geo.size.height * (grown ? fraction : 0)))
            }
        }
        .onAppear {
            if reduceMotion { grown = true; return }
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.9).delay(delay)) { grown = true }
        }
    }
}

struct GrowLine: View {
    let fraction: Double
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(WrappedStyle.white.opacity(0.1))
                Capsule().fill(LinearGradient(colors: [WrappedStyle.red, WrappedStyle.violet], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * (grown ? fraction : 0))
            }
        }
        .frame(height: 10)
        .onAppear {
            if reduceMotion { grown = true; return }
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.9).delay(delay)) { grown = true }
        }
    }
}

// MARK: Hareket (Hareketi azalt açıksa yok)

private struct Rise: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 28)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.7).delay(delay)) { shown = true }
            }
    }
}

private struct PopIn: ViewModifier {
    let delay: Double
    let rotation: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let on = shown || reduceMotion
        return content
            .opacity(on ? 1 : 0)
            .scaleEffect(on ? 1 : 0.85)
            .rotationEffect(.degrees(on ? 0 : rotation))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(delay)) { shown = true }
            }
    }
}

private struct SlideIn: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let on = shown || reduceMotion
        return content
            .opacity(on ? 1 : 0)
            .offset(x: on ? 0 : 40)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.6).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func rise(_ delay: Double = 0) -> some View { modifier(Rise(delay: delay)) }
    func popIn(delay: Double = 0.15, rotation: Double = -4) -> some View { modifier(PopIn(delay: delay, rotation: rotation)) }
    func slideIn(_ delay: Double) -> some View { modifier(SlideIn(delay: delay)) }
}

/// Paylaşılabilir 9:16 kart (Alptrack'teki gibi): dönem, afiş yelpazesi, süre, sayılar, en çok izlenenler.
struct WrappedShareCard: View {
    let recap: Recap
    let period: RecapPeriod
    let posters: [UIImage?]

    private let white = WrappedStyle.white

    var body: some View {
        let top = recap.topShows.isEmpty ? recap.movieList : recap.topShows
        let big = WrappedText.bigTime(recap.minutes)
        ZStack {
            LinearGradient(stops: [.init(color: WrappedStyle.hex(0x0D0A1A), location: 0), .init(color: WrappedStyle.hex(0x0A0A12), location: 0.55), .init(color: WrappedStyle.hex(0x14060C), location: 1)], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(red: 0.9, green: 0.04, blue: 0.08).opacity(0.38), .clear], center: UnitPoint(x: 0.17, y: 0.13), startRadius: 0, endRadius: 250)
            RadialGradient(colors: [Color(red: 0.49, green: 0.23, blue: 0.93).opacity(0.32), .clear], center: UnitPoint(x: 0.9, y: 0.78), startRadius: 0, endRadius: 270)
            VStack(alignment: .leading, spacing: 0) {
                Text(L.wrappedShareHeader).font(Theme.body(9).weight(.bold)).tracking(2.7).foregroundStyle(white.opacity(0.6))
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text(period.isMonth ? WrappedText.monthName(period.month ?? 1) : (period.year != nil ? L.wrappedShareYearLabel : L.wrappedAllTime))
                        .font(Theme.display(32)).foregroundStyle(white).lineLimit(1)
                    if let year = period.year {
                        Text("\(year)").font(.custom("Geist", size: 32).weight(.light)).foregroundStyle(white.opacity(0.35))
                    }
                }
                .padding(.top, 6)
                fan(top).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 12)
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text(WrappedText.number(big.value)).font(.custom("Geist Mono", size: 48).weight(.semibold)).tracking(-2).foregroundStyle(white)
                    Text(big.unit).font(Theme.title(16)).foregroundStyle(WrappedStyle.gradient)
                }
                Text(WrappedText.comparison(recap.minutes)).font(Theme.body(10)).foregroundStyle(white.opacity(0.65)).lineLimit(1)
                HStack(spacing: 6) {
                    pill(recap.episodes, L.wrappedPillEpisodes)
                    pill(recap.movies, L.wrappedPillMovies)
                    pill(recap.activeDays, L.wrappedPillActiveDays)
                }
                .padding(.top, 10)
                Text(recap.topShows.isEmpty ? L.wrappedShareMovies : L.wrappedShareTopShows)
                    .font(Theme.body(8).weight(.bold)).tracking(1.6).foregroundStyle(white.opacity(0.5))
                    .padding(.top, 12).padding(.bottom, 4)
                ForEach(Array(top.prefix(3).enumerated()), id: \.element.id) { i, t in
                    HStack(spacing: 4) {
                        Text("\(i + 1)").font(Theme.display(12)).foregroundStyle(i == 0 ? WrappedStyle.red : white.opacity(0.35)).frame(width: 16, alignment: .leading)
                        Text(t.ref.title).font(Theme.body(11).weight(.semibold)).foregroundStyle(white).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(t.ref.type == .tv ? L.wrappedEpisodes(t.count) : durationText(minutes: t.minutes)).font(Theme.mono(9)).foregroundStyle(white.opacity(0.5))
                    }
                    .padding(.vertical, 2)
                }
                ForEach(facts, id: \.self) { fact in
                    Text(fact).font(Theme.body(9)).foregroundStyle(white.opacity(0.7)).padding(.top, 4)
                }
                Text(L.wrappedShareFooter).font(Theme.body(8).weight(.semibold)).tracking(1.2).foregroundStyle(white.opacity(0.35)).padding(.top, 8)
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(white.opacity(0.1), lineWidth: 1))
    }

    private var facts: [String] {
        var out: [String] = []
        if let m = recap.marathon, m.episodes > 1 {
            let f = DateFormatter()
            f.locale = WrappedText.locale
            f.setLocalizedDateFormatFromTemplate("d MMM")
            out.append(L.wrappedFactMarathon(f.string(from: m.day), m.episodes))
        }
        if let g = recap.topGenres.first {
            out.append(L.wrappedFactGenre(g.name))
        } else if let a = recap.actors.first {
            out.append(L.wrappedFactFace(a.name))
        }
        return out
    }

    private func pill(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(WrappedText.number(value)).font(.custom("Geist Mono", size: 16).weight(.semibold)).foregroundStyle(white)
            Text(label).font(Theme.body(8)).foregroundStyle(white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(white.opacity(0.1), lineWidth: 1))
    }

    private func fan(_ top: [RecapTitle]) -> some View {
        let items = Array(top.prefix(3))
        // (yatay kayma, dönüş, ölçek); 3'lüde #1 ortada ve üstte.
        let slots: [(CGFloat, Double, CGFloat)] = items.count == 1 ? [(0, 0, 1.05)]
            : items.count == 2 ? [(-60, -7, 0.95), (60, 7, 0.95)]
            : [(-95, -10, 0.86), (95, 10, 0.86), (0, 0, 1.02)]
        let order = items.count == 3 ? [1, 2, 0] : Array(items.indices)
        return GeometryReader { geo in
            ZStack {
                ForEach(Array(order.enumerated()), id: \.offset) { k, idx in
                    let slot = slots[k]
                    let image = posters.indices.contains(idx) ? posters[idx] : nil
                    RoundedRectangle(cornerRadius: 12)
                        .fill(white.opacity(0.1))
                        .overlay {
                            if let image {
                                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
                            } else {
                                Text(String(items[idx].ref.title.prefix(1))).font(Theme.display(28)).foregroundStyle(white.opacity(0.7))
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .frame(width: geo.size.height * 0.95 * 2 / 3, height: geo.size.height * 0.95)
                        .shadow(color: .black.opacity(0.6), radius: 20, y: 8)
                        .scaleEffect(slot.2)
                        .rotationEffect(.degrees(slot.1))
                        .offset(x: slot.0, y: slot.1 == 0 ? 0 : 8)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}
