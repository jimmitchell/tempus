import CoreGraphics

/// Clock radius and speed for a set of screens.
struct ClockLayout: Equatable {
    var radius: CGFloat
    /// Points per second.
    var speed: CGFloat

    /// - Parameters:
    ///   - size: Clock diameter as a fraction of the shortest screen's height.
    ///   - speed: Clock radii per second, so the float looks the same at any
    ///     size, including the small preview in System Settings.
    init(screens: [CGRect], size: Double, speed: Double) {
        let shortestHeight = screens.map(\.height).min() ?? 0
        let shortestSide = screens.map { min($0.width, $0.height) }.min() ?? 0
        // Keep the clock small enough to fit on every screen with room to move.
        let diameter = min(CGFloat(size) * shortestHeight, shortestSide * 0.9)
        radius = max(diameter / 2, 1)
        self.speed = radius * CGFloat(speed)
    }
}
