import SwiftUI

/// Görüntü stüdyosu paneli: ön ayarlar ve ince ayar kaydırıcıları. Parlaklık/kontrast/doygunluk oynarken
/// değişir; keskinlik ve gren için "Şimdi uygula" oynatıcıyı aynı konumdan yeniden açar.
struct VideoStudioSections: View {
    @Bindable var model: PlayerModel

    var body: some View {
        if model.lookBroken {
            Section {
                Text(L.videoStudioOff).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                    .listRowBackground(Theme.glass)
                Button(L.videoStudioRetry) { model.retryLook() }
                    .foregroundStyle(Theme.accent)
                    .listRowBackground(Theme.glass)
            }
        } else {
            controls
        }
    }

    @ViewBuilder
    private var controls: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(VideoPreset.allCases.filter { $0 != .custom || model.look.preset == .custom }) { preset in
                        presetChip(preset)
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Theme.glass)
        }
        Section {
            if VideoLook.filtersAvailable {
                LookSlider(title: L.videoSharpen, value: model.look.sharpen, range: 0...1) { v in custom { $0.sharpen = v } }
            }
            LookSlider(title: L.videoBrightness, value: model.look.brightness, range: -0.5...0.5) { v in custom { $0.brightness = v } }
            LookSlider(title: L.videoContrast, value: model.look.contrast, range: -0.5...0.5) { v in custom { $0.contrast = v } }
            LookSlider(title: L.videoSaturation, value: model.look.saturation, range: -1...1) { v in custom { $0.saturation = v } }
            if VideoLook.filtersAvailable {
                LookSlider(title: L.videoGrain, value: model.look.grain, range: 0...1) { v in custom { $0.grain = v } }
            }
        }
        Section {
            if model.lookNeedsReload {
                Button(L.videoApplyNow) { model.applyLookNow() }
                    .foregroundStyle(Theme.accent)
                    .listRowBackground(Theme.glass)
            }
            Button(L.reset) { model.setLook(VideoLook()) }
                .disabled(model.look.isNeutral)
                .foregroundStyle(model.look.isNeutral ? Theme.textSecondary : Theme.accent)
                .listRowBackground(Theme.glass)
        } footer: {
            Text(VideoLook.filtersAvailable ? L.videoStudioNote : L.videoStudioNoteMac).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
        }
    }

    private func custom(_ change: (inout VideoLook) -> Void) {
        var look = model.look
        change(&look)
        look.preset = .custom
        model.setLook(look)
    }

    private func presetChip(_ preset: VideoPreset) -> some View {
        let selected = model.look.preset == preset
        return Button {
            if preset != .custom { model.setLook(VideoLooks.preset(preset)) }
        } label: {
            Text(L.videoPreset(preset))
                .font(Theme.body(14).weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(selected ? Theme.background : Theme.text)
                .background(selected ? Theme.accent : Theme.glass, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(.plain)
    }
}

/// Sürüklerken yalnız sayı değişir; ayar bırakınca bir kez uygulanır.
private struct LookSlider: View {
    let title: String
    let value: Double
    let range: ClosedRange<Double>
    let onChange: (Double) -> Void
    @State private var drag: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(Theme.body(15)).foregroundStyle(Theme.text)
                Spacer()
                Text("\(Int(((drag ?? value) * 100).rounded()))")
                    .font(Theme.mono(13))
                    .foregroundStyle(Theme.textSecondary)
            }
            Slider(
                value: Binding(get: { drag ?? value }, set: { drag = ($0 * 100).rounded() / 100 }),
                in: range
            ) { editing in
                guard !editing, let final = drag else { return }
                drag = nil
                if final != value { onChange(final) }
            }
            .tint(Theme.accent)
        }
        .listRowBackground(Theme.glass)
    }
}
