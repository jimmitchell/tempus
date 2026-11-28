import AppKit

/// The Options sheet in System Settings: clock size and speed sliders.
@MainActor
final class ConfigureSheet: NSObject {
    let window: NSWindow
    private let sizeSlider: NSSlider
    private let speedSlider: NSSlider
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 170),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        sizeSlider = Self.slider(value: Preferences.size, range: Preferences.sizeRange)
        speedSlider = Self.slider(value: Preferences.speed, range: Preferences.speedRange)
        super.init()

        for slider in [sizeSlider, speedSlider] {
            slider.target = self
            slider.action = #selector(slidersChanged(_:))
        }
        sizeSlider.toolTip = "How large the clock is compared with your shortest screen"
        speedSlider.toolTip = "How fast the clock floats across your screens"

        // Label, low-end caption, slider, high-end caption. Separate caption
        // columns keep both sliders the same length.
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "Clock size:"), Self.caption("Small"), sizeSlider, Self.caption("Large")],
            [NSTextField(labelWithString: "Speed:"), Self.caption("Slow"), speedSlider, Self.caption("Fast")],
        ])
        grid.rowSpacing = 12
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 0).trailingPadding = 4
        grid.column(at: 1).xPlacement = .trailing
        grid.column(at: 3).xPlacement = .leading
        grid.rowAlignment = .firstBaseline

        let done = NSButton(title: "Done", target: self, action: #selector(done(_:)))
        done.keyEquivalent = "\r"
        done.bezelStyle = .push
        let buttonRow = NSStackView(views: [NSView(), done])

        let stack = NSStackView(views: [grid, buttonRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 20
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        buttonRow.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true

        window.contentView = stack
    }

    private static func slider(value: Double, range: ClosedRange<Double>) -> NSSlider {
        let slider = NSSlider(value: value, minValue: range.lowerBound, maxValue: range.upperBound, target: nil, action: nil)
        slider.isContinuous = false
        slider.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true
        return slider
    }

    /// A small caption naming one end of a slider.
    private static func caption(_ text: String) -> NSTextField {
        let caption = NSTextField(labelWithString: text)
        caption.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        caption.textColor = .secondaryLabelColor
        return caption
    }

    private func save() {
        Preferences.size = sizeSlider.doubleValue
        Preferences.speed = speedSlider.doubleValue
        onChange()
    }

    @objc private func slidersChanged(_ sender: NSSlider) {
        save()
    }

    @objc private func done(_ sender: Any?) {
        save()
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            window.close()
        }
    }
}
