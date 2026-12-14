import MobileVLCKit
import SwiftUI

/// VLC görüntüsünün çizildiği görünüm.
struct VLCVideoView: UIViewRepresentable {
    let player: VLCMediaPlayer

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        player.drawable = view
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

/// Tam ekran oynatıcı: dokununca denetimler; yatay kilit; ekran kararmaz.
struct PlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var store
    @StateObject private var model: PlayerModel
    @State private var controls = true
    /// Açık seçim paneli (ses / altyazı). Açıkken denetimler gizlenmez; panel denetimlerden bağımsızdır.
    @State private var panel: PlayerPanel?
    @GestureState private var holding = false
    /// Kaydırma göstergesi: (simge, yüzde).
    @State private var swipeIndicator: (icon: String, percent: Int)?
    @State private var swipeStart: (value: Double, isVolume: Bool)?
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0
    @State private var hideTask: Task<Void, Never>?
    /// İki parmakla yakınlaştırma (1x–3x).
    @State private var zoom: CGFloat = 1
    /// Görüntü ölçeği (8.3): Sığdır / Doldur / Uzat.
    @State private var scale = VideoScale.saved
    @State private var externalError: String?
    /// Duraklatınca oyuncuya dokununca kişi sayfası (7.9); video duraklı kalır.
    @State private var openPerson: PersonRoute?
    @State private var preview: SeekPreview?
    @GestureState private var pinch: CGFloat = 1

    init(request: PlayRequest) {
        _model = StateObject(wrappedValue: PlayerModel(request: request))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                let base = scale.factors(video: model.videoSize, view: geo.size)
                let z = min(3, max(1, zoom * pinch))
                VLCVideoView(player: model.player)
                    .scaleEffect(x: base.width * z, y: base.height * z)
            }
            .ignoresSafeArea()
            GeometryReader { geo in
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { toggleControls() }
                    // Solda yukarı/aşağı: parlaklık; sağda: ses.
                    .gesture(
                        DragGesture(minimumDistance: 14)
                            .onChanged { value in swipe(value, size: geo.size) }
                            .onEnded { _ in
                                swipeStart = nil
                                withAnimation(.easeOut(duration: 0.2)) { swipeIndicator = nil }
                            }
                    )
                    // İki parmak: yakınlaştırma.
                    .simultaneousGesture(
                        MagnificationGesture()
                            .updating($pinch) { value, state, _ in state = value }
                            .onEnded { value in
                                zoom = min(3, max(1, zoom * value))
                                model.noteInteraction()
                            }
                    )
                    // Basılı tut: 2x.
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45)
                            .sequenced(before: DragGesture(minimumDistance: 0))
                            .updating($holding) { value, state, _ in
                                if case .second(true, _) = value { state = true }
                            }
                    )
            }
            .ignoresSafeArea()
            if model.boosting {
                VStack {
                    Label(L.playerBoost, systemImage: "forward.fill")
                        .font(Theme.mono(13).weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.surface.opacity(0.9), in: Capsule())
                        .foregroundStyle(Theme.text)
                    Spacer()
                }
                .padding(.top, 24)
                .allowsHitTesting(false)
            }
            if let indicator = swipeIndicator {
                Label("\(indicator.percent)%", systemImage: indicator.icon)
                    .font(Theme.mono(16).weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.surface.opacity(0.9), in: Capsule())
                    .foregroundStyle(Theme.text)
                    .allowsHitTesting(false)
            }
            if !model.playing && !model.buffering && !model.failed && model.countdown == nil && !model.cast.isEmpty && panel == nil {
                pausedCast
            }
            if let info = model.info {
                VStack {
                    HStack {
                        infoOverlay(info)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(.top, 70)
                .padding(.leading, 20)
            }
            if model.buffering && !model.failed {
                ProgressView().tint(Theme.accent).scaleEffect(1.4)
            }
            if model.failed {
                MessageView(text: L.playerFailed)
                    .background(Theme.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: 12))
                    .padding(40)
            }
            if controls { overlay }
            // Giriş/özet/jenerik atlama: denetimler gizliyken de görünür.
            if let skip = model.skip, model.countdown == nil {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button { model.skipSegment() } label: {
                            Label(skip.kind.label, systemImage: "forward.fill")
                                .font(Theme.body(16).weight(.semibold))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 11)
                                .background(Theme.surface.opacity(0.92), in: Capsule())
                                .foregroundStyle(Theme.text)
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, controls ? 96 : 32)
            }
            if let seconds = model.countdown {
                VStack(spacing: 14) {
                    Text(L.nextIn(seconds)).font(Theme.title(20)).foregroundStyle(Theme.text)
                    HStack(spacing: 12) {
                        Button(L.playerNext) {
                            model.cancelCountdown()
                            Task { await model.playNext() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        Button(L.cancel) { model.cancelCountdown() }
                            .buttonStyle(.bordered)
                            .tint(Theme.text)
                    }
                }
                .padding(24)
                .background(Theme.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .background { keyboardShortcuts }
        .statusBarHidden(!controls)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !Platform.isMac { AppDelegate.setOrientation(.landscape) }
            model.start(store: store)
            scheduleHide()
        }
        .onDisappear {
            model.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            if !Platform.isMac { AppDelegate.setOrientation(.all) }
        }
        .onChange(of: model.ended) { _, ended in
            if ended { controls = true }
        }
        .onChange(of: holding) { _, on in model.setBoost(on) }
        .alert(L.stillWatchingTitle, isPresented: $model.stillWatching) {
            Button(L.stillWatchingContinue) { model.continueWatching() }
            Button(L.stillWatchingStop, role: .cancel) { dismiss() }
        } message: {
            Text(L.stillWatchingBody)
        }
        .alert(externalError ?? "", isPresented: Binding(get: { externalError != nil }, set: { if !$0 { externalError = nil } })) {
            Button(L.ok, role: .cancel) {}
        }
        .sheet(item: $openPerson) { route in
            NavigationStack {
                PersonView(personId: route.id)
                    .navigationDestination(for: MediaRef.self) { DetailView(ref: $0) }
                    .navigationDestination(for: PersonRoute.self) { PersonView(personId: $0.id) }
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { Button(L.playerClose) { openPerson = nil } }
                    }
            }
            .environment(store)
            .preferredColorScheme(.dark)
        }
        .sheet(item: $panel, onDismiss: scheduleHide) { kind in
            TrackPanel(kind: kind, model: model) { panel = nil }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.surface)
        }
    }

    /// Klavye (Mac ve iPad klavyesi): boşluk oynat/duraklat, ←/→ 10 sn, ↑/↓ ses, S atla, Esc kapat.
    private var keyboardShortcuts: some View {
        ZStack {
            Button("") { model.togglePlay(); showControlsBriefly() }.keyboardShortcut(.space, modifiers: [])
            Button("") { model.jump(seconds: -10); showControlsBriefly() }.keyboardShortcut(.leftArrow, modifiers: [])
            Button("") { model.jump(seconds: 10); showControlsBriefly() }.keyboardShortcut(.rightArrow, modifiers: [])
            Button("") { changeVolume(10) }.keyboardShortcut(.upArrow, modifiers: [])
            Button("") { changeVolume(-10) }.keyboardShortcut(.downArrow, modifiers: [])
            Button("") { if model.skip != nil { model.skipSegment() } }.keyboardShortcut("s", modifiers: [])
            Button("") { dismiss() }.keyboardShortcut(.escape, modifiers: [])
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    private func changeVolume(_ delta: Int32) {
        let next = max(0, min(200, model.volume + delta))
        model.volume = next
        swipeIndicator = (next == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", Int(next))
        Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if swipeIndicator?.percent == Int(next) { withAnimation(.easeOut(duration: 0.2)) { swipeIndicator = nil } }
        }
    }

    private func showControlsBriefly() {
        controls = true
        scheduleHide()
    }

    private var overlay: some View {
        ZStack {
            LinearGradient(colors: [Color.black.opacity(0.6), .clear, Color.black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            VStack {
                topBar
                Spacer()
                centerButtons
                Spacer()
                bottomBar
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    private var topBar: some View {
        HStack(spacing: 16) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark").font(.system(size: Theme.s(20), weight: .semibold))
            }
            .accessibilityLabel(L.playerClose)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.request.ref.title).font(Theme.title(18)).lineLimit(1)
                if let s = model.request.season, let e = model.request.episode {
                    Text([episodeCode(s, e), model.request.episodeTitle].compactMap { $0 }.joined(separator: " · "))
                        .font(Theme.mono(12)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                }
            }
            Spacer()
            Button { model.setInfoVisible(model.info == nil) } label: {
                Image(systemName: model.info == nil ? "info.circle" : "info.circle.fill").font(.system(size: Theme.s(20)))
            }
            .accessibilityLabel(L.playbackInfo)
            if zoom > 1 {
                Button { withAnimation(.easeOut(duration: 0.2)) { zoom = 1 } } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left").font(.system(size: Theme.s(20)))
                }
                .accessibilityLabel(L.zoomReset)
            }
            audioMenu
            subtitleMenu
            scaleMenu
            Button { openPanel(.video) } label: {
                Image(systemName: "camera.filters").font(.system(size: Theme.s(20)))
            }
            .accessibilityLabel(L.videoStudio)
            speedMenu
            if !model.request.url.isFileURL {
                ExternalPlayerMenu(stream: model.request.url, opened: { dismiss() }, failed: { externalError = $0 }) {
                    Image(systemName: "arrow.up.forward.app").font(.system(size: Theme.s(20)))
                }
                .accessibilityLabel(L.openExternal)
            }
        }
        .foregroundStyle(Theme.text)
    }

    private var audioMenu: some View {
        Button { openPanel(.audio) } label: {
            Image(systemName: "speaker.wave.2").font(.system(size: Theme.s(20)))
        }
        .accessibilityLabel(L.playerAudio)
    }

    private var subtitleMenu: some View {
        Button { openPanel(.subtitles) } label: {
            Image(systemName: "captions.bubble").font(.system(size: Theme.s(20)))
        }
        .accessibilityLabel(L.playerSubtitles)
    }

    private func openPanel(_ kind: PlayerPanel) {
        hideTask?.cancel()
        panel = kind
    }

    /// Görüntü ölçeği (8.3): seçim kalıcı.
    private var scaleMenu: some View {
        Menu {
            ForEach(VideoScale.allCases) { option in
                Button {
                    scale = option
                    VideoScale.saved = option
                    scheduleHide()
                } label: {
                    if option == scale { Label(L.videoScaleName(option), systemImage: "checkmark") } else { Text(L.videoScaleName(option)) }
                }
            }
        } label: {
            Image(systemName: "aspectratio").font(.system(size: Theme.s(20)))
        }
        .accessibilityLabel(L.videoScale)
    }

    private var speedMenu: some View {
        Menu {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { (value: Double) in
                Button { model.setRate(Float(value)); scheduleHide() } label: {
                    let label = value == 1 ? "1×" : String(format: "%.2g×", value)
                    if abs(Double(model.rate) - value) < 0.01 { Label(label, systemImage: "checkmark") } else { Text(label) }
                }
            }
        } label: {
            Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: Theme.s(20)))
        }
        .accessibilityLabel(L.playerSpeed)
    }

    private var centerButtons: some View {
        HStack(spacing: 56) {
            Button { model.jump(seconds: -10); scheduleHide() } label: {
                Image(systemName: "gobackward.10").font(.system(size: Theme.s(34)))
            }
            Button { model.togglePlay(); scheduleHide() } label: {
                Image(systemName: model.playing ? "pause.fill" : "play.fill").font(.system(size: Theme.s(48)))
            }
            Button { model.jump(seconds: 10); scheduleHide() } label: {
                Image(systemName: "goforward.10").font(.system(size: Theme.s(34)))
            }
        }
        .foregroundStyle(Theme.text)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if model.next != nil && model.request.isEpisode {
                HStack {
                    Spacer()
                    Button {
                        Task { await model.playNext() }
                    } label: {
                        HStack(spacing: 8) {
                            if model.resolvingNext { ProgressView().tint(Theme.onAccent) }
                            Label(L.playerNext, systemImage: "forward.end.fill")
                        }
                        .font(Theme.body(15).weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Theme.accent, in: Capsule())
                        .foregroundStyle(Theme.onAccent)
                    }
                    .disabled(model.resolvingNext)
                }
            }
            HStack(spacing: 12) {
                Text(clockText(ms: scrubbing ? Int64(scrubValue) : model.timeMs)).font(Theme.mono(12))
                Slider(
                    value: Binding(
                        get: { scrubbing ? scrubValue : Double(model.timeMs) },
                        set: {
                            scrubValue = $0
                            if scrubbing { seekPreview().request(ms: Int64($0), lengthMs: model.lengthMs) }
                        }
                    ),
                    in: 0...Double(max(model.lengthMs, 1)),
                    onEditingChanged: { editing in
                        if editing {
                            scrubValue = Double(model.timeMs)
                            scrubbing = true
                            hideTask?.cancel()
                        } else {
                            model.seek(toMs: Int64(scrubValue))
                            scrubbing = false
                            preview?.clear()
                            scheduleHide()
                        }
                    }
                )
                .tint(Theme.accent)
                .overlay(alignment: .topLeading) { previewFrame }
                Text(clockText(ms: model.lengthMs)).font(Theme.mono(12))
            }
            .foregroundStyle(Theme.text)
        }
    }

    /// Sarma önizlemesi; oynatılan dosya değişince (sıradaki bölüm) yeniden kurulur. Görünüm gövdesinde değil,
    /// sürükleme sırasında çağrılır.
    private func seekPreview() -> SeekPreview {
        if let preview, preview.url == model.request.url { return preview }
        let fresh = SeekPreview(url: model.request.url, filename: model.request.filename)
        preview = fresh
        return fresh
    }

    /// Sürüklerken başparmağın üstünde kare ve süre (Android ile aynı).
    @ViewBuilder
    private var previewFrame: some View {
        if scrubbing, let frame = preview?.image {
            GeometryReader { geo in
                let width: CGFloat = 176
                let fraction = model.lengthMs > 0 ? scrubValue / Double(model.lengthMs) : 0
                let x = min(max(CGFloat(fraction) * geo.size.width - width / 2, 0), max(geo.size.width - width, 0))
                VStack(spacing: 4) {
                    Image(uiImage: frame)
                        .resizable()
                        .aspectRatio(16 / 9, contentMode: .fill)
                        .frame(width: width, height: width * 9 / 16)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.text.opacity(0.25), lineWidth: 1))
                    Text(clockText(ms: Int64(scrubValue))).font(Theme.mono(12)).foregroundStyle(Theme.text)
                }
                .offset(x: x, y: -(width * 9 / 16) - 30)
            }
            .allowsHitTesting(false)
        }
    }

    /// Dikey kaydırma: sol yarı parlaklık (ekran), sağ yarı ses (VLC, %200'e kadar).
    private func swipe(_ value: DragGesture.Value, size: CGSize) {
        guard abs(value.translation.height) > abs(value.translation.width) else { return }
        // Mac'te ekran parlaklığı uygulamadan değişmez: her yerde ses.
        let isVolume = Platform.isMac || value.startLocation.x > size.width / 2
        if swipeStart == nil {
            swipeStart = (isVolume ? Double(model.volume) / 200 : Double(UIScreen.main.brightness), isVolume)
        }
        guard let start = swipeStart else { return }
        let delta = -Double(value.translation.height) / Double(max(size.height, 1)) * 1.2
        let next = min(1, max(0, start.value + delta))
        if start.isVolume {
            model.volume = Int32(next * 200)
            swipeIndicator = (next == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", Int(next * 200))
        } else {
            UIScreen.main.brightness = CGFloat(next)
            swipeIndicator = ("sun.max.fill", Int(next * 100))
        }
    }

    /// Duraklatınca sağda oyuncular ve karakterleri.
    private var pausedCast: some View {
        HStack {
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                Text(L.cast).font(Theme.title(16)).foregroundStyle(Theme.text)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(model.cast) { person in
                            Button { openPerson = PersonRoute(id: person.id) } label: {
                            HStack(spacing: 10) {
                                RemoteImage(url: TMDBImage.profile(person.profilePath)) { image in
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } placeholder: {
                                    Theme.surfaceHigh
                                }
                                .frame(width: 40, height: 40)
                                .clipShape(Circle())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(person.name).font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                                    let role = [person.character, model.guestIds.contains(person.id) ? L.castGuest : nil]
                                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                                    if !role.isEmpty {
                                        Text(role).font(Theme.body(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(L.castOpenPerson)
                        }
                    }
                }
            }
            .padding(14)
            .frame(width: 230)
            .frame(maxHeight: 300)
            .background(Theme.surface.opacity(0.88), in: RoundedRectangle(cornerRadius: 12))
            .padding(.trailing, 24)
        }
        .allowsHitTesting(true)
    }

    /// Oynatma bilgisi: görüntü, ses, indirme hızı, gösterilen/kaybolan kareler.
    private func infoOverlay(_ info: PlaybackInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.playbackInfo).font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.accent)
            infoRow(L.infoVideo, [
                info.width.flatMap { w in info.height.map { "\(w)×\($0)" } },
                info.fps.map { L.infoFps($0) },
                info.videoCodec,
            ])
            infoRow(L.infoAudio, [
                info.audioCodec,
                info.audioChannels.map { L.infoChannels($0) },
                info.audioRate.map { L.infoKHz(Double($0) / 1000) },
            ])
            infoRow(L.infoDownload, [info.downloadKbps.map { L.infoMbps(Double($0) / 1000) }])
            infoRow(L.infoFrames, ["\(info.lost) / \(info.displayed)"])
        }
        .padding(12)
        .frame(maxWidth: 360, alignment: .leading)
        .background(Theme.surface.opacity(0.88), in: RoundedRectangle(cornerRadius: 12))
        .allowsHitTesting(false)
    }

    private func infoRow(_ label: String, _ parts: [String?]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary).frame(width: 110, alignment: .leading)
            Text(parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ").ifEmpty("—"))
                .font(Theme.mono(11)).foregroundStyle(Theme.text)
        }
    }

    private func toggleControls() {
        model.noteInteraction()
        controls.toggle()
        if controls { scheduleHide() }
    }

    /// Denetimler 4 saniye sonra gizlenir (oynarken).
    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if !Task.isCancelled && model.playing && !scrubbing && panel == nil { controls = false }
        }
    }
}

enum PlayerPanel: String, Identifiable {
    case audio, subtitles, video
    var id: String { rawValue }
}

/// Ses ve altyazı seçimi: kaydırılabilir liste; seçince kapanır. Tercih edilen dildekiler önce.
struct TrackPanel: View {
    let kind: PlayerPanel
    @Bindable var model: PlayerModel
    let close: () -> Void

    var body: some View {
        NavigationStack {
            List {
                switch kind {
                case .audio:
                    audioSettings
                    ForEach(model.audioTracks.filter { $0.id >= 0 }) { track in
                        row(track.name, selected: track.id == model.currentAudio) { model.selectAudio(track.id) }
                    }
                case .subtitles:
                    subtitles
                case .video:
                    VideoStudioSections(model: model)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(L.ok, action: close) }
            }
        }
    }

    private var title: String {
        switch kind {
        case .audio: return L.playerAudio
        case .subtitles: return L.playerSubtitles
        case .video: return L.videoStudio
        }
    }

    /// Gece modu ve ses gecikmesi (seçince panel kapanmaz).
    @ViewBuilder
    private var audioSettings: some View {
        Section {
            Toggle(isOn: Binding(get: { model.nightMode }, set: { model.setNightMode($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.nightMode).font(Theme.body(15)).foregroundStyle(Theme.text)
                    Text(L.nightModeDesc).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                }
            }
            .tint(Theme.accent)
            .listRowBackground(Theme.surfaceHigh)
        }
        Section(L.audioDelay) {
            HStack(spacing: 12) {
                Button { model.setAudioDelay(model.audioDelayMs - 50) } label: {
                    Image(systemName: "minus.circle").font(.system(size: Theme.s(24)))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(L.audioEarlier)
                Text(L.audioDelayValue(Double(model.audioDelayMs) / 1000))
                    .font(Theme.mono(15))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity)
                Button { model.setAudioDelay(model.audioDelayMs + 50) } label: {
                    Image(systemName: "plus.circle").font(.system(size: Theme.s(24)))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(L.audioLater)
                if model.audioDelayMs != 0 {
                    Button(L.reset) { model.setAudioDelay(0) }.buttonStyle(.borderless)
                }
            }
            .foregroundStyle(Theme.accent)
            .listRowBackground(Theme.surfaceHigh)
            Text(L.audioDelayHint).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                .listRowBackground(Theme.surfaceHigh)
        }
    }

    @ViewBuilder
    private var subtitles: some View {
        Section(L.subtitleDelay) {
            HStack(spacing: 12) {
                Button { model.setSubtitleDelay(model.subtitleDelayMs - 100) } label: {
                    Image(systemName: "minus.circle").font(.system(size: Theme.s(24)))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(L.subtitleEarlier)
                Text(L.subtitleDelayValue(Double(model.subtitleDelayMs) / 1000))
                    .font(Theme.mono(15))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity)
                Button { model.setSubtitleDelay(model.subtitleDelayMs + 100) } label: {
                    Image(systemName: "plus.circle").font(.system(size: Theme.s(24)))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(L.subtitleLater)
                if model.subtitleDelayMs != 0 {
                    Button(L.reset) { model.setSubtitleDelay(0) }.buttonStyle(.borderless)
                }
            }
            .foregroundStyle(Theme.accent)
            .listRowBackground(Theme.surfaceHigh)
        }
        Section {
            row(L.playerSubtitlesOff, selected: model.currentSubtitle < 0) { model.selectSubtitle(-1) }
            ForEach(model.subtitleTracks.filter { $0.id >= 0 }) { track in
                row(track.name, selected: track.id == model.currentSubtitle) { model.selectSubtitle(track.id) }
            }
        }
        if !model.externalSubtitles.isEmpty {
            Section(model.request.url.isFileURL ? L.subtitleDownloaded : L.subtitleSources) {
                ForEach(Array(model.externalSubtitles.enumerated()), id: \.offset) { _, sub in
                    row([sub.lang?.uppercaseTr, sub.id].compactMap { $0 }.joined(separator: " · "), selected: false) {
                        model.selectExternal(sub)
                    }
                }
            }
        }
        Section {
            if let results = model.subtitleResults {
                if results.isEmpty && !model.request.url.isFileURL {
                    Text(L.subtitleNoAddon)
                }
                ForEach(results, id: \.self) { result in
                    Text(result.summary)
                }
            } else {
                Text(L.subtitleSearching)
            }
        }
        .font(Theme.body(12))
        .foregroundStyle(Theme.textSecondary)
    }

    private func row(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            close()
        } label: {
            HStack {
                Text(title).font(Theme.body(15)).foregroundStyle(Theme.text)
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
            }
        }
        .listRowBackground(Theme.surfaceHigh)
    }
}
