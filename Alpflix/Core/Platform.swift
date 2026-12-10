import Foundation

/// Çalışılan cihaz (2.2): Apple Silicon Mac'te iPhone/iPad uygulaması olarak açılınca bazı davranışlar değişir
/// (ekran döndürme ve parlaklık yok, klavye ve kablolu ağ var).
enum Platform {
    static let isMac: Bool = ProcessInfo.processInfo.isiOSAppOnMac
}
