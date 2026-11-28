import Foundation

/// Which clock Tempus draws.
enum ClockStyle: String, CaseIterable, Sendable {
    case analog
    case digital
}

/// User-facing settings, stored in whatever `UserDefaults` the host provides
/// (`ScreenSaverDefaults` in the saver, standard defaults in the preview app).
struct TempusSettings: Equatable, Sendable {
    static let sizeRange: ClosedRange<Double> = 0.15...0.6
    static let speedRange: ClosedRange<Double> = 0.1...1.0

    var style = ClockStyle.analog
    /// Whether the digital clock shows 12-hour time with AM or PM. When
    /// false, it shows 24-hour time.
    var usesAMPM = false
    /// Clock size as a fraction of the shortest screen's height: the analog
    /// clock's diameter, and the digital clock's height in proportion to it.
    var size: Double = 1.0 / 3.0
    /// How fast the clock floats, in analog clock radii per second, so the
    /// float looks the same at any size.
    var speed: Double = 0.3

    private enum Key {
        static let style = "style"
        static let usesAMPM = "usesAMPM"
        static let size = "size"
        static let speed = "speed"
    }

    init() {}

    init(defaults: UserDefaults) {
        if let value = defaults.string(forKey: Key.style), let style = ClockStyle(rawValue: value) {
            self.style = style
        }
        if let value = defaults.object(forKey: Key.usesAMPM) as? Bool {
            usesAMPM = value
        }
        if let value = defaults.object(forKey: Key.size) as? Double {
            size = value.clamped(to: Self.sizeRange)
        }
        if let value = defaults.object(forKey: Key.speed) as? Double {
            speed = value.clamped(to: Self.speedRange)
        }
    }

    func save(to defaults: UserDefaults) {
        defaults.set(style.rawValue, forKey: Key.style)
        defaults.set(usesAMPM, forKey: Key.usesAMPM)
        defaults.set(size, forKey: Key.size)
        defaults.set(speed, forKey: Key.speed)
        defaults.synchronize()
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
