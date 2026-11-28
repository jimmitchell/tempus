import CoreGraphics
import Foundation
import Testing

private let screens: [CGRect] = [
    CGRect(x: 0, y: 0, width: 2560, height: 1440),
    CGRect(x: 2560, y: 200, width: 1920, height: 1080),
]

private func settings(style: ClockStyle = .analog, usesAMPM: Bool = false,
                      size: Double = 1.0 / 3.0, speed: Double = 0.3) -> TempusSettings {
    var settings = TempusSettings()
    settings.style = style
    settings.usesAMPM = usesAMPM
    settings.size = size
    settings.speed = speed
    return settings
}

@Test
func speedIsMeasuredInRadiiPerSecond() {
    let slow = ClockLayout(screens: screens, settings: settings(speed: 0.1))
    let fast = ClockLayout(screens: screens, settings: settings(speed: 1.0))
    #expect(slow.face == .analog(radius: 180))
    #expect(slow.halfSize == CGSize(width: 180, height: 180))
    #expect(abs(slow.speed - 18) < 1e-9)
    #expect(abs(fast.speed - 180) < 1e-9)
}

@Test(arguments: ClockStyle.allCases)
func speedScalesWithClockSize(style: ClockStyle) {
    // The preview in System Settings should float at the same pace, relative
    // to the clock, as the full-size screensaver.
    let preview = ClockLayout(screens: [CGRect(x: 0, y: 0, width: 320, height: 180)], settings: settings(style: style))
    let desktop = ClockLayout(screens: screens, settings: settings(style: style))
    #expect(abs(preview.speed / preview.halfSize.height - desktop.speed / desktop.halfSize.height) < 1e-9)
}

@Test
func digitalClockFloatsAsFastAsAnalog() {
    let analog = ClockLayout(screens: screens, settings: settings(style: .analog))
    let digital = ClockLayout(screens: screens, settings: settings(style: .digital))
    #expect(abs(analog.speed - digital.speed) < 1e-9)
}

@Test
func digitalClockIsWiderWithAMPM() {
    let twentyFour = ClockLayout(screens: screens, settings: settings(style: .digital))
    let twelve = ClockLayout(screens: screens, settings: settings(style: .digital, usesAMPM: true))
    #expect(twentyFour.halfSize.width > twentyFour.halfSize.height * 2)
    #expect(twelve.halfSize.width > twentyFour.halfSize.width)
    #expect(twelve.halfSize.height == twentyFour.halfSize.height)
}

@Test(arguments: DigitalWeight.allCases)
func everyWeightIsTheSameHeight(weight: DigitalWeight) {
    var weighted = settings(style: .digital, usesAMPM: true)
    weighted.digitalWeight = weight
    let layout = ClockLayout(screens: screens, settings: weighted)
    let light = ClockLayout(screens: screens, settings: settings(style: .digital, usesAMPM: true))
    // The font size depends only on the size setting, so the digits are
    // about the same height, and float at the same speed, in every weight.
    #expect(abs(layout.halfSize.height - light.halfSize.height) < 0.5)
    #expect(abs(layout.speed - light.speed) < 1e-9)
}

@Test(arguments: ClockStyle.allCases)
func clockAlwaysFitsOnTheSmallestScreen(style: ClockStyle) {
    let narrow = [CGRect(x: 0, y: 0, width: 800, height: 1280)]
    let layout = ClockLayout(screens: narrow, settings: settings(style: style, usesAMPM: true, size: 0.6))
    #expect(layout.halfSize.width * 2 <= 800 * 0.9 + 1e-9)
    #expect(layout.halfSize.height * 2 <= 1280 * 0.9 + 1e-9)
}

// MARK: Digital time

/// The digital clock's text for a time of day, as drawn.
private func time(_ hour: Int, _ minute: Int, _ second: Int, usesAMPM: Bool) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 28,
                                                  hour: hour, minute: minute, second: second))!
    let time = DigitalFace.Time(date: date, calendar: calendar, usesAMPM: usesAMPM)
    return time.hoursAndMinutes + ":" + time.seconds + time.suffix
}

@Test
func twentyFourHourTimeHasLeadingZeros() {
    #expect(time(9, 41, 7, usesAMPM: false) == "09:41:07")
    #expect(time(0, 5, 0, usesAMPM: false) == "00:05:00")
    #expect(time(21, 41, 7, usesAMPM: false) == "21:41:07")
}

@Test
func twelveHourTimeShowsAMOrPM() {
    #expect(time(9, 41, 7, usesAMPM: true) == "9:41:07 AM")
    #expect(time(21, 41, 7, usesAMPM: true) == "9:41:07 PM")
    #expect(time(0, 5, 0, usesAMPM: true) == "12:05:00 AM")
    #expect(time(12, 0, 59, usesAMPM: true) == "12:00:59 PM")
}
