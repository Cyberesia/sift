import SiftCore
import SwiftUI

/// Opens a file's folder before the preview is built, and keeps it open while the preview is shown.
/// A player or a document page that starts without the access stays empty: neither one tries again.
public struct MediaAccessReader<Content: View>: View {
    let asset: MediaAssetSummary
    let mediaAccess: (MediaAssetSummary) async -> MediaAccess?
    @ViewBuilder let content: (_ isReadable: Bool) -> Content

    @State private var opened: OpenedMedia?

    public init(
        asset: MediaAssetSummary,
        mediaAccess: @escaping (MediaAssetSummary) async -> MediaAccess?,
        @ViewBuilder content: @escaping (_ isReadable: Bool) -> Content
    ) {
        self.asset = asset
        self.mediaAccess = mediaAccess
        self.content = content
    }

    public var body: some View {
        content(opened?.fileURL == asset.fileURL)
            .task(id: asset.fileURL) {
                let access = await mediaAccess(asset)
                guard !Task.isCancelled else { return }
                opened = OpenedMedia(fileURL: asset.fileURL, access: access)
            }
            .onDisappear { opened = nil }
    }
}

/// A file that is ready to be read. `access` is nil when no saved folder could be opened; the preview is then
/// tried anyway, because Sift can read some files without one.
struct OpenedMedia {
    let fileURL: URL
    let access: MediaAccess?
}
