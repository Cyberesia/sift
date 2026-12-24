import Foundation
import Testing
@testable import SiftCore

@Test func aFileIsOpenedThroughTheClosestSavedFolder() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("sift-access-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    // Real folders: a bookmark can only be made for one that exists.
    let folders = try ["Photos", "Photos 2", "Photos/2026"].map { name in
        let url = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return SavedFolder(label: url.lastPathComponent, bookmarkData: try url.bookmarkData())
    }
    let photos = try #require(folders[0].savedPath)
    func opened(_ path: String, foundIn label: String) -> [String] {
        MediaAccessOpener.candidates(for: URL(fileURLWithPath: path), sourceLabel: label, in: folders).map(\.label)
    }
    #expect(opened(photos + "/2026/lake.jpg", foundIn: "Photos") == ["2026", "Photos"])
    // "Photos 2" starts with the same letters but is another folder.
    #expect(opened(photos + " 2/lake.jpg", foundIn: "Photos 2") == ["Photos 2"])
    // Moved since the scan: the folder the file was found in is still tried.
    #expect(opened("/Volumes/Old/Photos/lake.jpg", foundIn: "Photos") == ["Photos"])
    #expect(opened("/Volumes/Old/Music/song.mp3", foundIn: "Music").isEmpty)
}
