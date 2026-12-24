import SiftCore
import SwiftUI

public struct ConfirmDeleteOriginsSheet: View {
    let paths: [String]
    let onKeep: () -> Void
    let onDelete: () -> Void

    public init(paths: [String], onKeep: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.paths = paths
        self.onKeep = onKeep
        self.onDelete = onDelete
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Delete originals?", "Supprimer les originaux ?"))
                .font(.title3.weight(.semibold))
            Text(tr("Copied \(paths.count) file(s). Remove originals from their previous locations?", frPlural(paths.count, "\(paths.count) fichier copié. Retirer l’original de son ancien emplacement ?", "\(paths.count.grouped) fichiers copiés. Retirer les originaux de leur ancien emplacement ?")))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(paths.prefix(8), id: \.self) { path in
                        Text((path as NSString).lastPathComponent)
                            .font(.caption)
                            .lineLimit(1)
                    }
                    if paths.count > 8 {
                        Text(tr("…and \(paths.count - 8) more", "…et \((paths.count - 8).grouped) \(frPlural(paths.count - 8, "autre", "autres"))"))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .frame(maxHeight: 120)
            HStack {
                Button(tr("Keep originals", "Garder les originaux"), action: onKeep)
                    .prismClickable()
                Spacer()
                Button(tr("Delete originals", "Supprimer les originaux"), role: .destructive, action: onDelete)
                    .prismClickable()
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}
