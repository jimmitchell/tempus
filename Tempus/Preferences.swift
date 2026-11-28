import Foundation
import ScreenSaver

/// Settings stored with `ScreenSaverDefaults`.
@MainActor
enum Preferences {
    /// Clock diameter as a fraction of the shortest screen's height.
    static let sizeRange: ClosedRange<Double> = 0.15...0.6
    static let defaultSize: Double = 1.0 / 3.0

    /// How fast the clock floats, in clock radii per second.
    static let speedRange: ClosedRange<Double> = 0.1...1.0
    static let defaultSpeed: Double = 0.3

    private static let sizeKey = "SizeFraction"
    private static let speedKey = "Speed"

    private static var defaults: ScreenSaverDefaults? {
        let module = Bundle(for: TempusView.self).bundleIdentifier ?? "org.jimmitchell.tempus"
        return ScreenSaverDefaults(forModuleWithName: module)
    }

    static var size: Double {
        get { value(for: sizeKey, default: defaultSize, in: sizeRange) }
        set { store(newValue, for: sizeKey) }
    }

    static var speed: Double {
        get { value(for: speedKey, default: defaultSpeed, in: speedRange) }
        set { store(newValue, for: speedKey) }
    }

    private static func value(for key: String, default fallback: Double, in range: ClosedRange<Double>) -> Double {
        guard let value = defaults?.object(forKey: key) as? Double else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    private static func store(_ value: Double, for key: String) {
        guard let defaults else { return }
        defaults.set(value, forKey: key)
        defaults.synchronize()
    }
}
