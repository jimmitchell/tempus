import CoreGraphics
import Testing

/// Two displays side by side: a tall one and a shorter one sitting 200 points up.
private let tallAndShort: [CGRect] = [
    CGRect(x: 0, y: 0, width: 2560, height: 1440),
    CGRect(x: 2560, y: 200, width: 1920, height: 1080),
]

/// A laptop below and to the right of a big display, so they touch along part of an edge.
private let stacked: [CGRect] = [
    CGRect(x: 0, y: 0, width: 1512, height: 982),
    CGRect(x: -800, y: 982, width: 3008, height: 1692),
]

private let anchor: Double = 1_795_000_000

/// An analog clock 360 points across.
private let square = CGSize(width: 180, height: 180)
/// A digital clock with AM/PM, much wider than it is tall.
private let wide = CGSize(width: 410, height: 52)

/// True when the clock's whole bounding box sits on screen area.
private func boxIsOnScreens(center: CGPoint, halfSize: CGSize, screens: [CGRect]) -> Bool {
    // Sample the box's edges and interior on a grid.
    let steps = 12
    for i in 0...steps {
        for j in 0...steps {
            let p = CGPoint(
                x: center.x - halfSize.width + 2 * halfSize.width * CGFloat(i) / CGFloat(steps),
                y: center.y - halfSize.height + 2 * halfSize.height * CGFloat(j) / CGFloat(steps)
            )
            let onScreen = screens.contains { s in
                p.x >= s.minX - 1e-3 && p.x <= s.maxX + 1e-3 && p.y >= s.minY - 1e-3 && p.y <= s.maxY + 1e-3
            }
            if !onScreen { return false }
        }
    }
    return true
}

@Test(arguments: [(tallAndShort, square), (stacked, square), (tallAndShort, wide), (stacked, wide)])
func clockNeverLeavesTheScreens(screens: [CGRect], halfSize: CGSize) {
    var drift = Drift.daily(screens: screens, halfSize: halfSize, speed: 54, anchor: anchor)
    var t = anchor
    while t < anchor + 86_400 {
        let p = drift.position(at: t)
        #expect(drift.region.allows(p, tolerance: 1e-3), "center left the region at t=\(t - anchor)")
        #expect(boxIsOnScreens(center: p, halfSize: halfSize, screens: screens), "clock fell off screen at t=\(t - anchor)")
        t += 0.37
    }
}

@Test(arguments: [tallAndShort, stacked])
func clockVisitsEveryScreen(screens: [CGRect]) {
    var drift = Drift.daily(screens: screens, halfSize: square, speed: 54, anchor: anchor)
    var visited = Set<Int>()
    var t = anchor
    while t < anchor + 86_400 {
        let p = drift.position(at: t)
        for (i, s) in screens.enumerated() where s.insetBy(dx: 180, dy: 180).contains(p) {
            visited.insert(i)
        }
        t += 1
    }
    #expect(visited == Set(screens.indices))
}

@Test
func instancesAgreeRegardlessOfFrameTiming() {
    // Two views sampling at different rates and starting at different times
    // must still put the clock in the same place.
    var a = Drift.daily(screens: tallAndShort, halfSize: square, speed: 54, anchor: anchor)
    var b = Drift.daily(screens: tallAndShort, halfSize: square, speed: 54, anchor: anchor)
    var t = anchor
    while t < anchor + 3_600 {
        _ = a.position(at: t)
        t += 1.0 / 60.0
    }
    let target = anchor + 3_600.5
    let pa = a.position(at: target)
    let pb = b.position(at: target)
    #expect(abs(pa.x - pb.x) < 1e-6)
    #expect(abs(pa.y - pb.y) < 1e-6)
}

@Test
func eachDayHasItsOwnPath() {
    var today = Drift.daily(screens: tallAndShort, halfSize: square, speed: 54, anchor: anchor)
    var tomorrow = Drift.daily(screens: tallAndShort, halfSize: square, speed: 54, anchor: anchor + 86_400)
    let p1 = today.position(at: anchor + 600)
    let p2 = tomorrow.position(at: anchor + 86_400 + 600)
    #expect(p1 != p2)
}

@Test
func singleScreenBouncesInsideItsEdges() {
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let region = TravelRegion(screens: [screen], halfSize: CGSize(width: 100, height: 100))
    #expect(region.obstacles.isEmpty)
    #expect(region.bounds == CGRect(x: 100, y: 100, width: 1720, height: 880))

    var drift = Drift(region: region, start: CGPoint(x: 960, y: 540), velocity: CGVector(dx: 100, dy: 60), time: 0)
    // Heading right at 100 pt/s from x=960, it reaches x=1820 after 8.6 s,
    // then comes back.
    let p = drift.position(at: 9.6)
    #expect(abs(p.x - 1720) < 1e-9)
}

@Test
func wideClockStaysFartherFromTheSides() {
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let region = TravelRegion(screens: [screen], halfSize: CGSize(width: 400, height: 50))
    #expect(region.bounds == CGRect(x: 400, y: 50, width: 1120, height: 980))
}

@Test
func oversizedClockStaysPut() {
    let screen = CGRect(x: 0, y: 0, width: 300, height: 200)
    var drift = Drift.daily(screens: [screen], halfSize: CGSize(width: 150, height: 150), speed: 50, anchor: anchor)
    #expect(drift.position(at: anchor + 100) == CGPoint(x: 150, y: 100))
}
