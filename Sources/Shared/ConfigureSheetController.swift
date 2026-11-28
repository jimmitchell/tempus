import AppKit

/// The Options sheet shown from System Settings › Screen Saver, and from
/// Tempus Preview's app menu.
@MainActor
final class ConfigureSheetController: NSObject {
    let window: NSWindow
    private var settings: TempusSettings
    private let onSave: (TempusSettings) -> Void

    private let sizeSlider = NSSlider()
    private let speedSlider = NSSlider()

    init(settings: TempusSettings, onSave: @escaping (TempusSettings) -> Void) {
        self.settings = settings
        self.onSave = onSave
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 180),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        super.init()
        buildContent()
    }

    private func buildContent() {
        configure(sizeSlider, value: settings.size, range: TempusSettings.sizeRange,
                  toolTip: "How large the clock is compared with your shortest screen")
        configure(speedSlider, value: settings.speed, range: TempusSettings.speedRange,
                  toolTip: "How fast the clock floats across your screens")

        // Label, low-end caption, slider, high-end caption. Separate caption
        // columns keep both sliders the same length.
        let grid = NSGridView(views: [
            [label("Clock size:"), caption("Small"), sizeSlider, caption("Large")],
            [label("Speed:"), caption("Slow"), speedSlider, caption("Fast")],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .trailing
        grid.column(at: 3).xPlacement = .leading
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 12

        let version = Bundle(for: Self.self).infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let credit = NSTextField(labelWithString: "Tempus \(version)")
        credit.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        credit.textColor = .tertiaryLabelColor

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel(_:)))
        cancel.keyEquivalent = "\u{1b}"
        let done = NSButton(title: "OK", target: self, action: #selector(save(_:)))
        done.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footer = NSStackView(views: [credit, spacer, cancel, done])
        footer.spacing = 12

        let stack = NSStackView(views: [grid, footer])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 24
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            footer.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40),
            sizeSlider.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            speedSlider.widthAnchor.constraint(equalTo: sizeSlider.widthAnchor),
        ])
        window.contentView = content
    }

    private func configure(_ slider: NSSlider, value: Double, range: ClosedRange<Double>, toolTip: String) {
        slider.minValue = range.lowerBound
        slider.maxValue = range.upperBound
        slider.doubleValue = value
        slider.toolTip = toolTip
    }

    private func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.alignment = .right
        return field
    }

    /// A small caption naming one end of a slider.
    private func caption(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        field.textColor = .secondaryLabelColor
        return field
    }

    @objc private func save(_ sender: Any?) {
        settings.size = sizeSlider.doubleValue
        settings.speed = speedSlider.doubleValue
        onSave(settings)
        close()
    }

    @objc private func cancel(_ sender: Any?) {
        close()
    }

    private func close() {
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            window.close()
        }
    }
}
