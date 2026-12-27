import Foundation

/// Arayüz metinleri (Türkçe). Sabit kodlanmış metin yok; hepsi burada.
enum L {
    static let sidebarBrowse = "Göz at"
    static let sidebarYou = "Sen"
    static let tabHome = "Ana Sayfa"
    static let tabDiscover = "Keşfet"
    static let tabSearch = "Ara"
    static let tabLibrary = "Kütüphane"
    static let tabSettings = "Ayarlar"

    static let continueWatching = "İzlemeye devam et"
    static let watchlist = "İzleyeceklerim"
    static let removeFromContinue = "İzlemeye devam et'ten kaldır"
    static let seriesDetails = "Dizinin sayfası"
    static let movieDetails = "Filmin sayfası"
    static let trending = "Bu hafta trend"
    static let popularMovies = "Popüler filmler"
    static let popularSeries = "Popüler diziler"
    static let nowPlaying = "Vizyonda"
    static let onTheAir = "Yayında olan diziler"
    static let topRated = "En sevilenler"
    static let movies = "Filmler"
    static let series = "Diziler"
    static let all = "Tümü"
    static let genres = "Türler"
    static let platforms = "Platformlar"
    static let upcoming = "Yakında"
    static let periodThisWeek = "Bu hafta"
    static let periodNextWeek = "Gelecek hafta"
    static let periodComingWeeks = "Önümüzdeki haftalar"
    static let periodLater = "Daha sonra"
    static let kindNewSeries = "Yeni dizi"
    static func kindNewSeason(_ n: Int) -> String { "\(n). sezon başlıyor" }
    static let kindDigital = "Dijital çıkış"
    static func today(_ text: String) -> String { "Bugün: \(text)" }
    static let unknownPlatform = "Platform belli değil"
    static let reminders = "Hatırlatıcıların"
    static let remind = "Hatırlat"
    static let removeReminder = "Hatırlatıcıyı kaldır"
    static let upcomingEmpty = "Yakında bir çıkış bulunamadı."
    static let netflixTop10 = "Netflix Türkiye Top 10"
    static func weekEnding(_ date: String) -> String { "Hafta sonu: \(date)" }
    static let newEntry = "Yeni"
    static let sameRank = "Aynı"
    static func weeksCount(_ n: Int) -> String { "\(n) hafta" }
    static func platformNew(_ name: String) -> String { "\(name): son gelenler" }
    static let top10Failed = "Netflix listesi alınamadı."
    static let platformsCredit = "Netflix Top 10: Netflix Tudum (haftalık). Platform verileri JustWatch'tan (TMDB üzerinden)."

    static let searchPrompt = "Film, dizi ara"
    static let searchEmpty = "Sonuç bulunamadı."
    static let searchHint = "Aramak için en az iki harf yaz."

    static let play = "Oynat"
    static let resume = "Devam et"
    static let sources = "Kaynaklar"
    static let seasons = "Sezonlar"
    static func season(_ n: Int) -> String { "\(n). sezon" }
    static let cast = "Oyuncular"
    static let trailer = "Fragman"
    static let providersCredit = "Türkiye'de izlenebildiği platformlar · JustWatch"
    static let recommendations = "Benzer yapımlar"
    static let markWatched = "İzlendi olarak işaretle"
    static let markUnwatched = "İzlenmedi olarak işaretle"
    static let status = "Durum"
    static let removeStatus = "Kütüphaneden çıkar"
    static func minutesLeft(_ m: Int) -> String { "\(m) dk kaldı" }
    static func nextUp(_ code: String) -> String { "Sıradaki: \(code)" }

    static let statusWatching = "İzliyorum"
    static let statusPlan = "İzleyeceğim"
    static let statusOnHold = "Beklemede"
    static let statusDropped = "Bıraktım"
    static let statusCompleted = "Bitti"

    static let sourcesLoading = "Eklentilerden kaynaklar aranıyor…"
    static let sourcesEmpty = "Kaynak bulunamadı."
    static let sourcesNoAddons = "Hiç eklenti yok. Ayarlar > Eklentiler'den Torrentio gibi bir eklenti ekle."
    static let sourceTorrentOnly = "Torrent (iPhone'da doğrudan oynatılamaz)"
    static let cached = "Hazır"
    static let noImdb = "Bu yapımın IMDb kimliği yok; eklentiler kaynak bulamaz."

    static let playerAudio = "Ses"
    static let playerSubtitles = "Altyazı"
    static let playerSubtitlesOff = "Kapalı"
    static let playerSpeed = "Hız"
    static let playerNext = "Sıradaki bölüm"
    static let playerFailed = "Bu kaynak oynatılamadı. Başka bir kaynak dene."
    static let playerClose = "Kapat"
    static let sourcesBestMatch = "EN İYİ EŞLEŞME"
    static let sourcesNotCached = "Önbellekte değil"
    static func sourcesBucket(_ resolution: Int?, _ count: Int) -> String {
        switch resolution {
        case nil: return "Hepsi \(count)"
        case 2160: return "4K \(count)"
        case 0: return "Diğer \(count)"
        case let r?: return "\(r)p \(count)"
        }
    }
    static let detailEpisodesTab = "Bölümler"
    static let detailSourcesTab = "Kaynaklar"
    static func playEpisodeCode(_ code: String) -> String { "\(code) oynat" }
    static let episodeNextBadge = "SIRADAKİ"
    static let detailTabSimilar = "Benzerleri"
    static let detailTabSeries = "Seri"
    static let searchPeople = "Kişiler"
    static func statsSubtitle(_ movies: Int, _ episodes: Int) -> String { "\(movies) film · \(episodes) bölüm" }
    // Haberler (3.37)
    static let newsTitle = "Haberler"
    static let newsMarkAll = "Tümünü okundu say"
    static let newsClear = "Temizle"
    static let newsEmpty = "Henüz haber yok."
    static let newsEmptyBody = "Takip ettiğin diziler yenilendiğinde, iptal edildiğinde ya da yeni sezon tarihi belli olduğunda; takip ettiğin kişilerin yeni projesi çıktığında burada görünür."
    static func newsUnread(_ n: Int) -> String { n == 0 ? "Okunmamış haber yok" : "\(n) okunmamış" }
    static func newsRenewed(_ season: Int, _ date: String?) -> String {
        "\(season). sezon onaylandı!" + (date.map { " Başlangıç: \($0)." } ?? "")
    }
    static func newsPremiere(_ season: Int, _ date: String, moved: Bool) -> String {
        "\(season). sezonun başlangıç tarihi \(moved ? "değişti" : "belli oldu"): \(date)."
    }
    static let newsCanceled = "İptal edildi. Yeni sezon gelmeyecek."
    static func newsEnded(_ season: Int) -> String { season > 0 ? "Sona erdi — \(season). sezon final sezonu oldu." : "Sona erdi." }
    static let newsReturning = "Geri dönüyor! Dizi yeniden devam edecek."
    static func newsNewProject(_ title: String) -> String { "Yeni bir projede: \(title)" }
    static func newsKind(_ kind: NewsKind) -> String {
        switch kind {
        case .renewed: return "Yenilendi"
        case .premiereDate: return "Tarih belli"
        case .returning: return "Geri dönüyor"
        case .ended: return "Final"
        case .canceled: return "İptal"
        case .newProject: return "Yeni proje"
        }
    }
    static func newsAgo(_ date: Date, now: Date = Date()) -> String {
        let s = now.timeIntervalSince(date)
        if s < 3600 { return "\(max(1, Int(s / 60))) dk önce" }
        if s < 86400 { return "\(Int(s / 3600)) sa önce" }
        if s < 86400 * 7 { return "\(Int(s / 86400)) gün önce" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMM"
        return f.string(from: date)
    }
    static let calendarAlertsTitle = "Yeni bölüm bildirimi"
    static let detailTabEpisodes = "Bölümler"
    static func libraryCount(_ n: Int) -> String { "\(n) yapım" }
    static let detailTabExtras = "Ekstralar"
    static let playerPlay = "Oynat"
    static let playerPause = "Duraklat"
    static let playerBack10 = "10 saniye geri"
    static let playerForward10 = "10 saniye ileri"
    static let playerPosition = "Konum"
    static func playerSeekFlash(_ s: Int) -> String { s < 0 ? "\(s) sn" : "+\(s) sn" }
    static let playerVolume = "Ses düzeyi"
    static let skipIntro = "Girişi atla"
    static let skipRecap = "Özeti atla"
    static let skipCredits = "Jeneriği atla"
    static let skipPreview = "Önizlemeyi atla"
    static func nextIn(_ seconds: Int) -> String { "Sıradaki bölüm \(seconds) sn içinde" }
    static let autoPlayNext = "Sıradaki bölümü kendiliğinden oynat"

    static let libraryEmpty = "Bu bölümde yapım yok."

    static let profiles = "Profiller"
    static let defaultProfileName = "Alp"
    static let profilesHint = "Her profilin kütüphanesi, geçmişi, kaldığı yerleri ve eklentileri ayrıdır. Basılı tutunca: ad, PIN, sil."
    static let profileAdd = "Profil ekle"
    static let profileName = "Profil adı"
    static let profileRename = "Yeniden adlandır"
    static let profileActive = "Kullanımda"
    static let profileTapToSwitch = "Geçmek için dokun"
    static let profilePin = "PIN (4 hane)"
    static let profilePinSet = "PIN koy"
    static let profilePinRemove = "PIN'i kaldır"
    static let profilePinNew = "Yeni PIN (4 hane)"
    static let profilePinCurrent = "Şu anki PIN"
    static let profilePinWrong = "PIN yanlış."
    static func profileUnlock(_ name: String) -> String { "\(name) profilinin PIN'i" }
    static let profileGateBody = "Bu profil PIN ile kilitli."
    static let profileGateOpen = "Aç"
    static let profileGateOther = "Başka profil"

    static let settingsAddons = "Eklentiler"
    static let settingsAddAddon = "Eklenti ekle"
    static let settingsAddonUrl = "Manifest adresi (…/manifest.json)"
    static let settingsAddonAdd = "Ekle"
    static let settingsAddonFailed = "Eklenti eklenemedi. Adresi kontrol et."
    static let settingsTmdb = "TMDB anahtarı"
    static let settingsTmdbHint = "Derlemede anahtar yoksa buraya TMDB okuma anahtarını (v4) gir."
    static let settingsTmdbSave = "Kaydet"
    static let settingsBackup = "Yedek"
    static let settingsExport = "Yedeği Dosyalar'a kaydet"
    static let settingsExportDone = "Yedek kaydedildi."
    static let settingsImport = "Yedeği içe aktar (iOS ya da Android)"
    static let settingsImportHint = "iOS yedeği ya da Alpflix Android'in yedek dosyası (alpflix-yedek-….json.gz): kütüphane, izleme geçmişi, kaldığın yerler ve eklentiler birleştirilir."
    static func settingsImportDone(_ titles: Int, _ events: Int, _ addons: Int) -> String {
        "Aktarıldı: \(titles) yapım, \(events) izleme kaydı, \(addons) eklenti."
    }
    static let settingsImportFailed = "Yedek okunamadı."
    static let settingsSubtitleLanguage = "Altyazı dili"
    static let settingsPlayer = "Oynatıcı"
    static let languageTurkish = "Türkçe"
    static let languageEnglish = "İngilizce"
    static let settingsAbout = "Hakkında"
    static func settingsVersion(_ v: String, _ b: String) -> String { "Alpflix iOS \(v) (derleme \(b))" }
    static let settingsCredit = "Film ve dizi bilgileri TMDB'den. Bu ürün TMDB API'sini kullanır ama TMDB tarafından onaylanmamıştır."

    // Eklenti altyazıları (oynatıcı menüsünde durum satırları)
    static let subtitleSources = "Altyazı eklentileri"
    static let subtitleSearching = "Eklenti altyazıları aranıyor…"
    static let subtitleNoAddon = "Altyazı sunan eklenti yok (Ayarlar > Eklentiler)"
    static let subtitleDownloaded = "İndirilen altyazılar"
    static func subtitleCount(_ name: String, _ n: Int) -> String { "\(name): \(n) altyazı" }
    static func subtitleProblem(_ name: String, _ problem: String) -> String { "\(name): \(problem)" }
    static func subtitleHTTP(_ code: Int) -> String { "sunucu hatası (HTTP \(code))" }
    static let subtitleTimeout = "zaman aşımı"
    static let subtitleUnreadable = "yanıt okunamadı"
    static let subtitleNetwork = "bağlanılamadı"
    static let resourceStream = "Kaynak"
    static let resourceSubtitles = "Altyazı"
    static let resourceCatalog = "Katalog"
    static let resourceMeta = "Bilgi"

    // İndirmeler
    static let downloads = "İndirilenler"
    static let download = "İndir"
    static let downloadSwipeHint = "İndirmek için kaynağı sola kaydır ya da basılı tut. İndirme yalnız Wi-Fi ile yapılır."
    static let downloadsEmpty = "İndirilen yapım yok. Kaynak listesinde bir kaynağı sola kaydırıp İndir'e dokun."
    static let downloadWifiOnly = "İndirmeler yalnız Wi-Fi ile yapılır."
    static let downloadWaitingWifi = "Wi-Fi bekleniyor"
    static let downloadQueued = "Sırada"
    static let downloadPaused = "Duraklatıldı"
    static let downloadDone = "İndirildi"
    static let downloadPause = "Duraklat"
    static let downloadResume = "Sürdür"
    static let downloadRetry = "Yeniden dene"
    static let downloadPlay = "Oynat"
    static let downloadPlayLocal = "İndirilen dosyayı oynat"
    static let downloadStarted = "İndirme sıraya eklendi."
    static let downloadExists = "Bu yapım zaten indirilenlerde."
    static let downloadTorrent = "Torrent kaynağı indirilemez."
    static let downloadNoSpace = "Cihazda yeterli boş alan yok."
    static let downloadPlaceholder = "Kaynak hazır değil (debrid indiriyor ya da hata verdi). Başka bir kaynak dene."
    static let downloadFailed = "İndirme başarısız oldu."
    static func downloadSpace(_ used: String, _ free: String) -> String { "Kullanılan: \(used) · Boş: \(free)" }
    static func downloadProgress(_ done: String, _ total: String) -> String { "\(done) / \(total)" }
    static let downloadSeason = "Sezonu indir"
    static func downloadSeasonConfirm(_ season: Int, _ n: Int) -> String {
        "\(season). sezonun \(n) bölümü için kaynak kendiliğinden seçilip indirilecek (yalnız Wi-Fi)."
    }
    static func downloadSeasonProgress(_ done: Int, _ total: Int) -> String { "Kaynaklar seçiliyor: \(done)/\(total)" }
    static func downloadSeasonDone(_ added: Int, _ missing: Int) -> String {
        missing > 0 ? "\(added) bölüm sıraya eklendi; \(missing) bölüm için indirilebilir kaynak bulunamadı." : "\(added) bölüm sıraya eklendi."
    }
    static let downloadSeasonNothing = "Bu sezonda indirilecek yeni bölüm yok."

    // Genel
    static let save = "Kaydet"
    static let reset = "Sıfırla"
    static let more = "Diğer"
    static let watched = "İzlendi"

    // Listeler
    static let lists = "Listeler"
    static let listsEmpty = "Henüz liste yok. Sağ üstteki + ile kendi listeni ya da kurala göre dolan akıllı liste oluştur."
    static let listNew = "Yeni liste"
    static let listNewSmart = "Yeni akıllı liste"
    static let listEdit = "Listeyi düzenle"
    static let listAdd = "Listeye ekle"
    static let listName = "Liste adı"
    static let listSmart = "Akıllı liste"
    static func listCount(_ n: Int) -> String { "\(n) yapım" }
    static let listRemoveItem = "Listeden çıkar"
    static let listManualEmpty = "Liste boş. Yapım sayfasındaki liste simgesiyle ekleyebilirsin."
    static let listSmartEmpty = "Kurala uyan yapım bulunamadı."
    static let listRule = "Kural"
    static let listType = "Tür"
    static let listSort = "Sıralama"
    static let listLanguage = "Özgün dil"
    static let listYearFrom = "Yıldan"
    static let listYearTo = "Yıla"
    static let listMinVoteToggle = "En düşük TMDB ortalaması"
    static func listMinVote(_ v: Double) -> String { String(format: "TMDB ortalaması ≥ %.1f", v) }
    static let listHideKnown = "İzlediklerimi ve kütüphanemdekileri gösterme"
    static let sortPopular = "Popüler"
    static let sortNewest = "En yeni"
    static let sortTopVoted = "TMDB ortalaması yüksek"
    static let languageAny = "Hepsi"
    static let languageKorean = "Korece"
    static let languageJapanese = "Japonca"
    static let languageSpanish = "İspanyolca"
    static let languageFrench = "Fransızca"
    static let languageGerman = "Almanca"

    // İzleme işaretleri ve gizleme
    static let markWatchedOnDate = "Tarih seçerek izlendi işaretle"
    static let markUpTo = "Buraya kadar izledim"
    static let markSeason = "Sezonu izledim"
    static let seasonWatched = "Sezon izlendi"
    static let unmarkSeason = "Sezonun izlemelerini kaldır"
    static let watchDate = "İzleme tarihi"
    static let notInterested = "İlgilenmiyorum"
    /// Keşfet önizlemesi (8.6).
    static let trailerNone = "Bu yapımın fragmanı yok."
    // Sabitlenenler (8.8)
    static let homePinned = "Sabitlenenler"
    // Gruplama (8.9)
    static let sourcesTorrentGroup = "Yalnız torrent"
    // Eklenti uyarıları (8.10)
    static func addonNoResponse(_ name: String, _ problem: String) -> String { "\(name) yanıt vermedi: \(problem)" }
    static func addonSlowNow(_ name: String, _ seconds: Int) -> String { "\(name) yavaş yanıt verdi (\(seconds) sn)" }
    static func addonFailing(_ problem: String) -> String { "Son iki denemede yanıt vermedi: \(problem)" }
    static func addonSlow(_ seconds: Int) -> String { "Yavaş: yanıtlar ortalama \(seconds) sn" }
    static func sourcesMore(_ n: Int) -> String { "\(n) kaynak daha" }
    static func sourcesCount(_ n: Int) -> String { "\(n) kaynak" }
    static let searchSeries = "Diziler"
    static let searchMovies = "Filmler"
    static let pinToHome = "Ana sayfaya sabitle"
    static let unpinFromHome = "Sabitlemeyi kaldır"
    // Ekstralar (8.7)
    static let extrasTitle = "Ekstralar"
    static let extrasDeleted = "Silinmiş sahne"
    static let extrasFeaturette = "Yapım"
    static let extrasOpenYouTube = "YouTube'da aç"
    static let extrasEmbedOff = "Bu video yalnız YouTube'da oynatılabiliyor."
    static let unhide = "Yeniden göster"
    static let hiddenNotice = "İlgilenmiyorum dedin: satırlarda ve listelerde görünmüyor."
    static let hiddenTitle = "Gizlenenler"
    static let hiddenEmpty = "Gizlenen yapım yok."

    // Dizi rozetleri
    static let badgeCanceled = "İptal edildi"
    static let badgeEnded = "Final yaptı"
    static func badgeNewSeason(_ n: Int) -> String { "Yeni sezon: \(n). sezon" }
    static func badgeSeasonSoon(_ n: Int, _ date: String) -> String { "\(n). sezon \(date)" }
    static func badgeNextEpisode(_ date: String) -> String { "Sıradaki bölüm \(date)" }

    // Kişiler
    static let follow = "Takip et"
    static let following = "Takip ediliyor"
    static let unfollow = "Takibi bırak"
    static let followingTitle = "Takip ettiklerim"
    static let followingEmpty = "Takip ettiğin kimse yok. Oyuncu ya da yönetmen sayfasında Takip et'e dokun."
    static let filmography = "Filmografi"
    static func filmographyProgress(_ watched: Int, _ total: Int) -> String {
        "Filmografi: %\(total > 0 ? watched * 100 / total : 0) izlendi (\(watched) / \(total))"
    }
    static func personAge(_ born: Int, _ age: Int) -> String { "\(born) doğumlu · \(age) yaşında" }
    static func personLived(_ born: Int, _ died: Int) -> String { "\(born) – \(died)" }
    static let departmentActing = "Oyuncu"
    static let departmentDirecting = "Yönetmen"

    // Ana sayfa
    static let homeLayout = "Ana sayfa düzeni"
    static let homeLayoutHint = "Satırları sürükleyerek sırala; kapattıkların ana sayfada görünmez."
    static let homeLayoutReset = "Varsayılan düzene dön"
    static let homeSeasonal = "Mevsimlik satır"
    static let homeTurkeyPlatforms = "Türkiye'de platformlarda popüler"
    static let homeTurkishSeries = "Popüler Türk dizileri"
    static let homeTurkishMovies = "Popüler Türk filmleri"
    static let homeFollowing = "Takip ettiklerinin yeni yapımları"
    static let seasonalNewYear = "Yılbaşı filmleri"
    static let seasonalHalloween = "Cadılar Bayramı'na korku"
    static let seasonalValentine = "Sevgililer Günü'ne romantik filmler"
    static let seasonalSummer = "Yaz filmleri"

    // Takvim
    static let calendar = "Takvim"
    static let calendarEmpty = "Önümüzdeki 60 günde izlediğin dizilerde yeni bölüm yok."
    static let calendarLoading = "Bölümler yükleniyor…"
    static let episodeAlertsToggle = "Yeni bölüm bildirimi"
    static let episodeAlertsHint = "Takvimdeki dizilerde bölüm çıktığı gün, seçtiğin saatte bildirim."
    static let episodeAlertsTime = "Bildirim saati"
    // Uygulama simgesi (8.12)
    static let appIconTitle = "Uygulama simgesi"
    static let appIconStandard = "Varsayılan"
    static let appIconOrange = "Turuncu"
    static let appIconLight = "Açık"
    static let appIconGraphite = "Grafit"
    static let appIconFailed = "Simge değiştirilemedi."
    static func episodeAlert(_ code: String, _ name: String?) -> String {
        ["\(code) bugün yayında", name].compactMap { $0 }.joined(separator: " · ")
    }
    static let dayToday = "Bugün"
    static let dayTomorrow = "Yarın"
    static let dayYesterday = "Dün"

    // İstatistik
    static let stats = "İstatistikler"
    static let statsMonth = "Bu ay"
    static let statsYear = "Bu yıl"
    static let statsAll = "Tümü"
    static let statsTotalTime = "İzleme süresi"
    static let statsMovies = "Film"
    static let statsEpisodesTitle = "Bölüm"
    static let statsSeries = "Dizi"
    static let statsHours = "Saat"
    static let statsHoursAxis = "Saat"
    static let statsGenres = "Türler"
    static let statsTopSeries = "En çok izlenen diziler"
    static func statsEpisodes(_ n: Int) -> String { "\(n) bölüm" }
    static func statsHoursValue(_ h: Int) -> String { "\(h) sa" }
    static func statsMinutesValue(_ m: Int) -> String { "\(m) dk" }
    static func statsBusiestDay(_ day: String, _ time: String) -> String { "En yoğun gün: \(day) · \(time)" }
    static let statsEmpty = "Bu dönemde izleme kaydı yok."
    static let statsFilling = "Yapım süreleri TMDB'den tamamlanıyor…"

    // Oynatıcı ve altyazı görünümü
    static let playerBoost = "2x"
    static let subtitleDelay = "Altyazı gecikmesi"
    static func subtitleDelayValue(_ seconds: Double) -> String {
        seconds == 0 ? "0 sn" : String(format: "%@%.2f sn", seconds > 0 ? "+" : "", seconds).replacingOccurrences(of: ".", with: ",")
    }
    static let subtitleEarlier = "Altyazıyı öne al"
    // Görüntü ölçeği (8.3)
    static let videoScale = "Görüntü ölçeği"
    static func videoScaleName(_ scale: VideoScale) -> String {
        switch scale {
        case .fit: return "Sığdır"
        case .fill: return "Doldur (kırp)"
        case .stretch: return "Uzat"
        }
    }
    // Oynatıcı: gece modu, ses gecikmesi, hâlâ izliyor musun, oynatma bilgisi, yakınlaştırma (0.8)
    static let nightMode = "Gece modu"
    static let nightModeDesc = "Bası kısar, konuşmaları öne çıkarır."
    // Görüntü stüdyosu (7.16)
    static let videoStudio = "Görüntü stüdyosu"
    static let videoSharpen = "Keskinlik"
    static let videoBrightness = "Parlaklık"
    static let videoContrast = "Kontrast"
    static let videoSaturation = "Doygunluk"
    static let videoGrain = "Film greni"
    static let videoApplyNow = "Keskinlik ve greni şimdi uygula"
    static let videoStudioOff = "Görüntü stüdyosu açıkken oynatıcı kapandığı için bu cihazda kapatıldı; video ayarsız oynuyor."
    static let videoStudioRetry = "Yeniden dene"
    static let videoStudioNoteMac = "Klasik görüntü işleme (VLC filtreleri). Parlaklık, kontrast ve doygunluk video oynarken değişir; keskinlik ve film greni Mac'te kullanılamaz. Ayar bütün içeriklerde geçerlidir; sistem oynatıcısıyla açılan MP4 ve HLS kaynaklarda kullanılmaz."
    static let videoStudioNote = "Klasik görüntü işleme (VLC filtreleri). Parlaklık, kontrast ve doygunluk hemen değişir; keskinlik ve gren video yeniden açılınca kurulur. Ayar bütün içeriklerde geçerlidir; sistem oynatıcısıyla açılan MP4 ve HLS kaynaklarda kullanılmaz."
    static func videoPreset(_ preset: VideoPreset) -> String {
        switch preset {
        case .natural: return "Doğal"
        case .cinema: return "Sinema"
        case .vivid: return "Canlı"
        case .yesilcam: return "Yeşilçam"
        case .night: return "Gece"
        case .sharp: return "Keskin"
        case .custom: return "Özel"
        }
    }
    static let audioDelay = "Ses gecikmesi"
    static let audioDelayHint = "Artı değer sesi geciktirir; ses görüntüden önce geliyorsa artırın."
    static func audioDelayValue(_ seconds: Double) -> String { subtitleDelayValue(seconds) }
    static let audioEarlier = "Sesi öne al"
    static let audioLater = "Sesi geciktir"
    static let stillWatchingTitle = "Hâlâ izliyor musun?"
    static let stillWatchingBody = "Bir süredir bölümler kendiliğinden oynuyor. Sıradaki bölüm başlasın mı?"
    static let stillWatchingContinue = "Devam et"
    static let stillWatchingStop = "Kapat"
    static let stillWatchingSetting = "\"Hâlâ izliyor musun?\" sorusu"
    static let stillWatchingFooter = "Dokunmadan art arda bu kadar bölüm kendiliğinden başlayınca sorulur; uyuyakalırsanız bölümler izlendi sayılmaz."
    static let stillWatchingOff = "Sorma"
    static func episodesCount(_ n: Int) -> String { "\(n) bölüm" }
    static let playbackInfo = "Oynatma bilgisi"
    static let infoVideo = "Görüntü"
    static let infoAudio = "Ses"
    static let infoDownload = "İndirme"
    static let infoFrames = "Kaybolan / gösterilen"
    static func infoMbps(_ value: Double) -> String { String(format: "%.1f Mb/sn", value).replacingOccurrences(of: ".", with: ",") }
    static func infoFps(_ value: Double) -> String { String(format: "%.3f fps", value).replacingOccurrences(of: ".", with: ",") }
    static func infoChannels(_ n: Int) -> String { "\(n) kanal" }
    static func infoKHz(_ value: Double) -> String { String(format: "%.1f kHz", value).replacingOccurrences(of: ".", with: ",") }
    static let zoomReset = "Yakınlaştırmayı sıfırla"
    static let randomEpisode = "Rastgele bölüm"
    // Platformlar: sekmeler, süzgeç ve sıralama (0.9)
    static let platformsTabAdded = "Yeni eklenenler"
    static let platformsTabUpcoming = "Yakında"
    static let platformsTabTop10 = "Top 10"
    static func tabCount(_ label: String, _ n: Int) -> String { "\(label) \(n)" }
    static let allPlatforms = "Tüm platformlar"
    static let sortTitle = "Ada göre (A–Z)"
    static let sortNewestFirst = "Yeniden eskiye"
    static let sortOldest = "Eskiden yeniye"
    static let sortSoonest = "En yakın tarih önce"
    static let sortLatest = "En uzak tarih önce"
    static func sortAccessibility(_ current: String) -> String { "Sıralama: \(current)" }
    static let addedLegend = "Seçili platformlara son 90 günde gelen yapımlar, platformdaki çıkış tarihiyle."
    static let noAdditions = "Son 90 günde yeni gelen yapım bulunamadı."
    static func releasedOn(_ date: String) -> String { "Çıkış \(date)" }
    static let upcomingHint = "Önümüzdeki 60 gün içinde seçili platformlara gelecekler. Zil simgesiyle çıkış günü hatırlatıcı kurabilirsin."
    static let typeSeries = "Dizi"
    static let typeMovie = "Film"
    static let filterEmpty = "Süzgece uyan yapım yok."
    static let filterClear = "Süzgeci temizle"
    static let subtitleLater = "Altyazıyı geciktir"
    static let subtitleSize = "Altyazı boyutu"
    static let subtitleColor = "Altyazı rengi"
    static let subtitleBold = "Kalın altyazı"
    static let sizeSmall = "Küçük"
    static let sizeNormal = "Normal"
    static let sizeLarge = "Büyük"
    static let sizeHuge = "Çok büyük"
    static let colorCream = "Krem"
    static let colorYellow = "Sarı"
    static let colorGray = "Açık gri"
    static let wyzieTitle = "Ek altyazı kaynağı: Wyzie Subs"
    static let wyzieKey = "Wyzie anahtarı"
    static let wyzieHint = "sub.wyzie.io'dan ücretsiz anahtar al; girilirse OpenSubtitles, SubDL ve Podnapisi altyazıları eklentilere ek olarak listelenir. Anahtar yalnız bu cihazda tutulur."

    // Trakt
    static let traktImport = "İçe aktar (Trakt, IMDb, Letterboxd)"
    static let traktByUser = "Kullanıcı adıyla (doğrudan)"
    static let traktUser = "Trakt kullanıcı adı"
    static let traktClientId = "Trakt Client ID"
    static let traktImportButton = "İçe aktar"
    static let traktByUserHint = "Profilin herkese açık olmalı. Client ID için trakt.tv/oauth/applications/new adresinde bir uygulama oluştur (ad: Alpflix, Redirect URI: urn:ietf:wg:oauth:2.0:oob), çıkan Client ID'yi buraya yapıştır. Bir kerelik okunur; Trakt'a hiçbir şey yazılmaz."
    static let traktByFile = "Dosyadan"
    static let traktPickFile = "ZIP ya da JSON seç"
    static let traktByFileHint = "Trakt > Settings > Data > Export ile indirdiğin ZIP dosyası (ya da içindeki JSON'lar). Puan dosyaları okunmaz."
    static func traktFetchingHistory(_ page: Int, _ total: Int) -> String { "İzleme geçmişi alınıyor (sayfa \(page)/\(max(page, total)))" }
    static let traktFetchingWatched = "İzlenenler alınıyor…"
    static let traktFetchingWatchlist = "İzleme listesi alınıyor…"
    static let traktFetchingLists = "Listeler alınıyor…"
    static func traktMatching(_ done: Int, _ total: Int) -> String { "TMDB ile eşleştiriliyor: \(done)/\(total)" }
    static func traktStatuses(_ done: Int, _ total: Int) -> String { "Dizi durumları hesaplanıyor: \(done)/\(total)" }
    static let traktNothing = "İçe aktarılacak kayıt bulunamadı."
    static func traktDone(_ events: Int, _ titles: Int, _ lists: Int, _ unmatched: Int, _ ratings: Int) -> String {
        var parts = ["Aktarıldı: \(events) izleme kaydı, \(titles) yeni yapım, \(lists) liste."]
        if unmatched > 0 { parts.append("\(unmatched) yapım TMDB'de eşleşmedi.") }
        if ratings > 0 { parts.append("\(ratings) puan okunmadı (uygulamada puan yok).") }
        return parts.joined(separator: " ")
    }
    static let traktErrorNotFound = "Bu kullanıcı adı Trakt'ta bulunamadı."
    static let traktErrorPrivate = "Profil gizli. Trakt'ta profilini herkese açık yap ya da dışa aktarım dosyasını kullan."
    static let traktErrorKey = "Client ID kabul edilmedi. Trakt uygulamasındaki Client ID'yi kontrol et."
    static let traktErrorNetwork = "Trakt'a bağlanılamadı."

    // Wi-Fi eşitleme
    static let syncTitle = "Eşitleme"
    // iCloud eşitlemesi (3.40)
    static let cloudSyncTitle = "iCloud eşitlemesi"
    static let cloudSyncToggle = "iCloud ile eşitle"
    static let cloudSyncIntro = "Aynı Apple hesabındaki iPhone, iPad ve Mac, Wi-Fi'ye gerek kalmadan sürekli eşitlenir: kaldığın yerler, izleme geçmişi, durumlar, İzlemeye devam et ve eklentiler. Veri senin iCloud hesabında durur; sunucu ya da giriş yok. Android tablet bu eşitlemeye girmez, onunla Wi-Fi eşitlemesi sürer."
    static let cloudSyncNoAccount = "Bu cihazda iCloud'a giriş yapılmamış. Ayarlar > Apple Hesabı'ndan giriş yapınca eşitleme başlar."
    static let cloudSyncTooLarge = "Kütüphane iCloud'un sınırına sığmadı; en eski izlemeler bile çıkarıldığında aşıyor."
    static let cloudSyncLocked = "Profil kilitli; kilit açılınca eşitlenir."
    static let cloudSyncNever = "Henüz eşitlenmedi"
    static func cloudSyncDevices(_ names: [String]) -> String { "Öbür cihazlar: " + names.joined(separator: ", ") }
    static func cloudSyncSize(_ text: String) -> String { "iCloud'da kullanılan alan: \(text)" }
    static let cloudSyncNow = "Şimdi eşitle"
    static let lanSyncTitle = "Wi-Fi eşitleme"
    static let syncIntro = "Aynı Wi-Fi ağındaki cihazlarda Alpflix açıkken kaldığın yerler, izleme geçmişi, durumlar, İzlemeye devam et ve eklentiler (debrid anahtarlarıyla) kendiliğinden eşitlenir. Android telefon ve tabletle de çalışır. Bulut ya da hesap yok; veri yalnız cihazlar arasında, şifreli gider."
    static let syncCreateCode = "Kod oluştur"
    static let syncEnterCode = "Kodu gir"
    static let syncPairHint = "Bir cihazda kod oluştur, öbür cihazda (iPhone ya da Android) Ayarlar > Wi-Fi eşitleme > Kodu gir ile aynı kodu yaz. Bir kez yapılır. İlk seferde iPhone yerel ağ izni ister; izin ver."
    static let syncCodeTitle = "Eşleştirme kodu"
    static let syncCodeHint = "Bu kodu öbür cihazda Kodu gir ile yaz. Kodu bilen, aynı ağda verine erişebilir; kimseyle paylaşma."
    static let syncCodeFormat = "12 karakter, ör. K7PQ-2MXD-9RTA"
    static let syncCodeInvalid = "Kod 12 karakter olmalı (ör. K7PQ-2MXD-9RTA)."
    static let syncDevices = "Bulunan cihazlar"
    static func syncPeerLast(_ when: String) -> String { "Son eşitleme: \(when)" }
    static let syncPeerNever = "Henüz eşitlenmedi"
    static let syncNow = "Şimdi eşitle"
    static let syncShowCode = "Kodu göster"
    static let syncUnpair = "Eşleştirmeyi kaldır"
    static let syncUnpairConfirm = "Bu cihaz artık eşitlenmez. Veriler silinmez; yeniden eşleştirmek için kodu tekrar girmen gerekir."
    static let syncWhat = "Eşitlenenler: kaldığın yerler, izleme geçmişi (kaldırılan izlemeler dahil), kütüphane durumları ve İzlemeye devam et'ten kaldırılanlar. Her iki cihazda aynı adlı profil açık olmalı. İki cihazda da uygulama açıkken çalışır; değişiklik birkaç saniyede gider."
    static let syncStatusOff = "Kapalı (uygulama arka planda)"
    static let syncStatusSearching = "Açık · aynı ağda cihaz aranıyor"
    static let syncStatusConnected = "Açık · cihaz bulundu"
    static func syncLast(_ when: String) -> String { "Son eşitleme \(when)" }
    static let syncProblemProfile = "Öbür cihazda farklı bir profil açık; aynı adlı profili aç."
    static let syncProblemLocked = "Profil kilitli; PIN girilince eşitlenir."
    static let syncProblemConnection = "Son denemede bağlanılamadı; cihazlar aynı ağda mı?"

    // Dijitale düşenler
    static let platformsTabDrops = "Dijitale düşenler"
    static let dropsHint = "Sinemada vizyona girdikten sonra dijitale (kiralık, satın alma ya da platform) gelen filmler. Tarih Türkiye'nin, yoksa ABD'nin."
    static let dropsRecent = "Son 30 günde dijitalde"
    static let dropsUpcoming = "Yakında dijitalde"
    static let dropsEmpty = "Şu an dijitale yeni düşen film bulunamadı."
    static func dropsTheatrical(_ date: String) -> String { "Sinema: \(date)" }
    static func dropsDigital(_ date: String) -> String { "Dijitalde: \(date)" }
    static func dropsGap(_ days: Int) -> String { "Sinemadan \(days) gün sonra" }

    // Öne çıkan
    static let heroWatch = "İzle"
    static let heroEpisodes = "Bölümler"
    static let heroSave = "Listem"
    static let heroSaved = "Listemde"

    // İndirme kalitesi ve izlenmemişler
    static let downloadQuality = "İndirme kalitesi"
    static let qualitySmall = "Küçük"
    static let qualityBalanced = "Dengeli"
    static let qualityBest = "En iyi"
    static let downloadQualityHint = "Sezon indirirken kaynak buna göre seçilir. Küçük: 720p'ye kadar, bölüm ≤1,2 GB. Dengeli: 1080p'ye kadar, bölüm ≤2,5 GB. İkisinde de aynı kaliteyi daha az yerde tutan HEVC/AV1 sürümleri önce."
    static func downloadSeasonCount(_ n: Int) -> String { "Sezonu indir (\(n) bölüm)" }
    static func downloadUnwatchedCount(_ n: Int) -> String { "İzlemediklerimi indir (\(n) bölüm)" }

    static let offlineBanner = "Çevrimdışısın. İndirdiklerin internetsiz oynar."
    static let offlineNoDownloads = "İndirilmiş yapım yok. İnternet varken kaynak listesinden ya da dizide Sezonu indir ile indirebilirsin."

    static let errorNoToken = "TMDB anahtarı yok. Ayarlar'dan gir."
    static let errorNetwork = "Bağlantı kurulamadı."
    static let retry = "Yeniden dene"
    static let ok = "Tamam"
    static let cancel = "Vazgeç"
    static let delete = "Sil"

    // 2.0: ana sayfa panosu
    static let dashBusiest = "En yoğun gün"
    static let seeAll = "Tümü"
    static let homeSearchPrompt = "Film, dizi, kişi ara"

    // 2.5: resim içinde resim (AVPlayer yolu)
    static let openInVLC = "VLC ile aç"

    // 2.6: hata uyarıları
    static let errorTitle = "Bir sorun var"
    static let dataReadFailed = "Veri dosyası okunamadı. Bozuk dosya kenara alındı; yedekten geri yükleyebilirsin."
    static let dataSaveFailed = "Son değişiklikler kaydedilemedi. Cihazda yer olup olmadığına bak."
    static let backupFailed = "Yedek oluşturulamadı."

    // 2.8: Mac menüleri
    static let menuGo = "Git"
    static let menuFind = "Ara…"
    static let menuSettings = "Ayarlar…"

    // 2.9: kaynak seçim kuralları
    static let chooseSource = "Kaynak seç"
    static let sourceRulesTitle = "Kaynak seçimi"
    static let sourceAutoPick = "Kaynağı kendiliğinden seç"
    static let sourceAutoPickHint = "Oynat ya da İzlemeye devam ile açınca kurallara uyan ilk kaynak hemen oynar. Uyan yoksa liste gösterilir; listeyi görmek için yapım sayfasında Kaynak seç'e dokun."
    static let sourceRulesOrder = "Kurallar (sırayla denenir)"
    static let sourceRulesHint = "Her kuralda uyan kaynakların en kalitelisi seçilir. Yalnız torrent olan kaynaklar oynatılamadığı için hiç seçilmez. Sıradaki bölümde önce aynı sürüm aranır."
    static let sourceRuleAdd = "Kural ekle"
    static let sourceRulesReset = "Önerilen kurallara dön"
    static let sourceRuleResolution = "Çözünürlük"
    static let sourceRuleMaxSize = "En çok"
    static let sourceRuleCachedOnly = "Yalnız hazır (önbellekte)"
    static let sourceRulesNoMatch = "Kurallara uyan kaynak yok; listeden seç."
    static func sourceRuleResolutionLabel(_ value: Int?) -> String {
        guard let value else { return "Herhangi" }
        return value >= 2160 ? "4K" : "\(value)p"
    }
    static func sourceRuleSizeLabel(_ value: Double?) -> String {
        guard let value else { return "Sınırsız" }
        return "\(Int(value)) GB"
    }
    /// "1080p, hazır, 15 GB altı"
    static func sourceRuleSummary(_ rule: SourceRule) -> String {
        var parts = [sourceRuleResolutionLabel(rule.resolution)]
        if rule.cachedOnly { parts.append("hazır") }
        if let size = rule.maxSizeGB { parts.append("\(Int(size)) GB altı") }
        return parts.joined(separator: ", ")
    }

    // 2.10: harici oynatıcı
    static let openExternal = "Harici oynatıcıda aç"
    static let externalInfuse = "Infuse"
    static let externalVLC = "VLC uygulaması"
    static let externalOutplayer = "Outplayer"
    static let externalPlayerSetting = "Kaynakları şurada oynat"
    static let externalPlayerSettingDesc = "Harici uygulamada kaldığın yer ve izlendi bilgisi Alpflix'e dönmez. İndirilenler her zaman Alpflix'te oynar."
    static let externalPlayerNone = "Alpflix"
    static func externalPlayerMissing(_ app: String) -> String { "\(app) açılamadı. Uygulama yüklü mü?" }

    // 2.12: seri (Alptrack'teki gibi)
    static let seriesNext = "Sıradaki:"
    static let seriesFinished = "Seriyi bitirdin"
    static let seriesNextBadge = "SIRADAKİ"
    static let seriesSoonBadge = "YAKINDA"
    static let seriesWatched = "İzlendi"
    static let seriesNoDate = "Tarih yok"
    static func seriesSummary(_ films: Int, _ watched: Int, _ released: Int) -> String {
        "Yayın sırasıyla \(films) film · \(watched)/\(released) izlendi"
    }
    static func seriesAddRest(_ n: Int) -> String { "Kalanları listeye ekle (\(n))" }

    // 3.0: Wrapped (Alptrack'teki gibi; Android 8.0 ile aynı)
    static let wrappedKicker = "Alpflix Wrapped"
    static let wrappedAllTime = "Tüm zamanlar"
    static let wrappedEmpty = "Bu dönemde izleme kaydı yok."
    static let wrappedPause = "Duraklat"
    static let wrappedResume = "Devam"
    static let wrappedBack = "← Geri"
    static let wrappedIntroMonth = "Bu ay ekran başında neler yaşadın, bir bakalım."
    static let wrappedIntroYear = "Bir yılın hikâyesi. Hazırsan başlıyoruz."
    static let wrappedIntroAll = "Ekran başındaki bütün zamanın. Hazırsan başlıyoruz."
    static func wrappedTimeKicker(_ scope: String) -> String { "Bu \(scope) ekran başında" }
    static let wrappedTimeKickerAll = "Bugüne kadar ekran başında"
    static let wrappedScopeMonth = "ay"
    static let wrappedScopeYear = "yıl"
    static let wrappedUnitHours = "saat"
    static let wrappedUnitMinutes = "dakika"
    static func wrappedCmpDays(_ days: String) -> String { "Bu, aralıksız \(days) gün demek." }
    static func wrappedCmpFlights(_ n: Int) -> String { "İstanbul'dan New York'a \(n) kez uçabilirdin." }
    static func wrappedCmpTrains(_ n: Int) -> String { "Ankara–İstanbul hızlı treniyle \(n) sefer kadar." }
    static func wrappedCmpHalves(_ n: Int) -> String { "Yaklaşık \(n) maç devresi kadar." }
    static let wrappedCmpStart = "Küçük ama tatlı bir başlangıç."
    static let wrappedPillEpisodes = "bölüm"
    static let wrappedPillMovies = "film"
    static let wrappedPillNewShows = "yeni dizi"
    static let wrappedPillActiveDays = "aktif gün"
    static let wrappedTopMonth = "Ayın dizisi"
    static let wrappedTopYear = "Yılın dizisi"
    static let wrappedTopAll = "Bir numaralı dizin"
    static func wrappedEpisodes(_ n: Int) -> String { "\(n) bölüm" }
    static let wrappedTop5Kicker = "Zirvedekiler"
    static func wrappedTop5Title(_ n: Int) -> String { "Top \(n)" }
    static let wrappedMarathonKicker = "En uzun maratonun"
    static func wrappedMarathonBody(_ title: String) -> String { "bölüm, tek günde.\nÇoğu \(title)" }
    static let wrappedRhythmKicker = "Ritmin"
    static let wrappedRhythmBody = "en yoğun günün oldu."
    static func wrappedStreak(_ n: Int) -> String { "En uzun serin: \(n) gün üst üste" }
    static func wrappedActiveDays(_ n: Int) -> String { "\(n) gün ekran başındaydın" }
    static let wrappedGenreKicker = "Ruh hâlin"
    static let wrappedGenreBody = "en çok izlediğin tür oldu."
    static let wrappedActorMonth = "Ayın yüzü"
    static let wrappedActorYear = "Yılın yüzü"
    static let wrappedActorAll = "En çok gördüğün yüz"
    static let wrappedMoviesKicker = "Sinema köşesi"
    static func wrappedMoviesCount(_ n: Int) -> String { "\(n) film" }
    static let wrappedShareKicker = "Hepsi bu kadar"
    static let wrappedShare = "Paylaş"
    static let wrappedShareHeader = "ALPFLIX · WRAPPED"
    static let wrappedShareYearLabel = "Yılın"
    static let wrappedShareTopShows = "EN ÇOK İZLEDİKLERİN"
    static let wrappedShareMovies = "FİLMLERİN"
    static let wrappedShareFooter = "ALPFLIX"
    static func wrappedFactMarathon(_ day: String, _ episodes: Int) -> String { "Maraton: \(day) · \(episodes) bölüm" }
    static func wrappedFactGenre(_ name: String) -> String { "Favori tür: \(name)" }
    static func wrappedFactFace(_ name: String) -> String { "Yüzün: \(name)" }
    static func wrappedBannerTitle(_ label: String) -> String { "\(label) Wrapped" }
    static let wrappedBannerBody = "Süren, zirvedekiler, maratonun, ritmin ve paylaşılabilir kartın."

    // 3.1: IMDb ve Letterboxd CSV içe aktarma (Aşama 7.6)
    static let importOther = "IMDb ve Letterboxd (CSV)"
    static let importImdb = "IMDb CSV seç"
    static let importLetterboxd = "Letterboxd ZIP ya da CSV seç"
    static let importOtherHint = "IMDb: Watchlist, Ratings (yalnız izlenme tarihi) ya da liste dışa aktarımı. Letterboxd: Ayarlar > Data > Export'tan inen ZIP ya da içindeki diary, watched, watchlist ve lists dosyaları. Puanlar alınmaz; yapımlar TMDB ile eşleştirilir (IMDb kimliği, yoksa ad ve yıl)."

    // 3.2: dizi bitiş kartı (Aşama 7.7)
    static let finishTitle = "Diziyi bitirdin!"
    static let finishShare = "Paylaş"
    static let finishEpisodes = "bölüm"
    static let finishHours = "saat"
    static let finishDays = "gün"
    static func finishDates(_ first: String, _ last: String) -> String { "\(first) – \(last)" }
    static func finishBestDay(_ n: Int) -> String { "Bir günde en çok \(n) bölüm" }
    static func finishShareText(_ title: String, _ episodes: Int, _ hours: Int) -> String {
        "\(title) dizisini bitirdim: \(episodes) bölüm, \(hours) saat. (Alpflix)"
    }

    // 3.3: takvim hafta ve ay görünümü (Aşama 7.8)
    static let calendarAgenda = "Ajanda"
    static let calendarTomorrow = "Yarın"
    static let calendarEmptyAgenda = "Önümüzdeki iki haftada izlediğin dizilerde yeni bölüm yok."
    static let calendarWeek = "Hafta"
    static let calendarMonth = "Ay"
    static let calendarToday = "Bugün"
    static let calendarPrevious = "Önceki"
    static let calendarNext = "Sonraki"
    static let calendarDayEmpty = "Bu gün için kayıt yok."
    static let calendarEmptyWeek = "Bu hafta izlediğin dizilerde yeni bölüm yok. Takvimde en az bir bölümünü izlediğin diziler görünür; ay görünümüne de bakabilirsin."
    static func calendarCell(_ day: String, _ count: Int) -> String { count > 0 ? "\(day), \(count) yayın" : day }

    // 3.4: duraklatınca oyuncular (Aşama 7.9)
    static let castGuest = "Konuk"
    static let castOpenPerson = "Kişi sayfasını açar"

    // 3.5: başarımlar (Aşama 7.10; metinler Android strings.xml ile aynı)
    static let badgeTitles: [String: String] = [
        "movies": "Sinefil",
        "movie_hours": "Perde Başı",
        "rewatch": "Tekrar Tekrar",
        "decades": "Zaman Yolcusu",
        "classics": "Klasik Avcısı",
        "fresh": "Vizyon Takipçisi",
        "epic": "Uzun Soluk",
        "short": "Kısa ve Öz",
        "double_feature": "Çifte Gösterim",
        "triple_feature": "Üçleme Gecesi",
        "yesilcam": "Yeşilçam'dan Bugüne",
        "foreign": "Altyazı Ustası",
        "m_action": "Aksiyon Tutkunu",
        "m_adventure": "Maceracı",
        "m_animation": "Çizgi Dünyası",
        "m_comedy": "Kahkaha Avcısı",
        "m_crime": "Dedektif",
        "m_documentary": "Belgesel Meraklısı",
        "m_drama": "Dram Kraliçesi",
        "m_family": "Aile Boyu",
        "m_fantasy": "Büyülü Diyarlar",
        "m_history": "Tarihçi",
        "m_horror": "Korku Gecesi",
        "m_music": "Melomani",
        "m_mystery": "Sır Perdesi",
        "m_romance": "Romantik Ruh",
        "m_scifi": "Uzay Yolcusu",
        "m_thriller": "Diken Üstünde",
        "m_war": "Cephe Hattı",
        "m_western": "Kovboy",
        "episodes": "Bölüm Avcısı",
        "series_hours": "Dizi Bağımlısı",
        "series_started": "Pilot Kaşifi",
        "series_completed": "Dizi Bitirici",
        "binge": "Maratoncu",
        "devoted": "Sadık Seyirci",
        "pilots": "İlk Bölüm Sevdası",
        "yerli_dizi": "Yerli Dizi Tutkunu",
        "kdrama": "K-Drama",
        "anime": "Otaku",
        "s_action": "Aksiyon Dizicisi",
        "s_comedy": "Sitcom Sever",
        "s_crime": "Polisiye Kurdu",
        "s_documentary": "Belgesel Dizici",
        "s_drama": "Dram Dizicisi",
        "s_mystery": "Gizem Çözücü",
        "s_reality": "Gerçeklik Şovu",
        "s_scifi": "Başka Dünyalar",
        "s_war": "Siyaset ve Savaş",
        "total_hours": "Ekran Başında",
        "titles": "Arşivci",
        "countries": "Dünya Turu",
        "languages": "Poliglot",
        "genres": "Tür Kaşifi",
        "night_owl": "Gece Kuşu",
        "early_bird": "Erkenci",
        "weekend": "Hafta Sonu Keyfi",
        "streak": "İstikrar",
        "weekly_streak": "Haftalık Ritim",
        "active_days": "Sadık İzleyici",
        "new_year": "Yılbaşı Gecesi",
        "friday13": "13. Cuma",
        "halloween": "Cadılar Bayramı",
        "valentine": "Sevgililer Günü",
        "republic": "Cumhuriyet Bayramı",
        "custom": "Kendi Yolum",
    ]
    static func badgeDescription(_ key: String, _ n: Int) -> String {
        switch key {
        case "movies": return "\(n) farklı film izle"
        case "movie_hours": return "\(n) saat film izle"
        case "rewatch": return "\(n) filmi birden fazla kez izle"
        case "decades": return "\(n) farklı on yıldan film izle"
        case "classics": return "1970 öncesinden \(n) film izle"
        case "fresh": return "Çıktığı yıl içinde \(n) film izle"
        case "epic": return "150 dakikadan uzun \(n) film izle"
        case "short": return "90 dakikadan kısa \(n) film izle"
        case "double_feature": return "\(n) farklı günde iki film izle"
        case "triple_feature": return "\(n) farklı günde üç film izle"
        case "yesilcam": return "\(n) yerli film izle"
        case "foreign": return "İngilizce olmayan \(n) film izle"
        case "m_action": return "\(n) aksiyon filmi izle"
        case "m_adventure": return "\(n) macera filmi izle"
        case "m_animation": return "\(n) animasyon filmi izle"
        case "m_comedy": return "\(n) komedi filmi izle"
        case "m_crime": return "\(n) suç filmi izle"
        case "m_documentary": return "\(n) belgesel film izle"
        case "m_drama": return "\(n) dram filmi izle"
        case "m_family": return "\(n) aile filmi izle"
        case "m_fantasy": return "\(n) fantastik film izle"
        case "m_history": return "\(n) tarih filmi izle"
        case "m_horror": return "\(n) korku filmi izle"
        case "m_music": return "\(n) müzik filmi izle"
        case "m_mystery": return "\(n) gizem filmi izle"
        case "m_romance": return "\(n) romantik film izle"
        case "m_scifi": return "\(n) bilim kurgu filmi izle"
        case "m_thriller": return "\(n) gerilim filmi izle"
        case "m_war": return "\(n) savaş filmi izle"
        case "m_western": return "\(n) western izle"
        case "episodes": return "\(n) bölüm izle"
        case "series_hours": return "\(n) saat dizi izle"
        case "series_started": return "\(n) farklı diziye başla"
        case "series_completed": return "\(n) diziyi Tamamladım olarak işaretle"
        case "binge": return "Bir günde \(n) bölüm izle"
        case "devoted": return "Tek bir dizinin \(n) bölümünü izle"
        case "pilots": return "\(n) dizinin ilk bölümünü izle"
        case "yerli_dizi": return "\(n) yerli dizi bölümü izle"
        case "kdrama": return "\(n) Kore dizisi bölümü izle"
        case "anime": return "\(n) anime bölümü izle"
        case "s_action": return "\(n) aksiyon-macera dizisi bölümü izle"
        case "s_comedy": return "\(n) komedi dizisi bölümü izle"
        case "s_crime": return "\(n) suç dizisi bölümü izle"
        case "s_documentary": return "\(n) belgesel dizisi bölümü izle"
        case "s_drama": return "\(n) dram dizisi bölümü izle"
        case "s_mystery": return "\(n) gizem dizisi bölümü izle"
        case "s_reality": return "\(n) reality bölümü izle"
        case "s_scifi": return "\(n) bilim kurgu ve fantastik dizi bölümü izle"
        case "s_war": return "\(n) savaş ve siyaset dizisi bölümü izle"
        case "total_hours": return "Toplam \(n) saat izle"
        case "titles": return "\(n) farklı film ya da dizi izle"
        case "countries": return "\(n) farklı ülkeden yapım izle"
        case "languages": return "\(n) farklı dilde yapım izle"
        case "genres": return "\(n) farklı türden yapım izle"
        case "night_owl": return "Gece 00:00–05:00 arasında \(n) kez izle"
        case "early_bird": return "Sabah 05:00–09:00 arasında \(n) kez izle"
        case "weekend": return "Hafta sonu \(n) kez izle"
        case "streak": return "\(n) gün art arda izle"
        case "weekly_streak": return "\(n) hafta art arda izle"
        case "active_days": return "\(n) farklı günde izle"
        case "new_year": return "Yılbaşı gecesi bir şey izle"
        case "friday13": return "13'üne denk gelen bir cuma korku filmi izle"
        case "halloween": return "31 Ekim'de korku izle"
        case "valentine": return "14 Şubat'ta romantik bir yapım izle"
        case "republic": return "29 Ekim'de yerli bir yapım izle"
        case "custom": return "Kendi eklediğin bir dizinin bölümünü izle"
        default: return "\(n)"
        }
    }
    static let bingoTexts: [String: String] = [
        "tr_title": "Yerli bir yapım",
        "kr_title": "Kore yapımı",
        "jp_title": "Japon yapımı",
        "fr_title": "Fransız yapımı",
        "es_title": "İspanyolca bir yapım",
        "in_title": "Hint yapımı",
        "non_english_movie": "İngilizce olmayan bir film",
        "pre1970_movie": "1970 öncesi bir film",
        "y80s_movie": "80'lerden bir film",
        "y90s_movie": "90'lardan bir film",
        "this_year_movie": "Bu yıl çıkmış bir film",
        "short_movie": "90 dakikadan kısa film",
        "long_movie": "150 dakikadan uzun film",
        "documentary": "Bir belgesel",
        "animation": "Bir animasyon",
        "horror_movie": "Bir korku filmi",
        "romance_movie": "Romantik bir film",
        "scifi": "Bilim kurgu",
        "western_movie": "Bir western",
        "music": "Müzik ya da müzikal",
        "war": "Savaş temalı",
        "crime": "Suç hikâyesi",
        "comedy": "Bir komedi",
        "thriller": "Bir gerilim",
        "family": "Aile yapımı",
        "fantasy": "Fantastik",
        "mystery": "Bir gizem",
        "history": "Tarihî yapım",
        "adventure": "Bir macera",
        "drama": "Bir dram",
        "two_movies_day": "Bir günde iki film",
        "five_episodes_day": "Bir günde 5 bölüm",
        "pilot": "Yeni bir diziye başla",
        "after_midnight": "Gece yarısından sonra izle",
        "before_nine": "Sabah 9'dan önce izle",
        "monday": "Pazartesi izle",
        "weekend_three_hours": "Hafta sonu bir günde 3 saat",
        "new_country": "Hiç izlemediğin bir ülke",
        "new_language": "Hiç izlemediğin bir dil",
        "rewatch": "Bir filmi yeniden izle",
        "ten_days": "10 farklı gün izle",
        "tr_series": "Yerli dizi bölümü",
        "anime_episode": "Bir anime bölümü",
    ]
    static func questText(_ key: String, _ n: Int) -> String {
        switch key {
        case "q_hours_5": return "\(n) saat izle"
        case "q_hours_10": return "\(n) saat izle"
        case "q_movies_2": return "\(n) film izle"
        case "q_movies_3": return "\(n) film izle"
        case "q_episodes_6": return "\(n) bölüm izle"
        case "q_episodes_10": return "\(n) bölüm izle"
        case "q_countries_3": return "\(n) farklı ülkeden yapım izle"
        case "q_genres_3": return "\(n) farklı türde film izle"
        case "q_new_series": return "Yeni bir diziye başla"
        case "q_days_4": return "\(n) farklı gün izle"
        case "q_non_english": return "İngilizce olmayan \(n) yapım izle"
        case "q_old_movie": return "1990 öncesinden bir film izle"
        case "q_documentary": return "Bir belgesel izle"
        case "q_weekend_movie": return "Hafta sonu bir film izle"
        case "q_turkish": return "\(n) kez yerli yapım izle"
        case "q_mix": return "Aynı hafta bir film ve 3 bölüm izle"
        default: return "\(n)"
        }
    }
    static let badgeUnknown = "Rozet"
    static let achievementsTitle = "Başarılar"
    static let achievementsWeeklyStreak = "haftalık seri"
    static let achievementsNew = "Yeni"
    static let achievementsAllTiers = "Tüm kademeler tamam"
    static let questsTitle = "Bu haftanın görevleri"
    static let bingoFull = "Tam kart! Bu ayın bütün karelerini doldurdun."
    static let bingoFree = "Serbest"
    static let tournamentTitle = "Eleme turnuvası"
    static let tournamentIntro = "İzleyeceklerinden rastgele seçilenler ikişer karşılaşır; her eşleşmede izlemeyi daha çok istediğini seç. Kazanan bu akşamın seçimi olur. Sonuç hiçbir yere kaydedilmez."
    static let tournamentStart = "Turnuvayı başlat"
    static let tournamentNotEnough = "İzleyeceklerin az"
    static let tournamentNotEnoughBody = "Turnuva için \"İzleyeceğim\" durumunda en az iki film ya da dizi olmalı."
    static let tournamentFinal = "Final"
    static let tournamentPick = "Hangisini izlemeyi daha çok istiyorsun?"
    static let tournamentWinner = "Bu akşamın seçimi"
    static let tournamentAgain = "Yeni turnuva"
    static func achievementsScope(_ name: String, _ earned: Int, _ total: Int) -> String { "\(name) · \(earned)/\(total)" }
    static let achievementsScopeMovies = "Filmler"
    static let achievementsScopeSeries = "Diziler"
    static let achievementsScopeBoth = "Ortak"
    static func achievementsEarnedOn(_ date: String) -> String { "Kazanıldı: \(date)" }
    static func achievementsEarned(_ total: Int) -> String { "/ \(total) rozet kazanıldı" }
    static func questsNote(_ sunday: String) -> String { "Hafta \(sunday) Pazar biter. Üç görevden ikisini tamamlarsan haftalık serin sürer." }
    static func bingoTitle(_ month: String) -> String { "\(month) bingosu" }
    static func bingoProgress(_ lines: Int, _ marked: Int) -> String { "\(lines) çizgi · \(marked)/25 kare" }
    static func tournamentRound(_ n: Int) -> String { "\(n). tur" }
    static func tournamentAvailable(_ n: Int) -> String { "İzleyeceklerinde \(n) yapım var" }
    static func tournamentSize(_ n: Int) -> String { "\(n) yapım" }
    static let achievementsOpen = "Başarılar"
    static let tournamentAll = "Tümü"
    static let achievementsFilling = "Yapım bilgileri tamamlanıyor…"

    // 3.6: zaman makinesi, dönem makinesi, dünya haritası (Aşama 7.11)
    static let storyEraNames: [String: (name: String, span: String)] = [
        "prehistory": (name: "Tarih öncesi", span: "Taş Devri"),
        "ancient_egypt": (name: "Antik Mısır", span: "MÖ 3000–30"),
        "ancient_greece": (name: "Antik Yunan", span: "MÖ 800–146"),
        "ancient_rome": (name: "Antik Roma", span: "MÖ 753–MS 476"),
        "vikings": (name: "Vikingler", span: "793–1066"),
        "middle_ages": (name: "Orta Çağ", span: "476–1453"),
        "feudal_japan": (name: "Feodal Japonya", span: "1185–1868"),
        "ottoman": (name: "Osmanlı", span: "1299–1922"),
        "renaissance": (name: "Rönesans", span: "1400–1600"),
        "eighteenth": (name: "18. yüzyıl", span: "1700–1799"),
        "victorian": (name: "Viktorya dönemi", span: "1837–1901"),
        "wild_west": (name: "Vahşi Batı", span: "1865–1900"),
        "civil_war": (name: "Amerikan İç Savaşı", span: "1861–1865"),
        "ww1": (name: "1. Dünya Savaşı", span: "1914–1918"),
        "twenties": (name: "1920'ler", span: "1920–1929"),
        "thirties": (name: "1930'lar", span: "1930–1939"),
        "ww2": (name: "2. Dünya Savaşı", span: "1939–1945"),
        "fifties": (name: "1950'ler", span: "1950–1959"),
        "sixties": (name: "1960'lar", span: "1960–1969"),
        "cold_war": (name: "Soğuk Savaş", span: "1947–1991"),
        "seventies": (name: "1970'ler", span: "1970–1979"),
        "eighties": (name: "1980'ler", span: "1980–1989"),
        "nineties": (name: "1990'lar", span: "1990–1999"),
        "near_future": (name: "Yakın gelecek", span: "yarın"),
        "dystopia": (name: "Distopya", span: "bir gün"),
        "far_future": (name: "Uzak gelecek", span: "yüzyıllar sonra"),
    ]
    static let storyEraTitle = "Dönem makinesi"
    static let storyEraHint = "Şeritte bir döneme dokun: hikâyesi o dönemde geçen film ve diziler."
    static let timeMachineTitle = "Zaman makinesi"
    static let timeMachinePrevious = "Önceki yıl"
    static let timeMachineNext = "Sonraki yıl"
    static let timeMachineEmptyMonth = "Bu ay için kayıtlı yapım yok."
    static let worldMapTitle = "Dünya haritası"
    static let worldMapDescription = "Dünya haritası; bir ülkeye dokununca o ülkenin film ve dizileri açılır. İki parmakla yakınlaştırılır."
    static let worldMapHint = "Haritada bir ülkeye dokun ya da yukarıdan seç. İki parmakla yakınlaştırabilirsin."
    static let worldMapPopularMovies = "Popüler filmler"
    static let worldMapPopularSeries = "Popüler diziler"
    static let worldMapNewMovies = "Yeni filmler"
    static let worldMapNewSeries = "Yeni diziler"
    static let worldMapEmpty = "Bu ülke için TMDB'de yapım bulunamadı."
    static func timeMachineDecade(_ start: Int) -> String { "\(start)s" }
    static let worldMapPick = "Ülke seç"
    static let loadFailed = "Yüklenemedi. Bağlantını kontrol et."
    static let discoverTools = "Keşif araçları"

    // 3.7: ödül arşivi, ödül sezonu, gerçek hikâyesi (Aşama 7.12)
    static let awardBodyNames: [String: String] = [
        "OSCAR": "Oscar",
        "GOLDEN_GLOBE": "Altın Küre",
        "BAFTA": "BAFTA",
        "BERLIN": "Berlin",
        "CANNES": "Cannes",
        "VENICE": "Venedik",
        "EMMY": "Emmy",
        "ALTIN_PORTAKAL": "Altın Portakal",
    ]
    static let awardsTitle = "Ödül arşivi"
    static let awardsRefresh = "Ödülleri tazele"
    static let awardsHunts = "Ödül avı"
    static let awardsArchive = "Yıllara göre"
    static let awardsHuntAll = "Tüm kazananlar"
    static let awardsHuntRecent = "Son beş törenin adayları"
    static let awardsShowList = "Listeyi göster"
    static let awardsHideList = "Listeyi gizle"
    static let awardsWon = "Kazandı"
    static let awardsNominated = "Aday"
    static let awardsWatched = "İzlendi"
    static let awardsLoading = "Ödüller Wikidata'dan alınıyor; ilk seferde birkaç dakika sürebilir."
    static let awardsUpdating = "Ödüller tazeleniyor…"
    static let awardsFailed = "Ödüller alınamadı. Bağlantıyı denetleyip tazele."
    static let awardsEmpty = "Bu kurum için kayıt bulunamadı."
    static let awardSeasonCaption = "Ödül sezonu"
    static let awardSeasonArchive = "Arşiv"
    static let titleAwardsTitle = "Ödüller"
    static let titleAwardsLess = "Daha az göster"
    static let trueStoryTitle = "Gerçek hikâyesi"
    static let trueStorySubtitle = "Yapımın anlattığı gerçek kişiler ve olaylar"
    static let trueStoryPerson = "Gerçek kişi"
    static let trueStoryEvent = "Gerçek olay"
    static let trueStoryOrganization = "Kurum"
    static func awardsHuntDecade(_ decade: String) -> String { "Kazananlar · \(decade)" }
    static func awardSeasonTitle(_ body: String, _ year: Int) -> String { "\(body) \(year)" }
    static func titleAwardsSummary(_ wins: Int, _ nominations: Int) -> String { "\(wins) ödül · \(nominations) adaylık" }
    static func titleAwardsMore(_ n: Int) -> String { "\(n) tane daha" }
    static let awardsSource = "Kaynak: Wikidata (CC0) ve Vikipedi (CC BY-SA)."
    static let trueStoryWikipedia = "Vikipedi'de oku"

    // 3.8: film ve dizi müzikleri (Aşama 7.13)
    static let soundtrackTitle = "Müzikler"
    static let soundtrackOpenApple = "Apple Music"
    static func soundtrackShowAll(_ n: Int) -> String { "Tüm parçalar (\(n))" }
    static let soundtrackPreview = "Önizlemeyi çal"
    static let soundtrackStop = "Önizlemeyi durdur"
    static let soundtrackCredit = "Albüm ve 30 saniyelik önizlemeler iTunes'tan."

    // 3.9: sinema galaksisi, sinema kartları, haftalık gazete (Aşama 7.14; metinler Android ile aynı)
    static let galaxyTitle = "Sinema galaksin"
    static let galaxyEmpty = "Galaksin henüz boş"
    static let galaxyEmptyBody = "İzlediğin her film ve dizi galakside bir yıldız olur."
    static let galaxyWatchedStar = "İzlendi"
    static let cardsTitle = "Sinema kartları"
    static let cardsTabCollection = "Koleksiyon"
    static let cardsTabAlbums = "Albümler"
    static let cardsTabPack = "Haftanın paketi"
    static let cardsEmpty = "Henüz kartın yok"
    static let cardsEmptyBody = "İzlediğin her film ve dizi koleksiyonuna bir kart olarak girer."
    static let cardsShiny = "Parlak"
    static let cardsAlbumDone = "Tamam"
    static let cardsPackWaiting = "Paket hazırlanıyor; izlediklerinin bilgileri toplanınca kartlar gelecek."
    static let cardsPackOpened = "Açıldı"
    static let cardsPackHintTitle = "Ters kart"
    static let rarityCommon = "Yaygın"
    static let rarityUncommon = "Sıra dışı"
    static let rarityRare = "Nadir"
    static let rarityEpic = "Destansı"
    static let rarityLegendary = "Efsanevi"
    static let gazetteTitle = "Haftalık gazete"
    static let gazetteMasthead = "Alpflix Gazetesi"
    static let gazettePrevious = "Önceki sayı"
    static let gazetteNext = "Sonraki sayı"
    static let gazetteQuietTitle = "Sessiz bir hafta"
    static let gazetteQuietBody = "Bu hafta hiçbir şey izlenmedi; aşağıdaki seçkiler belki fikir verir."
    static let gazetteHeadlineSeries = "Haftanın dizisi"
    static let gazetteHeadlineMovie = "Haftanın filmi"
    static let gazetteNumbers = "Rakamlarla hafta"
    static let gazetteHours = "İzleme süresi"
    static let gazetteMovies = "Film"
    static let gazetteEpisodes = "Bölüm"
    static let gazetteActiveDays = "İzlenen gün"
    static let gazetteBusiest = "En dolu gün"
    static let gazetteQuests = "Haftalık görevler"
    static let gazetteStreak = "Haftalık seri"
    static let gazetteClassic = "Haftanın klasiği"
    static let gazetteClassicBody = "İzlediklerinin önerdiği eski bir başyapıt."
    static let gazetteCorner = "Rozet köşesi"
    static let gazetteUpcoming = "Önümüzdeki 7 gün"
    static let gazetteRecommendations = "Son izlediklerine göre"
    static let expeditionsTitle = "Seferler"
    static let expeditionsIntro = "Galaksinin sisli bölgelerine sefer düzenle. Hedefleri izledikçe ilerlersin; biten her sefer sana bir sefer kartı kazandırır."
    static let expeditionsNoneActive = "Etkin seferin yok. Aşağıdan birini başlat."
    static let expeditionsAvailable = "Yeni seferler"
    static let expeditionsStart = "Başlat"
    static let expeditionsAbandon = "Bırak"
    static let expeditionStarGoal = "İzlediklerinin en çok önerdiği bu yapımı izle"
    static let expeditionConstellationGoal = "Yönetmenin izlemediğin bir filmini izle"
    static let expeditionCannotStart = "Bu sefer için izlenecek yapım bulunamadı"
    static let expeditionCompleted = "Sefer tamamlandı! Sefer kartın koleksiyonuna eklendi."
    static func galaxySubtitle(_ percent: Int, _ stars: Int, _ constellations: Int) -> String { "%\(percent) keşfedildi · \(stars) yıldız · \(constellations) takımyıldız" }
    static func galaxyProgress(_ done: Int, _ total: Int) -> String { "Takımyıldızlar çiziliyor: \(done) / \(total)" }
    static func galaxyConstellations(_ names: String) -> String { "Takımyıldızlar: \(names)" }
    static func galaxyFogStar(_ n: Int) -> String { "Keşfedilmemiş · izlediğin \(n) yapım öneriyor" }
    static func cardsProgress(_ done: Int, _ total: Int) -> String { "Kartların nadirliği hesaplanıyor: \(done) / \(total)" }
    static func cardsCount(_ n: Int) -> String { "\(n) kart" }
    static func cardsAlbumProgress(_ filled: Int, _ target: Int) -> String { "\(filled) / \(target) yuva dolu" }
    static func cardsPackNote(_ opened: Int, _ total: Int) -> String { "Bu haftanın paketinde \(opened) / \(total) kart açıldı. Kartı açmak için o yapımı izle; paket her pazartesi yenilenir." }
    static func cardsPackHintBody(_ title: String) -> String { "Bu kartı açmak için \(title) yapımını izle." }
    static func gazetteIssue(_ n: Int, _ from: String, _ to: String) -> String { "Sayı \(n) · \(from) – \(to)" }
    static func gazetteHeadlineMinutes(_ h: Int, _ m: Int) -> String { "\(h) saat \(m) dakika" }
    static func gazetteHeadlineEpisodes(_ episodes: Int, _ hours: Int) -> String { "\(episodes) bölüm · \(hours) saat" }
    static func gazetteAlso(_ names: String) -> String { "Ayrıca: \(names)" }
    static func gazetteNewCountries(_ n: Int) -> String { "Bu hafta \(n) yeni ülke keşfettin" }
    static func gazetteQuestDone(_ text: String) -> String { "✓ \(text)" }
    static func gazetteQuestOpen(_ text: String) -> String { "· \(text)" }
    static func gazetteBadge(_ name: String) -> String { "Yeni rozet: \(name)" }
    static func gazetteBecause(_ title: String) -> String { "\(title) için" }
    static func expeditionsActive(_ n: Int, _ max: Int) -> String { "Etkin seferler (\(n)/\(max))" }
    static func expeditionNebula(_ genre: String) -> String { "\(genre) bulutsusu" }
    static func expeditionStar(_ title: String) -> String { "Parlak yıldız: \(title)" }
    static func expeditionConstellation(_ name: String) -> String { "\(name) takımyıldızı" }
    static func expeditionNebulaGoal(_ n: Int) -> String { "Bu bulutsunun sisli yıldızlarından \(n) tanesini izle" }
    static let galaxyOpen = "Sinema galaksisi"

    // 3.10: kısa videolar (Aşama 7.15; yalnız resmî YouTube gömme)
    static let shortsFailed = "Kısa videolar yüklenemedi."
    static let shortsEmpty = "Şu an gösterilecek yeni video yok."
    static let shortsHidden = "Bu yapım bir daha önerilmeyecek"
    static let shortsAdded = "İzleyeceklerime eklendi"
    static let shortsWatchlist = "Listeye ekle"
    static let shortsNotInterested = "İlgilenmiyorum"
    static let shortsDetail = "Detay"
    static let shortsMute = "Sessiz"
    static let shortsUnmute = "Sesi aç"
    static let shortsTypeClip = "Klip"
    static let shortsTypeTeaser = "Teaser"
    static let shortsTypeBehind = "Kamera arkası"
    static let shortsTypeBloopers = "Kamera arkası hataları"
    static let shortsTypeOpening = "Açılış"
    static let shortsTypeTrailer = "Fragmandan"
    static let shortsTitle = "Kısa videolar"
}
