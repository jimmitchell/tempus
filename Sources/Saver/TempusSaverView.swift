import AppKit
import ScreenSaver

/// The screen saver's principal class. macOS creates one per display. Each
/// hosts a `ClockView` that shows the part of the floating clock on its own
/// screen, and works around known problems in macOS's `legacyScreenSaver` host:
///
/// - `stopAnimation()` is often not called when the screen saver is dismissed,
///   so we also listen for the system's "will stop" notification.
/// - Old view instances are never torn down; each new session creates more.
///   When a new instance starts on a display, older ones on that display stop.
@objc(TempusSaverView)
final class TempusSaverView: ScreenSaverView {
    private let clockView: ClockView
    private let defaults: UserDefaults
    private var configureController: ConfigureSheetController?

    private static var liveViews: [WeakSaverView] = []

    override init?(frame: NSRect, isPreview: Bool) {
        let moduleName = Bundle(for: TempusSaverView.self).bundleIdentifier ?? "org.jimmitchell.Tempus"
        defaults = ScreenSaverDefaults(forModuleWithName: moduleName) ?? .standard
        // The small preview in System Settings is a world of its own.
        clockView = ClockView(frame: NSRect(origin: .zero, size: frame.size), spansDisplays: !isPreview)
        super.init(frame: frame, isPreview: isPreview)

        animationTimeInterval = 1.0 / 30 // unused: the clock view has its own display link
        clockView.autoresizingMask = [.width, .height]
        addSubview(clockView)
        applySettings()

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(systemScreenSaverWillStop(_:)),
            name: NSNotification.Name("com.apple.screensaver.willstop"),
            object: nil
        )
        Self.liveViews.removeAll { $0.view == nil }
        Self.liveViews.append(WeakSaverView(self))
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    // MARK: Lifecycle

    override func startAnimation() {
        super.startAnimation()
        applySettings()
        retireOlderInstances()
        clockView.startAnimating()
    }

    override func stopAnimation() {
        super.stopAnimation()
        clockView.stopAnimating()
    }

    override func animateOneFrame() {
        // Drawing is driven by the clock view's display link.
    }

    override func draw(_ rect: NSRect) {
        NSColor.black.setFill()
        rect.fill()
    }

    @objc private func systemScreenSaverWillStop(_ notification: Notification) {
        guard !isPreview else { return }
        clockView.stopAnimating()
    }

    private func retireOlderInstances() {
        guard !isPreview else { return }
        let screen = window?.screen
        for box in Self.liveViews {
            guard let other = box.view, other !== self, !other.isPreview else { continue }
            if other.window == nil || other.window?.screen == screen {
                other.clockView.stopAnimating()
            }
        }
    }

    private func applySettings() {
        clockView.settings = TempusSettings(defaults: defaults)
    }

    // MARK: Options

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        let controller = ConfigureSheetController(settings: TempusSettings(defaults: defaults)) { [weak self] settings in
            guard let self else { return }
            settings.save(to: self.defaults)
            self.applySettings()
        }
        configureController = controller
        return controller.window
    }
}

private struct WeakSaverView {
    weak var view: TempusSaverView?
    init(_ view: TempusSaverView) { self.view = view }
}
