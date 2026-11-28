import AppKit
import UniformTypeIdentifiers

/// Renders one frame to a PNG without opening a window.
@MainActor
enum Snapshot {
    static let usage = """
        usage: "Tempus Preview" --snapshot out.png [--time HH:MM[:SS]] [--size WxH] [--scale n]
                                [--style analog|digital] [--weight light|regular|bold] [--ampm]
                                [--clock-size fraction] [--speed radii-per-second]
                                [--desktop [--after seconds-since-midnight]]
        """

    static func run(arguments: [String]) -> Int32 {
        func value(_ flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        guard let path = value("--snapshot") else {
            print(usage)
            return 1
        }

        let calendar = Calendar.current
        let now = Date()
        var date = now
        if let time = value("--time") {
            let parts = time.split(separator: ":").compactMap { Int($0) }
            guard (2...3).contains(parts.count),
                  let parsed = calendar.date(bySettingHour: parts[0], minute: parts[1],
                                             second: parts.count == 3 ? parts[2] : 0, of: now) else {
                print("--time must look like 10:08 or 10:08:36")
                return 1
            }
            date = parsed
        }

        var size = CGSize(width: 1280, height: 720)
        if let text = value("--size") {
            let parts = text.lowercased().split(separator: "x").compactMap { Double($0) }
            guard parts.count == 2, parts[0] > 0, parts[1] > 0 else {
                print("--size must look like 1280x720")
                return 1
            }
            size = CGSize(width: parts[0], height: parts[1])
        }
        let scale = max(1, Double(value("--scale") ?? "1") ?? 1)

        var settings = TempusSettings()
        if let text = value("--style") {
            guard let style = ClockStyle(rawValue: text) else {
                print("--style must be analog or digital")
                return 1
            }
            settings.style = style
        }
        if let text = value("--weight") {
            guard let weight = DigitalWeight(rawValue: text) else {
                print("--weight must be light, regular or bold")
                return 1
            }
            settings.digitalWeight = weight
        }
        settings.usesAMPM = arguments.contains("--ampm")
        if let text = value("--clock-size"), let fraction = Double(text) { settings.size = fraction }
        if let text = value("--speed"), let speed = Double(text) { settings.speed = speed }

        let width = Int((size.width * scale).rounded())
        let height = Int((size.height * scale).rounded())
        guard let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return 1 }
        ctx.scaleBy(x: scale, y: scale)
        let bounds = CGRect(origin: .zero, size: size)

        if arguments.contains("--desktop") {
            // This Mac's display arrangement, with the clock where today's
            // path puts it the given number of seconds after midnight.
            let screens = NSScreen.screens.map(\.frame)
            guard !screens.isEmpty else {
                print("No displays found")
                return 1
            }
            let after = Double(value("--after") ?? "0") ?? 0
            let time = calendar.startOfDay(for: now).timeIntervalSince1970 + after
            var motion = ClockMotion(screens: screens, settings: settings, time: time, calendar: calendar)
            let center = motion.center(at: time)
            DesktopView.render(in: ctx, bounds: bounds, screens: screens, center: center,
                               layout: motion.layout, date: date, calendar: calendar)
            let half = motion.layout.halfSize
            print(String(format: "Clock center: (%.1f, %.1f), size %.1f×%.1f",
                         center.x, center.y, 2 * half.width, 2 * half.height))
        } else {
            ctx.setFillColor(.black)
            ctx.fill(bounds)
            let layout = ClockLayout(screens: [bounds], settings: settings)
            layout.draw(in: ctx, center: CGPoint(x: bounds.midX, y: bounds.midY), date: date, calendar: calendar)
        }

        guard let image = ctx.makeImage(),
              let destination = CGImageDestinationCreateWithURL(
                  URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil) else { return 1 }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            print("Couldn't write \(path)")
            return 1
        }
        print("Wrote \(path) (\(width)×\(height))")
        return 0
    }
}
