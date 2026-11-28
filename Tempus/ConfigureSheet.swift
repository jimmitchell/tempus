import AppKit

/// The Options sheet in System Settings: a clock size slider.
@MainActor
final class ConfigureSheet: NSObject {
    let window: NSWindow
    private let slider: NSSlider
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 140),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        slider = NSSlider(
            value: Preferences.size,
            minValue: Preferences.sizeRange.lowerBound,
            maxValue: Preferences.sizeRange.upperBound,
            target: nil,
            action: nil
        )
        super.init()

        slider.target = self
        slider.action = #selector(sizeChanged(_:))
        slider.isContinuous = false
        slider.toolTip = "How large the clock is compared with your shortest screen"
        slider.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        let label = NSTextField(labelWithString: "Clock size:")
        let small = NSTextField(labelWithString: "Small")
        let large = NSTextField(labelWithString: "Large")
        for caption in [small, large] {
            caption.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            caption.textColor = .secondaryLabelColor
        }

        let sliderRow = NSStackView(views: [small, slider, large])
        sliderRow.spacing = 8
        let sizeRow = NSStackView(views: [label, sliderRow])
        sizeRow.spacing = 12

        let done = NSButton(title: "Done", target: self, action: #selector(done(_:)))
        done.keyEquivalent = "\r"
        done.bezelStyle = .push
        let buttonRow = NSStackView(views: [NSView(), done])

        let stack = NSStackView(views: [sizeRow, buttonRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 20
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        buttonRow.widthAnchor.constraint(equalTo: sizeRow.widthAnchor).isActive = true

        window.contentView = stack
    }

    @objc private func sizeChanged(_ sender: NSSlider) {
        Preferences.size = sender.doubleValue
        onChange()
    }

    @objc private func done(_ sender: Any?) {
        Preferences.size = slider.doubleValue
        onChange()
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            window.close()
        }
    }
}
