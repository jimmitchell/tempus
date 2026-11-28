import Foundation

/// Where the clock's center is on the desktop at any moment.
///
/// The path starts over each day at midnight, so every view that starts on
/// the same day, in any process, computes the same path (see `Drift`).
struct ClockMotion {
    let screens: [CGRect]
    let layout: ClockLayout
    private var drift: Drift
    private let calendar: Calendar

    /// - Parameter time: Seconds since 1970 that the path should be ready for.
    init(screens: [CGRect], settings: TempusSettings, time: Double, calendar: Calendar = .autoupdatingCurrent) {
        self.screens = screens
        self.calendar = calendar
        layout = ClockLayout(screens: screens, size: settings.size, speed: settings.speed)
        drift = Self.dailyDrift(screens: screens, layout: layout, time: time, calendar: calendar)
    }

    /// The clock's center at `time` (seconds since 1970), in desktop coordinates.
    mutating func center(at time: Double) -> CGPoint {
        if time < drift.segmentStart - 1 {
            // The system clock went backward. Start the day's path over.
            drift = Self.dailyDrift(screens: screens, layout: layout, time: time, calendar: calendar)
        }
        return drift.position(at: time)
    }

    private static func dailyDrift(screens: [CGRect], layout: ClockLayout, time: Double, calendar: Calendar) -> Drift {
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: time)).timeIntervalSince1970
        return Drift.daily(screens: screens, radius: layout.radius, speed: layout.speed, anchor: midnight)
    }
}

/// Maps real time to the time the clock's path is drawn at, so the preview
/// app can fast-forward the float. The hands always show the real time.
struct Playback: Sendable {
    private(set) var rate: Double = 1
    private var realBase: Double
    private var pathBase: Double

    init(now: Double) {
        realBase = now
        pathBase = now
    }

    func pathTime(at now: Double) -> Double {
        pathBase + (now - realBase) * rate
    }

    mutating func setRate(_ rate: Double, now: Double) {
        pathBase = pathTime(at: now)
        realBase = now
        self.rate = rate
    }
}
