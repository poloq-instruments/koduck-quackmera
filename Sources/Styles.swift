import AppKit
import CoreImage

func rgb(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

let ink = rgb(0x1E1C1D), brandRed = rgb(0xE3342B)

func typeface(_ name: String, _ size: CGFloat) -> NSFont { NSFont(name: name, size: size) ?? .boldSystemFont(ofSize: size) }

// Drawing helpers, all in the flipped 460 x 256 space of the camera.

func fill(_ color: NSColor, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
    color.setFill()
    NSRect(x: x, y: y, width: w, height: h).fill(using: .sourceOver)
}

func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: NSColor, outline: NSColor? = nil) {
    let p = NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    color.setFill(); p.fill()
    if let outline = outline { outline.setStroke(); p.lineWidth = 1.5; p.stroke() }
}

func polygon(_ points: [(CGFloat, CGFloat)], fill: NSColor? = nil, stroke: NSColor? = nil, width: CGFloat = 1.5, closed: Bool = true) {
    let p = NSBezierPath()
    for (i, q) in points.enumerated() { i == 0 ? p.move(to: NSPoint(x: q.0, y: q.1)) : p.line(to: NSPoint(x: q.0, y: q.1)) }
    if closed { p.close() }
    if let fill = fill { fill.setFill(); p.fill() }
    if let stroke = stroke { stroke.setStroke(); p.lineWidth = width; p.lineJoinStyle = .miter; p.stroke() }
}

func text(_ s: String, _ font: String, _ size: CGFloat, _ color: NSColor, _ x: CGFloat, _ y: CGFloat, kern: CGFloat = 0) {
    NSAttributedString(string: s, attributes: [.font: typeface(font, size), .foregroundColor: color, .kern: kern]).draw(at: NSPoint(x: x, y: y))
}

/// Text stretched to fill a rectangle exactly.
func lettering(_ s: String, _ font: String, _ rect: NSRect, fill: NSColor? = nil, stroke: NSColor? = nil, width: CGFloat = 1.5, kern: CGFloat = 0) {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: typeface(font, 100), .kern: kern]))
    let path = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        for i in 0..<CTRunGetGlyphCount(run) {
            var glyph = CGGlyph(), position = CGPoint()
            CTRunGetGlyphs(run, CFRange(location: i, length: 1), &glyph)
            CTRunGetPositions(run, CFRange(location: i, length: 1), &position)
            if let g = CTFontCreatePathForGlyph(font, glyph, nil) { path.addPath(g, transform: CGAffineTransform(translationX: position.x, y: position.y)) }
        }
    }
    let b = path.boundingBoxOfPath
    var t = CGAffineTransform(translationX: rect.minX, y: rect.maxY).scaledBy(x: rect.width / b.width, y: -rect.height / b.height).translatedBy(x: -b.minX, y: -b.minY)
    guard let shape = path.copy(using: &t), let c = NSGraphicsContext.current?.cgContext else { return }
    if let fill = fill { c.addPath(shape); c.setFillColor(fill.cgColor); c.fillPath() }
    if let stroke = stroke { c.addPath(shape); c.setStrokeColor(stroke.cgColor); c.setLineWidth(width); c.strokePath() }
}

/// Koduck as on the front of the camera: heavy and compact.
func wordmark(_ rect: NSRect, _ color: NSColor) {
    let extra = rect.height * 0.02
    lettering("Koduck", "Tahoma-Bold", rect.insetBy(dx: extra / 2, dy: extra / 2), fill: color, stroke: color, width: extra)
}

/// Draws clipped to a shape.
func clipped(_ shape: NSBezierPath, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

/// Rows of "#" drawn as blocks.
func pixels(_ rows: [String], _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor) {
    let shape = NSBezierPath()
    for (r, row) in rows.enumerated() {
        for (c, cell) in row.enumerated() where cell == "#" { shape.appendRect(NSRect(x: x + CGFloat(c) * w, y: y + CGFloat(r) * h, width: w + 0.2, height: h + 0.2)) }
    }
    color.setFill(); shape.fill()
}

/// A twinkling star with tapered arms.
func glint(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    let w = r * 0.05 + 0.3, glow = rgb(0xCDB8FF)
    NSGradient(starting: glow.withAlphaComponent(0.7), ending: glow.withAlphaComponent(0))!
        .draw(in: NSBezierPath(ovalIn: NSRect(x: x - r / 2, y: y - r / 2, width: r, height: r)), relativeCenterPosition: .zero)
    polygon([(x - r, y), (x, y - w), (x + r, y), (x, y + w)], fill: rgb(0xE9DEFF))
    polygon([(x, y - r), (x + w, y), (x, y + r), (x - w, y)], fill: rgb(0xE9DEFF))
    circle(x, y, 1 + r * 0.05, .white)
}

struct CameraStyle {
    enum Header { case large, small, tagline, none }

    let id, name: String
    let body: (Int, Int)
    var textColor = ink
    var brand = brandRed
    /// "Quackmera" and the line under it, if not in the text color.
    var script: NSColor?
    var button = ink
    var buttonText = NSColor.white
    var silverLens = false
    var whiteLens = false
    var header = Header.large
    /// A pattern over the whole body, given its height.
    var texture: (CGFloat) -> Void = { _ in }
    /// The part the import has not reached yet is drawn faded.
    let art: () -> Void

    static func named(_ id: String) -> CameraStyle { all.first { $0.id == id } ?? all[0] }

    static let yellow = CameraStyle(id: "yellow", name: "Yellow", body: (0xFFCB45, 0xF5B21C), buttonText: rgb(0xFBBF2D), header: .tagline) {
        // The duck is a hole in the stripes, so its head runs into the yellow of the body
        let duck = Logo.duck(in: NSRect(x: 34, y: 57, width: 130, height: 120))
        let hole = NSBezierPath(rect: NSRect(x: 0, y: 0, width: 460, height: 256))
        hole.append(duck.body)
        hole.windingRule = .evenOdd
        let panel = rounded(20, 66, 424, 111, 8)
        clipped(panel) { clipped(hole) {
            fill(ink, 20, 66, 424, 111)
            for (y, h, c) in [(98, 19.5, 0x3A3590), (117.5, 9.2, 0x683C52), (127.4, 9.6, 0x683C52), (137, 8.9, 0xF23C44),
                              (146.7, 8.6, 0xF23C44), (156.1, 8.6, 0xF26A38), (165.5, 11.5, 0xF26A38)] as [(CGFloat, CGFloat, Int)] { fill(rgb(c), 20, y, 424, h) }
            // Only the half of the outline inside the stripes shows
            ink.setStroke()
            for p in [panel, duck.body] { p.lineWidth = 4.4; p.stroke() }
        } }
        ink.setFill(); duck.eye.fill()
        lettering("1987", "Futura-Medium", NSRect(x: 316, y: 71, width: 104, height: 45), fill: .white, kern: -13)
    }

    static let red = CameraStyle(id: "red", name: "Red", body: (0xF9413C, 0xEE3330), textColor: .white, brand: .white) {
        for i in 0..<12 { fill(.white, 16, 69 + CGFloat(i) * 7.7, 52, 0.8 + CGFloat(i) * 0.42) }
        wordmark(NSRect(x: 82, y: 68, width: 362, height: 91), .white)
    }

    static let grey = CameraStyle(id: "grey", name: "Grey", body: (0xCDCED3, 0xB9BAC0)) {
        ink.setFill(); rounded(15, 102, 430, 76, 5).fill()
        clipped(rounded(16, 103, 428, 74, 4)) {
            var y: CGFloat = 103
            for (c, h) in [(0x3A2F80, 12.5), (0xF23FA0, 16), (0xF23B3B, 15), (0xF9AC38, 15.5)] as [(Int, CGFloat)] { fill(rgb(c), 16, y, 428, h); y += h }
        }
    }

    static let cream = CameraStyle(id: "cream", name: "Cream", body: (0xF7EFE6, 0xEADFD3), header: .small) {
        let red = rgb(0xF0403A), blue = rgb(0x3159A8), gold = rgb(0xF9DC36)
        func box(_ c: NSColor, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            polygon([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], fill: c, stroke: ink)
        }
        box(red, 16, 15, 73, 108); box(blue, 89, 45, 79, 78); box(gold, 16, 123, 152, 54)
        // Leaves a gap around the flash
        rgb(0xF5EDE3).setFill(); rounded(37, 23, 61, 23, 11.5).fill()
        polygon((0..<24).map { i in
            let a = CGFloat(i) * .pi / 12, r: CGFloat = i % 2 == 0 ? 30 : 11
            return (52 + r * sin(a), 88 - r * cos(a))
        }, fill: rgb(0xFFF6EC))
        circle(52, 88, 9, gold)
        polygon([(200, 56), (212, 87), (180, 81)], fill: gold, stroke: ink)
        polygon([(317, 16), (444, 16), (444, 82), (303, 82)], fill: gold, stroke: ink)
        circle(316, 148, 28, blue, outline: ink)
        circle(342, 105, 15, gold, outline: ink)
        circle(400, 134, 43, red, outline: ink)
        Logo.draw(381, 115, height: 38, .white, on: red, letters: false)
        for i in 0..<6 { fill(red, 380, 134 + CGFloat(i) * 3.2, 41, 0.9) }
    }

    static let space = CameraStyle(id: "space", name: "Space", body: (0x2A2A2C, 0x19191B), textColor: .white, button: rgb(0x48484C)) {
        var seed: UInt32 = 7
        func random() -> CGFloat { seed = seed &* 1103515245 &+ 12345; return CGFloat(seed >> 16 & 0x7fff) / 32767 }
        // Ends at the top and right edges of the viewfinder
        clipped(rounded(14, 16, 430, 162, 6)) {
            for _ in 0..<80 { circle(16 + random() * 130, 60 + random() * 116, 0.3 + random() * 0.6, NSColor.white.withAlphaComponent(0.6)) }
            NSGradient(colors: [rgb(0x4A3A44), rgb(0x8F7684), rgb(0xD8BFC9)])!.draw(in: NSBezierPath(ovalIn: NSRect(x: 127, y: 60, width: 114, height: 114)), angle: 110)
            circle(106, 107, 3.5, rgb(0xB9A0AA)); circle(108, 107, 3, rgb(0x232225))
            let glow = NSGradient(colorsAndLocations:
                (rgb(0xF03030).withAlphaComponent(0), 0), (rgb(0xF03030).withAlphaComponent(0.55), 0.2), (rgb(0xF4333A), 0.36), (rgb(0xF7762E), 0.46),
                (rgb(0xFBE234), 0.55), (rgb(0xF3EC3C), 0.6), (rgb(0x6FD044), 0.69), (rgb(0x6FD044), 0.78), (rgb(0x6CCBF2), 0.88), (rgb(0x2F55AB), 1))!
            // Perpendicular to the slant of the rainbow
            let from = NSPoint(x: 236, y: 13), reach: CGFloat = 232 / (1 + 0.82 * 0.82)
            glow.draw(from: from, to: NSPoint(x: from.x + reach, y: from.y + 0.82 * reach), options: [.drawsAfterEndingLocation])
            circle(262, 180, 13, NSColor.white.withAlphaComponent(0.7))
            glint(226, 72, 22); glint(172, 139, 24); glint(136, 113, 7); circle(290, 82, 2, .white)
        }
    }

    static let blue = CameraStyle(id: "blue", name: "Blue", body: (0x2B57AC, 0x1F4796), textColor: .white, brand: .white, button: rgb(0x122E66), header: .none) {
        let yellow = rgb(0xF4F03A), cyan = rgb(0x45BEDB)
        clipped(rounded(15, 67, 430, 111, 4)) {
            fill(.white, 15, 67, 430, 111)
            fill(rgb(0x3767B8), 15, 74, 430, 35)
            fill(cyan, 15, 109, 430, 54)
        }
        lettering("Quackmera", "Superclarendon-Black", NSRect(x: 22, y: 82, width: 172, height: 20), fill: yellow)
        lettering("Koduck", "Rockwell-Bold", NSRect(x: 23, y: 116, width: 168, height: 40), stroke: NSColor.white.withAlphaComponent(0.9), width: 1.1)
        lettering("1987", "Futura-Bold", NSRect(x: 354, y: 122, width: 84, height: 33), fill: yellow)
        for i in 0..<9 { fill(cyan, 350, 134 + CGFloat(i) * 2.6, 92, 0.3 + CGFloat(i) * 0.17) }
        text("Keychain Photo Import", "Helvetica", 10.5, ink, 335, 164)
    }

    static let silver = CameraStyle(id: "silver", name: "Millennium Silver", body: (0xD2D3D8, 0xBDBEC4), buttonText: rgb(0xF6C64B), silverLens: true) {
        let gold = rgb(0xF9DC72)
        var y: CGFloat = 80
        for (c, h, gap) in [(0xE8242E, 4.5, 0), (0x17226F, 22.5, 1.5), (0x2A35A0, 20, 1.5), (0x5A64B4, 14, 1.5), (0xCDD2E4, 14, 1.5), (0xE6E6F0, 16.5, 0)] as [(Int, CGFloat, CGFloat)] {
            fill(rgb(c), 13, y, 434, h); fill(.white, 13, y + h, 434, gap); y += h + gap
        }
        lettering("MILLENNIUM", "Avenir-Heavy", NSRect(x: 21, y: 89, width: 129, height: 13.5), fill: gold)
        lettering("2000", "Avenir-Heavy", NSRect(x: 348, y: 89, width: 62, height: 13.5), fill: gold)
        pixels(["#.#", ".#.", "#.#"], 422, 85.5, 7.3, 7, gold)
        lettering("KEYCHAIN PHOTO IMPORT", "Avenir-Book", NSRect(x: 21, y: 133.5, width: 160, height: 8.5), fill: gold)
    }

    static let pink = CameraStyle(id: "pink", name: "Millennium Pink", body: (0xF6BFCB, 0xE9A6B5), brand: ink, silverLens: true) {
        fill(ink, 28, 55, 78, 1); fill(ink, 28, 76, 78, 1)
        lettering("MILLENNIUM", "HelveticaNeue-CondensedBold", NSRect(x: 31, y: 59.5, width: 72, height: 13), fill: ink)
        fill(rgb(0x121014), 15, 83, 430, 96)
        let bands = [(84, 12, 0xF43545), (97.5, 9.5, 0xF43545), (109, 8, 0xEE4FA6), (119, 5, 0xEE4FA6), (126, 4, 0xEA45A2), (132, 3, 0xD83F9C), (137, 2, 0xB04AAE),
                     (141.5, 1.6, 0x7D5CC0), (146, 1.4, 0x6A5BC0), (151, 1.2, 0x6058B8), (157.5, 1, 0x5A54B0), (166, 0.9, 0x544EA4)] as [(CGFloat, CGFloat, Int)]
        for (y, h, c) in bands { fill(rgb(c), 15, y, 430, h) }
    }

    /// KODUCK as blocks on a 70 x 16 grid, sampled from upright and slanted letters.
    static let pixelName: [String] = {
        var grid = [[Character]](repeating: [Character](repeating: ".", count: 70), count: 16)
        for (i, (letter, font)) in [("K", "Rockwell-Bold"), ("O", "Rockwell-BoldItalic"), ("D", "Rockwell-Bold"), ("U", "Rockwell-Bold"), ("C", "Rockwell-BoldItalic"), ("K", "Rockwell-Bold")].enumerated() {
            let ct = typeface(font, 100) as CTFont
            var character = Array(letter.utf16), glyph = CGGlyph()
            CTFontGetGlyphsForCharacters(ct, &character, &glyph, 1)
            guard let path = CTFontCreatePathForGlyph(ct, glyph, nil) else { continue }
            let b = path.boundingBoxOfPath, columns = 11
            for r in 0..<16 { for c in 0..<columns {
                let p = CGPoint(x: b.minX + (CGFloat(c) + 0.5) * b.width / CGFloat(columns), y: b.maxY - (CGFloat(r) + 0.5) * b.height / 16)
                if path.contains(p) { grid[r][i * 12 - i / 3 + c] = "#" }
            } }
        }
        return grid.map { String($0) }
    }()

    static let orange = CameraStyle(id: "orange", name: "Millennium Orange", body: (0xF58A35, 0xE8751F), brand: ink, silverLens: true, texture: { _ in
        for i in 0..<64 { fill(rgb(0xE0641F), 0, 2 + CGFloat(i) * 4, 460, 1.6) }
    }) {
        pixels(pixelName, 23, 79, 5.9, 5.9, rgb(0xF4E234))
    }

    static let green = CameraStyle(id: "green", name: "Millennium Green", body: (0x8CC63A, 0x76AE2C), brand: ink, silverLens: true) {
        for i in 0..<108 { fill(rgb(0xB4D67C), 15 + CGFloat(i) * 4, 67, 1.3, 112) }
        fill(rgb(0x82BA34), 34, 130, 36, 36)
        ink.setStroke(); let badge = rounded(34, 130, 36, 36, 5); badge.lineWidth = 1.2; badge.stroke()
        text("M", "HelveticaNeue-Bold", 14, ink, 38, 131); text("ini", "HelveticaNeue-Medium", 12, ink, 51, 133)
        text("C", "HelveticaNeue-Bold", 14, ink, 38, 147); text("am", "HelveticaNeue-Medium", 10.5, ink, 49, 150)
        fill(ink, 355, 107, 80, 37); fill(rgb(0xC6C9CC), 356, 108, 78, 35)
        for (width, color) in [(6.5, ink), (3.4, rgb(0xE4E6E8))] as [(CGFloat, NSColor)] {
            for i in 0..<4 {
                let x = 366 + CGFloat(i) * 16.5, w: CGFloat = 8.5, top: CGFloat = 117, h: CGFloat = 17
                if i == 0 { polygon([(x, top), (x + w, top), (x + w, top + h / 2), (x, top + h / 2), (x, top + h), (x + w, top + h)], stroke: color, width: width, closed: false) } else {
                    polygon([(x, top), (x + w, top), (x + w, top + h), (x, top + h)], stroke: color, width: width)
                }
            }
        }
    }

    static let gold = CameraStyle(id: "gold", name: "Millennium Gold", body: (0x1D1C1E, 0x0E0E0F), textColor: .white, button: rgb(0x3A393C), buttonText: rgb(0xD9B65A), silverLens: true, texture: { _ in
        for i in 0..<50 {
            let r = 48 + CGFloat(i) * 5, p = NSBezierPath(ovalIn: NSRect(x: 256 - r, y: 123 - r, width: 2 * r, height: 2 * r))
            NSColor.white.withAlphaComponent(0.045).setStroke(); p.lineWidth = 1.5; p.stroke()
        }
    }) {
        let line = rgb(0xB79C52)
        // The duck is open at the head and the neck, where it meets the frame
        let duck = Logo.duck(in: NSRect(x: 46, y: 55, width: 135, height: 125))
        let outside = NSBezierPath(rect: NSRect(x: 0, y: 0, width: 460, height: 256))
        outside.append(duck.body)
        outside.windingRule = .evenOdd
        line.setStroke()
        clipped(outside) {
            let frame = rounded(24, 68, 418, 109, 7); frame.lineWidth = 1.5; frame.stroke()
            for y in [116, 128] as [CGFloat] { fill(line, 24, y, 418, 1.3) }
        }
        clipped(NSBezierPath(rect: NSRect(x: 0, y: 67.3, width: 460, height: 110.4))) { for p in [duck.body, duck.eye] { p.lineWidth = 1.5; p.stroke() } }
        lettering("Gold", "Futura-Bold", NSRect(x: 318, y: 73, width: 96, height: 38), fill: rgb(0xC2A75B), kern: -7)
    }

    static let dots = CameraStyle(id: "dots", name: "Millennium Blue", body: (0x2F6DB8, 0x1F559C), textColor: .white, brand: .white, button: rgb(0x123A78), silverLens: true, header: .tagline) {
        let teal = 0x2FA98C, cyan = 0x3FB2E0, yellow = 0xE8CE3C, magenta = 0xD044A8, red = 0xE04450
        let lit = [(8, 0, teal), (1, 1, cyan), (4, 1, yellow), (13, 1, yellow), (3, 2, magenta), (12, 2, yellow), (7, 3, yellow), (10, 3, red), (5, 4, magenta), (14, 4, cyan),
                   (2, 5, red), (6, 5, teal), (9, 5, cyan), (11, 6, magenta), (15, 6, red), (32, 0, yellow), (25, 1, red), (31, 1, teal), (34, 1, teal), (30, 2, cyan),
                   (33, 2, red), (28, 3, cyan), (27, 4, magenta), (24, 4, cyan), (26, 5, yellow), (29, 6, red)]
        for r in 0..<8 { for c in 0..<36 {
            let x = 25 + CGFloat(c) * 11.65, y = 92 + CGFloat(r) * 10.1
            if (r > 5 && x < 148) || (r > 2 && x > 372) { continue }
            if let dot = lit.first(where: { $0.0 == c && $0.1 == r }) { circle(x, y, 3.3, rgb(dot.2)) } else { fill(.white, x - 2, y - 2, 4, 4) }
        } }
        let name = ["#...#.###.#....#....####.#...#.#...#.###.#...#.#...#",
                    "##.##..#..#....#....#....##..#.##..#..#..#...#.##.##",
                    "#.#.#..#..#....#....###..#.#.#.#.#.#..#..#...#.#.#.#",
                    "#...#..#..#....#....#....#..##.#..##..#..#...#.#...#",
                    "#...#.###.####.####.####.#...#.#...#.###..###..#...#"]
        pixels(name, 23, 150.2, 2.3, 2.9, .white)
        // Fills the corner of the grid: from the fourth row to the last, ending at the last column
        let height: CGFloat = 44.4
        Logo.draw(434.75 - height * Logo.frame.width / Logo.frame.height, 120.3, height: height, .white, on: rgb(0x255CA4), letters: true)
    }

    /// The circuit board of the clear camera, blurred as if behind frosted plastic.
    static let board: NSImage? = {
        let scale: CGFloat = 3, w = Int(460 * scale), h = Int(256 * scale)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0), let c = NSGraphicsContext(bitmapImageRep: rep)?.cgContext else { return nil }
        c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        let green = rgb(0x7FA67D), pale = rgb(0xC9CBCA), dark = rgb(0x7C7F7F)
        fill(green, 15, 19, 87, 92); fill(green, 45, 107, 60, 73)
        fill(green, 220, 21, 142, 159); fill(green, 360, 80, 83, 100)
        fill(green, 100, 21, 122, 40)
        fill(dark, 113, 18, 58, 14); fill(dark, 205, 18, 72, 13); fill(dark, 236, 24, 42, 60)
        fill(dark, 10, 118, 30, 64); fill(dark, 68, 142, 12, 12)
        fill(pale, 104, 57, 117, 111); fill(rgb(0x666868), 113, 168, 85, 12)
        fill(dark, 217, 84, 80, 96)
        fill(pale, 300, 93, 19, 13); fill(rgb(0xBCC0BE), 339, 128, 63, 52)
        for (x, y) in [(309, 62), (336, 62), (392, 96)] as [(CGFloat, CGFloat)] { fill(rgb(0x6B716C), x - 6, y - 6, 12, 12) }
        for (x, y, r) in [(348, 96, 6), (368, 96, 6), (288, 26, 4), (424, 144, 6), (422, 167, 5)] as [(CGFloat, CGFloat, CGFloat)] { circle(x, y, r, rgb(0xE9ECE9)) }
        circle(89, 89, 10, rgb(0x9DB59B)); circle(89, 89, 5.5, rgb(0xF2F4F2))
        NSGraphicsContext.restoreGraphicsState()
        guard let sharp = rep.cgImage else { return nil }
        let input = CIImage(cgImage: sharp), blurred = input.applyingGaussianBlur(sigma: Double(1.5 * scale))
        guard let soft = CIContext().createCGImage(blurred, from: input.extent) else { return nil }
        return NSImage(cgImage: soft, size: NSSize(width: 460, height: 256))
    }()

    static let clear = CameraStyle(id: "clear", name: "Clear", body: (0xE6E8E7, 0xCDD0CF), script: .white, texture: { height in
        // The thick edge of the casing
        let edge = rounded(8, 8, 444, height - 16, 17)
        rgb(0xFAFBFB).setStroke(); edge.lineWidth = 1.6; edge.stroke()
        let inner = rounded(10.5, 10.5, 439, height - 21, 15)
        rgb(0xB4B8B6).withAlphaComponent(0.7).setStroke(); inner.lineWidth = 0.8; inner.stroke()
    }) {
        board?.draw(in: NSRect(x: 0, y: 0, width: 460, height: 256), from: .zero, operation: .sourceOver, fraction: 0.95, respectFlipped: true, hints: nil)
        // Plates around the flash and the viewfinder
        let plate = rounded(22, 18.5, 91, 33, 16.5)
        rgb(0xC3CEC3).withAlphaComponent(0.75).setFill(); plate.fill()
        rgb(0xEEF2EE).withAlphaComponent(0.9).setStroke(); plate.lineWidth = 1; plate.stroke()
        for x in [31.5, 103.5] as [CGFloat] { circle(x, 35, 3.2, rgb(0xF3F5F3)); circle(x, 35, 1.7, rgb(0x9AA39A)) }
        rgb(0xE3E6E4).setFill(); rounded(364, 9, 86, 65, 6).fill()
        // Lens mount with its two screws
        let mount = rgb(0x8B8E8D)
        mount.setFill(); rounded(174, 105, 164, 36, 18).fill()
        circle(256, 123, 48, mount)
        for x in [192, 320] as [CGFloat] {
            circle(x, 123, 13.5, rgb(0x6F7271)); circle(x, 123, 11.5, rgb(0xA3A6A5)); circle(x, 123, 7.5, rgb(0x7C7F7E)); circle(x, 123, 4.5, rgb(0xD5D8D6))
        }
        for i in 0..<6 { fill(.white, 13, 132.5 + CGFloat(i) * 7.5, 432, 0.6 + CGFloat(i) * 0.36) }
    }

    static let chrome = CameraStyle(id: "chrome", name: "Millennium Chrome", body: (0xD4D5D6, 0xC2C3C5), brand: .white, script: .white, silverLens: true, whiteLens: true, header: .tagline, texture: { height in
        let shine = NSColor.white
        NSGradient(colors: [rgb(0x9A9B9D).withAlphaComponent(0.35), shine.withAlphaComponent(0), shine.withAlphaComponent(0.25), shine.withAlphaComponent(0)])!
            .draw(in: NSRect(x: 0, y: 0, width: 460, height: height), angle: 0)
        // Polished edge
        for (inset, width, color) in [(1, 2.4, rgb(0x77797C)), (3.4, 2, rgb(0xF4F5F6)), (5.6, 1.4, rgb(0xA9ABAE))] as [(CGFloat, CGFloat, NSColor)] {
            let edge = rounded(inset, inset, 460 - 2 * inset, height - 2 * inset, 24 - inset)
            color.setStroke(); edge.lineWidth = width; edge.stroke()
        }
    }) {
        fill(rgb(0x8F9194), 354.5, 108, 79, 36); fill(rgb(0xF4F2F1), 355, 108.5, 78, 35)
        fill(rgb(0x9C2226), 361, 113, 66, 26)
        lettering("Koduck", "Rockwell-Bold", NSRect(x: 364, y: 117.5, width: 60, height: 16.5), fill: .white)
    }

    /// Black pebbled leather, the same every time.
    static let leather: NSImage? = {
        let scale: CGFloat = 3, w = Int(460 * scale), h = Int(256 * scale)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0), let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: scale, y: scale)
        fill(rgb(0x1B1A1A), 0, 0, 460, 256)
        var seed: UInt32 = 7
        func random() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8) / CGFloat(1 << 24)
        }
        for row in 0..<86 {
            for column in 0..<128 {
                let x = CGFloat(column) * 3.7 + (row % 2 == 0 ? 0 : 1.85) + random() * 1.6, y = CGFloat(row) * 3.1 + random() * 1.4
                let size = 2.3 + random() * 1.3
                NSColor(white: 0.17 + random() * 0.05, alpha: 1).setFill()
                NSBezierPath(ovalIn: NSRect(x: x, y: y, width: size * 1.15, height: size)).fill()
                NSColor(white: 1, alpha: 0.07).setFill()
                NSBezierPath(ovalIn: NSRect(x: x + 0.4, y: y + size * 0.45, width: size * 0.7, height: size * 0.4)).fill()
            }
        }
        return rep.cgImage.map { NSImage(cgImage: $0, size: NSSize(width: 460, height: 256)) }
    }()

    static let classic = CameraStyle(id: "classic", name: "Classic", body: (0xE4E5E6, 0xC3C4C7), header: .none, texture: { height in
        // Brushed top and bottom plates
        var y: CGFloat = 0.5
        while y < height {
            fill(NSColor(white: Int(y * 7) % 3 == 0 ? 0 : 1, alpha: 0.045), 0, y, 460, 0.6)
            y += 1.7
        }
        fill(NSColor(white: 1, alpha: 0.8), 0, 66, 460, 1); fill(NSColor(white: 0, alpha: 0.45), 0, 67, 460, 1.6)
        fill(NSColor(white: 0, alpha: 0.35), 0, 180, 460, 1); fill(NSColor(white: 1, alpha: 0.8), 0, 181, 460, 1)
        // Rangefinder window
        rgb(0x8E8F92).setFill(); rounded(234, 23, 44, 24, 4).fill()
        rgb(0xF6F7F8).setFill(); rounded(235, 24, 42, 22, 3.4).fill()
        rgb(0x121315).setFill(); rounded(238, 27, 36, 16, 2).fill()
        clipped(rounded(238, 27, 36, 16, 2)) {
            NSGradient(starting: rgb(0x3D4A63), ending: rgb(0x14161B))!.draw(in: NSRect(x: 238, y: 27, width: 36, height: 16), angle: 60)
            polygon([(246, 27), (252, 27), (244, 43), (238, 43)], fill: NSColor(white: 1, alpha: 0.13))
        }
        // Focus ring with its distances
        circle(256, 123, 54, rgb(0x6F7073)); circle(256, 123, 53.2, rgb(0xF1F2F3)); circle(256, 123, 51.8, rgb(0xCFD0D3))
        for i in 0..<72 {
            let a = CGFloat(i) * .pi / 36, long = i % 6 == 0
            let tick = NSBezierPath()
            tick.move(to: NSPoint(x: 256 + 45 * cos(a), y: 123 + 45 * sin(a)))
            tick.line(to: NSPoint(x: 256 + (long ? 47.6 : 46.4) * cos(a), y: 123 + (long ? 47.6 : 46.4) * sin(a)))
            tick.lineWidth = 0.6
            ink.setStroke(); tick.stroke()
        }
        for (i, label) in ["1", "1.2", "1.5", "2", "3", "5", "10", "∞"].enumerated() {
            NSGraphicsContext.saveGraphicsState()
            let t = NSAffineTransform()
            t.translateX(by: 256, yBy: 123)
            t.rotate(byDegrees: CGFloat(i) * 30 - 105)
            t.concat()
            let a = NSAttributedString(string: label, attributes: [.font: typeface("Futura-Medium", 5.4), .foregroundColor: i == 7 ? brandRed : ink])
            a.draw(at: NSPoint(x: -a.size().width / 2, y: -53.3))
            NSGraphicsContext.restoreGraphicsState()
        }
    }) {
        let area = NSBezierPath(rect: NSRect(x: 0, y: 68.6, width: 460, height: 111.4))
        area.appendOval(in: NSRect(x: 256 - 54, y: 123 - 54, width: 108, height: 108))
        area.windingRule = .evenOdd
        clipped(area) {
            leather?.draw(in: NSRect(x: 0, y: 0, width: 460, height: 256), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            NSGradient(starting: NSColor(white: 1, alpha: 0.09), ending: NSColor(white: 0, alpha: 0.2))!.draw(in: NSRect(x: 0, y: 68, width: 460, height: 112), angle: 90)
        }
    }

    /// The generic design, the 1987 edition, then the Millennium edition.
    static let all = [classic, yellow, red, grey, cream, space, blue, clear, silver, pink, orange, green, gold, dots, chrome]
}

func drawLens(_ x: CGFloat, _ y: CGFloat, silver: Bool, white: Bool) {
    if silver {
        circle(x, y, 44, rgb(0x77787C)); circle(x, y, 42.8, rgb(0xF4F4F5))
        // Brushed metal: light and dark sectors under fine rings
        clipped(NSBezierPath(ovalIn: NSRect(x: x - 40.5, y: y - 40.5, width: 81, height: 81))) {
            for i in 0..<120 {
                let a = CGFloat(i) * .pi / 60, b = a + .pi / 50
                let shine = 0.08 * cos(2 * a + 0.9) + 0.045 * cos(5 * a + 0.4), shade = white ? 0.96 + shine * 0.3 : 0.86 + shine
                polygon([(x, y), (x + 50 * cos(a), y + 50 * sin(a)), (x + 50 * cos(b), y + 50 * sin(b))], fill: NSColor(white: shade, alpha: 1))
            }
        }
        for r in stride(from: CGFloat(14), through: 40, by: 2.2) {
            let ring = NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
            NSColor.black.withAlphaComponent(0.07).setStroke(); ring.lineWidth = 0.7; ring.stroke()
        }
        circle(x, y, 12.5, rgb(0xF2F2F3)); circle(x, y, 10.5, rgb(0x0E0E10)); circle(x, y, 5, rgb(0x23304A))
    } else {
        for (r, c) in [(44, 0x141315), (41.5, 0x3B3A3D), (40, 0x232225), (33, 0x2C2B2E), (22, 0x454448), (20.5, 0x1A191B), (12, 0x323135), (10.5, 0x0C0C0E), (6, 0x23385C)] as [(CGFloat, Int)] { circle(x, y, r, rgb(c)) }
    }
    circle(x - 2, y - 2.5, 1.8, NSColor.white.withAlphaComponent(0.8))
}

/// `lit` is nil when the flash is off.
func drawFlash(lit: NSColor?, millennium: Bool) {
    let shape = millennium ? rounded(39, 26, 57, 16, 8) : rounded(41, 27, 53, 15, 7.5)
    NSColor.black.withAlphaComponent(0.18).setStroke(); shape.lineWidth = 2.5; shape.stroke()
    clipped(shape) {
        fill(rgb(millennium ? 0x1F1F21 : 0x0F2418), 39, 26, 57, 17)
        if !millennium {
            fill(rgb(0x3A4A17), 51, 26, 34, 17)
            NSGradient(colors: [rgb(0x5E5C12), rgb(0x9A9630), rgb(0x7E7A1C)])!.draw(in: NSRect(x: 54, y: 26, width: 28, height: 17), angle: 90)
        }
        if let lit = lit {
            NSGradient(colors: [lit.withAlphaComponent(0.25), lit, lit.withAlphaComponent(0.25)])!.draw(in: NSRect(x: 39, y: 26, width: 57, height: 17), angle: 0)
            fill(lit, 54, 26, 28, 17)
        }
        fill(NSColor.black.withAlphaComponent(0.35), 39, 26, 57, 2.5)
    }
}

/// The counter shows in the viewfinder: a white window, or dark glass on the Millennium cameras.
func drawViewfinder(_ counter: String, millennium: Bool) {
    let frame = NSRect(x: 372, y: 15, width: 73, height: 48)
    rgb(millennium ? 0x2B2B2D : 0x3C3B3D).setFill(); NSBezierPath(roundedRect: frame, xRadius: 3, yRadius: 3).fill()
    let glass = millennium ? frame.insetBy(dx: 3.5, dy: 3.5) : frame.insetBy(dx: 8, dy: 8)
    if millennium {
        NSGradient(starting: rgb(0x1B1B1D), ending: rgb(0x0F0F11))!.draw(in: glass, angle: 90)
    } else {
        // The sides slope in towards the window
        polygon([(372, 15), (445, 15), (437, 23), (380, 23)], fill: rgb(0x29282A))
        polygon([(372, 63), (445, 63), (437, 55), (380, 55)], fill: rgb(0x4B4A4C))
        fill(rgb(0xF6F6F3), glass.minX, glass.minY, glass.width, glass.height)
    }
    NSColor.black.withAlphaComponent(0.3).setStroke()
    let edge = NSBezierPath(roundedRect: frame, xRadius: 3, yRadius: 3); edge.lineWidth = 1; edge.stroke()
    let size: CGFloat = counter.count > 7 ? 10 : counter.count > 5 ? 13 : 17
    let count = NSAttributedString(string: counter, attributes: [.font: typeface("Futura-Medium", size), .foregroundColor: millennium ? NSColor.white : ink])
    count.draw(at: NSPoint(x: glass.midX - count.size().width / 2, y: glass.midY - count.size().height / 2))
}

/// The top 193 points have the proportions of the real camera; the status line goes below.
/// The window is a camera with room for the buttons below it.
let cameraHeight: CGFloat = 193

func drawCamera(_ s: CameraStyle, height: CGFloat = 256, progress: CGFloat = 1, light: NSColor? = nil, counter: String = "") {
    let bounds = NSRect(x: 0, y: 0, width: 460, height: height)
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let body = NSBezierPath(roundedRect: bounds, xRadius: 24, yRadius: 24)
    body.addClip()
    NSGradient(starting: rgb(s.body.0), ending: rgb(s.body.1))!.draw(in: bounds, angle: 90)
    s.texture(height)
    clipped(NSBezierPath(rect: NSRect(x: 0, y: 0, width: 460 * progress, height: 256)), s.art)
    if progress < 1, let c = NSGraphicsContext.current?.cgContext {
        clipped(NSBezierPath(rect: NSRect(x: 460 * progress, y: 0, width: 460 * (1 - progress), height: 256))) {
            c.setAlpha(0.2)
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            s.art()
            c.endTransparencyLayer()
        }
    }

    drawFlash(lit: light, millennium: s.silverLens)
    let script = s.script ?? s.textColor
    switch s.header {
    case .large:
        wordmark(NSRect(x: 119, y: 29, width: 88, height: 19), s.brand)
        text("Quackmera", "SnellRoundhand", 31, script, 213, 19)
    case .small:
        wordmark(NSRect(x: 118, y: 21, width: 70, height: 15), s.brand)
        text("Quackmera", "SnellRoundhand", 25, script, 193, 13)
    case .tagline:
        wordmark(NSRect(x: 126, y: 18, width: 74, height: 16), s.brand)
        text("Quackmera", "SnellRoundhand", 27, script, 206, 9)
        lettering("KEYCHAIN PHOTO IMPORT", "Avenir-Book", NSRect(x: 127, y: 44.5, width: 158, height: 8), fill: script)
    case .none: break
    }
    drawViewfinder(counter, millennium: s.silverLens)

    drawLens(256, 123, silver: s.silverLens, white: s.whiteLens)
}
