import AppKit

/// The Options sheet shown from System Settings › Screen Saver, and from
/// Tempus Preview's app menu.
@MainActor
final class ConfigureSheetController: NSObject {
    let window: NSWindow
    private var settings: TempusSettings
    private let onSave: (TempusSettings) -> Void

    private let stylePopUp = NSPopUpButton()
    private let weightLabel = NSTextField(labelWithString: "Weight:")
    private let weightPopUp = NSPopUpButton()
    private let ampmCheckbox = NSButton(checkboxWithTitle: "Use AM/PM", target: nil, action: nil)
    private let sizeSlider = NSSlider()
    private let speedSlider = NSSlider()
    private let updateButton = NSButton(title: "", target: nil, action: nil)
    private var update: UpdateChecker.Release?
    private let currentVersion = Bundle(for: ConfigureSheetController.self)
        .infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    init(settings: TempusSettings, onSave: @escaping (TempusSettings) -> Void) {
        self.settings = settings
        self.onSave = onSave
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 250),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        super.init()
        buildContent()
        checkForUpdate()
    }

    private func buildContent() {
        for style in ClockStyle.allCases {
            stylePopUp.addItem(withTitle: Self.title(for: style))
            stylePopUp.lastItem?.representedObject = style.rawValue
        }
        stylePopUp.selectItem(at: ClockStyle.allCases.firstIndex(of: settings.style) ?? 0)
        stylePopUp.target = self
        stylePopUp.action = #selector(styleChanged(_:))
        stylePopUp.toolTip = "Show an analog clock with hands, or a digital clock"

        for weight in DigitalWeight.allCases {
            weightPopUp.addItem(withTitle: Self.title(for: weight))
            weightPopUp.lastItem?.representedObject = weight.rawValue
        }
        weightPopUp.selectItem(at: DigitalWeight.allCases.firstIndex(of: settings.digitalWeight) ?? 0)
        weightPopUp.toolTip = "How heavy the digital clock's Helvetica digits are"
        weightLabel.alignment = .right

        ampmCheckbox.state = settings.usesAMPM ? .on : .off
        ampmCheckbox.toolTip = "Show 12-hour time with AM or PM. When off, the digital clock shows 24-hour time"
        updateDigitalOptions()

        configure(sizeSlider, value: settings.size, range: TempusSettings.sizeRange,
                  toolTip: "How large the clock is compared with your shortest screen")
        configure(speedSlider, value: settings.speed, range: TempusSettings.speedRange,
                  toolTip: "How fast the clock floats across your screens")

        // Label, low-end caption, slider, high-end caption. Separate caption
        // columns keep both sliders the same length.
        let grid = NSGridView(views: [
            [label("Style:"), stylePopUp, NSGridCell.emptyContentView, NSGridCell.emptyContentView],
            [weightLabel, weightPopUp, NSGridCell.emptyContentView, NSGridCell.emptyContentView],
            [NSGridCell.emptyContentView, ampmCheckbox, NSGridCell.emptyContentView, NSGridCell.emptyContentView],
            [label("Clock size:"), caption("Small"), sizeSlider, caption("Large")],
            [label("Speed:"), caption("Slow"), speedSlider, caption("Fast")],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .trailing
        grid.column(at: 3).xPlacement = .leading
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 12
        // The menus and checkbox span the slider columns, starting at the
        // left edge of the captions.
        for row in 0...2 {
            grid.mergeCells(inHorizontalRange: NSRange(location: 1, length: 3), verticalRange: NSRange(location: row, length: 1))
            grid.cell(atColumnIndex: 1, rowIndex: row).xPlacement = .leading
        }
        // Set the style choices apart from the sliders.
        grid.row(at: 2).bottomPadding = 8

        let credit = NSTextField(labelWithString: "Tempus \(currentVersion)")
        credit.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        credit.textColor = .tertiaryLabelColor

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel(_:)))
        cancel.keyEquivalent = "\u{1b}"
        let done = NSButton(title: "OK", target: self, action: #selector(save(_:)))
        done.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // A link, shown only when a newer version is out.
        updateButton.isBordered = false
        updateButton.target = self
        updateButton.action = #selector(openUpdate(_:))
        updateButton.isHidden = true

        let footer = NSStackView(views: [credit, updateButton, spacer, cancel, done])
        footer.spacing = 12
        footer.setCustomSpacing(8, after: credit)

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

    private static func title(for style: ClockStyle) -> String {
        switch style {
        case .analog: "Analog"
        case .digital: "Digital"
        }
    }

    private static func title(for weight: DigitalWeight) -> String {
        switch weight {
        case .light: "Light"
        case .regular: "Regular"
        case .bold: "Bold"
        }
    }

    private var selectedStyle: ClockStyle {
        (stylePopUp.selectedItem?.representedObject as? String).flatMap(ClockStyle.init(rawValue:)) ?? .analog
    }

    private var selectedWeight: DigitalWeight {
        (weightPopUp.selectedItem?.representedObject as? String).flatMap(DigitalWeight.init(rawValue:)) ?? .light
    }

    /// Weight and AM/PM apply only to the digital clock.
    private func updateDigitalOptions() {
        let isDigital = selectedStyle == .digital
        weightPopUp.isEnabled = isDigital
        weightLabel.textColor = isDigital ? .labelColor : .disabledControlTextColor
        ampmCheckbox.isEnabled = isDigital
    }

    @objc private func styleChanged(_ sender: Any?) {
        updateDigitalOptions()
    }

    // MARK: Updates

    private func checkForUpdate() {
        let currentVersion = currentVersion
        Task { [weak self] in
            guard let release = await UpdateChecker.newerRelease(than: currentVersion) else { return }
            self?.show(release)
        }
    }

    /// Offers `release` with a button that opens its download page.
    func show(_ release: UpdateChecker.Release) {
        update = release
        updateButton.attributedTitle = NSAttributedString(string: "Version \(release.version) is available", attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.linkColor,
        ])
        updateButton.toolTip = "Open the download page for Tempus \(release.version)"
        updateButton.setAccessibilityLabel("Tempus \(release.version) is available. Open the download page")
        updateButton.isHidden = false
    }

    @objc private func openUpdate(_ sender: Any?) {
        guard let url = update?.pageURL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func save(_ sender: Any?) {
        settings.style = selectedStyle
        settings.usesAMPM = ampmCheckbox.state == .on
        settings.digitalWeight = selectedWeight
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
