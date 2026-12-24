import SiftCore
import SwiftUI

public struct LibraryToolbar: View {
    @Binding var viewMode: LibraryViewMode
    let assetCount: Int
    let folderCount: Int
    let onAddFolder: () -> Void
    let onOpenSources: () -> Void
    let onSearch: () -> Void
    let statusNote: String

    public init(
        viewMode: Binding<LibraryViewMode>,
        assetCount: Int,
        folderCount: Int,
        onAddFolder: @escaping () -> Void,
        onOpenSources: @escaping () -> Void,
        onSearch: @escaping () -> Void,
        statusNote: String = ""
    ) {
        _viewMode = viewMode
        self.assetCount = assetCount
        self.folderCount = folderCount
        self.onAddFolder = onAddFolder
        self.onOpenSources = onOpenSources
        self.onSearch = onSearch
        self.statusNote = statusNote
    }

    public var body: some View {
        // In a narrow window the counts, then the view picker, go under the buttons, so no button name is cut.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                actions
                Spacer()
                counts(alignment: .trailing)
                    .frame(minWidth: 150, idealWidth: 150, alignment: .trailing)
                viewPicker
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    actions
                    Spacer()
                    viewPicker
                }
                counts(alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) { actions }
                HStack(spacing: 12) {
                    counts(alignment: .leading)
                    Spacer()
                    viewPicker
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .prismGlass(cornerRadius: 16, padding: 0)
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: onAddFolder) {
            Label(tr("Add folder", "Ajouter"), systemImage: "folder.badge.plus")
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
        .prismClickable()

        Button(action: onOpenSources) {
            Label("Sources (\(folderCount))", systemImage: "externaldrive")
        }
        .buttonStyle(.bordered)
        .prismClickable()

        Button(action: onSearch) {
            Label(tr("Search content", "Rechercher"), systemImage: "sparkle.magnifyingglass")
        }
        .buttonStyle(.borderedProminent)
        .help(tr("Find visible content, OCR text, people, labels, and filenames in the indexed catalog (⌘K)", "Trouver ce que montrent les images, le texte lu, les personnes, les labels et les noms de fichiers du catalogue (⌘K)"))
        .keyboardShortcut("k", modifiers: .command)
        .prismClickable()
    }

    private func counts(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(tr("\(assetCount) in the catalog", "\(assetCount) dans le catalogue"))
                .font(.caption)
                .foregroundStyle(.secondary)
            if !statusNote.isEmpty {
                Text(statusNote)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
            }
        }
    }

    private var viewPicker: some View {
        Picker(tr("View", "Vue"), selection: $viewMode) {
            ForEach(LibraryViewMode.allCases) { mode in
                Label(mode.label, systemImage: mode.systemImage)
                    .tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 230)
        .prismClickable()
    }
}
