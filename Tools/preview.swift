// Runs Tempus full-screen on every display, the way the screensaver does,
// without changing the system's screensaver setting.
//
//     make preview
//
// Press any key or click to quit. It also quits on its own after 10 minutes.
// Settings come from this tool's own defaults, so it may use the default size
// and speed rather than what you chose in System Settings.

import AppKit
import ScreenSaver

/// Borderless windows can't become key by default, so they'd miss key presses.
final class PreviewWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

guard CommandLine.arguments.count > 1,
      let bundle = Bundle(path: CommandLine.arguments[1]), bundle.load(),
      let saverClass = bundle.principalClass as? ScreenSaverView.Type else {
    FileHandle.standardError.write(Data("usage: tempus-preview path/to/Tempus.saver\n".utf8))
    exit(1)
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)

var windows: [NSWindow] = []
for screen in NSScreen.screens {
    let window = PreviewWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.setFrame(screen.frame, display: false)
    window.level = .screenSaver
    window.backgroundColor = .black
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    window.contentView = saverClass.init(frame: NSRect(origin: .zero, size: screen.frame.size), isPreview: false)
    window.orderFrontRegardless()
    windows.append(window)
    print("Showing on \(screen.localizedName): \(screen.frame)")
}
windows.first?.makeKey()
app.activate(ignoringOtherApps: true)
NSCursor.hide()
for window in windows {
    (window.contentView as? ScreenSaverView)?.startAnimation()
}

NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { _ in
    NSApp.terminate(nil)
    return nil
}
Timer.scheduledTimer(withTimeInterval: 600, repeats: false) { _ in
    MainActor.assumeIsolated { NSApp.terminate(nil) }
}
print("Press any key or click to quit.")
app.run()
