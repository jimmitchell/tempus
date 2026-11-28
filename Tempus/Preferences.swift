import Foundation
import ScreenSaver

/// Settings stored with `ScreenSaverDefaults`.
@MainActor
enum Preferences {
    /// Clock diameter as a fraction of the shortest screen's height.
    static let sizeRange: ClosedRange<Double> = 0.15...0.6
    static let defaultSize: Double = 1.0 / 3.0

    private static let sizeKey = "SizeFraction"

    private static var defaults: ScreenSaverDefaults? {
        let module = Bundle(for: TempusView.self).bundleIdentifier ?? "org.jimmitchell.tempus"
        return ScreenSaverDefaults(forModuleWithName: module)
    }

    static var size: Double {
        get {
            guard let value = defaults?.object(forKey: sizeKey) as? Double else { return defaultSize }
            return min(max(value, sizeRange.lowerBound), sizeRange.upperBound)
        }
        set {
            guard let defaults else { return }
            defaults.set(newValue, forKey: sizeKey)
            defaults.synchronize()
        }
    }
}
