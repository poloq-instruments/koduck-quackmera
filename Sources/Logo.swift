import AppKit

/// The logo in the coordinates of logo/koduck.svg.
enum Logo {
    static let frame = NSRect(x: 162.2, y: 163.7, width: 1108.7, height: 812.6)
    static let eye = NSRect(x: 579.11, y: 348.40, width: 92.76, height: 92.76)
    static let duckPath = "M857.06 976.30C836.16 976.30 802.55 956.36 808.00 921.49C818.32 856.22 882.59 803.88 923.84 755.38C954.41 719.43 982.10 680.84 1002.52 638.15C1057.80 522.61 1053.81 387.64 981.44 280.31C932.00 206.98 852.78 153.99 764.01 144.41C626.12 129.52 503.01 217.20 454.19 343.76C448.56 358.34 444.11 373.35 440.46 388.55C434.21 414.63 430.27 439.41 411.20 459.76C381.66 491.24 336.30 497.69 295.31 492.79C281.16 491.09 266.27 486.08 251.97 488.54C213.78 495.11 220.49 539.34 234.84 564.30C268.54 622.85 352.10 646.73 414.56 654.02C445.82 657.67 477.24 657.52 508.64 658.19C524.91 658.54 541.16 658.96 557.42 659.36C570.63 659.67 584.48 658.81 597.34 662.40C608.78 665.61 620.23 673.23 626.69 683.36C655.07 727.79 594.74 795.23 565.72 825.92C545.35 847.46 524.04 868.03 504.76 890.57C481.57 917.68 461.69 946.51 442.18 976.30L442.18 979.30L857.06 979.30Z"
    static let letters: [(x: CGFloat, y: CGFloat, path: String)] = [
        (1106.613, 223.700, "M0 0H30V40L63.5 0H109L60 49L111 100H71.5L30 59V100H0Z"),
        (1106.188, 345.220, "M0.00 50.00C0.00 9.83 12.32 -1.50 56.00 -1.50C99.68 -1.50 112.00 9.83 112.00 50.00C112.00 90.17 99.68 101.50 56.00 101.50C12.32 101.50 0.00 90.17 0.00 50.00ZM30.00 50.00C30.00 29.72 35.72 24.00 56.00 24.00C76.28 24.00 82.00 29.72 82.00 50.00C82.00 70.28 76.28 76.00 56.00 76.00C35.72 76.00 30.00 70.28 30.00 50.00Z"),
        (1108.313, 466.740, "M0 0H58C94 0 107 13 107 50C107 87 94 100 58 100H0ZM30 25H56C71.5 25 77 31 77 50C77 69 71.5 75 56 75H30Z"),
        (1108.313, 588.260, "M0 0H30V53C30 69 36.5 75.5 53.5 75.5C70.5 75.5 77 69 77 53V0H107V54C107 89 92 101.5 53.5 101.5C15 101.5 0 89 0 54Z"),
        (1107.463, 709.780, "M109 37.5H78.5C76 28.5 70 24.5 56.5 24.5C36.5 24.5 30 31 30 50C30 69 36.5 75.5 56.5 75.5C70 75.5 76 71.5 78.5 62.5H109C105 90 89.5 101.5 56.5 101.5C13 101.5 0 88 0 50C0 12 13 -1.5 56.5 -1.5C89.5 -1.5 105 10 109 37.5Z"),
        (1106.613, 831.300, "M0 0H30V40L63.5 0H109L60 49L111 100H71.5L30 59V100H0Z"),
    ]

    /// Reads the absolute M, L, H, V, C and Z commands of an SVG path.
    static func path(_ d: String) -> NSBezierPath {
        let p = NSBezierPath(), scanner = Scanner(string: d)
        p.windingRule = .evenOdd
        func number() -> CGFloat { CGFloat(scanner.scanDouble() ?? 0) }
        func point() -> NSPoint { let x = number(); return NSPoint(x: x, y: number()) }
        while let command = scanner.scanCharacter() {
            switch command {
            case "M": p.move(to: point())
            case "L": p.line(to: point())
            case "H": p.line(to: NSPoint(x: number(), y: p.currentPoint.y))
            case "V": p.line(to: NSPoint(x: p.currentPoint.x, y: number()))
            case "C": let a = point(), b = point(); p.curve(to: point(), controlPoint1: a, controlPoint2: b)
            default: p.close()
            }
        }
        return p
    }

    /// The duck alone, standing on the bottom edge of `rect` and as tall as it.
    static func duck(in rect: NSRect) -> (body: NSBezierPath, eye: NSBezierPath) {
        let body = path(duckPath), eye = NSBezierPath(ovalIn: eye), t = NSAffineTransform()
        t.translateX(by: rect.minX, yBy: rect.minY)
        t.scale(by: rect.height / (frame.maxY - body.bounds.minY))
        t.translateX(by: -body.bounds.minX, yBy: -body.bounds.minY)
        body.transform(using: t as AffineTransform)
        eye.transform(using: t as AffineTransform)
        return (body, eye)
    }

    /// Without its letters the logo is cropped to an almost square badge around the duck.
    static func draw(_ x: CGFloat, _ y: CGFloat, height: CGFloat, _ color: NSColor, on background: NSColor, letters withLetters: Bool) {
        var badge = frame
        if !withLetters { badge.size.width = 951 }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let t = NSAffineTransform()
        t.translateX(by: x, yBy: y)
        t.scale(by: height / badge.height)
        t.translateX(by: -badge.minX, yBy: -badge.minY)
        t.concat()
        let shape = NSBezierPath(roundedRect: badge, xRadius: 65, yRadius: 65)
        // The duck is a hole in the badge
        let hole = NSBezierPath(rect: badge.insetBy(dx: -200, dy: -200))
        hole.append(path(duckPath))
        hole.windingRule = .evenOdd
        color.setFill()
        clipped(hole) { shape.fill() }
        NSBezierPath(ovalIn: eye).fill()
        guard withLetters else { return }
        background.setFill()
        for letter in letters {
            let shape = path(letter.path), place = NSAffineTransform()
            place.translateX(by: letter.x, yBy: letter.y)
            place.scale(by: 0.85)
            shape.transform(using: place as AffineTransform)
            shape.fill()
        }
    }
}
