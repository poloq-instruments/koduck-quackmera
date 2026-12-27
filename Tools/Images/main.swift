import AppKit
import ImageIO

// Draws every picture in docs/images. See scripts/images.sh.

let app = NSApplication.shared
let output = URL(fileURLWithPath: CommandLine.arguments[1])

func bitmap(_ width: CGFloat, _ height: CGFloat, scale: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: width, height: height)
    return rep
}

/// A picture drawn from the top left, like the app's own views.
func picture(_ width: CGFloat, _ height: CGFloat, scale: CGFloat = 2, _ draw: () -> Void) -> NSBitmapImageRep {
    let rep = bitmap(width, height, scale: scale)
    let c = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    c.translateBy(x: 0, y: height)
    c.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func snapshot(_ view: NSView, scale: CGFloat = 2) -> NSImage {
    view.layoutSubtreeIfNeeded()
    let rep = bitmap(view.bounds.width, view.bounds.height, scale: scale)
    view.cacheDisplay(in: view.bounds, to: rep)
    let image = NSImage(size: view.bounds.size)
    image.addRepresentation(rep)
    return image
}

func save(_ rep: NSBitmapImageRep, _ name: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
    print(name)
}

func place(_ image: NSImage, _ rect: NSRect) {
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
}

/// Draws in the given spot, size and angle, with a soft shadow under the result.
func placed(_ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, angle: CGFloat = 0, shadow: CGFloat, _ draw: () -> Void) {
    guard let c = NSGraphicsContext.current?.cgContext else { return }
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.rotate(by: angle * .pi / 180)
    c.scaleBy(x: scale, y: scale)
    // Shadows ignore the flip, so down is negative
    c.setShadow(offset: CGSize(width: 0, height: -shadow * 0.45), blur: shadow, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    draw()
    c.endTransparencyLayer()
    c.restoreGState()
}

func centered(_ s: String, _ font: NSFont, _ color: NSColor, x: CGFloat, y: CGFloat) {
    let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
    a.draw(at: NSPoint(x: x - a.size().width / 2, y: y))
}

// The import window

let controller = AppController()
controller.buildWindow()

func window(_ style: String, _ state: AppController.State, _ title: String, _ detail: String, counter: String = "", progress: CGFloat = 1, canEject: Bool = false) -> NSImage {
    controller.applyStyle(style)
    controller.cameraView.counter = counter
    controller.show(state, title, detail)
    controller.cameraView.progress = progress
    controller.ejectButton.isEnabled = canEject
    return snapshot(controller.window.contentView!)
}

// Banner, also used as the preview of links to the repository

func banner(_ width: CGFloat, _ height: CGFloat) {
    NSGradient(starting: rgb(0xFFC93C), ending: rgb(0xF7AE12))!.draw(in: NSRect(x: 0, y: 0, width: width, height: height), angle: 90)
    let middle = height / 2
    for i in 0..<34 {
        let r = 150 + CGFloat(i) * 26
        let ring = NSBezierPath(ovalIn: NSRect(x: width * 0.72 - r, y: middle - r, width: 2 * r, height: 2 * r))
        NSColor.white.withAlphaComponent(0.13).setStroke(); ring.lineWidth = 2; ring.stroke()
    }
    Logo.draw(72, middle - 178, height: 128, rgb(0xD9000D), on: rgb(0xFDB813), letters: true)
    wordmark(NSRect(x: 74, y: middle - 14, width: 212, height: 45), rgb(0xD9000D))
    text("Quackmera", "SnellRoundhand", 74, ink, 299, middle - 38)
    text("Plug in your keychain camera.", "Futura-Medium", 23, ink, 74, middle + 66)
    text("Your photos copy themselves.", "Futura-Medium", 23, ink, 74, middle + 98)

    let copying = window("space", .running, "Copying photo 9 of 24", "Charmera: PICT0042.jpg", counter: "9/24", progress: 0.72)
    let red = window("red", .finished, "24 new photos copied", "Charmera can be ejected.", counter: "24/24", canEject: true)
    let dots = window("dots", .finished, "Nothing to sync", "Charmera can be ejected.", canEject: true)
    for (image, x, y, angle) in [(red, 905, -118, 7), (dots, 940, 122, -6), (copying, 915, 6, 0)] as [(NSImage, CGFloat, CGFloat, CGFloat)] {
        placed(x, middle + y, scale: 1.05, angle: angle, shadow: 34) { place(image, NSRect(x: -230, y: -128, width: 460, height: 256)) }
    }
}
save(picture(1280, 560) {
    rounded(0, 0, 1280, 560, 28).addClip()
    banner(1280, 560)
}, "banner.png")
save(picture(1280, 640, scale: 1) { banner(1280, 640) }, "social-preview.png")

// Every design, with captions that read on light and dark pages

let columns = 5, cell = NSSize(width: 256, height: 158)
let rows = (CameraStyle.all.count + columns - 1) / columns
save(picture(cell.width * CGFloat(columns), cell.height * CGFloat(rows)) {
    for (i, style) in CameraStyle.all.enumerated() {
        let x = CGFloat(i % columns) * cell.width, y = CGFloat(i / columns) * cell.height
        placed(x + 16, y + 10, scale: 224 / 460, shadow: 10) { drawCamera(style, height: cameraHeight) }
        centered(style.name, .systemFont(ofSize: 15, weight: .medium), rgb(0x848D97), x: x + cell.width / 2, y: y + 118)
    }
}, "designs.png")

// An import from start to end

let total = 12
var frames: [(NSImage, Double)] = [(window("yellow", .running, "Checking for new photos…", "Charmera", progress: 0), 1)]
for i in 1...total {
    frames.append((window("yellow", .running, "Copying photo \(i) of \(total)", String(format: "Charmera: PICT%04d.jpg", 30 + i),
                          counter: "\(i)/\(total)", progress: CGFloat(i) / CGFloat(total)), 0.22))
}
frames.append((window("yellow", .finished, "\(total) new photos copied", "Charmera can be ejected.", counter: "\(total)/\(total)", canEject: true), 2))
frames.append((window("yellow", .ejecting, "Ejecting…", "", counter: "\(total)/\(total)"), 0.7))
controller.show(.ejecting, "Safe to unplug")
controller.cameraView.light = nil
frames.append((snapshot(controller.window.contentView!), 2))

let demo = CGImageDestinationCreateWithURL(output.appendingPathComponent("import.png") as CFURL, "public.png" as CFString, frames.count, nil)!
CGImageDestinationSetProperties(demo, [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0]] as CFDictionary)
for (image, delay) in frames {
    let frame = picture(520, 316) { placed(30, 22, shadow: 24) { place(image, NSRect(x: 0, y: 0, width: 460, height: 256)) } }
    CGImageDestinationAddImage(demo, frame.cgImage!, [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: delay]] as CFDictionary)
}
guard CGImageDestinationFinalize(demo) else { fatalError("Could not write import.png") }
print("import.png")

// Settings, with made-up cameras

func demoCard(_ id: String, _ name: String, _ style: String) -> Card {
    var card = Card(id: id, name: name, log: "")
    card.style = style
    return card
}
Settings.cards = [demoCard("demo/1", "Charmera", "yellow"), demoCard("demo/2", "Charmera Gold", "gold"), demoCard("demo/3", "Old compact", "classic")]
Settings.setupDone = true
for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
    app.appearance = NSAppearance(named: appearance)
    let settings = SettingsWindow(selecting: "demo/1") { _ in }
    RunLoop.main.run(until: Date() + 1)
    // Whatever is connected to this Mac stays out of the picture
    for line in settings.list.arrangedSubviews where !(line is CardRow) { line.removeFromSuperview() }
    settings.addLine("To add another camera, connect it or put its card in a card reader.", nil)
    settings.rows[0].connected = true
    settings.folderStatus.stringValue = "✓ Photos can be saved here"
    settings.cameraStatus.isHidden = true
    settings.fitWindow()
    let content = snapshot(settings.window.contentView!), size = content.size, bar: CGFloat = 30, dark = name == "dark"
    save(picture(size.width + 80, size.height + bar + 80) {
        placed(40, 28, shadow: 30) {
            let frame = rounded(0, 0, size.width, size.height + bar, 12)
            rgb(dark ? 0x2B2A2C : 0xF0EFEF).setFill(); frame.fill()
            for (i, color) in [0xFF5F57, dark ? 0x555457 : 0xD5D4D5, dark ? 0x555457 : 0xD5D4D5].enumerated() { circle(20 + CGFloat(i) * 20, 16, 6, rgb(color)) }
            centered(settings.window.title, .systemFont(ofSize: 13, weight: .semibold), rgb(dark ? 0xDDDCDD : 0x3C3B3C), x: size.width / 2, y: 8)
            place(content, NSRect(x: 0, y: bar, width: size.width, height: size.height))
            NSColor.gray.withAlphaComponent(0.4).setStroke(); frame.lineWidth = 0.5; frame.stroke()
        }
    }, "settings-\(name).png")
}
for key in ["cards", "setupDone"] { Settings.store.removeObject(forKey: key) }
