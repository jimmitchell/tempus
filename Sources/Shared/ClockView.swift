import AppKit
import QuartzCore

/// Draws the floating clock on black, paced by its display's refresh rate.
///
/// The screen saver hosts one per display. The preview app uses one in its
/// window and one per display for Play on All Displays.
@MainActor
final class ClockView: NSView {
    /// When true, the clock travels across every display and this view shows
    /// the part that falls on its own screen. When false, the view's bounds
    /// are the whole world, as in the small preview in System Settings.
    let spansDisplays: Bool

    var settings = TempusSettings() {
        didSet { if settings != oldValue { restart() } }
    }

    /// How fast the path plays compared with real time. The preview app uses
    /// this to fast-forward; the hands always show the real time.
    var playbackRate: Double {
        get { playback.rate }
        set { playback.setRate(newValue, now: Date().timeIntervalSince1970) }
    }

    /// The clock's center in desktop coordinates, after the latest frame.
    private(set) var desktopCenter: CGPoint?

    var isAnimating: Bool { displayLink != nil }

    private let calendar = Calendar.autoupdatingCurrent
    private var motion: ClockMotion?
    private var playback = Playback(now: Date().timeIntervalSince1970)
    private var displayLink: CADisplayLink?
    /// The clock's center in this view's coordinates.
    private var center: CGPoint?
    private var angles = ClockFace.Angles(date: Date(), calendar: .autoupdatingCurrent)
    private var drawnRect: CGRect?

    init(frame: NSRect, spansDisplays: Bool) {
        self.spansDisplays = spansDisplays
        super.init(frame: frame)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    required init?(coder: NSCoder) { nil }

    override var isOpaque: Bool { true }

    // MARK: Animation

    func startAnimating() {
        guard displayLink == nil else { return }
        restart()
        let link = displayLink(target: self, selector: #selector(displayLinkFired(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stopAnimating() {
        displayLink?.invalidate()
        displayLink = nil
    }

    /// Recomputes the path from the current displays and settings.
    func restart() {
        let now = Date().timeIntervalSince1970
        motion = ClockMotion(screens: worldScreens(), settings: settings, time: playback.pathTime(at: now))
        center = nil
        drawnRect = nil
        needsDisplay = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // A display link follows the screen of the window it was made for.
        if isAnimating {
            stopAnimating()
            startAnimating()
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if !spansDisplays, motion != nil { restart() }
    }

    @objc private func screensChanged(_ notification: Notification) {
        if spansDisplays, motion != nil { restart() }
    }

    @objc private func displayLinkFired(_ link: CADisplayLink) {
        // Draw for the moment the frame reaches the screen.
        advance(to: Date(timeIntervalSinceNow: link.targetTimestamp - CACurrentMediaTime()))
    }

    /// Moves the clock to where it is at `date` and marks what needs redrawing.
    func advance(to date: Date) {
        guard var motion else { return }
        let position = motion.center(at: playback.pathTime(at: date.timeIntervalSince1970))
        self.motion = motion
        desktopCenter = position

        let origin = viewOrigin()
        let newCenter = CGPoint(x: position.x - origin.x, y: position.y - origin.y)
        angles = ClockFace.Angles(date: date, calendar: calendar)
        center = newCenter

        // Redraw only where the clock was and where it is now.
        if let drawnRect {
            setNeedsDisplay(drawnRect)
        }
        let rect = ClockFace.bounds(center: newCenter, radius: motion.layout.radius)
        if rect.intersects(bounds) {
            setNeedsDisplay(rect)
            drawnRect = rect
        } else {
            drawnRect = nil
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        dirtyRect.fill()
        guard let center, let radius = motion?.layout.radius,
              let ctx = NSGraphicsContext.current?.cgContext,
              ClockFace.bounds(center: center, radius: radius).intersects(dirtyRect) else { return }
        ClockFace.draw(in: ctx, center: center, radius: radius, angles: angles)
    }

    // MARK: Coordinates

    /// The area the clock travels in, in the same coordinates as `viewOrigin()`.
    private func worldScreens() -> [CGRect] {
        if spansDisplays, !NSScreen.screens.isEmpty {
            return NSScreen.screens.map(\.frame)
        }
        return [bounds]
    }

    /// This view's bottom-left corner in desktop coordinates.
    private func viewOrigin() -> CGPoint {
        guard spansDisplays, let window else { return .zero }
        return window.convertToScreen(convert(bounds, to: nil)).origin
    }
}
