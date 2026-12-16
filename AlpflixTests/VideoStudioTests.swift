import Foundation
import Testing
@testable import Alpflix

struct VideoStudioTests {
    @Test func neutralLookHasNoFilters() {
        let look = VideoLook()
        #expect(look.isNeutral)
        #expect(!look.needsAdjust)
        #expect(look.mediaOptions.isEmpty)
        #expect(look.vlcBrightness == 1 && look.vlcContrast == 1 && look.vlcSaturation == 1)
    }

    @Test func clampsToRanges() {
        let look = VideoLook(preset: .custom, sharpen: 3, brightness: -2, contrast: 0.9, saturation: -5, grain: -1).clamped()
        #expect(look.sharpen == 1)
        #expect(look.brightness == -0.5)
        #expect(look.contrast == 0.5)
        #expect(look.saturation == -1)
        #expect(look.grain == 0)
    }

    @Test func adjustValuesAroundOne() {
        let look = VideoLook(preset: .custom, brightness: -0.2, contrast: 0.12, saturation: 0.25)
        #expect(look.needsAdjust)
        #expect(abs(look.vlcBrightness - 0.8) < 0.0001)
        #expect(abs(look.vlcContrast - 1.12) < 0.0001)
        #expect(abs(look.vlcSaturation - 1.25) < 0.0001)
        #expect(look.mediaOptions.isEmpty)
    }

    @Test func sharpenAndGrainBecomeMediaOptions() {
        #expect(VideoLooks.preset(.cinema).mediaOptions == [":video-filter=sharpen:grain", ":sharpen-sigma=0.24", ":grain-variance=0.60"])
        #expect(VideoLooks.preset(.sharp).mediaOptions == [":video-filter=sharpen", ":sharpen-sigma=0.84"])
        #expect(VideoLooks.preset(.yesilcam).mediaOptions == [":video-filter=grain", ":grain-variance=1.40"])
        #expect(VideoLooks.preset(.vivid).needsAdjust)
    }

    @Test func presetsKeepTheirName() {
        for preset in VideoPreset.allCases {
            let look = VideoLooks.preset(preset)
            #expect(look.preset == preset)
            #expect(look == look.clamped())
        }
        #expect(VideoLooks.preset(.natural).isNeutral)
        #expect(!VideoLooks.preset(.night).isNeutral)
    }

    @Test func savesAndLoads() throws {
        let defaults = try #require(UserDefaults(suiteName: "video-studio-tests"))
        defaults.removePersistentDomain(forName: "video-studio-tests")
        #expect(VideoLook.load(defaults) == VideoLook())
        let look = VideoLooks.preset(.cinema)
        look.save(defaults)
        #expect(VideoLook.load(defaults) == look)
        VideoLook().save(defaults)
        #expect(defaults.data(forKey: SettingsKeys.videoLook) == nil)
    }

    /// Çökme koruması (3.28.2): ayarla açılan video oynamadan uygulama kapandıysa stüdyo kapanır; yeniden denenebilir.
    @Test func crashGuardDisablesStudioAfterUnfinishedLaunch() throws {
        let defaults = try #require(UserDefaults(suiteName: "video-look-guard-test"))
        defaults.removePersistentDomain(forName: "video-look-guard-test")
        VideoLook.checkPreviousLaunch(defaults)
        #expect(!VideoLook.isBroken(defaults))
        defaults.set(true, forKey: SettingsKeys.videoLookArmed)
        VideoLook.checkPreviousLaunch(defaults)
        #expect(VideoLook.isBroken(defaults))
        #expect(!defaults.bool(forKey: SettingsKeys.videoLookArmed))
        VideoLook.clearBroken(defaults)
        #expect(!VideoLook.isBroken(defaults))
    }
}
