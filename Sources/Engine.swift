import AppKit
import CryptoKit
import NetFS

struct Folder: Codable, Equatable {
    var path: String
    /// Set when the folder is on a network share, so it can be mounted again.
    var shareURL: String?
    var shareSubpath: String?

    static let standard = Folder(path: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/KODUCK Quackmera").path)

    init(path: String) { self.path = path }

    init(_ url: URL) {
        path = url.path
        let keys: Set<URLResourceKey> = [.volumeIsLocalKey, .volumeURLForRemountingKey, .volumeURLKey]
        if let v = try? url.resourceValues(forKeys: keys), v.volumeIsLocal == false,
           let remount = v.volumeURLForRemounting, let root = v.volume?.path, url.path.hasPrefix(root) {
            shareURL = remount.absoluteString
            shareSubpath = String(url.path.dropFirst(root.count)).trimmingCharacters(in: ["/"])
        }
    }
}

/// A camera or memory card the user chose to import from. Cards that share a folder are grouped.
struct Card: Codable, Equatable {
    var id: String
    var name: String
    var style = "classic"
    var folder = Folder.standard
    /// Puts photos in year and month folders, such as 2026/12.
    var byMonth: Bool?
    /// File in the state folder with the hashes of everything imported from this card.
    var log: String
    var lastImport: Date?
    /// Optional correction for a camera whose clock was wrong: photos dated before
    /// clockFixBefore are moved forward by clockFixDays.
    var clockFixBefore: Date?
    var clockFixDays: Int?
}

/// A connected volume with photos on it.
struct Drive: Equatable {
    let url: URL
    let id: String
    let size: Int
    var name: String { url.lastPathComponent }
}

enum Settings {
    static let store = UserDefaults.standard

    static var cards: [Card] {
        get {
            let json = store.string(forKey: "cards") ?? "[]"
            return (try? JSONDecoder().decode([Card].self, from: Data(json.utf8))) ?? []
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            store.set(String(decoding: data, as: UTF8.self), forKey: "cards")
        }
    }
    static func update(_ id: String, _ change: (inout Card) -> Void) {
        var all = cards
        guard let i = all.firstIndex(where: { $0.id == id }) else { return }
        change(&all[i])
        cards = all
    }
    static var autoStart: Bool {
        get { store.object(forKey: "autoStart") == nil || store.bool(forKey: "autoStart") }
        set { store.set(newValue, forKey: "autoStart") }
    }
    /// Whether to remove the empty *.sb-* folders left behind when photos are edited on a network share.
    static var cleanUp: Bool {
        get { store.bool(forKey: "cleanUp") }
        set { store.set(newValue, forKey: "cleanUp") }
    }
    static var setupDone: Bool {
        get { store.bool(forKey: "setupDone") }
        set { store.set(newValue, forKey: "setupDone") }
    }
    static var stateFolder: URL {
        store.string(forKey: "stateFolder").map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/KODUCK Quackmera")
    }
}

struct ImportError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

func isPermissionError(_ error: Error) -> Bool {
    let e = error as NSError
    if e.domain == NSPOSIXErrorDomain { return e.code == Int(EPERM) || e.code == Int(EACCES) }
    if e.domain == NSCocoaErrorDomain && [NSFileReadNoPermissionError, NSFileWriteNoPermissionError].contains(e.code) { return true }
    return (e.userInfo[NSUnderlyingErrorKey] as? Error).map(isPermissionError) ?? false
}

func isFolder(_ url: URL) -> Bool {
    var dir: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
}

enum Engine {
    static let fm = FileManager.default
    static let extensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "hif", "tif", "tiff", "gif", "webp",
        "dng", "raw", "cr2", "cr3", "crw", "nef", "nrw", "arw", "sr2", "srf", "srw", "raf", "orf", "rw2", "rwl", "pef", "x3f", "gpr", "3fr", "iiq",
        "avi", "mov", "mp4", "m4v", "mts", "m2ts", "mpg", "mpeg", "3gp", "wmv", "mkv", "insv", "insp", "360", "wav",
    ]
    /// Previews and indexes that cameras keep for themselves.
    static let ignored: Set<String> = ["thm", "lrv", "lrf", "ctg", "dat", "db", "ind", "inf", "ini", "log", "txt", "xml", "bdm", "cpi", "mpl", "bin"]

    static func log(of card: Card) -> URL { Settings.stateFolder.appendingPathComponent(card.log) }

    /// Connected volumes that hold a DCIM folder, whether or not they were chosen.
    static func drives() -> [Drive] {
        let keys: [URLResourceKey] = [.volumeUUIDStringKey, .volumeTotalCapacityKey, .volumeIsLocalKey]
        let volumes = fm.mountedVolumeURLs(includingResourceValuesForKeys: keys) ?? []
        return volumes.sorted { $0.path < $1.path }.compactMap { url in
            guard url.path.hasPrefix("/Volumes/"), isFolder(url.appendingPathComponent("DCIM")),
                  let v = try? url.resourceValues(forKeys: Set(keys)), v.volumeIsLocal == true else { return nil }
            // Cheap cards can share an ID, so the size is part of it
            let size = v.volumeTotalCapacity ?? 0
            return Drive(url: url, id: "\(v.volumeUUIDString ?? url.lastPathComponent)/\(size)", size: size)
        }
    }

    static func chosenDrives() -> [(drive: Drive, card: Card)] {
        let cards = Settings.cards
        return drives().compactMap { d in cards.first { $0.id == d.id }.map { (d, $0) } }
    }

    static func checkWritable(_ folder: URL) throws {
        let probe = folder.appendingPathComponent(".koduck-\(UUID().uuidString)")
        try Data().write(to: probe)
        try fm.removeItem(at: probe)
    }

    static func mountedShare(_ share: URL) -> URL? {
        let volumes = fm.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeURLForRemountingKey]) ?? []
        return volumes.first {
            guard let r = (try? $0.resourceValues(forKeys: [.volumeURLForRemountingKey]))?.volumeURLForRemounting else { return false }
            return r.host?.lowercased() == share.host?.lowercased() && r.path.lowercased() == share.path.lowercased()
        }
    }

    static func resolve(_ destination: Folder) throws -> URL {
        let folder = URL(fileURLWithPath: destination.path)
        guard let share = destination.shareURL.flatMap(URL.init(string:)) else {
            if isFolder(folder) { return folder }
            throw ImportError("The folder \(folder.path) was not found.")
        }
        var root = mountedShare(share)
        if root == nil {
            var points: Unmanaged<CFArray>?
            let status = NetFSMountURLSync(share as CFURL, nil, nil, nil, nil, nil, &points)
            root = (points?.takeRetainedValue() as? [String])?.first.map { URL(fileURLWithPath: $0) } ?? mountedShare(share)
            if root == nil { throw ImportError("Could not connect to \(share.host ?? "the server") (error \(status)).") }
        }
        let subpath = destination.shareSubpath ?? ""
        let target = subpath.isEmpty ? root! : root!.appendingPathComponent(subpath)
        if isFolder(target) { return target }
        throw ImportError("The folder \(target.path) was not found.")
    }

    /// Every file on the camera, except hidden ones.
    static func files(in folder: URL) throws -> [URL] {
        try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).sorted { $0.path < $1.path }.flatMap { item -> [URL] in
            if item.lastPathComponent.hasPrefix(".") { return [] }
            return isFolder(item) ? try files(in: item) : [item]
        }
    }

    static func isMedia(_ url: URL) -> Bool { extensions.contains(url.pathExtension.lowercased()) }

    /// The folder and the year and month folders in it. Anything else in there is not ours to look at.
    static func photoFolders(in folder: URL) -> [URL] {
        func numbered(_ parent: URL, _ digits: Int) -> [URL] {
            ((try? fm.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil)) ?? []).filter {
                $0.lastPathComponent.count == digits && $0.lastPathComponent.allSatisfy(\.isNumber) && isFolder($0)
            }
        }
        return [folder] + numbered(folder, 4).flatMap { numbered($0, 2) }
    }

    static func attributes(_ url: URL) throws -> (size: Int, modified: Date) {
        let a = try fm.attributesOfItem(atPath: url.path)
        return ((a[.size] as? Int) ?? 0, (a[.modificationDate] as? Date) ?? Date())
    }

    /// Hashes a file, writing what it reads to `output` if given.
    static func hash(_ url: URL, copyingTo output: FileHandle? = nil) throws -> String {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        var sha = SHA256()
        while try autoreleasepool(invoking: { () throws -> Bool in
            guard let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty else { return false }
            sha.update(data: chunk)
            try output?.write(contentsOf: chunk)
            return true
        }) {}
        return sha.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Recognises a file that was read before without reading all of it again.
    static func fingerprint(_ url: URL) throws -> String {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        let start = SHA256.hash(data: try input.read(upToCount: 1 << 16) ?? Data()).prefix(8).map { String(format: "%02x", $0) }.joined()
        let a = try attributes(url)
        return "\(url.lastPathComponent) \(a.size) \(Int(a.modified.timeIntervalSince1970)) \(start)"
    }

    static func takenAt(_ url: URL, card: Card) throws -> Date {
        let date = try attributes(url).modified
        if let before = card.clockFixBefore, let days = card.clockFixDays, date < before {
            return Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
        }
        return date
    }

    static func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    static func target(for source: URL, taken: Date, in folder: URL, byMonth: Bool) -> URL {
        let folder = byMonth ? folder.appendingPathComponent(format(taken, "yyyy/MM")) : folder
        let stem = format(taken, "yyyy-MM-dd_HHmmss_") + source.deletingPathExtension().lastPathComponent
        var url = folder.appendingPathComponent("\(stem).\(source.pathExtension)"), n = 2
        while fm.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(stem)-\(n).\(source.pathExtension)")
            n += 1
        }
        return url
    }

    static func copy(_ source: URL, to target: URL, hash expected: String, taken: Date) throws {
        let folder = target.deletingLastPathComponent()
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let partial = folder.appendingPathComponent(".\(target.lastPathComponent).partial")
        defer { try? fm.removeItem(at: partial) }
        try Data().write(to: partial)
        let output = try FileHandle(forWritingTo: partial)
        do {
            _ = try hash(source, copyingTo: output)
            try output.close()
        } catch {
            try? output.close()
            throw error
        }
        guard try hash(partial) == expected else { throw ImportError("\(source.lastPathComponent) did not copy correctly.") }
        try fm.setAttributes([.modificationDate: taken], ofItemAtPath: partial.path)
        try fm.moveItem(at: partial, to: target)
    }

    /// Removes the empty *.sb-* folders macOS and iOS leave behind when saving over a photo.
    static func removeEmptySaveFolders(in folder: URL, minimumAge: TimeInterval = 3600) {
        for item in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where item.lastPathComponent.contains(".sb-") && isFolder(item) {
            var tree = [item], i = 0, removable = true
            while i < tree.count && removable {
                guard let age = try? -attributes(tree[i]).modified.timeIntervalSinceNow, age > minimumAge,
                      let inside = try? fm.contentsOfDirectory(at: tree[i], includingPropertiesForKeys: nil),
                      inside.allSatisfy(isFolder) else { removable = false; break }
                tree += inside
                i += 1
            }
            if removable { tree.reversed().forEach { rmdir($0.path) } }
        }
    }

    static func forgetImported(_ card: Card) throws {
        let log = log(of: card)
        guard fm.fileExists(atPath: log.path) else { return }
        let backup = log.deletingLastPathComponent().appendingPathComponent("\(card.log).\(format(Date(), "yyyyMMdd-HHmmss")).old")
        try fm.moveItem(at: log, to: backup)
        Settings.update(card.id) { $0.lastImport = nil }
    }

    static func run(drive: Drive, card: Card, progress: (Int, Int, String) -> Void) throws -> (copied: Int, warning: String?) {
        let log = log(of: card)
        let text = fm.fileExists(atPath: log.path) ? try String(contentsOf: log, encoding: .utf8) : ""
        let known = Set(text.split(separator: "\n").compactMap { $0.split(separator: " ").first.map(String.init) })

        try fm.createDirectory(at: Settings.stateFolder, withIntermediateDirectories: true)
        let index = Settings.stateFolder.appendingPathComponent((card.log as NSString).deletingPathExtension + "-files.json")
        let read = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: index))) ?? [:]
        var hashes: [String: String] = [:]

        var pending: [(hash: String, url: URL)] = [], seen = known, skipped: [String] = []
        for name in ["DCIM", "SPIDCIM"] {
            let folder = drive.url.appendingPathComponent(name)
            guard isFolder(folder) else { continue }
            for url in try files(in: folder) {
                guard isMedia(url) else {
                    let type = url.pathExtension.lowercased()
                    if !ignored.contains(type) { skipped.append(type) }
                    continue
                }
                let print = try fingerprint(url)
                let h = try read[print] ?? hash(url)
                hashes[print] = h
                if seen.insert(h).inserted { pending.append((h, url)) }
            }
        }
        if hashes != read { try? JSONEncoder().encode(hashes).write(to: index, options: .atomic) }
        let types = Set(skipped).sorted().map { $0.isEmpty ? "no type" : "." + $0 }.joined(separator: ", ")
        let skipWarning = skipped.isEmpty ? nil : "\(skipped.count) file\(skipped.count == 1 ? "" : "s") can't be copied (\(types))."

        if pending.isEmpty {
            let mounted = card.folder.shareURL.flatMap(URL.init(string:)).map { mountedShare($0) != nil } ?? true
            if Settings.cleanUp, mounted, let destination = try? resolve(card.folder) { photoFolders(in: destination).forEach { removeEmptySaveFolders(in: $0) } }
            Settings.update(card.id) { $0.lastImport = Date() }
            return (0, skipWarning)
        }

        let destination = try resolve(card.folder)
        let folders = photoFolders(in: destination)
        if Settings.cleanUp { folders.forEach { removeEmptySaveFolders(in: $0) } }

        let sizes = Set(try pending.map { try attributes($0.url).size })
        var existing = Set<String>()
        for folder in folders {
            for url in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where isMedia(url) && !url.lastPathComponent.hasPrefix(".") {
                if !isFolder(url), sizes.contains(try attributes(url).size) { existing.insert(try hash(url)) }
            }
        }

        if !fm.fileExists(atPath: log.path) { try Data().write(to: log) }
        let out = try FileHandle(forWritingTo: log)
        defer { try? out.close() }
        try out.seekToEnd()

        var copied = 0, newest = Date.distantPast
        for (i, item) in pending.enumerated() {
            progress(i + 1, pending.count, item.url.lastPathComponent)
            let taken = try takenAt(item.url, card: card)
            newest = max(newest, taken)
            if !existing.contains(item.hash) {
                try copy(item.url, to: target(for: item.url, taken: taken, in: destination, byMonth: card.byMonth ?? false), hash: item.hash, taken: taken)
                copied += 1
            }
            try out.write(contentsOf: Data("\(item.hash)  \(item.url.lastPathComponent)\n".utf8))
        }

        let day: TimeInterval = 86400
        let oldest = card.lastImport.map { $0 - day } ?? Date() - 60 * day
        let warning = newest > Date() + day || newest < oldest
            ? "Check the camera's date: the newest photo says \(format(newest, "d MMM yyyy"))." : nil
        Settings.update(card.id) { $0.lastImport = Date() }
        return (copied, [warning, skipWarning].compactMap { $0 }.first)
    }
}

/// The launch agent that opens the app when a volume is mounted.
enum AutoStart {
    static let label = Bundle.main.bundleIdentifier!
    static let startedByAgent = CommandLine.arguments.contains("--agent")
    static var plist: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    @discardableResult
    static func launchctl(_ arguments: String...) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = arguments
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }

    /// Never unloads the agent from a process it started, since that would kill this app.
    /// In that case --agent launches check Settings.autoStart instead.
    static func apply() throws {
        let service = "gui/\(getuid())/\(label)"
        if !Settings.autoStart {
            try? FileManager.default.removeItem(at: plist)
            if !startedByAgent { launchctl("bootout", service) }
            return
        }
        let wanted: NSDictionary = [
            "Label": label,
            "ProgramArguments": [Bundle.main.executablePath!, "--agent"],
            "StartOnMount": true,
        ]
        let current = NSDictionary(contentsOf: plist)
        if current == wanted && launchctl("print", service) == 0 { return }
        try FileManager.default.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: wanted, format: .xml, options: 0).write(to: plist)
        if startedByAgent { return }
        launchctl("bootout", service)
        if launchctl("bootstrap", "gui/\(getuid())", plist.path) != 0 {
            throw ImportError("Could not turn on automatic opening.")
        }
    }
}
