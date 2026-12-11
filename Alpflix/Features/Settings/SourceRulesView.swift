import SwiftUI

/// Ayarlar > Kaynak seçimi (Aşama 7.1): Oynat ya da İzlemeye devam ile açılan kaynaklarda sırayla denenen
/// kurallar (örn. "1080p, hazır, 15 GB altı"). İlk uyan kuralın en kaliteli kaynağı kendiliğinden oynar;
/// hiçbiri uymazsa liste gösterilir.
struct SourceRulesView: View {
    @AppStorage(SettingsKeys.sourceAutoPick) private var autoPick = true
    @State private var rules: [SourceRule] = SourceRules.stored

    private static let resolutions: [Int?] = [nil, 2160, 1080, 720, 480]
    private static let sizes: [Double?] = [nil, 2, 5, 10, 15, 25, 40, 60]

    var body: some View {
        List {
            Section {
                Toggle(L.sourceAutoPick, isOn: $autoPick).tint(Theme.accent)
            } footer: {
                Text(L.sourceAutoPickHint)
            }
            if autoPick {
                Section {
                    ForEach($rules) { $rule in
                        RuleRow(rule: $rule)
                    }
                    .onDelete { rules.remove(atOffsets: $0) }
                    .onMove { rules.move(fromOffsets: $0, toOffset: $1) }
                    Button {
                        rules.append(SourceRule(resolution: 1080, cachedOnly: true))
                    } label: {
                        Label(L.sourceRuleAdd, systemImage: "plus")
                    }
                } header: {
                    Text(L.sourceRulesOrder)
                } footer: {
                    Text(L.sourceRulesHint)
                }
                Section {
                    Button(L.sourceRulesReset) { rules = SourceRules.defaults }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.sourceRulesTitle)
        .toolbar { if autoPick { EditButton() } }
        .onChange(of: rules) { _, new in SourceRules.stored = new }
    }

    private struct RuleRow: View {
        @Binding var rule: SourceRule

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $rule.enabled) {
                    Text(L.sourceRuleSummary(rule)).font(Theme.body(15))
                }
                .tint(Theme.accent)
                HStack(spacing: 12) {
                    Picker(L.sourceRuleResolution, selection: $rule.resolution) {
                        ForEach(SourceRulesView.resolutions, id: \.self) { value in
                            Text(L.sourceRuleResolutionLabel(value)).tag(value)
                        }
                    }
                    Picker(L.sourceRuleMaxSize, selection: $rule.maxSizeGB) {
                        ForEach(SourceRulesView.sizes, id: \.self) { value in
                            Text(L.sourceRuleSizeLabel(value)).tag(value)
                        }
                    }
                }
                .pickerStyle(.menu)
                .font(Theme.body(14))
                Toggle(L.sourceRuleCachedOnly, isOn: $rule.cachedOnly)
                    .font(Theme.body(14))
                    .tint(Theme.accent)
            }
            .padding(.vertical, 4)
            .opacity(rule.enabled ? 1 : 0.6)
        }
    }
}
