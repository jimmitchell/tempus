import CoreGraphics
import CoreText
import Foundation

/// Draws the digital clock: the time in Helvetica Light, Regular or Bold, in
/// the analog clock's light ink, with the seconds in its accent color.
///
/// The clock's box fits the widest time it can show, so its size never
/// changes and every display computes the same path for it.
enum DigitalFace {
    /// Font size as a fraction of the diameter the analog clock has at the
    /// same size setting.
    static let relativeFontSize: CGFloat = 0.4

    /// The time split into the parts drawn in different colors.
    struct Time: Equatable {
        /// "9:41" or "21:41".
        var hoursAndMinutes: String
        /// "07"
        var seconds: String
        /// " AM", " PM", or "" for 24-hour time.
        var suffix: String

        init(date: Date, calendar: Calendar, usesAMPM: Bool) {
            let c = calendar.dateComponents([.hour, .minute, .second], from: date)
            let hour = c.hour ?? 0
            let minute = String(format: "%02d", c.minute ?? 0)
            seconds = String(format: "%02d", c.second ?? 0)
            if usesAMPM {
                let twelve = hour % 12 == 0 ? 12 : hour % 12
                hoursAndMinutes = "\(twelve):\(minute)"
                suffix = hour < 12 ? " AM" : " PM"
            } else {
                hoursAndMinutes = String(format: "%02d:", hour) + minute
                suffix = ""
            }
        }
    }

    /// The clock's width and height at `fontSize`: wide enough for the
    /// widest time, and as tall as the digits.
    static func size(fontSize: CGFloat, weight: DigitalWeight, usesAMPM: Bool) -> CGSize {
        let font = font(weight, size: fontSize)
        // Helvetica's digits all have the same width, so any digits will do.
        let widest = usesAMPM ? ["00:00:00 AM", "00:00:00 PM"] : ["00:00:00"]
        let width = widest.map { width(of: $0, font: font) }.max() ?? 0
        return CGSize(width: width, height: CTFontGetCapHeight(font))
    }

    /// The area the clock covers, with room for overshoot and antialiasing.
    static func bounds(center: CGPoint, halfSize: CGSize, fontSize: CGFloat) -> CGRect {
        let pad = max(2, fontSize * 0.05)
        return CGRect(x: center.x - halfSize.width - pad, y: center.y - halfSize.height - pad,
                      width: 2 * (halfSize.width + pad), height: 2 * (halfSize.height + pad))
    }

    static func draw(in ctx: CGContext, center: CGPoint, fontSize: CGFloat, weight: DigitalWeight, time: Time) {
        let font = font(weight, size: fontSize)
        let ink = AnalogFace.ink
        let accent = AnalogFace.accent
        let pieces = time.hoursAndMinutes.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        var runs: [(text: String, color: CGColor, isColon: Bool)] = []
        for (i, piece) in pieces.enumerated() {
            if i > 0 { runs.append((":", ink, true)) }
            runs.append((piece, ink, false))
        }
        runs.append((":", ink, true))
        runs.append((time.seconds, accent, false))
        if !time.suffix.isEmpty { runs.append((time.suffix, ink, false)) }

        let lines = runs.map { (line: line($0.text, font: font, color: $0.color), isColon: $0.isColon) }
        let totalWidth = lines.reduce(0) { $0 + CGFloat(CTLineGetTypographicBounds($1.line, nil, nil, nil)) }

        // Helvetica's colon sits low, near the x-height. Raise it so its dots
        // are centered on the digits.
        let capHeight = CTFontGetCapHeight(font)
        let colonLift = capHeight / 2 - colonMidY(font: font)

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setShouldAntialias(true)
        ctx.textMatrix = .identity
        var x = center.x - totalWidth / 2
        let baseline = center.y - capHeight / 2
        for (line, isColon) in lines {
            ctx.textPosition = CGPoint(x: x, y: baseline + (isColon ? colonLift : 0))
            CTLineDraw(line, ctx)
            x += CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        }
    }

    // MARK: Text

    private static func font(_ weight: DigitalWeight, size: CGFloat) -> CTFont {
        CTFontCreateWithName(weight.fontName as CFString, size, nil)
    }

    private static func line(_ text: String, font: CTFont, color: CGColor) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            // No kerning, so the time keeps the same width from second to second.
            NSAttributedString.Key(kCTKernAttributeName as String): 0,
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }

    private static func width(of text: String, font: CTFont) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(line(text, font: font, color: AnalogFace.ink), nil, nil, nil))
    }

    /// The vertical middle of the colon's dots, above the baseline.
    private static func colonMidY(font: CTFont) -> CGFloat {
        var character: UniChar = 0x3A // ":"
        var glyph: CGGlyph = 0
        guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1) else { return 0 }
        let rect = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
        return rect.midY
    }
}
