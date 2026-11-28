import AppKit

/// Tempus Preview: runs the screen saver's clock in an ordinary window.
///
/// Window keys: ⌘1 desktop layout, ⌘2 single screen, ⌘] fast forward,
/// ⌘P play on all displays, ⌘, options, ⌃⌘F full screen.
///
/// Snapshot mode (no window), for checking frames from the command line:
///
///     "Tempus Preview" --snapshot out.png [--time 10:08:36] [--size 1280x720] [--scale 2]
///                      [--style digital [--weight bold] [--ampm]] [--clock-size 0.33]
///                      [--desktop [--after seconds-since-midnight]]
@main
@MainActor
enum PreviewMain {
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.contains("--snapshot") || arguments.contains("--help") {
            exit(Snapshot.run(arguments: arguments))
        }
        let app = NSApplication.shared
        let delegate = PreviewAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}

@MainActor
final class PreviewAppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private enum Mode: Int {
        /// Every display drawn to scale, with the clock crossing between them.
        case desktop = 0
        /// The window is the whole world, like the small preview in System Settings.
        case singleScreen = 1
    }

    /// How much faster the path plays when fast-forwarding.
    private static let fastRate = 20.0

    private var window: NSWindow!
    private var desktopView: DesktopView!
    private var singleView: ClockView!
    private var mode = Mode.desktop
    private var settings = TempusSettings(defaults: .standard)
    private var fastForward = false
    private var titleTimer: Timer?
    private var configureController: ConfigureSheetController?

    // Play on All Displays
    private var showWindows: [NSWindow] = []
    private var showMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        let frame = NSRect(x: 0, y: 0, width: 1280, height: 720)
        desktopView = DesktopView(frame: frame)
        singleView = ClockView(frame: frame, spansDisplays: false)
        for view in [desktopView!, singleView!] as [NSView] {
            view.autoresizingMask = [.width, .height]
        }
        desktopView.settings = settings
        singleView.settings = settings

        window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Tempus Preview"
        window.collectionBehavior = [.fullScreenPrimary]
        window.center()
        show(.desktop)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()

        titleTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateTitle() }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func show(_ mode: Mode) {
        self.mode = mode
        desktopView.stopAnimating()
        singleView.stopAnimating()
        switch mode {
        case .desktop:
            desktopView.frame = window.contentLayoutRect
            window.contentView = desktopView
            desktopView.startAnimating()
        case .singleScreen:
            singleView.frame = window.contentLayoutRect
            window.contentView = singleView
            singleView.startAnimating()
        }
        applyRate()
        updateTitle()
    }

    /// Show which display the clock is on, which helps when checking crossings.
    private func updateTitle() {
        var parts: [String] = []
        if mode == .desktop, let center = desktopView.desktopCenter,
           let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
            parts.append("on \(screen.localizedName)")
        }
        if mode == .singleScreen { parts.append("single screen") }
        if fastForward { parts.append("\(Int(Self.fastRate))× speed") }
        window.title = parts.isEmpty ? "Tempus Preview" : "Tempus Preview — " + parts.joined(separator: " · ")
    }

    private func applyRate() {
        let rate = fastForward ? Self.fastRate : 1
        desktopView.playbackRate = rate
        singleView.playbackRate = rate
    }

    // MARK: Menu

    private func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Options…", action: #selector(showOptions(_:)), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Tempus Preview", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        let modes: [(String, Mode)] = [("Desktop Layout", .desktop), ("Single Screen", .singleScreen)]
        for (title, mode) in modes {
            let item = viewMenu.addItem(withTitle: title, action: #selector(chooseMode(_:)), keyEquivalent: "\(mode.rawValue + 1)")
            item.tag = mode.rawValue
            item.target = self
        }
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: "Fast Forward", action: #selector(toggleFastForward(_:)), keyEquivalent: "]").target = self
        viewMenu.addItem(withTitle: "Play on All Displays", action: #selector(playOnAllDisplays(_:)), keyEquivalent: "p").target = self
        viewMenu.addItem(.separator())
        let fullScreen = viewMenu.addItem(withTitle: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        NSApp.mainMenu = main
    }

    @objc private func chooseMode(_ sender: NSMenuItem) {
        show(Mode(rawValue: sender.tag) ?? .desktop)
    }

    @objc private func toggleFastForward(_ sender: Any?) {
        fastForward.toggle()
        applyRate()
        updateTitle()
    }

    @objc private func showOptions(_ sender: Any?) {
        guard window.attachedSheet == nil else { return }
        let controller = ConfigureSheetController(settings: settings) { [weak self] settings in
            guard let self else { return }
            self.settings = settings
            settings.save(to: .standard)
            self.desktopView.settings = settings
            self.singleView.settings = settings
        }
        configureController = controller
        window.beginSheet(controller.window)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(chooseMode(_:)) {
            item.state = item.tag == mode.rawValue ? .on : .off
        }
        if item.action == #selector(toggleFastForward(_:)) {
            item.state = fastForward ? .on : .off
        }
        return showWindows.isEmpty
    }

    // MARK: Play on All Displays

    /// Runs the clock full screen on every display, the way the screen saver
    /// does. Any key or click ends it.
    @objc private func playOnAllDisplays(_ sender: Any?) {
        guard showWindows.isEmpty else { return }
        for screen in NSScreen.screens {
            let showWindow = ShowWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            showWindow.setFrame(screen.frame, display: false)
            showWindow.isReleasedWhenClosed = false
            showWindow.level = .screenSaver
            showWindow.backgroundColor = .black
            showWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let view = ClockView(frame: NSRect(origin: .zero, size: screen.frame.size), spansDisplays: true)
            view.settings = settings
            showWindow.contentView = view
            showWindow.orderFrontRegardless()
            view.startAnimating()
            view.playbackRate = fastForward ? Self.fastRate : 1
            showWindows.append(showWindow)
        }
        showWindows.first?.makeKey()
        NSCursor.hide()
        showMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.endShow() }
            return nil
        }
    }

    private func endShow() {
        if let showMonitor { NSEvent.removeMonitor(showMonitor) }
        showMonitor = nil
        for showWindow in showWindows {
            (showWindow.contentView as? ClockView)?.stopAnimating()
            showWindow.close()
        }
        showWindows.removeAll()
        NSCursor.unhide()
        window.makeKeyAndOrderFront(nil)
    }
}

/// Borderless windows can't become key by default, so they'd miss key presses.
private final class ShowWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
