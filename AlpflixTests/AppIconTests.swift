import Testing
@testable import Alpflix

/// Alternatif uygulama simgeleri (Aşama 8.12).
struct AppIconTests {
    @Test func namesMatchAssetCatalog() {
        #expect(AppIconChoice.standard.iconName == nil)
        #expect(AppIconChoice.allCases.compactMap(\.iconName) == ["AppIconOrange", "AppIconLight", "AppIconGraphite"])
        #expect(AppIconChoice.orange.previewName == "AppIconOrangePreview")
        #expect(AppIconChoice.standard.previewName == "AppIconPreview")
    }

    @Test func currentFromSystemName() {
        #expect(AppIconChoice.current(nil) == .standard)
        #expect(AppIconChoice.current("AppIconLight") == .light)
        #expect(AppIconChoice.current("Bilinmeyen") == .standard)
    }
}
