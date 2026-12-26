import SwiftUI

/// Haberler paneli (3.37, Alptrack'teki gibi): yenilenen, iptal edilen, finale giden diziler, sezon tarihleri, kişilerin yeni projeleri.
struct NewsView: View {
    @Environment(LibraryStore.self) private var store
    var news = NewsStore.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s(16)) {
                PageHeader(title: L.newsTitle, subtitle: L.newsUnread(news.unread)) {
                    HStack(spacing: 8) {
                        if news.unread > 0 {
                            Button { news.markRead() } label: { GlassCircleIcon(icon: "checkmark.circle") }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L.newsMarkAll)
                        }
                        if !news.items.isEmpty {
                            Button { news.clear() } label: { GlassCircleIcon(icon: "trash") }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L.newsClear)
                        }
                    }
                }
                .padding(.top, 4)
                if news.items.isEmpty {
                    VStack(spacing: 12) {
                        IconBadge(icon: "bell", size: 56)
                        Text(L.newsEmpty).font(Theme.body(16).weight(.semibold)).foregroundStyle(Theme.text)
                        Text(L.newsEmptyBody).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(28)
                    .glassCard()
                    .padding(.horizontal, Theme.gutter)
                } else {
                    VStack(spacing: 10) {
                        ForEach(news.items) { item in
                            NavigationLink(value: NewsTarget(item.target)) { row(item) }
                                .buttonStyle(.plain)
                                .simultaneousGesture(TapGesture().onEnded { news.markRead(item.id) })
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
            }
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 24)
        }
        .glassPage(L.newsTitle)
        .onAppear { news.load(for: store) }
    }

    private func row(_ item: NewsItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PosterImage(path: item.poster, title: item.title, size: "w185")
                .frame(width: PosterSize.mac(46))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Label(L.newsKind(item.kind), systemImage: Self.icon(item.kind))
                        .labelStyle(.titleAndIcon)
                        .font(Theme.body(11).weight(.bold))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .foregroundStyle(Self.tone(item.kind))
                        .background(Self.tone(item.kind).opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                    if !item.read { Circle().fill(Theme.accent).frame(width: 7, height: 7) }
                    Spacer(minLength: 0)
                    Text(L.newsAgo(item.createdAt)).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                }
                Text(item.title).font(Theme.body(15).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                Text(item.body).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
        .opacity(item.read ? 0.72 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .hoverEffect(.lift)
    }

    static func icon(_ kind: NewsKind) -> String {
        switch kind {
        case .renewed: return "party.popper"
        case .premiereDate: return "calendar.badge.clock"
        case .returning: return "arrow.counterclockwise"
        case .ended: return "flag.checkered"
        case .canceled: return "xmark.circle"
        case .newProject: return "film"
        }
    }

    static func tone(_ kind: NewsKind) -> Color {
        switch kind {
        case .renewed, .returning: return Theme.success
        case .premiereDate, .newProject: return Color(red: 0.45, green: 0.68, blue: 0.95)
        case .ended: return Color(red: 0.95, green: 0.76, blue: 0.35)
        case .canceled: return Theme.accent
        }
    }
}

/// Haberden açılacak yer: yapım ya da kişi.
struct NewsTarget: Hashable {
    let key: String
    init(_ key: String) { self.key = key }

    @MainActor @ViewBuilder
    var destination: some View {
        let parts = key.split(separator: ":")
        if parts.count == 2, let id = Int(parts[1]) {
            if parts[0] == "person" {
                PersonView(personId: id)
            } else if let type = MediaType(rawValue: String(parts[0])) {
                DetailView(ref: MediaRef(tmdbId: id, type: type, title: "", posterPath: nil, backdropPath: nil, year: nil))
            }
        }
    }
}

