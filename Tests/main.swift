import AppKit

let fm = FileManager.default
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let camera = root.appendingPathComponent("camera"), photos = camera.appendingPathComponent("DCIM/100TEST")
let recently = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down) - 10 * 86400)
var failures = 0

func check(_ name: String, _ passed: Bool, _ detail: Any = "") {
    print(passed ? "✓" : "✗ FAILED:", name, passed ? "" : detail)
    if !passed { failures += 1 }
}

func folder(_ name: String) -> URL {
    let url = root.appendingPathComponent(name)
    try! fm.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

func write(_ data: Data, _ url: URL, date: Date = recently) {
    try! data.write(to: url)
    try! fm.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
}

func noise(_ size: Int) -> Data { Data((0..<size).map { _ in UInt8.random(in: 0...255) }) }

func names(in url: URL) -> [String] {
    (fm.enumerator(atPath: url.path)?.allObjects as! [String]).filter { !isFolder(url.appendingPathComponent($0)) }.sorted()
}

func stamp(_ date: Date, _ pattern: String = "yyyy-MM-dd_HHmmss") -> String { Engine.format(date, pattern) }

let drive = Drive(url: camera, id: "test/1", size: 1)
var card = Card(id: "test/1", name: "Test camera", log: "test.txt")

func run() -> (copied: Int, warning: String?) { try! Engine.run(drive: drive, card: card) { _, _, _ in } }

Settings.store.set(folder("state").path, forKey: "stateFolder")
try! fm.createDirectory(at: photos, withIntermediateDirectories: true)

print("First import")
let destination = folder("photos")
card.folder = Folder(path: destination.path)
Settings.cards = [card]
let jpg = noise(200_000), heic = noise(90_000), video = noise(400_000)
write(jpg, photos.appendingPathComponent("A.JPG"))
write(noise(300_000), photos.appendingPathComponent("A.CR2"))
write(heic, photos.appendingPathComponent("B.HEIC"))
write(video, photos.appendingPathComponent("C.AVI"))
write(video, photos.appendingPathComponent("C copy.AVI"))
write(noise(10), photos.appendingPathComponent("A.THM"))
write(noise(10), photos.appendingPathComponent("odd.xyz"))
write(noise(10), photos.appendingPathComponent(".hidden.jpg"))
// Already in the folder: one photo in a month folder, and one inside a library that is not ours to look at
write(heic, folder("photos/2026/09").appendingPathComponent("mine.heic"))
write(jpg, folder("photos/Photos Library.photoslibrary").appendingPathComponent("x.jpg"))
let saveFolders = ["photos/a.jpg.sb-1", "photos/2026/09/b.jpg.sb-2", "photos/Private/c.jpg.sb-3"].map(folder)
for url in saveFolders { try! fm.setAttributes([.modificationDate: Date() - 9999], ofItemAtPath: url.path) }

var result = run()
check("copies photos, RAW files and videos, but no duplicates", result.copied == 3, result.copied)
check("names files by date", fm.fileExists(atPath: destination.appendingPathComponent("\(stamp(recently))_A.JPG").path), names(in: destination))
check("mentions the files it can't copy", result.warning == "1 file can't be copied (.xyz).", result.warning ?? "no warning")
check("copies are identical and keep their date", {
    let copy = destination.appendingPathComponent("\(stamp(recently))_A.JPG")
    return try! Data(contentsOf: copy) == jpg && Engine.attributes(copy).modified == recently
}())
check("leaves nothing half-copied behind", !names(in: destination).contains { $0.hasSuffix(".partial") })
check("does not change the camera", names(in: photos).count == 8, names(in: photos))

print("Later imports")
check("copies nothing twice", run().copied == 0)
check("leaves other people's folders alone by default", saveFolders.allSatisfy(isFolder))
Settings.cleanUp = true
_ = run()
check("cleans up only next to the photos when asked to", saveFolders.map(isFolder) == [false, false, true], saveFolders.map(isFolder))
var tail = jpg
tail[tail.count - 1] ^= 1
write(tail, photos.appendingPathComponent("A.JPG"))
check("does not read all of a known file again", run().copied == 0)
write(noise(200_000), photos.appendingPathComponent("A.JPG"))
check("copies a new photo that reuses a name, size and date", run().copied == 1)
check("gives it a name of its own", fm.fileExists(atPath: destination.appendingPathComponent("\(stamp(recently))_A-2.JPG").path), names(in: destination))
write(Data("{broken".utf8), root.appendingPathComponent("state/test-files.json"))
check("recovers from a damaged index", run().copied == 0)

print("Settings")
let monthly = folder("monthly")
card.folder = Folder(path: monthly.path)
card.byMonth = true
try! Engine.forgetImported(card)
check("copies everything again into a new folder", run().copied == 4)
check("sorts by month when asked to", names(in: monthly).allSatisfy { $0.hasPrefix(stamp(recently, "yyyy/MM/")) }, names(in: monthly))
card.folder = Folder(path: root.appendingPathComponent("missing").path)
write(noise(100), photos.appendingPathComponent("D.JPG"))
check("fails if the folder is missing", (try? Engine.run(drive: drive, card: card) { _, _, _ in }) == nil)
card.folder = Folder(path: monthly.path)
check("and copies the photo once it is back", run().copied == 1)
write(noise(100), photos.appendingPathComponent("E.JPG"), date: Date() + 400 * 86400)
check("warns about a wrong camera date", run().warning?.hasPrefix("Check the camera's date") == true)
card.clockFixBefore = recently + 1
card.clockFixDays = 3
check("corrects the dates of a camera with a wrong clock", try! Engine.takenAt(photos.appendingPathComponent("A.JPG"), card: card) == Calendar.current.date(byAdding: .day, value: 3, to: recently))
Settings.store.set(#"[{"id":"old/1","name":"Old","style":"pink","log":"x.txt","folder":{"path":"/tmp"}}]"#, forKey: "cards")
check("reads settings saved without the newer options", Settings.cards.first?.name == "Old" && Settings.cards.first?.byMonth == nil)

print("Designs")
check("have different ids and names", Set(CameraStyle.all.map(\.id)).count == CameraStyle.all.count && Set(CameraStyle.all.map(\.name)).count == CameraStyle.all.count)
check("include the one new cameras start with", CameraStyle.named(Card(id: "", name: "", log: "").style).id == Card(id: "", name: "", log: "").style)

for key in ["stateFolder", "cards", "cleanUp"] { Settings.store.removeObject(forKey: key) }
print(failures == 0 ? "All passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
