import CoreGraphics
import Testing

private let screens: [CGRect] = [
    CGRect(x: 0, y: 0, width: 2560, height: 1440),
    CGRect(x: 2560, y: 200, width: 1920, height: 1080),
]

@Test
func speedIsMeasuredInRadiiPerSecond() {
    let slow = ClockLayout(screens: screens, size: 1.0 / 3.0, speed: 0.1)
    let fast = ClockLayout(screens: screens, size: 1.0 / 3.0, speed: 1.0)
    #expect(slow.radius == 180)
    #expect(abs(slow.speed - 18) < 1e-9)
    #expect(abs(fast.speed - 180) < 1e-9)
}

@Test
func speedScalesWithClockSize() {
    // The preview in System Settings should float at the same pace, relative
    // to the clock, as the full-size screensaver.
    let preview = ClockLayout(screens: [CGRect(x: 0, y: 0, width: 320, height: 180)], size: 1.0 / 3.0, speed: 0.3)
    let desktop = ClockLayout(screens: screens, size: 1.0 / 3.0, speed: 0.3)
    #expect(abs(preview.speed / preview.radius - desktop.speed / desktop.radius) < 1e-9)
}

@Test
func clockAlwaysFitsOnTheSmallestScreen() {
    let narrow = [CGRect(x: 0, y: 0, width: 800, height: 1280)]
    let layout = ClockLayout(screens: narrow, size: 0.6, speed: 0.3)
    #expect(layout.radius * 2 <= 800 * 0.9)
}
