import CoreGraphics

// Motion of the clock across the desktop.
//
// Everything here is pure and deterministic: given the same screen layout,
// clock size, speed, and anchor time, every instance computes exactly the same
// path. macOS creates one screensaver view per display, so this is what keeps
// the views in agreement about where the clock is. Each view simulates the
// path on its own and draws whatever part of the clock falls on its screen.

/// The area the clock's center may occupy, in global desktop coordinates.
///
/// The clock's bounding box must always lie on real screen area. That leaves
/// the bounding box of all screens, inset by half the clock's size, minus
/// every "dead" area no screen covers, grown by half the clock's size. The
/// result is a rectilinear region the center bounces around in.
struct TravelRegion: Equatable, Sendable {
    /// Where the center may go if the screens formed one full rectangle.
    let bounds: CGRect
    /// Open rectangles the center must never enter.
    let obstacles: [CGRect]

    /// - Parameter halfSize: Half the clock's width and height.
    init(screens: [CGRect], halfSize: CGSize) {
        let screens = screens.filter { !$0.isEmpty }
        let box = screens.reduce(CGRect.null) { $0.union($1) }
        bounds = box.insetBy(dx: halfSize.width, dy: halfSize.height)

        // Split the bounding box into a grid along every screen edge. Each
        // cell is either fully covered by a screen or fully uncovered.
        let xs = Set(screens.flatMap { [$0.minX, $0.maxX] }).sorted()
        let ys = Set(screens.flatMap { [$0.minY, $0.maxY] }).sorted()
        var blocked: [CGRect] = []
        for i in 0..<max(0, xs.count - 1) {
            for j in 0..<max(0, ys.count - 1) {
                let cell = CGRect(x: xs[i], y: ys[j], width: xs[i + 1] - xs[i], height: ys[j + 1] - ys[j])
                let mid = CGPoint(x: cell.midX, y: cell.midY)
                if !screens.contains(where: { $0.contains(mid) }) {
                    blocked.append(cell.insetBy(dx: -halfSize.width, dy: -halfSize.height))
                }
            }
        }
        obstacles = blocked
    }

    /// Whether the center may sit at `point`.
    func allows(_ point: CGPoint, tolerance: CGFloat = 1e-6) -> Bool {
        guard !bounds.isNull else { return false }
        let outer = bounds.insetBy(dx: -tolerance, dy: -tolerance)
        guard point.x >= outer.minX, point.x <= outer.maxX,
              point.y >= outer.minY, point.y <= outer.maxY else { return false }
        return !obstacles.contains { o in
            point.x > o.minX + tolerance && point.x < o.maxX - tolerance
                && point.y > o.minY + tolerance && point.y < o.maxY - tolerance
        }
    }

    /// The next bounce for a center at `point` moving at `velocity`.
    func nextHit(from point: CGPoint, velocity: CGVector) -> Drift.Hit? {
        guard !bounds.isNull, velocity.dx != 0 || velocity.dy != 0 else { return nil }
        var best: Drift.Hit?

        func consider(_ hit: Drift.Hit) {
            guard let current = best else { best = hit; return }
            if hit.dt < current.dt - Drift.timeEpsilon {
                best = hit
            } else if abs(hit.dt - current.dt) <= Drift.timeEpsilon {
                // Simultaneous hits, such as an inside corner: flip both axes.
                best = current.merged(with: hit)
            }
        }

        // The outer walls.
        if velocity.dx != 0 {
            let face = velocity.dx > 0 ? bounds.maxX : bounds.minX
            consider(Drift.Hit(dt: max(0, (face - point.x) / velocity.dx), faceX: face, faceY: nil))
        }
        if velocity.dy != 0 {
            let face = velocity.dy > 0 ? bounds.maxY : bounds.minY
            consider(Drift.Hit(dt: max(0, (face - point.y) / velocity.dy), faceX: nil, faceY: face))
        }

        // Dead areas, using the slab method for a ray against a rectangle.
        for o in obstacles {
            guard let (enterX, exitX) = Self.slab(point.x, velocity.dx, o.minX, o.maxX),
                  let (enterY, exitY) = Self.slab(point.y, velocity.dy, o.minY, o.maxY) else { continue }
            let enter = max(enterX, enterY)
            let exit = min(exitX, exitY)
            guard exit - enter > Drift.timeEpsilon, exit > Drift.timeEpsilon, enter > -1e-6 else { continue }
            let hitsX = enterX >= enterY - Drift.timeEpsilon
            let hitsY = enterY >= enterX - Drift.timeEpsilon
            consider(Drift.Hit(
                dt: max(0, enter),
                faceX: hitsX ? (velocity.dx > 0 ? o.minX : o.maxX) : nil,
                faceY: hitsY ? (velocity.dy > 0 ? o.minY : o.maxY) : nil
            ))
        }
        return best
    }

    /// The time interval during which a 1D point is strictly inside `lo...hi`.
    private static func slab(_ p: CGFloat, _ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> (Double, Double)? {
        if v == 0 {
            return (p > lo && p < hi) ? (-.infinity, .infinity) : nil
        }
        let t1 = (lo - p) / v
        let t2 = (hi - p) / v
        return (min(t1, t2), max(t1, t2))
    }
}

/// A center point that travels in straight lines and bounces off the edges of
/// a `TravelRegion`.
struct Drift: Sendable {
    /// Two events closer together than this count as simultaneous.
    static let timeEpsilon: Double = 1e-9

    struct Hit: Sendable {
        /// Seconds from the start of the segment until the bounce.
        var dt: Double
        /// The face hit on each axis, or nil when that axis doesn't flip.
        var faceX: CGFloat?
        var faceY: CGFloat?

        func merged(with other: Hit) -> Hit {
            Hit(dt: min(dt, other.dt), faceX: faceX ?? other.faceX, faceY: faceY ?? other.faceY)
        }
    }

    let region: TravelRegion
    /// When the current straight-line segment began.
    private(set) var segmentStart: Double
    private(set) var origin: CGPoint
    private(set) var velocity: CGVector
    private var hit: Hit?

    init(region: TravelRegion, start: CGPoint, velocity: CGVector, time: Double) {
        self.region = region
        self.segmentStart = time
        self.origin = start
        self.velocity = velocity
        self.hit = region.nextHit(from: start, velocity: velocity)
    }

    /// Where the center is at `time`. Times must not go backward; a time
    /// before the current segment returns the segment's start.
    mutating func position(at time: Double) -> CGPoint {
        guard time > segmentStart else { return origin }
        var bounces = 0
        while let hit, time >= segmentStart + hit.dt, bounces < 100_000 {
            bounce(hit)
            bounces += 1
        }
        let dt = time - segmentStart
        return CGPoint(x: origin.x + velocity.dx * dt, y: origin.y + velocity.dy * dt)
    }

    private mutating func bounce(_ hit: Hit) {
        segmentStart += hit.dt
        var p = CGPoint(x: origin.x + velocity.dx * hit.dt, y: origin.y + velocity.dy * hit.dt)
        var v = velocity
        // Snap onto the face so rounding error can never carry the center
        // into a dead area.
        if let face = hit.faceX { p.x = face; v.dx = -v.dx }
        if let face = hit.faceY { p.y = face; v.dy = -v.dy }
        origin = p
        velocity = v
        self.hit = region.nextHit(from: p, velocity: v)
    }
}

extension Drift {
    /// The path for the day that began at `anchor` (seconds since 1970).
    ///
    /// The clock starts in the middle of the primary screen and heads off at
    /// an angle picked from the anchor, so each day has its own path. Every
    /// screensaver instance simulates forward from the same anchor, which is
    /// how they agree without talking to each other.
    static func daily(screens: [CGRect], halfSize: CGSize, speed: CGFloat, anchor: Double) -> Drift {
        let region = TravelRegion(screens: screens, halfSize: halfSize)

        var rng = SplitMix64(seed: UInt64(bitPattern: Int64(anchor.rounded())))
        // Stay between 25° and 65° off the axes: flatter paths look sluggish.
        let degrees = 25 + 40 * rng.nextUnit()
        let quadrant = Double(rng.next() % 4)
        let angle = degrees * .pi / 180 + quadrant * .pi / 2
        let velocity = CGVector(dx: speed * cos(angle), dy: speed * sin(angle))

        let primary = screens.first { $0.origin == .zero } ?? screens.first ?? .zero
        let candidates = [primary] + screens
        let start = candidates
            .map { CGPoint(x: $0.midX, y: $0.midY) }
            .first { region.allows($0) }

        guard let start else {
            // The clock is too big to move. Park it in the middle.
            let box = screens.reduce(CGRect.null) { $0.union($1) }
            return Drift(region: region, start: CGPoint(x: box.midX, y: box.midY), velocity: .zero, time: anchor)
        }
        return Drift(region: region, start: start, velocity: velocity, time: anchor)
    }
}

/// A tiny seeded random generator, so the daily path is the same everywhere.
struct SplitMix64: Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A value in 0..<1.
    mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
