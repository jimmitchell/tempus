import AppKit
import ScreenSaver

/// The screensaver view. macOS creates one per display.
///
/// Each view works in global desktop coordinates: it simulates the same
/// deterministic path (see `Drift`) and draws only the part of the clock that
/// lands on its own screen, so the clock glides from one monitor to the next.
@objc(TempusView)
final class TempusView: ScreenSaverView {
    private static let willStop = Notification.Name("com.apple.screensaver.willstop")

    private let calendar = Calendar.autoupdatingCurrent
    private var drift: Drift?
    private var clockLayout = ClockLayout(screens: [], size: Preferences.defaultSize, speed: Preferences.defaultSpeed)
    /// The bottom-left corner of this view in desktop coordinates.
    private var viewOrigin: CGPoint = .zero
    /// The clock's center in this view's coordinates, set on each frame.
    private var center: CGPoint?
    private var angles = ClockFace.Angles(date: Date(), calendar: .autoupdatingCurrent)
    private var drawnRect: CGRect?
    private var sheet: ConfigureSheet?

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        setUp()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    private func setUp() {
        animationTimeInterval = 1.0 / 60.0
        // Since macOS 14, legacyScreenSaver may keep views alive and animating
        // after the screensaver is dismissed unless they stop themselves.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(screenSaverWillStop(_:)), name: Self.willStop, object: nil
        )
    }

    override var isOpaque: Bool { true }

    // MARK: Animation

    override func startAnimation() {
        super.startAnimation()
        rebuild()
        needsDisplay = true
    }

    @objc private func screenSaverWillStop(_ note: Notification) {
        guard !isPreview else { return }
        stopAnimation()
    }

    /// Reads the screen layout and settings and recomputes the path.
    private func rebuild() {
        let screens = desktopScreens()
        clockLayout = ClockLayout(screens: screens, size: Preferences.size, speed: Preferences.speed)
        let now = Date()
        let anchor = calendar.startOfDay(for: now).timeIntervalSince1970
        drift = Drift.daily(screens: screens, radius: clockLayout.radius, speed: clockLayout.speed, anchor: anchor)
        drawnRect = nil
        center = nil
    }

    /// The screens the clock travels across, in the same coordinates as `viewOrigin`.
    private func desktopScreens() -> [CGRect] {
        if isPreview || NSScreen.screens.isEmpty {
            return [bounds]
        }
        return NSScreen.screens.map(\.frame)
    }

    private func currentViewOrigin() -> CGPoint {
        guard !isPreview, let window else { return .zero }
        return window.convertToScreen(convert(bounds, to: nil)).origin
    }

    override func animateOneFrame() {
        guard var drift else { return }
        let now = Date()
        let time = now.timeIntervalSince1970
        if time < drift.segmentStart - 1 {
            // The system clock went backward. Start the day's path over.
            rebuild()
            guard let rebuilt = self.drift else { return }
            drift = rebuilt
        }

        let position = drift.position(at: time)
        self.drift = drift
        viewOrigin = currentViewOrigin()
        let newCenter = CGPoint(x: position.x - viewOrigin.x, y: position.y - viewOrigin.y)
        angles = ClockFace.Angles(date: now, calendar: calendar)
        center = newCenter

        // Redraw only where the clock was and where it is now.
        if let drawnRect {
            setNeedsDisplay(drawnRect)
        }
        let rect = ClockFace.bounds(center: newCenter, radius: clockLayout.radius)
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
        guard let center, let ctx = NSGraphicsContext.current?.cgContext else { return }
        guard ClockFace.bounds(center: center, radius: clockLayout.radius).intersects(dirtyRect) else { return }
        ClockFace.draw(in: ctx, center: center, radius: clockLayout.radius, angles: angles)
    }

    // MARK: Options

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        let sheet = ConfigureSheet { [weak self] in
            guard let self else { return }
            rebuild()
            needsDisplay = true
        }
        self.sheet = sheet
        return sheet.window
    }
}
