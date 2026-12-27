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
    /// Açılış ekranı (3.37): ilk kare gelene kadar yapımın görseli ve logosu.
    @State private var started = false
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
    /// Sessize almadan önceki ses (alt çubuktaki ses simgesi).
    @State private var lastVolume: Int32 = 100
    /// ±10 sn göstergesi (toplam saniye).
    @State private var seekFlash: Int?
    @State private var flashTask: Task<Void, Never>?
    @State private var doubleTap = DoubleTapSeek()
    /// Tek dokunuş, ikincisi gelmezse uygulanır.
    @State private var tapTask: Task<Void, Never>?
    @GestureState private var pinch: CGFloat = 1

    init(request: PlayRequest) {
        _model = StateObject(wrappedValue: PlayerModel(request: request))
    }

    /// Açılış ekranı ya da arabellek göstergesi (3.37).
    @ViewBuilder
    private var loadingLayer: some View {
        if !started && !model.failed {
            PlayerIntro(request: model.request, onClose: { dismiss() }).transition(.opacity)
        } else if model.buffering && !model.failed {
            ProgressView().tint(Theme.accent).scaleEffect(1.4)
        }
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
                    // Tek dokunuş: denetimler; çift dokunuş: solda 10 sn geri, sağda 10 sn ileri.
                    .onTapGesture { point in tapped(DoubleTapSeek.side(x: point.x, width: geo.size.width)) }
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
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                        .foregroundStyle(Theme.text)
                    Spacer()
                }
                .padding(.top, 24)
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            // ±10 sn göstergesi: kısa, yumuşak (akışı kesmez).
            if let flash = seekFlash {
                HStack {
                    if flash < 0 { seekFlashLabel(flash); Spacer() } else { Spacer(); seekFlashLabel(flash) }
                }
                .padding(.horizontal, Theme.s(60))
                .allowsHitTesting(false)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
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
            loadingLayer
            if model.failed {
                MessageView(text: L.playerFailed)
                    .background(Theme.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: 12))
                    .padding(40)
            }
            if controls && (started || model.failed) { overlay.transition(.opacity) }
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
                .padding(.bottom, controls ? Theme.s(130) : 32)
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
            // Ses, altyazı, görüntü: sağdan açılan cam panel (Stremio gibi, 3.31); dışına dokununca kapanır.
            if let kind = panel {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        Color.black.opacity(0.35)
                            .contentShape(Rectangle())
                            .onTapGesture { closePanel() }
                        TrackPanel(kind: kind, model: model) { closePanel() }
                            .frame(width: min(Theme.s(400), geo.size.width * 0.46))
                            .background(.ultraThinMaterial)
                            .background(Color.black.opacity(0.55))
                            .overlay(alignment: .leading) { Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1) }
                    }
                }
                .ignoresSafeArea()
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .environment(\.colorScheme, .dark)
            }
        }
        .animation(.easeOut(duration: 0.2), value: controls)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: model.boosting)
        .animation(.easeOut(duration: 0.18), value: seekFlash)
        .animation(.easeOut(duration: 0.25), value: model.skip?.kind)
        .modifier(PointerHidden(hidden: !controls && panel == nil))
        .animation(.easeOut(duration: 0.22), value: panel)
        // Mac (ve iPad imleci): fare hareket edince denetimler görünür, durunca gizlenir.
        .onContinuousHover { phase in
            if case .active = phase { showControlsBriefly() }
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
        // İlk kare oynayınca açılış ekranı solar (3.37).
        .onChange(of: model.playing && !model.buffering) { _, live in
            if live && !started { withAnimation(.easeOut(duration: 0.45)) { started = true } }
        }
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
    }

    private func closePanel() {
        panel = nil
        scheduleHide()
    }

    /// Mac ve iPad: alt çubukta bütün düğmeler (Stremio masaüstü gibi), ortada yalnız duraklayınca oynat. iPhone: ortada
    /// geri/oynat/ileri.
    private var desktopLayout: Bool { Platform.isMac || UIDevice.current.userInterfaceIdiom == .pad }

    /// Klavye (Mac ve iPad klavyesi): boşluk oynat/duraklat, ←/→ 10 sn, ↑/↓ ses, S atla, Esc kapat.
    private var keyboardShortcuts: some View {
        ZStack {
            Button("") { model.togglePlay(); showControlsBriefly() }.keyboardShortcut(.space, modifiers: [])
            Button("") { jumpWithFlash(-10); showControlsBriefly() }.keyboardShortcut(.leftArrow, modifiers: [])
            Button("") { jumpWithFlash(10); showControlsBriefly() }.keyboardShortcut(.rightArrow, modifiers: [])
            Button("") { changeVolume(10) }.keyboardShortcut(.upArrow, modifiers: [])
            Button("") { changeVolume(-10) }.keyboardShortcut(.downArrow, modifiers: [])
            Button("") { if model.skip != nil { model.skipSegment() } }.keyboardShortcut("s", modifiers: [])
            Button("") { if panel != nil { closePanel() } else { dismiss() } }.keyboardShortcut(.escape, modifiers: [])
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

    /// ±10 sn: arka arkaya basışlar toplanır, gösterge 0,8 sn sonra kaybolur.
    private func jumpWithFlash(_ seconds: Int64) {
        model.jump(seconds: seconds)
        let total = (seekFlash.map { ($0 < 0) == (seconds < 0) ? $0 : 0 } ?? 0) + Int(seconds)
        seekFlash = total
        flashTask?.cancel()
        flashTask = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            if !Task.isCancelled { seekFlash = nil }
        }
    }

    private func seekFlashLabel(_ seconds: Int) -> some View {
        Label(L.playerSeekFlash(seconds), systemImage: seconds < 0 ? "gobackward" : "goforward")
            .font(Theme.mono(15).weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            .foregroundStyle(Theme.text)
    }

    private func showControlsBriefly() {
        if !controls { controls = true }
        scheduleHide()
    }

    private var overlay: some View {
        ZStack {
            // Üstte ve altta yumuşak karartma (Stremio gibi); ortası açık.
            VStack(spacing: 0) {
                LinearGradient(colors: [Color.black.opacity(0.7), .clear], startPoint: .top, endPoint: .bottom).frame(height: 160)
                Spacer()
                LinearGradient(colors: [.clear, Color.black.opacity(0.8)], startPoint: .top, endPoint: .bottom).frame(height: 220)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            VStack(spacing: 0) {
                topBar
                Spacer()
                centerControls
                Spacer()
                bottomBar
            }
            .padding(.horizontal, Theme.s(24))
            .padding(.top, 14)
            .padding(.bottom, Theme.s(16))
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: Theme.s(17), weight: .semibold))
                    .frame(width: Theme.s(40), height: Theme.s(40))
                    .glassCapsule()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L.playerClose)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.request.ref.title).font(Theme.title(20)).tracking(-0.3).lineLimit(1)
                if let s = model.request.season, let e = model.request.episode {
                    HStack(spacing: 6) {
                        Text(episodeCode(s, e)).font(Theme.mono(12).weight(.semibold)).foregroundStyle(Theme.accent)
                        if let name = model.request.episodeTitle, !name.isEmpty {
                            Text(name).font(Theme.body(13)).foregroundStyle(Theme.text.opacity(0.8))
                        }
                    }
                    .lineLimit(1)
                }
            }
            Spacer()
            if zoom > 1 {
                controlButton("arrow.down.right.and.arrow.up.left", L.zoomReset) { withAnimation(.easeOut(duration: 0.2)) { zoom = 1 } }
            }
        }
        .foregroundStyle(Theme.text)
    }

    /// Alt çubuktaki simge düğmesi: aynı boy, imleçte vurgu.
    private func controlButton(_ icon: String, _ label: String, size: CGFloat = 20, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: Theme.s(size), weight: .medium))
                .frame(width: Theme.s(44), height: Theme.s(44))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(label)
    }

    private var audioMenu: some View {
        controlButton("speaker.wave.2", L.playerAudio) { openPanel(.audio) }
    }

    private var subtitleMenu: some View {
        controlButton("captions.bubble", L.playerSubtitles) { openPanel(.subtitles) }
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
            Image(systemName: "aspectratio").font(.system(size: Theme.s(20), weight: .medium)).frame(width: Theme.s(40), height: Theme.s(40))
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
            Group {
                if abs(model.rate - 1) > 0.01 {
                    Text(String(format: "%.2g×", Double(model.rate))).font(Theme.mono(14).weight(.semibold))
                } else {
                    Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: Theme.s(20), weight: .medium))
                }
            }
            .frame(width: Theme.s(40), height: Theme.s(40))
        }
        .accessibilityLabel(L.playerSpeed)
    }

    /// Ortada: iPhone'da geri/oynat/ileri; Mac ve iPad'de yalnız duraklayınca büyük oynat düğmesi.
    @ViewBuilder
    private var centerControls: some View {
        if desktopLayout {
            if !model.playing && !model.buffering && !model.failed {
                Button { model.togglePlay(); scheduleHide() } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: Theme.s(30)))
                        .frame(width: Theme.s(84), height: Theme.s(84))
                        .glassCapsule()
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.text)
                .accessibilityLabel(L.playerPlay)
            }
        } else {
            HStack(spacing: 48) {
                Button { jumpWithFlash(-10); scheduleHide() } label: {
                    Image(systemName: "gobackward.10").font(.system(size: Theme.s(28)))
                        .frame(width: 60, height: 60).glassCapsule()
                }
                .accessibilityLabel(L.playerBack10)
                Button { model.togglePlay(); scheduleHide() } label: {
                    Image(systemName: model.playing ? "pause.fill" : "play.fill").font(.system(size: Theme.s(34)))
                        .frame(width: 80, height: 80).glassCapsule()
                }
                .accessibilityLabel(model.playing ? L.playerPause : L.playerPlay)
                Button { jumpWithFlash(10); scheduleHide() } label: {
                    Image(systemName: "goforward.10").font(.system(size: Theme.s(28)))
                        .frame(width: 60, height: 60).glassCapsule()
                }
                .accessibilityLabel(L.playerForward10)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.text)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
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
                    .buttonStyle(.plain)
                    .disabled(model.resolvingNext)
                }
            }
            SeekBar(
                position: scrubbing ? scrubValue : Double(model.timeMs),
                length: Double(max(model.lengthMs, 1)),
                label: L.playerPosition,
                valueText: clockText(ms: scrubbing ? Int64(scrubValue) : model.timeMs),
                onStart: {
                    scrubValue = Double(model.timeMs)
                    scrubbing = true
                    hideTask?.cancel()
                },
                onChange: { value in
                    scrubValue = value
                    seekPreview().request(ms: Int64(value), lengthMs: model.lengthMs)
                },
                onEnd: { value in
                    model.seek(toMs: Int64(value))
                    scrubbing = false
                    preview?.clear()
                    scheduleHide()
                }
            )
            .overlay(alignment: .topLeading) { previewFrame }
            HStack(spacing: Theme.s(6)) {
                controlButton(model.playing ? "pause.fill" : "play.fill", model.playing ? L.playerPause : L.playerPlay, size: 22) {
                    model.togglePlay(); scheduleHide()
                }
                if desktopLayout {
                    controlButton("gobackward.10", L.playerBack10) { jumpWithFlash(-10); scheduleHide() }
                    controlButton("goforward.10", L.playerForward10) { jumpWithFlash(10); scheduleHide() }
                    volumeControl
                }
                Text("\(clockText(ms: scrubbing ? Int64(scrubValue) : model.timeMs)) / \(clockText(ms: model.lengthMs))")
                    .font(Theme.mono(13))
                    .foregroundStyle(Theme.text.opacity(0.85))
                    .padding(.leading, 6)
                    .lineLimit(1)
                    .fixedSize()
                Spacer(minLength: 8)
                subtitleMenu
                audioMenu
                speedMenu
                scaleMenu
                controlButton("camera.filters", L.videoStudio) { openPanel(.video) }
                controlButton(model.info == nil ? "info.circle" : "info.circle.fill", L.playbackInfo) { model.setInfoVisible(model.info == nil) }
                if !model.request.url.isFileURL {
                    ExternalPlayerMenu(stream: model.request.url, opened: { dismiss() }, failed: { externalError = $0 }) {
                        Image(systemName: "arrow.up.forward.app").font(.system(size: Theme.s(20), weight: .medium)).frame(width: Theme.s(40), height: Theme.s(40))
                    }
                    .accessibilityLabel(L.openExternal)
                }
            }
            .foregroundStyle(Theme.text)
        }
    }

    /// Ses: simge (dokununca sessiz / önceki) ve kaydırıcı (VLC %0–200).
    private var volumeControl: some View {
        HStack(spacing: 4) {
            controlButton(model.volume == 0 ? "speaker.slash.fill" : (model.volume < 100 ? "speaker.wave.1.fill" : "speaker.wave.2.fill"), L.playerVolume) {
                if model.volume == 0 { model.volume = lastVolume } else { lastVolume = model.volume; model.volume = 0 }
                scheduleHide()
            }
            SeekBar(
                position: Double(model.volume),
                length: 200,
                label: L.playerVolume,
                valueText: "\(model.volume)%",
                tint: Theme.text,
                step: 10,
                onStart: { hideTask?.cancel() },
                onChange: { model.volume = Int32($0) },
                onEnd: { model.volume = Int32($0); scheduleHide() }
            )
            .frame(width: Theme.s(96))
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

    private func tapped(_ side: DoubleTapSeek.Side) {
        tapTask?.cancel()
        if let seconds = doubleTap.tap(side) {
            jumpWithFlash(seconds)
            return
        }
        tapTask = Task {
            try? await Task.sleep(for: .seconds(DoubleTapSeek.singleTapDelay))
            if !Task.isCancelled { toggleControls() }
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
        if AppNavigation.keepControls { return }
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
            .listRowBackground(Theme.glass)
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
            .listRowBackground(Theme.glass)
            Text(L.audioDelayHint).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                .listRowBackground(Theme.glass)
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
            .listRowBackground(Theme.glass)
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
        .listRowBackground(Theme.glass)
    }
}

/// İnce sarma çubuğu (Stremio gibi): oynanan kısım turuncu; imleç üstündeyken ya da sürüklerken kalınlaşır ve tutamak görünür.
struct SeekBar: View {
    let position: Double
    let length: Double
    let label: String
    let valueText: String
    /// Dolu kısmın rengi (sarma turuncu, ses beyaz).
    var tint: Color = Theme.accent
    /// Erişilebilirlikte bir adım (sarmada 10 sn).
    var step: Double = 10_000
    let onStart: () -> Void
    let onChange: (Double) -> Void
    let onEnd: (Double) -> Void
    @State private var dragging = false
    @State private var hovering = false

    var body: some View {
        GeometryReader { geo in
            let fraction = length > 0 ? min(max(position / length, 0), 1) : 0
            let active = dragging || hovering
            let height: CGFloat = active ? 6 : 4
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22)).frame(height: height)
                Capsule().fill(tint).frame(width: geo.size.width * fraction, height: height)
                Circle()
                    .fill(Theme.text)
                    .frame(width: active ? 16 : 0, height: active ? 16 : 0)
                    .offset(x: geo.size.width * fraction - (active ? 8 : 0))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !dragging {
                            dragging = true
                            onStart()
                        }
                        onChange(Self.value(at: value.location.x, width: geo.size.width, length: length))
                    }
                    .onEnded { value in
                        dragging = false
                        onEnd(Self.value(at: value.location.x, width: geo.size.width, length: length))
                    }
            )
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.15), value: active)
        }
        .frame(height: 32)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onEnd(min(length, position + step))
            case .decrement: onEnd(max(0, position - step))
            @unknown default: break
            }
        }
    }

    private static func value(at x: CGFloat, width: CGFloat, length: Double) -> Double {
        guard width > 0 else { return 0 }
        return Double(min(max(x / width, 0), 1)) * length
    }
}

/// Denetimler gizliyken fare imleci de gizlenir (Mac'te "Designed for iPad" ve iPad imleci). Pencereye bir imleç etkileşimi
/// eklenir; gizliyken imleç stili `.hidden()`. Fare oynayınca denetimler görünür, imleç de geri gelir.
struct PointerHidden: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        content.background(PointerHider(hidden: hidden).allowsHitTesting(false))
    }
}

private struct PointerHider: UIViewRepresentable {
    let hidden: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> HostView {
        let view = HostView()
        view.coordinator = context.coordinator
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: HostView, context: Context) {
        context.coordinator.hidden = hidden
        context.coordinator.interaction?.invalidate()
    }

    static func dismantleUIView(_ view: HostView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class HostView: UIView {
        weak var coordinator: Coordinator?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let window { coordinator?.attach(to: window) } else { coordinator?.detach() }
        }
    }

    final class Coordinator: NSObject, UIPointerInteractionDelegate {
        var hidden = false
        var interaction: UIPointerInteraction?

        func attach(to window: UIWindow) {
            guard interaction == nil else { return }
            let interaction = UIPointerInteraction(delegate: self)
            window.addInteraction(interaction)
            self.interaction = interaction
        }

        func detach() {
            if let interaction { interaction.view?.removeInteraction(interaction) }
            interaction = nil
        }

        func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
            hidden ? .hidden() : nil
        }
    }
}


/// Oynatıcı açılışı (3.37, Stremio/Nuvio'daki gibi): siyah ekran yerine yapımın koyulaştırılmış görseli, ortada logo (yoksa ad),
/// altında bölüm ve ince yükleniyor göstergesi; video oynamaya başlayınca solarak kaybolur.
struct PlayerIntro: View {
    let request: PlayRequest
    var onClose: () -> Void = {}
    @State private var logo: String?

    var body: some View {
        ZStack {
            Color.black
            if let url = TMDBImage.backdropLarge(request.ref.backdropPath) {
                RemoteImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.clear
                }
                .opacity(0.45)
                .ignoresSafeArea()
            }
            LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 18) {
                TitleLogo(path: logo, title: request.ref.title, font: Theme.title(34), height: Theme.s(110), maxWidth: Theme.s(420))
                    .multilineTextAlignment(.center)
                if let season = request.season, let episode = request.episode {
                    Text([episodeCode(season, episode), request.episodeTitle].compactMap { $0 }.joined(separator: " · "))
                        .font(Theme.mono(14)).foregroundStyle(Theme.text.opacity(0.85)).lineLimit(1)
                }
                ProgressView().tint(Theme.accent).padding(.top, 6)
            }
            .padding(32)
            .allowsHitTesting(false)
            // Yüklenirken de çıkılabilsin.
            VStack {
                HStack {
                    Button(action: onClose) { GlassCircleIcon(icon: "chevron.left") }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L.playerClose)
                    Spacer()
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 52)
        }
        .ignoresSafeArea()
        .task {
            if let d = try? await TMDBClient.shared.detail(request.ref.type, request.ref.tmdbId) { logo = d.logoPath }
        }
    }
}
