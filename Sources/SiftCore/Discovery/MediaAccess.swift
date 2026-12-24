import Foundation

/// A folder the person chose, with the bookmark that opens it again after a restart.
public struct SavedFolder: Sendable, Equatable {
    public let label: String
    public let bookmarkData: Data

    public init(label: String, bookmarkData: Data) {
        self.label = label
        self.bookmarkData = bookmarkData
    }

    /// Where the folder was when it was saved. The bookmark holds it, so no disk is touched.
    var savedPath: String? {
        URL.resourceValues(forKeys: [.pathKey], fromBookmarkData: bookmarkData)?.path
    }
}

/// Keeps the sandbox open on a saved folder for as long as this object exists.
/// The sandbox forgets every folder when Sift quits. Until its bookmark is opened again, a file in it cannot be read.
public final class MediaAccess: Sendable {
    private let folder: URL

    fileprivate init?(folder: URL) {
        #if os(macOS)
        guard folder.startAccessingSecurityScopedResource() else { return nil }
        #endif
        self.folder = folder
    }

    deinit {
        #if os(macOS)
        folder.stopAccessingSecurityScopedResource()
        #endif
    }
}

/// Opens the saved folder that holds a file, away from the main thread: a network disk that no longer answers
/// can hold the call for a minute, and pointing at a file must not freeze the app.
public actor MediaAccessOpener {
    public static let shared = MediaAccessOpener()

    /// One call at a time for each folder, so a silent disk holds one thread, however many of its files are pointed at.
    private var running: [Data: Task<URL?, Never>] = [:]

    /// Nil when no saved folder holds the file, or when none can be opened.
    public func open(file: URL, sourceLabel: String, folders: [SavedFolder]) async -> MediaAccess? {
        for folder in Self.candidates(for: file, sourceLabel: sourceLabel, in: folders) {
            if let url = await resolve(folder.bookmarkData), let access = MediaAccess(folder: url) {
                return access
            }
        }
        return nil
    }

    /// The folders that may hold the file: the closest one first, then the one the file was found in, whose
    /// bookmark still opens it when the folder was moved or renamed since.
    static func candidates(for file: URL, sourceLabel: String, in folders: [SavedFolder]) -> [SavedFolder] {
        let path = file.path
        let holding = folders
            .compactMap { folder in folder.savedPath.map { (folder: folder, path: $0) } }
            .filter { path.hasPrefix($0.path == "/" ? "/" : $0.path + "/") }
            .sorted { $0.path.count > $1.path.count }
            .map(\.folder)
        return holding + folders.filter { $0.label == sourceLabel && !holding.contains($0) }
    }

    private func resolve(_ bookmark: Data) async -> URL? {
        if let task = running[bookmark] { return await task.value }
        let task = Task {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: Self.resolveNow(bookmark))
                }
            }
        }
        running[bookmark] = task
        let url = await task.value
        running[bookmark] = nil
        return url
    }

    /// Never mounts a disk nor asks anything. A bookmark macOS calls stale still opens its folder.
    private static func resolveNow(_ bookmark: Data) -> URL? {
        #if os(macOS)
        let options: URL.BookmarkResolutionOptions = [.withSecurityScope, .withoutUI, .withoutMounting]
        #else
        let options: URL.BookmarkResolutionOptions = [.withoutUI]
        #endif
        var isStale = false
        return try? URL(resolvingBookmarkData: bookmark, options: options, relativeTo: nil, bookmarkDataIsStale: &isStale)
    }
}
