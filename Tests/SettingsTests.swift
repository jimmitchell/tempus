import Foundation
import Testing

private func scratchDefaults() -> UserDefaults {
    let name = "tempus-tests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@Test
func settingsRoundTrip() {
    let defaults = scratchDefaults()
    var settings = TempusSettings()
    settings.style = .digital
    settings.usesAMPM = true
    settings.digitalWeight = .bold
    settings.size = 0.5
    settings.speed = 0.7
    settings.save(to: defaults)
    #expect(TempusSettings(defaults: defaults) == settings)
}

@Test
func missingSettingsUseDefaults() {
    #expect(TempusSettings(defaults: scratchDefaults()) == TempusSettings())
}

@Test
func unknownStyleFallsBackToAnalog() {
    let defaults = scratchDefaults()
    defaults.set("sundial", forKey: "style")
    defaults.set("heavy", forKey: "digitalWeight")
    #expect(TempusSettings(defaults: defaults).style == .analog)
    #expect(TempusSettings(defaults: defaults).digitalWeight == .light)
}

@Test
func outOfRangeSettingsAreClamped() {
    let defaults = scratchDefaults()
    defaults.set(5.0, forKey: "size")
    defaults.set(-1.0, forKey: "speed")
    let settings = TempusSettings(defaults: defaults)
    #expect(settings.size == TempusSettings.sizeRange.upperBound)
    #expect(settings.speed == TempusSettings.speedRange.lowerBound)
}

@Test
func fastForwardNeverJumpsBackward() {
    var playback = Playback(now: 1000)
    #expect(playback.pathTime(at: 1010) == 1010)
    playback.setRate(20, now: 1010)
    #expect(playback.pathTime(at: 1011) == 1030)
    playback.setRate(1, now: 1011)
    #expect(playback.pathTime(at: 1012) == 1031)
}
