import CoreGraphics
import Foundation

/// Draws the analog clock: 60 ticks, hour and minute hands with short tails,
/// and a thin red second hand over a red center dot.
///
/// Proportions were measured from the reference image and are expressed as
/// fractions of the outer tick radius. The colors are inverted from the
/// reference (light ink on black) so the face sits gently on a dark screen.
enum AnalogFace {
    static let ink = CGColor(srgbRed: 0.93, green: 0.93, blue: 0.93, alpha: 1)
    /// Swiss Red (#E30613), for the second hand and center dot, and the
    /// digital seconds.
    static let accent = CGColor(srgbRed: 227 / 255, green: 6 / 255, blue: 19 / 255, alpha: 1)

    // Ticks
    static let hourTickInner: CGFloat = 0.86
    static let minuteTickInner: CGFloat = 0.952
    static let tickWidth: CGFloat = 0.0095

    // Hands: (length beyond center, tail behind center, width)
    static let hourHand = Hand(length: 0.56, tail: 0.127, width: 0.024)
    static let minuteHand = Hand(length: 0.82, tail: 0.117, width: 0.023)
    static let secondHand = Hand(length: 0.83, tail: 0.10, width: 0.0038)
    static let dotRadius: CGFloat = 0.042

    struct Hand {
        var length: CGFloat
        var tail: CGFloat
        var width: CGFloat
    }

    /// Hand angles in radians, clockwise from 12 o'clock.
    struct Angles: Equatable {
        var hour: CGFloat
        var minute: CGFloat
        var second: CGFloat

        /// Every hand moves continuously, including a smooth second sweep.
        init(date: Date, calendar: Calendar) {
            let c = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
            let seconds = Double(c.second ?? 0) + Double(c.nanosecond ?? 0) / 1_000_000_000
            let minutes = Double(c.minute ?? 0) + seconds / 60
            let hours = Double((c.hour ?? 0) % 12) + minutes / 60
            hour = hours / 12 * 2 * .pi
            minute = minutes / 60 * 2 * .pi
            second = seconds / 60 * 2 * .pi
        }
    }

    /// The area the face covers, with room for line widths and antialiasing.
    static func bounds(center: CGPoint, radius: CGFloat) -> CGRect {
        let r = radius + max(2, radius * 0.02)
        return CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)
    }

    static func draw(in ctx: CGContext, center: CGPoint, radius: CGFloat, angles: Angles) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setLineCap(.butt)
        ctx.setShouldAntialias(true)

        // Ticks
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(max(1, radius * tickWidth))
        for i in 0..<60 {
            let theta = CGFloat(i) / 60 * 2 * .pi
            let inner = i.isMultiple(of: 5) ? hourTickInner : minuteTickInner
            let d = direction(theta)
            ctx.move(to: CGPoint(x: center.x + d.dx * radius * inner, y: center.y + d.dy * radius * inner))
            ctx.addLine(to: CGPoint(x: center.x + d.dx * radius, y: center.y + d.dy * radius))
        }
        ctx.strokePath()

        stroke(hourHand, at: angles.hour, color: ink, in: ctx, center: center, radius: radius, minWidth: 2)
        stroke(minuteHand, at: angles.minute, color: ink, in: ctx, center: center, radius: radius, minWidth: 2)
        stroke(secondHand, at: angles.second, color: accent, in: ctx, center: center, radius: radius, minWidth: 1)

        let r = max(2, radius * dotRadius)
        ctx.setFillColor(accent)
        ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
    }

    private static func stroke(
        _ hand: Hand, at theta: CGFloat, color: CGColor,
        in ctx: CGContext, center: CGPoint, radius: CGFloat, minWidth: CGFloat
    ) {
        let d = direction(theta)
        ctx.setStrokeColor(color)
        ctx.setLineWidth(max(minWidth, radius * hand.width))
        ctx.move(to: CGPoint(x: center.x - d.dx * radius * hand.tail, y: center.y - d.dy * radius * hand.tail))
        ctx.addLine(to: CGPoint(x: center.x + d.dx * radius * hand.length, y: center.y + d.dy * radius * hand.length))
        ctx.strokePath()
    }

    /// Unit vector for an angle measured clockwise from 12, with y pointing up.
    private static func direction(_ theta: CGFloat) -> CGVector {
        CGVector(dx: sin(theta), dy: cos(theta))
    }
}
