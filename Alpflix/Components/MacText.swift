import SwiftUI

/// Mac'te ana sayfa dışındaki ekranlarda yazılar büyük (kullanıcı isteği: kütüphane, istatistik ve alt sayfalarda yazılar
/// küçük kalıyordu). Geist yazıları `Font.custom` ile Dinamik Yazı'ya göre ölçeklendiği için ortamdaki boyut büyütülür;
/// iPhone ve iPad'de kullanıcının kendi ayarı geçerli kalır.
struct MacText: ViewModifier {
    func body(content: Content) -> some View {
        if Platform.isMac {
            content.dynamicTypeSize(.xxLarge)
        } else {
            content
        }
    }
}

extension View {
    /// Mac'te büyük yazı (bkz. `MacText`).
    func macText() -> some View { modifier(MacText()) }
}
