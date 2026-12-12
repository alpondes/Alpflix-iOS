import SwiftUI
import UIKit

/// Alternatif uygulama simgeleri (Aşama 8.12): tema renkleriyle üç simge. Asset kataloğunda `AppIcon*`
/// (project.yml `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`); Ayarlar'da küçük önizlemeleri `*Preview`.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case standard, orange, light, graphite
    var id: String { rawValue }

    /// `setAlternateIconName` adı; varsayılan simge için nil.
    var iconName: String? {
        switch self {
        case .standard: return nil
        case .orange: return "AppIconOrange"
        case .light: return "AppIconLight"
        case .graphite: return "AppIconGraphite"
        }
    }

    var previewName: String { (iconName ?? "AppIcon") + "Preview" }

    var label: String {
        switch self {
        case .standard: return L.appIconStandard
        case .orange: return L.appIconOrange
        case .light: return L.appIconLight
        case .graphite: return L.appIconGraphite
        }
    }

    static func current(_ name: String?) -> AppIconChoice {
        allCases.first { $0.iconName == name } ?? .standard
    }
}

/// Ayarlar satırı: simgeler yan yana; seçilen turuncu kenarlı. Simge değiştirmeyi desteklemeyen yerde (Mac) görünmez.
struct AppIconSection: View {
    @State private var selected = AppIconChoice.current(UIApplication.shared.alternateIconName)
    @State private var failed = false

    var body: some View {
        if UIApplication.shared.supportsAlternateIcons {
            Section {
                HStack(spacing: 14) {
                    ForEach(AppIconChoice.allCases) { choice in
                        Button { select(choice) } label: {
                            VStack(spacing: 6) {
                                Image(choice.previewName)
                                    .resizable()
                                    .frame(width: 56, height: 56)
                                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(choice == selected ? Theme.accent : Theme.hairline, lineWidth: choice == selected ? 2 : 1))
                                Text(choice.label).font(Theme.body(11)).foregroundStyle(choice == selected ? Theme.text : Theme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(choice.label)
                        .accessibilityAddTraits(choice == selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text(L.appIconTitle)
            } footer: {
                if failed { Text(L.appIconFailed) }
            }
        }
    }

    private func select(_ choice: AppIconChoice) {
        guard choice != selected else { return }
        UIApplication.shared.setAlternateIconName(choice.iconName) { error in
            Task { @MainActor in
                if error == nil {
                    selected = choice
                    failed = false
                } else {
                    failed = true
                }
            }
        }
    }
}
