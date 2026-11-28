import AppKit
import QuartzCore

/// Tempus Preview's main view: every display drawn to scale, with the clock
/// floating across them as the screen saver moves it.
@MainActor
final class DesktopView: NSView {
    var settings = TempusSettings() {
        didSet { if settings != oldValue { restart() } }
    }

    var playbackRate: Double {
        get { playback.rate }
        set { playback.setRate(newValue, now: Date().timeIntervalSince1970) }
    }

    /// The clock's center in desktop coordinates, after the latest frame.
    private(set) var desktopCenter: CGPoint?

    private let calendar = Calendar.autoupdatingCurrent
    private var motion: ClockMotion?
    private var playback = Playback(now: Date().timeIntervalSince1970)
    private var displayLink: CADisplayLink?
    private var angles = ClockFace.Angles(date: Date(), calendar: .autoupdatingCurrent)

    override init(frame: NSRect) {
        super.init(frame: frame)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    required init?(coder: NSCoder) { nil }

    override var isOpaque: Bool { true }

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

    func restart() {
        let screens = NSScreen.screens.map(\.frame)
        guard !screens.isEmpty else { return }
        motion = ClockMotion(screens: screens, settings: settings, time: playback.pathTime(at: Date().timeIntervalSince1970))
        needsDisplay = true
    }

    @objc private func screensChanged(_ notification: Notification) {
        restart()
    }

    @objc private func displayLinkFired(_ link: CADisplayLink) {
        guard var motion else { return }
        let date = Date(timeIntervalSinceNow: link.targetTimestamp - CACurrentMediaTime())
        desktopCenter = motion.center(at: playback.pathTime(at: date.timeIntervalSince1970))
        self.motion = motion
        angles = ClockFace.Angles(date: date, calendar: calendar)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        Self.render(in: ctx, bounds: bounds, screens: motion?.screens ?? [], center: desktopCenter,
                    radius: motion?.layout.radius ?? 0, angles: angles)
    }

    /// Draws `screens` (in desktop coordinates) scaled to fit `bounds`, with
    /// the clock among them. Areas no screen covers are gray.
    static func render(in ctx: CGContext, bounds: CGRect, screens: [CGRect], center: CGPoint?,
                       radius: CGFloat, angles: ClockFace.Angles) {
        ctx.setFillColor(CGColor(gray: 0.16, alpha: 1))
        ctx.fill(bounds)
        let box = screens.reduce(CGRect.null) { $0.union($1) }
        guard !box.isNull, box.width > 0, box.height > 0 else { return }

        let margin: CGFloat = 24
        let scale = min((bounds.width - 2 * margin) / box.width, (bounds.height - 2 * margin) / box.height)
        guard scale > 0 else { return }

        ctx.saveGState()
        ctx.translateBy(x: bounds.midX - box.midX * scale, y: bounds.midY - box.midY * scale)
        ctx.scaleBy(x: scale, y: scale)

        ctx.setFillColor(.black)
        ctx.fill(screens)

        if let center {
            ctx.saveGState()
            ctx.clip(to: screens)
            ClockFace.draw(in: ctx, center: center, radius: radius, angles: angles)
            ctx.restoreGState()
        }

        // Outline each display so the edges where they meet are visible.
        ctx.setStrokeColor(CGColor(gray: 0.4, alpha: 1))
        ctx.setLineWidth(1 / scale)
        for screen in screens {
            ctx.stroke(screen.insetBy(dx: 0.5 / scale, dy: 0.5 / scale))
        }
        ctx.restoreGState()
    }
}
