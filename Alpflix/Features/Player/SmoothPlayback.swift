import Foundation

/// Hız değişiminde ve sarmada sesin kesilmemesi (3.38). VLC hız değişince yeni sesi, önceden hazırladığı sesle
/// çakışacak ya da arada boşluk kalacak biçimde zamanlar: önce hazır sesi atar, sonra sessizlik koyar (3 sn'lik
/// ağ önbelleğiyle 1–2 sn). Ses gecikmesi aynı anda `AudioLead.ms` × (hız − 1) kadar kaydırılınca yeni ses eskisinin
/// tam ucuna denk gelir. Sayılar VLC 3.0'ın iOS ses çıkışı mantığıyla ölçülerek seçildi.
enum SmoothPlayback {
    /// VLC'nin oynatmadan önce hazır tuttuğu süre (ms). Kısa olması sarmayı hızlandırır; ağ dalgalanmasını
    /// aşağıdaki bellek tamponu karşılar.
    static let cachingMs = 300
    /// Hız bu adımlarla değişir: iki ayar arasına ses bloğu düşse bile fark duyulmaz.
    static let step: Float = 0.25

    /// Belirli hızda VLC'ye verilecek ses gecikmesi (ms). Yavaş hızda ve ses öne alınmışken telafi yok
    /// (eksi gecikme VLC'nin önbelleğini kalıcı olarak uzatır).
    static func audioDelayMs(user: Int, rate: Float, lead: Int) -> Int {
        guard rate > 1, user >= 0 else { return user }
        return user + Int((Float(lead + user) * (rate - 1)).rounded())
    }

    /// Şimdiki hızdan hedefe ara adımlar (hedef dahil, başlangıç hariç).
    static func rates(from: Float, to: Float) -> [Float] {
        guard from != to else { return [] }
        let count = max(1, Int((abs(to - from) / step).rounded(.up)))
        return (1...count).map { $0 == count ? to : from + (to - from) * Float($0) / Float(count) }
    }

    /// Ağdan okunan video için VLC'nin bellek tamponu (KB): 10 sn ileri sarma yeni istek açmadan bellekten gelir.
    static func bufferKB(mac: Bool) -> Int { (mac ? 192 : 96) * 1024 }

    /// Oynanan yerin gerisinde ve ilerisinde bellekte tutulan veri (bayt). Geri pay, 10 sn'yi ve oradan önceki
    /// anahtar kareyi kapsar.
    static func history(mac: Bool) -> (back: Int, ahead: Int) {
        let mb = 1024 * 1024
        return mac ? (64 * mb, 128 * mb) : (40 * mb, 72 * mb)
    }

    /// Medya seçenekleri (VLC 3 `prefetch` süzgeci; okuma parçası küçük tutulur ki geriye dönük veri birden atılmasın).
    /// `history`: veri `HistoryStream`'den geliyor, VLC'nin tamponu küçük kalır (oynanmış kısmı atıyor).
    static func mediaOptions(mac: Bool, history: Bool = false) -> [String] {
        [
            ":network-caching=\(cachingMs)",
            ":file-caching=\(cachingMs)",
            ":prefetch-buffer-size=\(history ? 1024 : bufferKB(mac: mac))",
            ":prefetch-read-size=262144",
        ]
    }
}

/// Çözülen sesin oynatma saatinden ne kadar önde olduğu (ms; 3.39). Cihaza ve dosyaya göre değişir; tutmazsa VLC
/// hız değişince sesi keser. VLC'nin bildirdiği kayma ile düzeltilir ve sonraki videolar için saklanır.
struct AudioLead: Equatable {
    /// VLC'nin ağ payı; ağ geciktiğinde VLC büyütür.
    var delayMs = SmoothPlayback.cachingMs
    private(set) var extraMs: Int

    static let defaultExtra = 100
    /// Tek ölçüm başka kaymaları da içerir: tamamı değil bu kadarı uygulanır.
    static let gain: Float = 0.75

    init(extraMs: Int = AudioLead.defaultExtra) {
        self.extraMs = min(500, max(0, extraMs))
    }

    var ms: Int { delayMs + extraMs }

    /// `from` → `to` geçişinden sonra bildirilen kayma (ms; artı: ses geç kaldı).
    mutating func learn(driftMs: Int, from: Float, to: Float, used: Int) {
        let share = 1 / from - 1 / to
        guard from > 0, to > 0, abs(share) > 0.05 else { return }
        self = AudioLead(delayMs: delayMs, extraMs: used - delayMs + Int((Float(driftMs) / share * Self.gain).rounded()))
    }

    private init(delayMs: Int, extraMs: Int) {
        self.init(extraMs: extraMs)
        self.delayMs = delayMs
    }
}

/// VLC'nin ses eşitleme bildirimleri.
enum SyncMessage: Equatable {
    /// Ses kaydı: ms, artı geç / eksi erken.
    case drift(Int)
    /// Ağ payı büyüdü (ms).
    case delay(Int)

    static func parse(_ message: String) -> SyncMessage? {
        if message.hasPrefix("playback "), message.contains("too late (") || message.contains("too early (") {
            return number(after: "(", in: message).map { .drift($0 / 1000) }
        }
        if message.contains("(pts_delay increased to ") {
            return number(after: "increased to ", in: message).map { .delay($0) }
        }
        return nil
    }

    private static func number(after marker: String, in text: String) -> Int? {
        guard let start = text.range(of: marker)?.upperBound else { return nil }
        return Int(text[start...].prefix { $0 == "-" || $0.isNumber })
    }
}
