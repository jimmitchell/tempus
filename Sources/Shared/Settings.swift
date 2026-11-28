import Foundation

/// User-facing settings, stored in whatever `UserDefaults` the host provides
/// (`ScreenSaverDefaults` in the saver, standard defaults in the preview app).
struct TempusSettings: Equatable, Sendable {
    static let sizeRange: ClosedRange<Double> = 0.15...0.6
    static let speedRange: ClosedRange<Double> = 0.1...1.0

    /// Clock diameter as a fraction of the shortest screen's height.
    var size: Double = 1.0 / 3.0
    /// How fast the clock floats, in clock radii per second, so the float
    /// looks the same at any size.
    var speed: Double = 0.3

    private enum Key {
        static let size = "size"
        static let speed = "speed"
    }

    init() {}

    init(defaults: UserDefaults) {
        if let value = defaults.object(forKey: Key.size) as? Double {
            size = value.clamped(to: Self.sizeRange)
        }
        if let value = defaults.object(forKey: Key.speed) as? Double {
            speed = value.clamped(to: Self.speedRange)
        }
    }

    func save(to defaults: UserDefaults) {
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
