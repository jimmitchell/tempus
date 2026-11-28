import CoreGraphics

/// Clock radius and speed for a set of screens.
struct ClockLayout: Equatable {
    var radius: CGFloat
    /// Points per second.
    var speed: CGFloat

    init(screens: [CGRect], size: Double) {
        let shortestHeight = screens.map(\.height).min() ?? 0
        let shortestSide = screens.map { min($0.width, $0.height) }.min() ?? 0
        // Keep the clock small enough to fit on every screen with room to move.
        let diameter = min(CGFloat(size) * shortestHeight, shortestSide * 0.9)
        radius = max(diameter / 2, 1)
        // A slow float: about 0.3 radii per second.
        speed = radius * 0.3
    }
}
