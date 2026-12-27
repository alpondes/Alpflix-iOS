# Alpflix iOS — Claude Code çalışma notları

Alpflix'in (Android, `alpondes/Alpflix`) iPhone sürümü: SwiftUI, iOS 17+, kişisel kullanım, TestFlight.
İlk sürüm: keşfet, arama, yapım sayfası (sezon/bölüm, izlendi), Stremio eklentileriyle kaynaklar,
VLC oynatıcı (ses/altyazı/hız, kaldığın yer, sıradaki bölüm), kütüphane durumları, izlemeye devam et, indirme (arka planda, yalnız Wi-Fi; sezonu indir),
Android yedeğini içe aktarma. 0.6: listeler ve akıllı listeler, tarihli izleme / buraya kadar / sezonu izledim,
İlgilenmiyorum, dizi rozetleri, kişi sayfası ve takip, ana sayfa düzeni (Türkiye ve mevsim satırları), takvim ve
yeni bölüm bildirimi, istatistikler, oynatıcıda altyazı gecikmesi/görünümü, basılı tut 2x, parlaklık/ses kaydırma,
duraklatınca oyuncular, Wyzie Subs, bir kerelik Trakt içe aktarma (kullanıcı adı + Client ID ya da ZIP).
0.7: Wi-Fi eşitleme (Android ile aynı protokol, `Sync/`): Bonjour `_alpflix._tcp`, 12 karakterlik eşleştirme kodu,
AES-GCM şifreli TCP çerçeveleri; kaldığın yer, izlemeler/silmeler, durumlar, İzlemeye devam et kaldırmaları.
0.8 (Android 5.4.0 ile aynı): dosya parmak iziyle sürüme göre altyazı (`VideoHash`), gece modu (VLC ekolayzeri +
sıkıştırıcı), ses gecikmesi, "Hâlâ izliyor musun?", rastgele bölüm, oynatma bilgisi, iki parmakla yakınlaştırma.
0.9 (Android 5.5.0 ile aynı): Platformlar yeni tasarım (sekmeler, platform çoklu süzgeç, tür, tarih/ad sıralaması,
gün başlıkları); ad kuralı `TMDBClient.named` (Türk yapımı özgün adıyla, yabancı yapım İngilizce; en-US adları kalıcı
önbellekte); 2.13'ten beri her yerde (`Core/TitleNames.swift`).
1.0 (Android 6.0.0 ile aynı): sinematik sade tasarım (ana sayfada öne çıkan `HeroBanner`, afişlerde ince kenar,
iPad'de geniş afiş ve okunur genişlikte yapım sayfası), Platformlar'da Dijitale düşenler sekmesi (`DigitalDrops`,
sinemadan dijitale; son 30 gün ve yakında), ağ istekleri `concurrentMap` ile paralel (Platformlar, ana sayfa,
takvim, takip, afiş tamamlama).
1.1 (Android 6.1.0 ile aynı): İzlemediklerimi indir, indirme kalitesi (`DownloadPick`: Küçük/Dengeli/En iyi, HEVC/AV1
önce, boyut sınırı), internetsiz açılış (TMDB ayrıntı/sezon `tmdb-cache` diske; çevrimdışıyken ana sayfada indirilenler,
`NetworkStatus`).
2.0 (Android 7.0.0 ile aynı): pano düzeni — ana sayfada `HomeDashboard` (bu akşam, dijitale düştü, bu hafta, Netflix 1
numara, İzleyeceklerim, bu ay), `Components/Bento.swift` (`BentoTile`, `TileLabel`, `GlassBorder`, `glassCapsule`: iOS 26'da
Liquid Glass, öncesinde ince malzeme); iOS 26'da sistemin yüzen cam sekme çubuğu; İstatistikler ve Platformlar kutulu
(Platformlar'da sayılı bölüm kutuları, `PlatformsRoute(tab:)`).
2.1: taşma düzeltmesi — geniş görseller `BackdropImage` ile (doğal genişliği yerleşimi büyütmez; `.fill` görsele
`frame(maxWidth: .infinity)` verme, sütunu ekrandan taşırır). Ana sayfada başlık çubuğu gizli: öne çıkan görsel durum
çubuğunun altına uzanır, üstte cam takvim/profil düğmeleri (`HomeTopButtons`); görsel yokken tarihli kendi başlığı.
iOS 26'da gezinme çubuğuna özel görünüm verilmez (başlıklar hiç çizilmiyordu). Simülatör denetimi TMDB anahtarıyla
derlenir (ekran görüntülerinde gerçek içerik).
2.1.1 (Android 7.0.1 ile aynı): atlama zamanlarında TheIntroDB'de eksik tür introdb.app'ten (IMDb) tamamlanır.
2.2: Apple Silicon Mac'te (TestFlight, "Designed for iPad") çalışır: `Core/Platform.swift` (`Platform.isMac`); Mac'te
ekran döndürme ve parlaklık yok (kaydırma hep ses), indirme kablolu ağda da sürer (pahalı olmayan her bağlantı),
oynatıcıda klavye: boşluk, ←/→ 10 sn, ↑/↓ ses, S atla, Esc kapat. Simülatör denetimi iPad ana sayfa görüntüsü de alır.
Mac'te açmak için App Store Connect → TestFlight → test grubu → "Test iPhone and iPad Apps on Apple Silicon Macs" açık olmalı.
2.2.1 (Android 7.1.0 ile aynı): Wi-Fi eşitleme eklentileri de taşır (`SyncDoc.addons`, `SyncAddons.plan`; `syncAddonAt`,
`syncAddonRemovals`); eklenecekler manifest ağdan alınarak `LanSyncEngine.handle` sonrası eklenir.
2.3 (Aşama 1): Xcode 27 / iOS 27 SDK; CI sadeleşti (tek denetim işi, main'de yalnız TestFlight, belge değişikliği
çalıştırmaz). Sahne yaşam döngüsü zaten SwiftUI `App` + `UIApplicationSceneManifest`.
2.4 (Aşama 2): kilit ekranı, Denetim Merkezi, kulaklık ve Mac medya tuşları — `Features/Player/NowPlaying.swift`
(`NowPlayingCenter`: MPNowPlayingInfoCenter + MPRemoteCommandCenter; oynat/duraklat, ±10 sn, sarma, sonraki bölüm;
oynatıcı kapanınca temizlenir).
2.5 (Aşama 3): MP4/MOV/M4V ve HLS kaynaklarda AVPlayer yolu (`Features/Player/AVPlayback.swift`: `AVCompat`,
`PlaybackScreen`, `AVPlaybackView`) — PiP (uygulamadan çıkınca kendiliğinden), AirPlay, kaldığın yer, izlendi, atlama;
"VLC ile aç" ile aynı konumdan VLC'ye geçilir. Diğer kaynaklar VLC'de. Atlama yüklemesi ortak: `SkipSegments.load`.
2.6 (Aşama 4): bütün modeller `@Observable` (görünümlerde `@State`, `@Environment(Tip.self)`, `@Bindable`; ağır
oynatıcı modelleri tek seferlik oluşturma için `@StateObject` + `ObservableObject`). `LibraryStore` alanları ayrı ayrı
izlenir (`titles`, `events`, … ; `reminderItems`, `followingPeople`), disk biçimi `AppData` aynı; yalnız değişen alan
atanır. Eşitleme değişiklikleri `LibraryStore.onChange` ile (Combine yok). `Core/Log.swift`: `os.Logger` kategorileri ve
`AppAlert` (veri okunamaz/yazılamaz, yedek oluşmaz → kısa Türkçe uyarı). Ayar anahtarları `Core/SettingsKeys.swift`.
`concurrentMap` Sendable uyumlu.
2.7 (Aşama 5): `AlpflixTests` (Swift Testing; `project.yml` test hedefi, Podfile'da `inherit! :search_paths`): atlama
zamanları, eşitleme (kod/anahtar/grup test vektörü, birleştirme, eklentiler, eski belge), Android yedeği, ZIP, Trakt,
indirme seçimi, sıradaki bölüm, AppData/LibraryStore kodlama. Denetimde ve TestFlight'tan önce `xcodebuild test`;
testler geçmezse TestFlight'a yüklenmez.
2.8 (Aşama 6): Mac menüleri — `Core/AppNavigation.swift` (`AppNavigation.selection`, `AlpflixCommands`: Git menüsü,
⌘1–5 sekmeler, ⌘F arama ve odak, ⌘, ayarlar); iOS 18+'da sekmeler `Tab` + `.sidebarAdaptable` (iPad/Mac'te kenar çubuğu,
iPhone'da aynı alt çubuk); afiş kartları ve pano kutularında `.hoverEffect`.
2.9 (Aşama 7.1, Android kaynak kuralları): Oynat / İzlemeye devam kaynakları `SourcesRoute(auto: true)` ile açar; Ayarlar >
Kaynak seçimi'ndeki kurallara (`Addons/SourceRules.swift`: `SourceRule`, ör. "1080p, hazır, 15 GB altı") ilk uyan kaynak
kendiliğinden oynar, uyan yoksa liste; yapım sayfasında "Kaynak seç" listeyi açar. Süzgeç `SourceFilter` / `SourcePicking`
indirme seçimiyle (`DownloadPick`) ortak.
2.10 (Aşama 7.2): harici oynatıcı — `Features/Player/ExternalPlayer.swift` (Infuse `infuse://x-callback-url/play?url=`,
VLC `vlc-x-callback://x-callback-url/stream?url=`, Outplayer `outplayer://`); kaynak satırı menüsü, oynatıcı düğmesi,
Ayarlar'da "Kaynakları şurada oynat". Yalnız http adresler; adres log'a yazılmaz.
2.11 (Aşama 7.3): sarma önizlemesi — `Features/Player/SeekPreview.swift` (VLC oynatıcı sarma çubuğu; 5 sn dilim, 48 kare
önbellek, yalnız son istek). MP4/MOV/M4V yerel ya da http AVAssetImageGenerator, indirilmiş MKV vb. `VLCMediaThumbnailer`;
HLS ve uzak MKV'de kapalı. AVPlayer yolunda sistem oynatıcısının kendi sarma çubuğu.
2.12 (Aşama 7.4, Alptrack'teki gibi; evrenler kullanıcı kararıyla yapılmadı): film sayfasında seri — `Features/Detail/SeriesSection.swift`
(`belongs_to_collection` → `TMDBClient.collection`, diske de yazılır): yayın sırasıyla numaralı afişler, izlendi işareti,
sıradaki film ("SIRADAKİ"), çıkmamışlar "YAKINDA", "Yayın sırasıyla N film · X/Y izlendi · Sıradaki: …" ya da "Seriyi bitirdin",
ilerleme çubuğu, "Kalanları listeye ekle" (çıkmış, listede olmayanlar İzleyeceğim'e). Mantık `FilmSeries` testli.
2.13 (Aşama 7.5): ad kuralı her listede (`TitleNames.display`, `TMDBClient.names`: Keşfet, aramalar, ana sayfa, akıllı listeler,
öneriler, yapım sayfası adı; kütüphaneye de kuralla yazılır) ve başlık logoları (`TitleNames.pickLogo`: Türk yapımında
Türkçe, yabancıda İngilizce, yoksa dilsiz; yalnız PNG; ayrıntı isteğine `images` eklendi) — yapım sayfasında ve öne çıkan
alanda `TitleLogo`, logo yoksa yazı.
3.0 (Android 8.0 ile aynı; kullanıcı kararı: Alptrack'in tasarımı ve Wrapped mantığı): nötr, neredeyse siyah zemin
(`#0B0B0D`, yüzeyler `#131316`/`#1B1B1F`, kenar `#27272C`, metin `#EDEDEF`/`#9B9BA4`), vurgu turuncu kaldı; Geist ve
Geist Mono (`Resources/Fonts`, OFL); afiş köşesi 14, ince ışık kenarı (beyaz %7), kutular 18 (3.27'den beri 14). Wrapped
(`Features/Wrapped/`: `Recaps.build` testli; hikâye slaytları, 6 sn'de geçer, basılı tutunca durur; paylaşılabilir 9:16 kart
`ImageRenderer` + `ShareLink`): İstatistikler'de seçili dönemin kutusundan açılır.
3.1 (Aşama 7.6, Android içe aktarma ile aynı): IMDb ve Letterboxd CSV — `Features/Import/CsvImport.swift` (`CSV`,
`CSVImportParser.imdb/letterboxd/letterboxdMerged`): IMDb watchlist, ratings (yalnız izlenme tarihi), listeler; Letterboxd ZIP ya da
diary/watched/watchlist/lists (diary'deki film watched.csv'den ikinci kez gelmez). Puanlar okunmaz, sayılır. Eşleşme IMDb kimliği,
yoksa ad + yıl (`TMDBClient.match(year:)`).
3.2 (Aşama 7.7, Android bitiş kartı ile aynı): yıl ve ay özeti Wrapped'te (3.0). Dizi bitiş kartı — `Features/Wrapped/SeriesFinish.swift`
(`SeriesFinish.of/isComplete` testli; `SeriesFinishWatcher`: son izlenen dizi sona ermiş/iptal ve bütün bölümleri izlendiyse
oynatıcı kapandıktan sonra bir kez; gösterilenler `finished_series_shown`), kart `ImageRenderer` + `ShareLink` ile paylaşılır.
3.3 (Aşama 7.8, Android takvimi ile aynı): hafta ve ay görünümü (`CalendarMode`, `CalendarMath` testli; önceki/sonraki, Bugün,
ayda güne dokununca o günün bölümleri). Takvimdeki diziler Android'deki kural: en az bir bölümü izlenmiş, "Bıraktım" olmayan.
İzleyeceklerim'deki filmlerin çıkışı Android'de kullanıcı kararıyla takvimden çıkarıldığı için eklenmedi.
3.4 (Aşama 7.9, Android ile aynı): duraklatınca oyuncular — bölümde önce konuklar ("Konuk" etiketi, `episodeCast` → `guests`),
oyuncuya dokununca kişi sayfası oynatıcının üstünde sayfa olarak açılır (video duraklı kalır).
3.5 (Aşama 7.10, Android başarımları ile aynı): `Features/Achievements/` — 68 rozet ailesi / 200'den fazla kademe (`Badges`),
aylık bingo (`Bingo`), haftalık görevler ve seri (`WeeklyQuests`), eleme turnuvası (`Tournament`, İzleyeceklerimden 4/8/16).
Bingo ve görevler Kotlin `Random(seed).shuffled` ile aynı (`KotlinRandom`, XorWow; vektörler Android'de doğrulandı), yani iki cihazda
aynı kart. `TitleFacts` tür kimliği, ülke, dil, yıl taşır (eskiler başarımlar ekranında tamamlanır). Metinler Android'den (`L.badgeTitles`).
Giriş: Kütüphane ve İstatistikler araç çubuğu.
3.6 (Aşama 7.11, Android ile aynı): Keşfet'te keşif araçları — zaman makinesi (`TimeMachine` testli; yıl, on yıl kısayolları, her ay
çıkanlar, film/dizi süzgeci), dönem makinesi (`StoryEras`: 26 dönem, TMDB konu etiketleri VEYA), dünya haritası (MapKit: haritaya
dokununca ülke `CLGeocoder` ile, ya da listeden; popüler/yeni film ve diziler `countryTitles`).
3.7 (Aşama 7.12, Android ile aynı): ödül arşivi (`Features/Awards/`: `Awards` SPARQL ve ayrıştırma testli, `AwardsStore`
Wikidata'dan iki adımda, `Application Support/awards`'ta; haftada bir, sezonda günde bir tazelenir; 8 film/dizi kurumu, ödül avları,
kategoriler, yıllara göre), ana sayfada ödül sezonu, yapım sayfasında Ödüller ve "Gerçek hikâyesi" (`TrueStory`: TMDB konu etiketi
ya da belgesel/tarih türü → Wikidata öznesi → Vikipedi özeti). Müzik ödülleri (Grammy, film şarkıları) iPhone'da müzik olmadığı için yok.
3.8 (Aşama 7.13, Android müzik önizlemeleri ile aynı): yapım sayfasında Müzikler — `Features/Music/Soundtracks.swift` (iTunes Arama
API'si, önce TR sonra US mağazası; `Soundtracks.match` testli: ad kelime olarak geçmeli, soundtrack sözcüğü ve yıl yakınlığı), 30 sn
önizleme (`PreviewPlayer`, sayfadan çıkınca susar), albüm Apple Music'te açılır.
3.9 (Aşama 7.14, Android ile aynı): `Features/Galaxy/` — yapım özetleri (`TitleProfiles`: tür, ülke, oy sayısı, kişiler, 20 öneri;
`Application Support/facts/titles.json`), sinema galaksisi (`Galaxy`: türler kümeler, izlenenler yıldız, önerilenler sis, yönetmen/oyuncu
takımyıldızları; Canvas, sürükle/yakınlaştır, seferler `Expeditions`), sinema kartları (`Cards`: nadirlik oy sayısından, albümler,
haftanın paketi Kotlin tohumuyla aynı), haftalık gazete (`Gazette`). Hesaplar testli. Giriş: Keşfet araçları, Kütüphane.
3.10 (Aşama 7.15, Android ile aynı): kısa videolar — `Features/Shorts/Shorts.swift` (`Shorts.pick/interleave` testli; TMDB video
anahtarları, resmî YouTube IFrame gömme oynatıcısı `YouTubeEmbed` (WKWebView), akış ayıklama yok; dikey sayfalı akış, yalnız görünen oynar,
sessiz başlar; Listeye ekle, İlgilenmiyorum, Detay; gömmesi kapalı video akıştan düşer). Platformlara yeni gelenler etiketi iPhone'da yok
(iPhone'da seçili platform ayarı yok).
3.11 (Aşama 7.16, Android görüntü stüdyosu ile): `Features/Player/VideoStudio.swift` (`VideoLook`, `VideoLooks` testli) ve
`VideoStudioPanel.swift` — VLC oynatıcıda ön ayarlar (Doğal, Sinema, Canlı, Yeşilçam, Gece, Keskin), parlaklık/kontrast/doygunluk
VLC adjust filtresiyle oynarken, keskinlik ve film greni VLC sharpen/grain filtreleri yüklemede ("Şimdi uygula" aynı konumdan yeniden
açar, ses/altyazı seçimi korunur). Sıcaklık yok (VLCKit 3'te renk sıcaklığı filtresi yok; Gece ön ayarı sıcaklıksız). Kendi giriş/jenerik
tespiti yapılmadı: VLCKit 3 çözülmüş ses örneklerini vermiyor (Android'deki `AudioTap` karşılığı yok); atlama TheIntroDB/introdb.app'ten.
3.12 (Aşama 8.1): widget'lar — `AlpflixWidgets` eklentisi (`com.alpflix.ios.widgets`): Bu akşam, Sıradaki bölüm, Geri sayım; ana ekran
(küçük/orta) ve kilit ekranı. Veri `Shared/WidgetSnapshot.swift` (testli) + `Shared/WidgetShare.swift`: App Group yerine (kullanıcı kararı)
ortak anahtar zinciri grubu `$(AppIdentifierPrefix)com.alpflix.shared` (`Config/*.entitlements`; profillerde zaten izinli, kayıt gerekmez).
Uygulama yazar: `Features/Widgets/WidgetFeed.swift` (ana sayfa takvimi ve İzlemeye devam et yüklenince). Dokununca `alpflix://title/<tür>/<id>`
→ Ana Sayfa yığınında yapım sayfası (`AppNavigation.open`). Widget metinleri `AlpflixWidgets/WidgetStrings.swift` (`WL`; `L` eklentide
derlenmez). TestFlight eklentinin kimliğini ve profilini kendisi oluşturur.
3.13 (Aşama 8.2): bölümler arasında ses ve altyazı dili — `Features/Player/TrackMemory.swift` (testli): dizide kullanıcının seçtiği ses/altyazı
dili (VLC iz adından ya da eklenti dil kodundan iki harfli koda; tanınmazsa iz adı; altyazı kapalı da) dizi başına `track_memory`'de, sonraki
bölümlerde izler belirince bir kez seçilir; gömülü izde yoksa eklenti altyazısından. Filmlerde yok.
3.14 (Aşama 8.3): altyazı gecikmesi 100 ms adımla; oynatıcıda görüntü ölçeği menüsü (`Features/Player/VideoScale.swift`, testli:
Sığdır / Doldur (kırp) / Uzat; VLC'nin sığdırdığı görüntüye ölçek, iki parmakla yakınlaştırmayla çarpılır; kalıcı `video_scale`).
3.15 (Aşama 8.5; 8.4 sarma önizlemesi 7.3'te yapıldı): takvimde Ajanda görünümü (`CalendarMode.agenda`, `CalendarMath.agenda` testli):
seçili günden 14 gün, yalnız bölümü olan günler, Bugün/Yarın başlıkları; görünüm seçimi kalıcı (`calendar_mode`).
3.16 (Aşama 8.6): Keşfet'te (ve zaman makinesinde) kartı basılı tutunca fragman önizlemesi — `Features/Discover/TrailerPreview.swift`
(`TrailerPreviewMenu`: `contextMenu` önizlemesi; `TMDBDetail.trailerKey` testli, resmî YouTube gömme `YouTubeEmbed` sessiz; fragman yoksa geniş
görsel ve özet; menüde İzleyeceklerime ekle, İlgilenmiyorum).
3.17 (Aşama 8.7): yapım sayfasında Ekstralar — `Features/Detail/ExtrasSection.swift` (`Extras.pick/label` testli: TMDB videolarından kamera
arkası, yapım, hatalı çekimler, klipler/silinmiş sahneler, açılış; fragmanlar hariç, en çok 20), dokununca resmî YouTube gömme oynatıcısı
denetimli ve döngüsüz (`YouTubeEmbed(controls:loop:)`), gömmesi kapalıysa YouTube'da aç.
3.18 (Aşama 8.8): ana sayfada Sabitlenenler satırı — yapım sayfasında Daha fazla → "Ana sayfaya sabitle" (`LibraryStore.togglePin`,
`AppData.pinned`, eski veride boş); satır `HomeRow.pinned`, ana sayfa düzeninden taşınır/gizlenir; sonradan eklenen satırlar kayıtlı sıraya
varsayılan yerlerinde girer (`LibraryStore.homeRows(saved:)`, testli). Sabitlenenler Wi-Fi eşitlemesine girmez (Android'de yok).
3.19 (Aşama 8.9): kaynaklar sürümlere göre gruplu — `Addons/SourceGroups.swift` (`SourceGroups.make` testli: çözünürlük + DV/HDR/REMUX/HEVC/AV1;
genel sıra korunur, yalnız torrent sonda; grupta 2 kaynak, "N kaynak daha" açar; tek sürümde düz liste); aramada Diziler ve Filmler ayrı
bölümler (`SearchGroups`, ilk sonucun türü önce).
3.20 (Aşama 8.10): eklenti uyarıları — `Addons/AddonHealth.swift` (`AddonHealthRules` testli): her kaynak isteği ölçülür
(`AddonClient.streamsChecked/allStreamsReport`), son 10 deneme adres özetiyle (SHA-256, adres ikinci kez saklanmaz) `addon_health`'te;
son iki deneme başarısızsa "yanıt vermedi", başarılı yanıtların ortancası 8 sn'den uzunsa "yavaş" (Ayarlar'daki eklenti satırında);
kaynaklar ekranında bu yüklemede yanıt vermeyen ya da 10 sn'yi aşan eklenti adıyla uyarı. Metinlerde adres yok.
3.21 (Aşama 8.11): yeni bölüm bildiriminin saati seçilir (takvimde bildirim açıkken saat seçici; `episode_alert_minutes`, varsayılan 10.00;
`EpisodeAlerts.components` testli); saat değişince bildirimler yeniden kurulur. Yakında hatırlatıcıları (Platformlar) 10.00'da kalır.
3.22 (Aşama 8.12): alternatif uygulama simgeleri — Gece (varsayılan), Turuncu, Açık, Grafit (`Assets.xcassets/AppIcon*.appiconset`, Ayarlar
önizlemeleri `*Preview.imageset`; project.yml `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`); Ayarlar'da `AppIconSection`
(`AppIconChoice` testli); simge değiştirilemeyen yerde (Mac) bölüm görünmez.
3.23 (Aşama 9.1): indirmeler için Canlı Etkinlik — `Shared/DownloadActivityAttributes.swift`, `Downloads/DownloadActivity.swift`
(`DownloadSummary` testli; `DownloadActivityController`: indirme başlayınca açılır, en sık 5 sn'de bir ve durum değişince güncellenir, hepsi
bitince kapanır; Mac'te ve Canlı Etkinlikler kapalıysa yok), görünüm `AlpflixWidgets/DownloadLiveActivity.swift` (kilit ekranı, Dynamic Island).
Arka planda iOS uygulamayı yalnız indirme olaylarında uyandırdığı için ilerleme o anlarda ve uygulama açıkken güncellenir.
3.24 (Aşama 9.2): Kestirmeler ve Spotlight — `Features/Intents/AppIntents.swift`: `PlayNextEpisodeIntent` ("Sıradaki bölümü oynat";
dizi verilmezse en son izlenen, yarım kalan kaldığı yerden; `NextUp.route`, kaynaklar kurallarla açılır), `OpenTitleIntent` (OpenIntent),
`TitleEntity`/`TitleQuery` (kütüphanede Türkçe harf/aksan duyarsız arama `IntentSearch` testli), `AlpflixShortcuts`. Spotlight: iOS 18'de
`IndexedEntity` + `indexAppEntities`, iOS 17'de Core Spotlight öğeleri (`onContinueUserActivity`); kütüphane değişince yenilenir.
`LibraryStore.current` etkin kütüphane. App Intents başlıkları ve kestirme cümleleri derlemede okunduğu için bu dosyada sabit Türkçe metin.
3.25 (Aşama 9.3): arka plan yenilemesi — `Core/BackgroundRefresh.swift` (BGAppRefreshTask `com.alpflix.ios.refresh`, SwiftUI
`.backgroundTask(.appRefresh)`, en erken 6 saatte bir; arka plana geçerken istenir): yeni bölüm bildirimleri yeniden kurulur, hatırlatıcı
bildirimleri eşitlenir (`ReminderScheduler.plan/resync` testli), widget özeti tazelenir. Info.plist `fetch` ve `BGTaskSchedulerPermittedIdentifiers`.
Yedek işi değildir.
3.26 (Aşama 9.4): ATS — genel `NSAllowsArbitraryLoads` kalır (herkese açık HTTP eklenti/altyazı adresleri önceden bilinemez;
`...ForMedia`, `...InWebContent` ya da `NSAllowsLocalNetworking` eklenirse iOS genel izni yok sayar ve HTTP eklentiler bozulur), bilinen
alanlarda (TMDB, Wikidata/Vikipedi, iTunes, YouTube, TheIntroDB, introdb.app, Wyzie, Trakt, Netflix, GitHub) `NSExceptionDomains` ile HTTPS ve
TLS 1.2 zorunlu (`TransportSecurityTests`). VLC kendi ağ katmanını kullanır, ATS'den etkilenmez. Kamera/mikrofon izin metinleri kalır:
MobileVLCKit kamera/mikrofon yakalama API'lerini bağlar, açıklama yoksa App Store yüklemeyi reddeder; uygulama ikisini de kullanmaz.
3.26.1: Mac'te afişler büyük (`PosterSize` in `Components.swift`: satır 200, ızgara 180–240, liste 76, seri 150; iPhone/iPad aynı);
`SectionTitle(inset:)` — boşluklu kabın içinde `inset: false` (yapım sayfası bölümleri, ödül sezonu: çift girinti kaldırıldı); arama kutusu
hep görünür (`.navigationBarDrawer(displayMode: .always)`); kütüphane menüsünde uzun adlar küçülerek sığar.
3.27 (kullanıcı isteği; iPhone ve Mac): ana sayfada öne çıkan film (`HeroBanner`) ve ödül sezonu yok, üstte tarih + başlık; pano
`HomeDashboard` Alptrack'in istatistik kartları gibi sade `StatCard`'lar (turuncu simge, büyük mono değer, etiket; düz yüzey, ince kenar):
Bu akşam, Bu hafta, Dijitale düştü, Netflix 1 numara, İzleyeceklerim, Bu ay. `BentoTile` düz yüzey + `Theme.border` kenarı, köşe 14, vurgulu
kutu dolu değil (turuncu kenar/etiket). Vurgu turuncu kaldı (kullanıcı kararı). Mac (13 inç): `Theme.scale = 1.25` (açılışta) — bütün
`Theme.body/title/mono/display`, `Theme.s(...)` ile SF simge boyları, `gutter`, `tileGap` ölçeklenir (widget'ta 1); yapım sayfası Mac'te
1240 genişlikte (`readableWidth`); afişler `PosterSize`; kenar çubuğu Alptrack gibi gruplu (`TabSection`: Göz at / Sen).
3.28 (kullanıcı kararı: "Cam Katmanlar" tasarımı, 4 taslak arasından B; iPhone, Mac ve Android): zemin `#101015`, her ekranın arkasında
`AmbientBackground` (`Components/Glass.swift`: solda mavi-gri `ambientCool`, sağda sıcak `ambientWarm` bulanık ışık; sabit, animasyonsuz);
kartlar cam — `glassCard(radius:)` (iOS 26'da Liquid Glass `glassEffect`, öncesinde ince malzeme + beyaz %8 + %16 kenar); liste satırları ve
haplar `Theme.glass` / `glassHigh`; kutu köşesi 20, afiş 16. Ana sayfada üstte cam düğmeler ve `ResumeHero` ("Kaldığın yerden": geniş görsel
üstünde cam panel, ilerleme ve oynat), altında cam `StatCard`'lar. Oynatıcı katmanları ve sayfa (sheet) zeminleri düz kaldı (okunurluk).
3.28.1: yapım sayfası iPad/Mac'te ferah — üst görsel 16:9 oranında (pencerenin %75'ini geçmez, `heroHeight`), alta doğru saydamlaşır
(maske; düz renge kararmaz), ad ve düğmeler görselin alt kısmına biner; geniş kenar boşluğu `side` (32, Mac'te ölçekli), bölüm aralığı 32,
düğmeler 560 ve özet 820 genişlikte; oyuncu hücreleri görselden geniş (`PosterSize.mac(88)`); `MediaRow(gutter:)`. Simülatör denetimi iPad'de
yapım sayfasının görüntüsünü de alır (`-alpflixOpen movie:771`, `AppNavigation.homePath`).
3.28.2: Mac'te görüntü stüdyosuyla ("Sinema" ön ayarı) her oynatıcı açılışında çökme düzeltmesi — keskinlik ve gren (yüklemede VLC
`video-filter`) Mac'te kapalı (`VideoLook.filtersAvailable`, kaydırıcılar gizli); parlaklık/kontrast/doygunluk açılışta değil video oynamaya
başlayınca kurulur (`adjustPending`); çökme koruması: ayarla açılan video 3 sn oynamadan uygulama kapanırsa (`local_video_look_armed`) sonraki
açılışta stüdyo bu cihazda kapanır (`local_video_look_broken`, panelde not ve "Yeniden dene"); kullanıcı kapatınca koruma kalkar.
3.29 (kullanıcı kararı: Stremio'nun Board sayfası gibi; iPhone, Mac ve Android): ana sayfada pano kutuları (`HomeDashboard`, `StatCard`) ve
"Kaldığın yerden" kartı (`ResumeHero`) yok; üstte başlık, `HomeSearchButton` (geniş ekranda yazılı cam hap, Ara sekmesini açar), takvim ve profil;
"İzlemeye devam et" geniş kartlarla (`ContinueCard`: 16:9 görsel, ilerleme, oynat dairesi; iPhone 260, iPad 320, Mac 400), satırlarda "Tümü ›"
(`MediaRow(seeAll:)` → `RowGridView`, satırın yapımları ızgarada). Stremio'nun adı, logosu ve rengi kullanılmaz; renkler Cam Katmanlar.
3.30 (kullanıcı isteği: bütün sayfalar Stremio'daki premium hissi): yapım sayfası ve kaynaklarda yapımın görseli sabit sayfa zemini
(`BackdropBackground` in `Components/Glass.swift`: tam ekran, soldan ve alttan koyulaşır; görsel yoksa ortam zemini), içerik üstünde kayar;
yapım sayfasında üstte görselin açık payı (`topSpace`), bilgi sütunu (`info`: logo, bilgi, rozetler, özet, eylemler, platformlar); geniş
ekranda dizide sağda cam sezon/bölüm paneli (`seasons`, genişlik `episodesPanelWidth`), sezon seçici açılır menü; bölüm satırı geniş kare,
kod rozeti, süre, ad ve iki satır özet; kaynak satırı cam kart (solda eklenti ve çözünürlük, ortada ad ve özellikler, sağda turuncu oynat),
üstte yapım adı ve bölüm. Simülatör denetimi iPad'de dizi sayfasının görüntüsünü de alır (`-alpflixOpen tv:1396`).
3.31 (kullanıcı isteği: Stremio gibi şık oynatıcı, özellikle Mac): VLC oynatıcı denetimleri yeniden — üstte cam geri düğmesi, ad ve turuncu
bölüm kodu; altta ince sarma çubuğu (`SeekBar`: imleçte/sürüklerken kalınlaşır, tutamak, erişilebilirlikte ±10 sn) ve tek sıra düğmeler
(`controlButton`: oynat/duraklat; Mac/iPad'de ±10 sn ve ses kaydırıcısı, süre "geçen / toplam"; sağda altyazı, ses, hız (1× değilse değer yazılır),
ölçek, görüntü stüdyosu, bilgi, harici); ortada iPhone'da cam geri/oynat/ileri, Mac/iPad'de yalnız duraklayınca büyük oynat (`desktopLayout`).
Ses/altyazı/görüntü panelleri sağdan açılan cam çekmece (sheet değil; dışına dokununca ya da Esc ile kapanır). Mac'te fare hareketi denetimleri
gösterir (`onContinuousHover`), 4 sn sonra gizlenir.
Ses düzeyi `PlayerModel.volume` saklanır (izlenir; ses çıkışı hazır olunca VLC'ye uygulanır), kaydırıcısı da ince `SeekBar` (beyaz).
Simülatörde oynatıcı görüntüsü için `-alpflixPlay <adres>` (`AppNavigation.debugPlay`, örnek MKV ile VLC oynatıcı açılır).
Kullanıcının MacBook'u (Remote Control, `~/Developer/Alpflix-iOS`) bağlanabilir: XcodeGen `~/Developer/tools/xcodegen/bin`, CocoaPods 1.15.2
kullanıcı gem'i (`~/.gem/ruby/2.6.0/bin`, sistem Ruby 2.6); `xcodebuild -workspace Alpflix.xcworkspace -scheme Alpflix -destination
'generic/platform=iOS Simulator' -derivedDataPath build/sim CODE_SIGNING_ALLOWED=NO build`.
3.31.1: afiş kartında ada hep iki satır ayrılır (`lineLimit(2, reservesSpace: true)`): uzun adlı kartta afiş yukarı kaymaz.
3.32 (kullanıcı kararı: tasarım C ve simge 2, öneri tuvalinden): Mac/iPad yapım sayfasında ilk ekran sabit — solda bilgi sütunu, sağda tam boy cam
panel (`sidePanel`): dizide "Bölümler | Kaynaklar · S02B05" sekmeleri, bölüme dokununca kaynakları aynı panelde açılır (`EpisodeRow(onSelect:)`,
`panelRoute`); filmde panel doğrudan kaynaklar. Panelde `SourcesView(embedded: true)` (başlık, zemin, gezinme başlığı yok). iPhone eski düzende.
Kaynaklar sade: en iyi eşleşme tek kart (`SourceRules.select`, yoksa ilk hazır; `L.sourcesBestMatch`), çözünürlük süzgeci (`ResolutionBuckets`,
testli: Hepsi/4K/1080p/720p/Diğer, sayılı), tek satırlık kaynak (`SourceRow`: çözünürlük, "Hazır · etiketler", "boyut · eklenti", oynat); uzun
sürüm adı basılı tutunca menüde. Sürüm grupları (`SourceGroups`, 8.9) ekranda kullanılmıyor. Varsayılan simge yeni: turuncu zemin (#F7915F→#E5643A),
koyu geometrik "A", bacakları arasında küçük oynat (`AppIcon.appiconset/icon-1024.png`, Ayarlar'da "Varsayılan"); diğer simgeler aynı.
TestFlight işi elle başlatılırken makine seçilir (`workflow_dispatch` girdisi `runner`): `xcode-27` (varsayılan) dolu kaldığında `macos-26`
(Xcode 26, iOS 26 SDK; App Store Nisan 2027'ye kadar kabul eder). Push'ta hep `xcode-27`.
3.32.1–3.32.2 (kullanıcı geri bildirimi: "C tasarımı böyle değildi"): Mac her zaman geniş düzen (`wide`: `Platform.isMac` ya da regular).
Geniş yapım sayfası taslağa uyar (`wideContent`): ilk ekran sabit, solda `wideInfo` (logo, tek satır bilgi, en çok 2 rozet, 4 satır özet) ve küçük
düğmeler (`wideActions`: içeriğe göre turuncu "S02B05 oynat", durum hapı, listeye ekle dairesi, "…" menüsü: fragman, kaynak seç, rastgele bölüm,
izledim/tarihli, sabitle, ilgilenmiyorum), altta sekmeler (`DetailLowerTab`: Oyuncular, Benzerleri, Ödüller, Ekstralar; seçilenin içeriği ilk
ekranın altında); sağda pencere boyu panel; sol sütun genişliği hesaplanır (`infoWidth`, panel kenara yapışmaz); gezinme başlığı boş. Sıradaki
bölüm turuncu vurgulu ve "SIRADAKİ" (`EpisodeRow(isNext:)`).
3.33 (kullanıcı isteği): İzlemeye devam et'te aynı yapımın birden çok yarım bölümü tek kart (aynı kimlik `LazyHStack`'te boş kart bırakıyordu);
kartın sağ üstünde çarpı (44 pt alan) kaldırır. Afiş ve kart adları Fraunces SemiBold (`Theme.titleSerif`, `Resources/Fonts/Fraunces-SemiBold.ttf`,
OFL; değişken fonttan wght 600 / opsz 24 sabit örnek), ad üstünde 6 pt, satır altında 6 pt boşluk. Sinema galaksisi, dünya haritası, dönem
makinesi, zaman makinesi ve ödül arşivi/yapım sayfası ödülleri kaldırıldı (Keşfet araçlarında yalnız Kısa videolar; `TimeMachine` yalnız
`interleave` vb. hesaplar, `Awards` mantığı Gerçek hikâyesi için kalır). Geniş yapım sayfasında filmde seri varsa "Seri" sekmesi
(`DetailLowerTab.series`); Ödüller sekmesi yok, Gerçek hikâyesi Ekstralar'da. Oynatıcı: ±10 sn art arda basışlar birikir ve hemen görünür
(`jump`, `seek` arayüzü hemen günceller), "+10 sn" göstergesi, 2x ve atlama düğmesi yaylı geçiş; denetimler gizliyken imleç gizli
(`PointerHidden`: pencereye `UIPointerInteraction`, `.hidden()`; `pointerVisibility` iOS'ta yok). Dokunma alanları en az 44 pt
(oynatıcı düğmeleri, bölüm işareti, üst düğmeler, sarma çubuğu 32).
3.34 (kullanıcı isteği: diğer ekranlar yeni tarzda): ortak parçalar `Components/Glass.swift` — `PageHeader` (büyük başlık, alt satır, sağda
cam düğmeler), `GlassTile` (turuncu tonlu `IconBadge` + ad + ok, en az 60 pt, cam), `BadgeLabelStyle` (liste/form `Label` simgesi rozette, en az
44 pt). Kütüphane ve Keşfet: gezinme çubuğu gizli, `PageHeader`; Kütüphane kısayolları `GlassTile`, durum hapları sayılı; Keşfet'te cam film/dizi
seçici, Platformlar başlıkta. Kişi sayfası: en popüler yapımın görseli zemin (`BackdropBackground`), büyük fotoğraf, ad Fraunces, takip 44 pt,
biyografi 4 satır cam kartta. Ayarlar ve Takvim `BadgeLabelStyle`, Ayarlar ve Arama büyük başlık, Arama boş durumu rozetli.
3.34.1 (kullanıcı isteği): afiş ve kart adları kalın düz Geist (`Theme.titleSerif` artık Geist Bold); Fraunces kaldırıldı.
3.35 (kullanıcı isteği): tasarım C iPhone'da — üstte görsel payı, `wideInfo` (dar ekranda tam genişlik; durum düğmesi simge dairesi), yatay
kaydırılan sekmeler (`DetailLowerTab`: dizide önce Bölümler, sonra Oyuncular, Seri, Benzerleri, Ekstralar; seçilmediyse ilk sekme, `currentTab`),
seçilenin içeriği; bölüme dokununca kaynaklar sayfası. Aramada kişiler: `TMDBClient.searchPeople` (search/person, fotoğraflılar önde),
sonuçların başında yuvarlak fotoğraflı "Kişiler" satırı (`SearchView.peopleRow`) → kişi sayfası; search/multi kişileri ref'e çeviremediği için
önceden kişi sonucu çıkmıyordu.
3.36 (kullanıcı isteği: bütün sayfalar yeni tarzda): ortak parçalar `Components/Glass.swift` — `GlassSegmented` (cam bölümlü seçici), `GlassChip`,
`GlassCircleIcon` / `GlassPillLabel` (başlık düğmeleri, 44 pt), `GlassSectionLabel`, `GlassList` (satırlı cam kart), `glassPage(_:)` (itilen sayfa:
saydam çubuk, geri düğmesi kalır, başlık içerikte `PageHeader`), `formPage(_:)` (liste/form sayfası: büyük başlık, rozetli simgeler). İstatistikler
(başlık + dönem seçici + cam kutular, Başarılar başlıkta), Takvim (List yerine kaydırma: görünüm seçici, ‹ › düğmeleri, günler cam kartta, boş gün tek
satır, bildirim cam kartta), Başarılar, Turnuva, Kartlar, Gazete, Platformlar, "Tümü" ızgarası, liste ayrıntısı `glassPage`; Listeler, İndirilenler,
Takip, Gizlenenler, Profiller, Eşitleme, Kaynak seçimi, Ana sayfa düzeni, Trakt `formPage`. Simülatörde `-alpflixOpen stats|calendar|lists|achievements`.
3.37 (kullanıcı isteği: Nuvio/Stremio gibi premium his): görseller birden belirmez — `RemoteImage(onImage:)` 0,32 sn solarak açılır (Hareketi
azalt açıksa anında); afiş yer tutucusu afişin kendi renginde (`Components/ImageTint.swift`: 1×1 ortalama renk, doygunluk/parlaklık sınırlı,
`local_image_tints`'te en çok 1500 yol; bilinmiyorsa yoldan türetilen sakin ton), ad yalnız afiş yoksa; Mac'te afiş w500, tam ekran zemin
`TMDBImage.backdropLarge` (Mac'te original). `BackdropBackground` (yapım, kaynaklar) afişin renginde iki sabit radyal ışık. Satır kartlarında yalnız ad
(yıl kaldırıldı); Gündemdekiler satırı ve Platformlar Top 10 numaralı büyük kartlarla (`RankedPosterCard`, `RankNumeral`: dış çizgili iri numara,
1 turuncu). Oynatıcı açılışı `PlayerIntro`: koyulaştırılmış görsel, logo/ad, bölüm, yükleniyor; ilk kare oynayınca solar, o zamana kadar denetimler gizli,
geri düğmesi var. Sinema kartları, eleme turnuvası ve başarılar ekranları kaldırıldı (mantık `Achievements.swift`, `Galaxy.swift` testler ve Gazete
için kalır). Haberler (Alptrack'teki gibi, `Features/News/`): `ShowNews` (testli) takip edilen dizilerin durumunu önceki kontrolle karşılaştırır —
yenilendi, sezon tarihi belli/değişti, iptal, final, geri dönüyor; takip edilen kişilerin yeni projeleri; ilk kontrol yalnız temel kayıt. `NewsStore`
profil başına `<profil>.news.json`; ana sayfa açılınca 4 sn sonra, dizi 12 saatte, kişi günde bir, en çok 3 istek; en çok 100 haber. Ana sayfada zil
(`NewsBellButton`, okunmamış sayısı) → `NewsView` (cam kartlar, tür çipi, göreli zaman, okundu/temizle). Seçili sekmeye yeniden basınca yığını köke
döner, kök sayfanın kaydırma yeri korunur (`AppNavigation.select`, `paths`; ⌘1–5 de). Simülatörde `-alpflixOpen news`.
3.38 (kullanıcı isteği: 2x'e geçince, 2x'ten dönünce ve ±10 sn'de ses kesilmesin): `Features/Player/SmoothPlayback.swift` (testli).
Neden: VLC 3 hız değişince önceden hazırladığı sesi atıp araya sessizlik koyar; süresi `network-caching` ile orantılı (3000 ms'de 2x'e
geçerken ~1 sn, dönerken ~1,6 sn). Çözüm: `network-caching` 300 ms, ağ dalgalanması için VLC `prefetch` tamponu (iPhone/iPad 96 MB, Mac 192 MB;
ileri sarma bellekten), hız `PlayerModel.applyRate` ile 0,25'lik adımlarla ve aynı anda ses gecikmesi `360 ms × (hız − 1)` ile değişir
(yeni ses eskisinin ucuna denk gelir; 2x'te ses görüntünün ~0,18 sn gerisinde). Hızlıyken sarma 1x'te yapılır, oynayınca hıza dönülür
(`restoreRate`). `player.rate`'i ya da `currentAudioPlaybackDelay`'i doğrudan değiştirme. Ölçüm (Linux libvlc 3.0.20 + iOS ses çıkışı mantığını
taklit eden modül): hız değişiminde 18/18 kesintisiz, ±10 sn ~0,7 sn → ~0,03 sn; tampon doluyken 10 sn geri ağdan gelir (~0,4 sn).
Çift dokunuş (kullanıcı isteği; Android'de zaten vardı): görüntünün soluna 10 sn geri, sağına 10 sn ileri; art arda dokunuş eklenir
(`Features/Player/DoubleTapSeek.swift`, testli). Tek dokunuş 0,28 sn beklenip denetimleri açar/kapatır.
3.38.1 (kullanıcı geri bildirimi: yeni sayfa eskisinin altında açılıyordu): sayfalar yalnız değerle açılır (`NavigationLink(value:)` +
`AppDestinations`, ya da `AppNavigation` yoluna ekleme). Yollu `NavigationStack`'te `NavigationLink { Görünüm }` ve
`navigationDestination(item:)` KULLANMA. "Tümü ›" `RowGridRoute`, Profiller `LibraryRoute.profiles`, devam kartında Detaylar `homePath.append`.
Gezinme testleri `AlpflixUITests` (şema `AlpflixGezinme`, yalnız simülatör denetiminde; `-alpflixSampleContinue` örnek devam kartı koyar).
3.38.2 (kullanıcı geri bildirimi: Wrapped'te taşma): `WrappedBackdrop` afişi `overlay` içinde (yerleşimi genişletmez), slayt genişliği sabit.
Ekranı dolduran `.fill` görseli ZStack'e doğrudan koyma. Denetim: `testWrappedEkrandanTasmaz`, `-alpflixWrapped` örnek verili Wrapped açar.
3.39 (kullanıcı geri bildirimi: ±10 sn'de ve 2x'e geçerken hâlâ kısa kesilme): uzak MKV `Features/Player/HistoryStream.swift` ile oynar
(testli): video 16 MB'lık aralıklarla belleğe iner, oynanan yerin gerisi de tutulur (iPhone/iPad 40+72 MB, Mac 64+128 MB); VLC'nin
`prefetch` tamponu dolunca geçmişi attığı için 10 sn geri almak 4 yeni istek açıyordu (ölçüm: 3,0 sn → 0,37 sn ve 0,07 sn). `VLCMedia(stream:)`;
VLC boyu bilmediği için yalnız MKV, aralık desteklemeyen sunucuda kendiliğinden adresle açılır (`directOnly`). `player.stop()` ya da
medya değişiminden önce `stream.loader.cancel()` (yoksa VLC süren okumayı bekler). Peş peşe ±10 basışları tek sarmada birleşir. 2x geçişindeki
ses payı (`AudioLead`: ağ payı + 100 ms) VLC'nin kayma uyarılarından (`SyncLogger`) öğrenilir, `local_audio_lead`'de saklanır; bu günlükçü iletileri
saklamaz (adres içerebilir). Denetimde `PlayerUITests` örnek videoyu `scripts/aralik-sunucusu.py`'den oynatır.
3.40 (kullanıcı isteği: Wi-Fi'siz sürekli iPhone–Mac eşitlemesi): iCloud anahtar-değer deposu (`Sync/CloudSync.swift`: `CloudSyncEngine`,
`CloudSyncCodec` testli). Her cihaz kendi anahtarına (`sync1|<profil>|<cihaz>`) Wi-Fi eşitlemesiyle aynı `SyncDoc`'u (sıralı JSON + zlib) yazar,
öbürlerininkini `SyncMerge`/`SyncAddons` ile uygular; yalnız `syncFingerprint` değişince yazar (döngü yok). Sınır 1 MB: cihaz başına pay
`900 KB / max(2, cihaz)`, aşarsa en eski izlemeler ve ilerlemeler belgeden kırpılır (yerelde silinmez). Açılışta, öne gelince, iCloud değişiklik
bildiriminde ve yerel değişiklikten 4 sn sonra (`LanSyncEngine.configure`'daki bekleme). Ayarlar > Eşitleme'de üstte iCloud bölümü (aç/kapa,
son eşitleme, öbür cihazlar, kullanılan alan). Yetki `com.apple.developer.ubiquity-kvstore-identifier` (`Config/Alpflix.entitlements`); App ID'de
iCloud yeteneği açık olmalı (Apple Developer > Identifiers > com.alpflix.ios > iCloud), yoksa TestFlight imzalaması düşer. Android girmez.
Hesap ve sunucu yok; veri cihazda tek JSON (`LibraryStore`).

## Kurallar (Android ile aynı)
- Puanlama yok. Yapay zekâ özelliği yok. Analitik/reklam yok. Trakt yok. Doğrudan debrid API yok.
  Kazıma yasağı kullanıcı kararıyla kaldırıldı (2.2; yöntem kullanıcıyla birlikte seçilir). Uygulama içinde torrent motoru yok (torrent kaynakları gösterilir, oynatılmaz).
- Gizli değerler depoya girmez: TMDB anahtarı GitHub secret'ından (TMDB_API_TOKEN) derlemede
  `Alpflix/Core/BuildSecrets.swift`'e yazılır (depoda boş) ya da uygulamada Ayarlar'dan girilir.
  Eklenti adresleri arayüzde maskelenir (`maskedUrl`), hata metnine ve log'a yazılmaz.
- Türkçe arayüz; metinler `App/Strings.swift` (`L`) içinde, görünümlerde sabit metin yok.
- Ayrıştırıcı, kural, istatistik ve eşitleme değişiklikleri `AlpflixTests`'te testle gelir (Aşama 5'ten itibaren).
- Tasarım: `App/Theme.swift` (3.0: zemin #0B0B0D, metin #EDEDEF, vurgu #F2784B; Geist / Geist Mono, fontlar
  `Resources/Fonts`). Saf siyah/beyaz, mor-mavi gradyan yok. 3.28'den beri (kullanıcı kararı) Cam Katmanlar: ortam ışıklı zemin ve
  cam kartlar her ekranda (`Components/Glass.swift`); renkli ışıklar yalnız `AmbientBackground`'da, kartlarda renk geçişi yok. İstisna (kullanıcı kararı, 3.0): Wrapped hikâyesinde bulanık afiş zemini, renk geçişleri ve
  sayma animasyonu serbest; Hareketi azalt açıksa animasyon yok.

## Derleme
- Mac yok; depo herkese açık, GitHub Actions'ın Mac makineleri ücretsiz:
  - `.github/workflows/derleme-denetimi.yml` (`xcode-27` makinesi; main dışındaki dallarda, yalnız kod değişince, aynı
    daldaki eski çalışma iptal): tek iş — XcodeGen → CocoaPods (MobileVLCKit 3.6) → simülatör derlemesi + her sekmenin
    açılışı (ekran görüntüleri günlükte base64) → imzasız cihaz derlemesi.
  - `.github/workflows/testflight.yml` (`xcode-27` makinesi: macOS 27, Xcode 27, iOS 27 SDK — App Store Nisan 2027'den
    itibaren istiyor; dağıtım hedefi iOS 17 kalır): codemagic-cli-tools ile
    dağıtım sertifikası + App Store profili API anahtarından oluşturulur/alınır, imzalı IPA, `app-store-connect publish`.
    Sertifika özel anahtarı `Config/signing/dist-key.enc` (AES-256, şifre .p8'in SHA-256'sı; fastlane match gibi).
    Secret'lar: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, TMDB_API_TOKEN.
- Kurulum: `KURULUM.md`. Xcode projesi ve Pods depoda yok (`.gitignore`); her derlemede üretilir.
- Bulut konteynerinde Swift derleyicisi yok; sözdizimi tree-sitter ile, gerisi Actions'ta denetlenir.
