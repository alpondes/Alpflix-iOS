import Foundation

/// Hız değişiminde ve sarmada sesin kesilmemesi (3.38). VLC hız değişince yeni sesi, önceden hazırladığı sesle
/// çakışacak ya da arada boşluk kalacak biçimde zamanlar: önce hazır sesi atar, sonra sessizlik koyar (3 sn'lik
/// ağ önbelleğiyle 1–2 sn). Ses gecikmesi aynı anda `clockMs` × (hız − 1) kadar kaydırılınca yeni ses eskisinin
/// tam ucuna denk gelir. Sayılar VLC 3.0'ın iOS ses çıkışı mantığıyla ölçülerek seçildi.
enum SmoothPlayback {
    /// VLC'nin oynatmadan önce hazır tuttuğu süre (ms). Kısa olması sarmayı hızlandırır; ağ dalgalanmasını
    /// aşağıdaki bellek tamponu karşılar.
    static let cachingMs = 300
    /// Hız telafisinin tabanı (ms): hazır tutulan süre + çözülmüş sesin payı.
    static let clockMs = 360
    /// Hız bu adımlarla değişir: iki ayar arasına ses bloğu düşse bile fark duyulmaz.
    static let step: Float = 0.25

    /// Belirli hızda VLC'ye verilecek ses gecikmesi (ms). Yavaş hızda ve ses öne alınmışken telafi yok
    /// (eksi gecikme VLC'nin önbelleğini kalıcı olarak uzatır).
    static func audioDelayMs(user: Int, rate: Float) -> Int {
        guard rate > 1, user >= 0 else { return user }
        return user + Int((Float(clockMs + user) * (rate - 1)).rounded())
    }

    /// Şimdiki hızdan hedefe ara adımlar (hedef dahil, başlangıç hariç).
    static func rates(from: Float, to: Float) -> [Float] {
        guard from != to else { return [] }
        let count = max(1, Int((abs(to - from) / step).rounded(.up)))
        return (1...count).map { $0 == count ? to : from + (to - from) * Float($0) / Float(count) }
    }

    /// Ağdan okunan video için VLC'nin bellek tamponu (KB): 10 sn ileri sarma yeni istek açmadan bellekten gelir.
    static func bufferKB(mac: Bool) -> Int { (mac ? 192 : 96) * 1024 }

    /// Medya seçenekleri (VLC 3 `prefetch` süzgeci; okuma parçası küçük tutulur ki geriye dönük veri birden atılmasın).
    static func mediaOptions(mac: Bool) -> [String] {
        [
            ":network-caching=\(cachingMs)",
            ":file-caching=\(cachingMs)",
            ":prefetch-buffer-size=\(bufferKB(mac: mac))",
            ":prefetch-read-size=262144",
        ]
    }
}
