import AppKit

final class CameraView: NSView {
    var style = CameraStyle.all[0] { didSet { needsDisplay = true } }
    var progress: CGFloat = 1 { didSet { needsDisplay = true } }
    var light: NSColor? { didSet { needsDisplay = true } }
    var counter = "" { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }
    override func draw(_ dirty: NSRect) { drawCamera(style, progress: progress, light: light, counter: counter) }
}

final class CameraButton: NSButton {
    var style = CameraStyle.all[0] { didSet { needsDisplay = true } }
    var width: NSLayoutConstraint!

    convenience init(_ title: String, width: CGFloat, height: CGFloat, target: AnyObject, action: Selector) {
        self.init(title: title, target: target, action: action)
        isBordered = false
        translatesAutoresizingMaskIntoConstraints = false
        self.width = widthAnchor.constraint(equalToConstant: width)
        self.width.isActive = true
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    override var isEnabled: Bool { didSet { needsDisplay = true } }

    override func draw(_ dirty: NSRect) {
        let r = bounds.height / 2
        style.button.withAlphaComponent(isEnabled ? (isHighlighted ? 0.7 : 1) : 0.35).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: r, yRadius: r).fill()
        let font = typeface("Futura-Medium", title == "⚙︎" ? 20 : title.count == 1 ? 14 : 12)
        let color = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: [.font: font, color: style.buttonText.cgColor]))
        // Centered by its visible shape, as symbols sit off-center in their line
        let shape = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.textMatrix = CGAffineTransform(scaleX: 1, y: isFlipped ? -1 : 1)
        c.textPosition = CGPoint(x: bounds.midX - shape.midX, y: bounds.midY + (isFlipped ? shape.midY : -shape.midY))
        CTLineDraw(line, c)
    }
}

final class CameraWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

/// A small picture of a camera style, to pick from.
final class StyleButton: NSButton {
    var style = CameraStyle.all[0]
    var chosen = false { didSet { needsDisplay = true } }
    var scale: CGFloat = 0.15
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 460 * scale + 8, height: cameraHeight * scale + 8) }

    override func draw(_ dirty: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: 4, yBy: 4)
        t.scale(by: scale)
        t.concat()
        drawCamera(style, height: cameraHeight)
        NSGraphicsContext.restoreGraphicsState()
        if chosen {
            NSColor.controlAccentColor.setStroke()
            let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 7, yRadius: 7)
            p.lineWidth = 3
            p.stroke()
        }
    }
}

/// One of the user's cameras in the settings list.
final class CardRow: NSButton {
    var card: Card! { didSet { setAccessibilityLabel(card.name); needsDisplay = true } }
    var connected = false
    var chosen = false
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 230, height: 52) }

    override func draw(_ dirty: NSRect) {
        if chosen {
            NSColor.controlAccentColor.withAlphaComponent(0.25).setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 3), xRadius: 6, yRadius: 6).fill()
        }
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: 12, yBy: 14)
        t.scale(by: 0.125)
        t.concat()
        drawCamera(CameraStyle.named(card.style), height: cameraHeight)
        NSGraphicsContext.restoreGraphicsState()

        func label(_ s: String, _ y: CGFloat, _ font: NSFont, _ color: NSColor) {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
                .draw(in: NSRect(x: 80, y: y, width: bounds.width - 92, height: 18))
        }
        label(card.name, 9, .systemFont(ofSize: 13, weight: .medium), .labelColor)
        label(connected ? "● Connected" : "Not connected", 27, .systemFont(ofSize: 11), connected ? .systemGreen : .secondaryLabelColor)
    }
}

/// Settings, also shown as the setup screen the first time the app is opened.
final class SettingsWindow: NSObject, NSWindowDelegate, NSTextFieldDelegate {
    let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
    var styleButtons: [StyleButton] = []
    let list = NSStackView()
    let details = NSStackView()
    let detailsHeading = NSTextField(labelWithString: "")
    let detailsPicture = StyleButton(title: "", target: nil, action: nil)
    let emptyNote = NSTextField(wrappingLabelWithString: "Connect your camera, or put its card in a card reader, then click Add.")
    let tabs = NSSegmentedControl(labels: ["Cameras", "General"], trackingMode: .selectOne, target: nil, action: nil)
    let camerasPane = NSStackView()
    let generalPane = NSStackView()
    var rows: [CardRow] = []
    var addButtons: [NSButton] = []
    var newDrives: [Drive] = []
    let nameField = NSTextField(string: "")
    let folderPopup = NSPopUpButton()
    let folderStatus = NSTextField(labelWithString: "")
    let cameraStatus = NSTextField(labelWithString: "")
    lazy var monthCheck = NSButton(checkboxWithTitle: "Sort new photos into folders by month", target: self, action: #selector(toggleMonth))
    lazy var removeButton = NSButton(title: "Remove This Camera…", target: self, action: #selector(removeCard))
    lazy var autoCheck = NSButton(checkboxWithTitle: "Open automatically when I connect one of my cameras", target: self, action: #selector(toggleAuto))
    lazy var cleanUpCheck = NSButton(checkboxWithTitle: "Remove empty “.sb” folders from the folders photos are saved to", target: self, action: #selector(toggleCleanUp))
    lazy var privacyButton = NSButton(title: "Open Privacy Settings…", target: self, action: #selector(openPrivacy))
    lazy var doneButton = NSButton(title: "Done", target: self, action: #selector(done))
    let onClose: (_ finished: Bool) -> Void
    var blocked = Set<String>() { didSet { privacyButton.isHidden = blocked.isEmpty } }
    var selected: String?
    var folders: [Folder] = []
    var card: Card? { Settings.cards.first { $0.id == selected } }

    init(selecting id: String?, onClose: @escaping (Bool) -> Void) {
        self.onClose = onClose
        super.init()
        selected = id ?? Engine.chosenDrives().first?.card.id ?? Settings.cards.first?.id
        build()
    }

    func note(_ s: String, width: CGFloat = 540) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: s)
        l.textColor = .secondaryLabelColor
        l.font = .systemFont(ofSize: 11)
        l.widthAnchor.constraint(equalToConstant: width).isActive = true
        return l
    }

    func build() {
        styleButtons = CameraStyle.all.map { style in
            let b = StyleButton(title: "", target: self, action: #selector(chooseStyle(_:)))
            b.isBordered = false
            b.style = style
            b.toolTip = style.name
            b.setAccessibilityLabel(style.name)
            return b
        }
        func grid(_ buttons: ArraySlice<StyleButton>) -> NSGridView {
            let rows = stride(from: buttons.startIndex, to: buttons.endIndex, by: 7).map { Array(buttons[$0..<min($0 + 7, buttons.endIndex)]) as [NSView] }
            let grid = NSGridView(views: rows)
            grid.rowSpacing = 4
            grid.columnSpacing = 0
            return grid
        }
        let generic = grid(styleButtons[..<1]), quackmera = grid(styleButtons[1...])

        func frame(_ box: NSView) {
            box.wantsLayer = true
            box.layer?.cornerRadius = 8
            box.layer?.borderWidth = 1
            box.layer?.borderColor = NSColor.gray.withAlphaComponent(0.4).cgColor
        }
        func column(_ stack: NSStackView, _ spacing: CGFloat) {
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = spacing
        }
        list.translatesAutoresizingMaskIntoConstraints = false
        column(list, 0)
        folderPopup.target = self
        folderPopup.action = #selector(chooseFolder)
        folderPopup.widthAnchor.constraint(equalToConstant: 400).isActive = true
        nameField.delegate = self
        nameField.widthAnchor.constraint(equalToConstant: 220).isActive = true
        doneButton.keyEquivalent = "\r"
        privacyButton.isHidden = true

        func row(_ title: String, _ content: NSView) -> [NSView] {
            let l = NSTextField(labelWithString: title)
            l.alignment = .right
            return [l, content]
        }
        let folderColumn = NSStackView(views: [folderPopup, folderStatus])
        column(folderColumn, 4)
        let form = NSGridView(views: [row("Name:", nameField), row("Save photos to:", folderColumn), row("", monthCheck)])
        form.rowSpacing = 10
        form.column(at: 0).xPlacement = .trailing
        form.rowAlignment = .firstBaseline
        detailsHeading.font = .boldSystemFont(ofSize: 17)
        detailsHeading.lineBreakMode = .byTruncatingTail
        detailsHeading.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detailsPicture.isBordered = false
        detailsPicture.scale = 0.25
        detailsPicture.setAccessibilityElement(false)
        let title = NSStackView(views: [detailsHeading, note("These settings are only for this camera.", width: 380)])
        column(title, 3)
        let header = NSStackView(views: [detailsPicture, title])
        header.spacing = 12
        details.setViews([
            header, cameraStatus, form,
            note("Photos are named by date. Give several cameras the same folder to keep their photos together."),
            NSTextField(labelWithString: "Design:"), note("Any camera"), generic, note("Quackmera"), quackmera, privacyButton, removeButton,
        ], in: .top)
        column(details, 8)
        details.setCustomSpacing(16, after: header)
        for group in [generic, quackmera] {
            details.setCustomSpacing(14, after: group)
            details.setCustomSpacing(2, after: details.views[details.views.firstIndex(of: group)! - 1])
        }

        // Your cameras on the left, the selected one's settings on the right
        let sidebar = NSView(), panel = NSView()
        for (box, content, inset) in [(sidebar, list, 0), (panel, details, 16)] as [(NSView, NSStackView, CGFloat)] {
            frame(box)
            content.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(content)
            NSLayoutConstraint.activate([
                content.topAnchor.constraint(equalTo: box.topAnchor, constant: inset),
                content.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: inset),
                content.bottomAnchor.constraint(lessThanOrEqualTo: box.bottomAnchor, constant: -inset),
            ])
        }
        camerasPane.setViews([sidebar, panel], in: .leading)
        camerasPane.alignment = .top
        camerasPane.spacing = 12
        emptyNote.textColor = .secondaryLabelColor
        emptyNote.alignment = .center
        emptyNote.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(emptyNote)
        NSLayoutConstraint.activate([
            sidebar.widthAnchor.constraint(equalToConstant: 230),
            panel.widthAnchor.constraint(equalToConstant: 572),
            panel.heightAnchor.constraint(greaterThanOrEqualToConstant: 220),
            sidebar.heightAnchor.constraint(equalTo: panel.heightAnchor),
            emptyNote.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            emptyNote.centerYAnchor.constraint(equalTo: panel.centerYAnchor),
            emptyNote.widthAnchor.constraint(equalToConstant: 300),
        ])
        generalPane.setViews([
            note("These settings are for the whole app.", width: 780), autoCheck, cleanUpCheck,
            note("Editing photos in a network folder can leave these empty folders behind. Leave this off if you don't see any.", width: 780),
        ], in: .top)
        column(generalPane, 8)
        generalPane.setCustomSpacing(14, after: generalPane.views[0])
        generalPane.setCustomSpacing(14, after: autoCheck)
        generalPane.isHidden = true
        tabs.target = self
        tabs.action = #selector(chooseTab)
        tabs.selectedSegment = 0

        func fullWidth(_ view: NSView, _ place: NSLayoutConstraint.Attribute) -> NSView {
            let box = NSStackView(views: [view])
            box.orientation = .vertical
            box.alignment = place
            box.widthAnchor.constraint(equalToConstant: 814).isActive = true
            return box
        }
        var views = [fullWidth(tabs, .centerX)]
        if !Settings.setupDone {
            let title = NSTextField(labelWithString: "Welcome to KODUCK Quackmera")
            title.font = .boldSystemFont(ofSize: 20)
            views = [title, note("Add your camera below. New photos are copied each time you connect it, and nothing is ever deleted from it. If macOS asks for access, click Allow.", width: 814)]
        }
        views += [camerasPane, generalPane, fullWidth(doneButton, .trailing)]
        let stack = NSStackView(views: views)
        column(stack, 14)
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24)
        stack.widthAnchor.constraint(equalToConstant: 862).isActive = true

        window.title = Settings.setupDone ? "KODUCK Quackmera Settings" : "Set Up KODUCK Quackmera"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = stack
        doneButton.title = Settings.setupDone ? "Done" : "Start"
        autoCheck.state = Settings.autoStart ? .on : .off
        cleanUpCheck.state = Settings.cleanUp ? .on : .off
        refresh()
        window.center()
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func refresh() {
        let cards = Settings.cards
        if card == nil { selected = cards.first?.id }
        let card = self.card
        details.isHidden = card == nil
        nameField.stringValue = card?.name ?? ""
        monthCheck.state = card?.byMonth == true ? .on : .off
        detailsHeading.stringValue = card?.name ?? ""
        detailsPicture.style = CameraStyle.named(card?.style ?? "yellow")
        detailsPicture.needsDisplay = true
        emptyNote.isHidden = card != nil
        doneButton.isEnabled = Settings.setupDone || card != nil
        for b in styleButtons { b.chosen = card.map { b.style.id == CameraStyle.named($0.style).id } ?? false }

        folders = []
        for f in cards.map(\.folder) + [.standard] where !folders.contains(f) { folders.append(f) }
        folderPopup.removeAllItems()
        for f in folders {
            folderPopup.menu?.addItem(NSMenuItem(title: (f.path as NSString).abbreviatingWithTildeInPath, action: nil, keyEquivalent: ""))
        }
        folderPopup.menu?.addItem(.separator())
        folderPopup.addItem(withTitle: "Choose Another Folder…")
        folderPopup.selectItem(at: folders.firstIndex(of: card?.folder ?? .standard) ?? 0)
        refreshList()
        checkFolder()
        checkCamera()
    }

    /// The user's cameras, followed by connected drives that could be added.
    func refreshList() {
        let drives = Engine.drives(), cards = Settings.cards
        list.arrangedSubviews.forEach { $0.removeFromSuperview() }
        rows = cards.map { card in
            let r = CardRow(title: "", target: self, action: #selector(chooseCard(_:)))
            r.isBordered = false
            r.connected = drives.contains { $0.id == card.id }
            r.chosen = card.id == selected
            r.card = card
            return r
        }
        newDrives = drives.filter { d in !cards.contains { $0.id == d.id } }
        addButtons = newDrives.enumerated().map { i, _ in
            let b = NSButton(title: "Add", target: self, action: #selector(addDrive(_:)))
            b.tag = i
            return b
        }
        rows.forEach(list.addArrangedSubview)
        for (d, button) in zip(newDrives, addButtons) {
            let size = ByteCountFormatter.string(fromByteCount: Int64(d.size), countStyle: .file)
            addLine("\(d.name) (\(size))", button)
        }
        if newDrives.isEmpty && !cards.isEmpty { addLine("To add another camera, connect it or put its card in a card reader.", nil) }
        fitWindow()
    }

    func addLine(_ text: String, _ button: NSButton?) {
        let label = button == nil ? NSTextField(wrappingLabelWithString: text) : NSTextField(labelWithString: text)
        label.textColor = button == nil ? .secondaryLabelColor : .labelColor
        if button == nil { label.font = .systemFont(ofSize: 11) } else { label.lineBreakMode = .byTruncatingMiddle }
        label.toolTip = text
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let line = NSStackView(views: [label, spacer] + (button.map { [$0] } ?? []))
        line.edgeInsets = NSEdgeInsets(top: 9, left: 14, bottom: 9, right: 12)
        list.addArrangedSubview(line)
        line.widthAnchor.constraint(equalToConstant: 230).isActive = true
    }

    func fitWindow() {
        guard let content = window.contentView else { return }
        let top = window.frame.maxY
        window.setContentSize(content.fittingSize)
        if window.isVisible { window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top)) }
    }

    /// Runs a check in the background, since macOS holds the call while it asks for permission.
    func check(_ label: NSTextField, _ key: String, _ work: @escaping () throws -> String) {
        label.stringValue = "Checking…"
        label.textColor = .secondaryLabelColor
        let checked = selected
        DispatchQueue.global().async {
            let result = Result(catching: work)
            DispatchQueue.main.async {
                guard self.selected == checked else { return }
                self.blocked.remove(key)
                switch result {
                case .success(let message):
                    label.stringValue = message
                case .failure(let error) where isPermissionError(error):
                    label.stringValue = "⚠️ macOS is blocking access. Allow KODUCK Quackmera under Files and Folders."
                    self.blocked.insert(key)
                case .failure(let error):
                    label.stringValue = "⚠️ " + error.localizedDescription
                }
                if key == "camera" { self.cameraStatus.isHidden = !label.stringValue.hasPrefix("⚠️") }
                self.fitWindow()
            }
        }
    }

    func checkFolder() {
        let folder = card?.folder
        check(folderStatus, "folder") {
            guard let folder = folder else { return "Add a camera first" }
            if folder == .standard && !isFolder(URL(fileURLWithPath: folder.path)) { return "✓ This folder will be created" }
            try Engine.checkWritable(try Engine.resolve(folder))
            return "✓ Photos can be saved here"
        }
    }

    func checkCamera() {
        let card = self.card
        check(cameraStatus, "camera") {
            guard let card = card else { return "No camera added" }
            guard let drive = Engine.drives().first(where: { $0.id == card.id }) else { return "Not connected" }
            _ = try FileManager.default.contentsOfDirectory(atPath: drive.url.appendingPathComponent("DCIM").path)
            return "✓ Connected as “\(drive.name)”"
        }
    }

    func drivesChanged() {
        refreshList()
        checkCamera()
    }

    @objc func chooseCard(_ sender: CardRow) {
        selected = sender.card.id
        refresh()
    }

    @objc func addDrive(_ sender: NSButton) {
        if newDrives.indices.contains(sender.tag) { add(newDrives[sender.tag]) }
    }

    func add(_ drive: Drive) {
        let cards = Settings.cards
        guard !cards.contains(where: { $0.id == drive.id }) else { return }
        let base = ["NO NAME", "UNTITLED"].contains(drive.name.uppercased()) ? "Quackmera" : drive.name
        var name = base, n = 2
        while cards.contains(where: { $0.name == name }) { name = "\(base) \(n)"; n += 1 }
        var new = Card(id: drive.id, name: name, log: "imported-\(UUID().uuidString).txt")
        if let last = cards.last {
            new.folder = last.folder
            new.byMonth = last.byMonth
        }
        Settings.cards = cards + [new]
        selected = new.id
        refresh()
    }

    @objc func removeCard() {
        guard let card = card else { return }
        let alert = NSAlert()
        alert.messageText = "Remove “\(card.name)”?"
        alert.informativeText = "It will no longer be imported. Photos already copied stay where they are."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: window) { if $0 == .alertFirstButtonReturn { self.remove(card) } }
    }

    func remove(_ card: Card) {
        Settings.cards = Settings.cards.filter { $0.id != card.id }
        selected = nil
        refresh()
    }

    func controlTextDidChange(_ note: Notification) {
        guard let id = selected else { return }
        let name = nameField.stringValue.trimmingCharacters(in: .whitespaces)
        if name.isEmpty { return }
        Settings.update(id) { $0.name = name }
        detailsHeading.stringValue = name
        rows.first { $0.chosen }?.card = card
    }

    func controlTextDidEndEditing(_ note: Notification) { nameField.stringValue = card?.name ?? "" }

    @objc func chooseStyle(_ sender: StyleButton) {
        guard let id = selected else { return }
        Settings.update(id) { $0.style = sender.style.id }
        detailsPicture.style = sender.style
        detailsPicture.needsDisplay = true
        for b in styleButtons { b.chosen = b === sender }
        rows.first { $0.chosen }?.card = card
    }

    @objc func chooseFolder() {
        let i = folderPopup.indexOfSelectedItem
        if folders.indices.contains(i) { return change(to: folders[i]) }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Save Photos Here"
        panel.beginSheetModal(for: window) { response in
            panel.orderOut(nil)
            if response == .OK, let url = panel.url { self.change(to: Folder(url)) } else { self.refresh() }
        }
    }

    func change(to folder: Folder) {
        guard let card = card, card.folder != folder else { return refresh() }
        guard FileManager.default.fileExists(atPath: Engine.log(of: card).path) else { return setFolder(folder) }
        let alert = NSAlert()
        alert.messageText = "Copy earlier photos to the new folder too?"
        alert.informativeText = "Photos still on “\(card.name)” that were already imported can be copied again. The old folder is left as it is."
        alert.addButton(withTitle: "Only New Photos")
        alert.addButton(withTitle: "Copy All")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: window) { answer in
            if answer == .alertThirdButtonReturn { return self.refresh() }
            if answer == .alertSecondButtonReturn {
                do { try Engine.forgetImported(card) } catch {
                    self.refresh()
                    NSAlert(error: error).runModal()
                    return
                }
            }
            self.setFolder(folder)
        }
    }

    func setFolder(_ folder: Folder) {
        guard let id = selected else { return }
        Settings.update(id) { $0.folder = folder }
        refresh()
    }

    @objc func toggleMonth() {
        guard let id = selected else { return }
        Settings.update(id) { $0.byMonth = monthCheck.state == .on }
    }

    @objc func chooseTab() {
        camerasPane.isHidden = tabs.selectedSegment != 0
        generalPane.isHidden = tabs.selectedSegment != 1
        fitWindow()
    }

    @objc func toggleCleanUp() { Settings.cleanUp = cleanUpCheck.state == .on }

    @objc func toggleAuto() {
        Settings.autoStart = autoCheck.state == .on
        if Settings.setupDone { applyAuto() }
    }

    func applyAuto() {
        do { try AutoStart.apply() } catch { NSAlert(error: error).runModal() }
    }

    @objc func openPrivacy() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")!)
    }

    @objc func done() {
        if Settings.cards.contains(where: { $0.folder == .standard }) {
            do { try FileManager.default.createDirectory(atPath: Folder.standard.path, withIntermediateDirectories: true) } catch {
                NSAlert(error: error).runModal()
                return
            }
        }
        if !Settings.setupDone {
            Settings.setupDone = true
            applyAuto()
        }
        window.close()
    }

    func windowWillClose(_ note: Notification) { onClose(Settings.setupDone) }
}

final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    enum State { case idle, running, finished, failed, ejecting }

    let titleLabel = NSTextField(labelWithString: "")
    let detailLabel = NSTextField(wrappingLabelWithString: "")
    let cameraView = CameraView(frame: NSRect(x: 0, y: 0, width: 460, height: 256))
    lazy var ejectButton = CameraButton("⏏ EJECT", width: 92, height: 36, target: self, action: #selector(eject))
    lazy var retryButton = CameraButton("TRY AGAIN", width: 92, height: 36, target: self, action: #selector(start))
    lazy var closeButton = CameraButton("✕", width: 36, height: 36, target: self, action: #selector(closeWindow))
    lazy var settingsButton = CameraButton("⚙︎", width: 36, height: 36, target: self, action: #selector(openSettings))
    var window: NSWindow!
    var settings: SettingsWindow?
    var drives: [Drive] = []
    var state = State.idle
    let showRequest = Notification.Name((Bundle.main.bundleIdentifier ?? "") + ".show")

    var cameraIsMounted: Bool { drives.contains { isFolder($0.url.appendingPathComponent("DCIM")) } }

    func applicationDidFinishLaunching(_ note: Notification) {
        if handOverToRunningCopy() || mustBeMoved() { return NSApp.terminate(nil) }
        if AutoStart.startedByAgent {
            if !Settings.autoStart || !Settings.setupDone { return NSApp.terminate(nil) }
            return waitForChosenDrive(attempts: 16)
        }
        launch()
    }

    /// launchd starts the app as soon as a volume appears, which can be before it is readable.
    func waitForChosenDrive(attempts: Int) {
        if !Engine.chosenDrives().isEmpty { return launch() }
        if attempts == 0 { return NSApp.terminate(nil) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.waitForChosenDrive(attempts: attempts - 1) }
    }

    func launch() {
        buildWindow()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(volumeMounted), name: NSWorkspace.didMountNotification, object: nil)
        center.addObserver(self, selector: #selector(volumeUnmounted), name: NSWorkspace.didUnmountNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(bringToFront), name: showRequest, object: nil)

        if !Settings.setupDone { return openSettings() }
        // The app may have been moved since the launch agent was written
        if !AutoStart.startedByAgent { try? AutoStart.apply() }
        start()
    }

    func handOverToRunningCopy() -> Bool {
        let me = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        guard others.contains(where: { $0.processIdentifier < me && !$0.isTerminated }) else { return false }
        if !AutoStart.startedByAgent { DistributedNotificationCenter.default().postNotificationName(showRequest, object: nil, deliverImmediately: true) }
        return true
    }

    func mustBeMoved() -> Bool {
        let path = Bundle.main.bundlePath
        guard path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") else { return false }
        let alert = NSAlert()
        alert.messageText = "Move KODUCK Quackmera to Applications first"
        alert.informativeText = "Drag KODUCK Quackmera to the Applications folder, then open it from there."
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        return true
    }

    func buildWindow() {
        titleLabel.font = typeface("Futura-Bold", 14)
        titleLabel.lineBreakMode = .byTruncatingTail
        detailLabel.font = typeface("Futura-Medium", 11)
        detailLabel.maximumNumberOfLines = 2
        detailLabel.cell?.truncatesLastVisibleLine = true
        ejectButton.keyEquivalent = "\r"
        closeButton.keyEquivalent = "\u{1b}"
        closeButton.setAccessibilityLabel("Close")
        settingsButton.setAccessibilityLabel("Settings")
        ejectButton.setAccessibilityLabel("Eject")
        ejectButton.toolTip = "Eject"
        closeButton.toolTip = "Close"
        settingsButton.toolTip = "Settings"

        let text = NSStackView(views: [titleLabel, detailLabel])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 3
        text.setHuggingPriority(.defaultLow, for: .horizontal)
        let buttons = NSStackView(views: [retryButton, ejectButton, settingsButton, closeButton])
        buttons.spacing = 6
        buttons.setHuggingPriority(.required, for: .horizontal)
        for v in [text, buttons] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            cameraView.addSubview(v)
        }
        for l in [titleLabel, detailLabel] { l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) }
        NSLayoutConstraint.activate([
            text.leadingAnchor.constraint(equalTo: cameraView.leadingAnchor, constant: 28),
            text.trailingAnchor.constraint(equalTo: buttons.leadingAnchor, constant: -12),
            text.centerYAnchor.constraint(equalTo: cameraView.topAnchor, constant: 218),
            buttons.trailingAnchor.constraint(equalTo: cameraView.trailingAnchor, constant: -24),
            buttons.centerYAnchor.constraint(equalTo: cameraView.topAnchor, constant: 218),
        ])

        window = CameraWindow(contentRect: cameraView.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.title = "KODUCK Quackmera"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.delegate = self
        window.contentView = cameraView
        applyStyle(Settings.cards.first?.style)
    }

    func applyStyle(_ id: String?) {
        let style = CameraStyle.named(id ?? "yellow")
        cameraView.style = style
        for b in [ejectButton, retryButton, closeButton, settingsButton] { b.style = style }
        titleLabel.textColor = style.textColor
        detailLabel.textColor = style.textColor
    }

    func show(_ newState: State, _ title: String, _ detail: String = "") {
        state = newState
        titleLabel.stringValue = title
        titleLabel.toolTip = title
        detailLabel.stringValue = detail
        detailLabel.toolTip = detail
        let busy = newState == .running || newState == .ejecting
        cameraView.light = newState == .failed ? .systemRed : busy ? rgb(0xFFF3B0) : nil
        if newState == .finished || newState == .idle { cameraView.progress = 1 }
        ejectButton.isEnabled = !busy && cameraIsMounted
        retryButton.isHidden = newState != .failed
        // Leaves room for the error next to Try Again
        ejectButton.title = newState == .failed ? "⏏" : "⏏ EJECT"
        ejectButton.width.constant = newState == .failed ? 36 : 92
    }

    @objc func bringToFront() {
        if let settings = settings { return settings.show() }
        if !window.isVisible { window.center() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc func openSettings() {
        if settings == nil {
            window.orderOut(nil)
            settings = SettingsWindow(selecting: nil, onClose: { [weak self] finished in
                guard let self = self else { return }
                self.settings = nil
                if !finished { return NSApp.terminate(nil) }
                if self.state == .running || self.state == .ejecting { self.bringToFront() } else { self.start() }
            })
        }
        settings?.show()
    }

    @objc func closeWindow() { window.close() }

    @objc func start() {
        let chosen = Engine.chosenDrives()
        drives = chosen.map(\.drive)
        cameraView.counter = ""
        if chosen.isEmpty {
            applyStyle(Settings.cards.first?.style)
            let other = Engine.drives().first
            show(.idle, "No camera connected", other.map { "To import from “\($0.name)”, add it in ⚙︎." } ?? "Connect it to import your photos.")
            return bringToFront()
        }
        applyStyle(chosen[0].card.style)
        cameraView.progress = 0
        show(.running, "Checking for new photos…", chosen[0].card.name)
        bringToFront()
        DispatchQueue.global().async {
            var copied = 0, warnings: [String] = [], failures: [(card: Card, error: Error)] = []
            for (drive, card) in chosen {
                DispatchQueue.main.async {
                    self.applyStyle(card.style)
                    self.cameraView.progress = 0
                    self.cameraView.counter = ""
                    self.show(.running, "Checking for new photos…", card.name)
                }
                do {
                    let result = try Engine.run(drive: drive, card: card) { i, n, file in
                        DispatchQueue.main.async {
                            self.cameraView.progress = CGFloat(i) / CGFloat(n)
                            self.cameraView.counter = "\(i)/\(n)"
                            self.show(.running, "Copying photo \(i) of \(n)", "\(card.name): \(file)")
                        }
                    }
                    copied += result.copied
                    if let warning = result.warning { warnings.append(chosen.count > 1 ? "\(card.name): \(warning)" : warning) }
                } catch {
                    failures.append((card, error))
                }
            }
            DispatchQueue.main.async {
                let title = copied == 0 ? "Nothing to sync" : "\(copied) new photo\(copied == 1 ? "" : "s") copied"
                let names = chosen.map(\.card.name).joined(separator: ", ")
                if failures.isEmpty {
                    self.show(.finished, title, warnings.first ?? "\(names) can be ejected.")
                } else {
                    self.fail(failures, others: copied == 0 ? nil : title)
                }
                self.importNewlyConnected()
            }
        }
    }

    /// Another chosen card may have been connected while the window was busy or finished.
    func importNewlyConnected() {
        if Engine.chosenDrives().contains(where: { !drives.contains($0.drive) }) { start() }
    }

    /// `others` says what was copied from the cards that did work.
    func fail(_ failures: [(card: Card, error: Error)], others: String?) {
        let log = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/KODUCK Quackmera.log")
        if !FileManager.default.fileExists(atPath: log.path) { FileManager.default.createFile(atPath: log.path, contents: nil) }
        if let file = try? FileHandle(forWritingTo: log) {
            file.seekToEndOfFile()
            for f in failures { file.write(Data("\(Date()) \(f.card.name): \(f.error.localizedDescription)\n".utf8)) }
            try? file.close()
        }
        let first = failures[0]
        let reason = isPermissionError(first.error) ? "macOS is blocking access. Open ⚙︎ to fix it." : first.error.localizedDescription
        let title = drives.count == 1 ? "Import failed" : failures.map(\.card.name).joined(separator: ", ") + " failed"
        applyStyle(first.card.style)
        show(.failed, title, [others.map { $0 + "." }, reason].compactMap { $0 }.joined(separator: " "))
        bringToFront()
    }

    @objc func eject() {
        let paths = drives.map(\.url.path).filter { isFolder(URL(fileURLWithPath: $0)) }
        show(.ejecting, "Ejecting…")
        DispatchQueue.global().async {
            let stuck = paths.filter { path in
                for attempt in 0..<5 {
                    if attempt > 0 { sleep(2) }
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
                    p.arguments = ["eject", path]
                    p.standardOutput = FileHandle.nullDevice
                    p.standardError = FileHandle.nullDevice
                    guard (try? p.run()) != nil else { continue }
                    p.waitUntilExit()
                    if p.terminationStatus == 0 { return false }
                }
                return true
            }
            DispatchQueue.main.async {
                if stuck.isEmpty {
                    self.show(.ejecting, "Safe to unplug")
                    self.cameraView.light = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { NSApp.terminate(nil) }
                } else {
                    let names = stuck.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
                    self.show(.finished, "Could not eject \(names)", "Another app may be using it. Close it and try again.")
                }
            }
        }
    }

    @objc func volumeMounted() {
        if let settings = settings { return settings.drivesChanged() }
        if state == .idle || state == .failed || state == .finished { importNewlyConnected() }
    }

    @objc func volumeUnmounted() {
        if let settings = settings { return settings.drivesChanged() }
        if state == .finished && !cameraIsMounted { NSApp.terminate(nil) }
        if state == .failed {
            // Forget unplugged cards, so that connecting them again retries the import
            drives = drives.filter { isFolder($0.url.appendingPathComponent("DCIM")) }
            ejectButton.isEnabled = cameraIsMounted
            if !cameraIsMounted && !window.isVisible { NSApp.terminate(nil) }
        }
    }

    // Stay alive, hidden, while the camera is mounted: otherwise launchd would reopen
    // the window whenever another volume mounts.
    func windowWillClose(_ note: Notification) {
        if state != .running && state != .ejecting && !cameraIsMounted { NSApp.terminate(nil) }
    }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        bringToFront()
        return false
    }
}
