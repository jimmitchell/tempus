import CoreGraphics
import Foundation

/// The clock's face, size and speed for a set of screens.
struct ClockLayout: Equatable {
    enum Face: Equatable {
        case analog(radius: CGFloat)
        case digital(fontSize: CGFloat, weight: DigitalWeight, usesAMPM: Bool)
    }

    var face: Face
    /// Half the clock's width and height. Its center stays at least this far
    /// from any edge with no screen beyond it.
    var halfSize: CGSize
    /// Points per second.
    var speed: CGFloat

    /// - Parameters:
    ///   - settings.size: The analog clock's diameter as a fraction of the
    ///     shortest screen's height. The digital clock is sized in proportion.
    ///   - settings.speed: Analog clock radii per second, so the float looks
    ///     the same at any size, including the small preview in System Settings.
    init(screens: [CGRect], settings: TempusSettings) {
        let shortestWidth = screens.map(\.width).min() ?? 0
        let shortestHeight = screens.map(\.height).min() ?? 0
        let shortestSide = min(shortestWidth, shortestHeight)
        let size = CGFloat(settings.size)

        switch settings.style {
        case .analog:
            // Keep the clock small enough to fit on every screen with room to move.
            let diameter = min(size * shortestHeight, shortestSide * 0.9)
            let radius = max(diameter / 2, 1)
            face = .analog(radius: radius)
            halfSize = CGSize(width: radius, height: radius)
            speed = radius * CGFloat(settings.speed)

        case .digital:
            // Measure at a large size, since text metrics scale linearly.
            let perPoint = DigitalFace.size(fontSize: 100, weight: settings.digitalWeight, usesAMPM: settings.usesAMPM)
            let perPointWidth = perPoint.width / 100
            let perPointHeight = perPoint.height / 100
            var fontSize = DigitalFace.relativeFontSize * size * shortestHeight
            // Keep the clock small enough to fit on every screen with room to move.
            if perPointWidth > 0 { fontSize = min(fontSize, shortestWidth * 0.9 / perPointWidth) }
            if perPointHeight > 0 { fontSize = min(fontSize, shortestHeight * 0.9 / perPointHeight) }
            fontSize = max(fontSize, 1)
            face = .digital(fontSize: fontSize, weight: settings.digitalWeight, usesAMPM: settings.usesAMPM)
            halfSize = CGSize(width: perPointWidth * fontSize / 2, height: perPointHeight * fontSize / 2)
            // The radius an analog clock of the same size would have.
            let radius = fontSize / DigitalFace.relativeFontSize / 2
            speed = radius * CGFloat(settings.speed)
        }
    }

    /// The area the clock covers, with room for line widths and antialiasing.
    func bounds(center: CGPoint) -> CGRect {
        switch face {
        case .analog(let radius):
            AnalogFace.bounds(center: center, radius: radius)
        case .digital(let fontSize, _, _):
            DigitalFace.bounds(center: center, halfSize: halfSize, fontSize: fontSize)
        }
    }

    /// Draws the clock showing `date`.
    func draw(in ctx: CGContext, center: CGPoint, date: Date, calendar: Calendar) {
        switch face {
        case .analog(let radius):
            AnalogFace.draw(in: ctx, center: center, radius: radius,
                            angles: AnalogFace.Angles(date: date, calendar: calendar))
        case .digital(let fontSize, let weight, let usesAMPM):
            DigitalFace.draw(in: ctx, center: center, fontSize: fontSize, weight: weight,
                             time: DigitalFace.Time(date: date, calendar: calendar, usesAMPM: usesAMPM))
        }
    }
}
