import SiftCore
import SwiftUI

public struct PostOrganizeSuccessSheet: View {
    let assetCount: Int
    let destinationCount: Int
    let activeDestinationName: String
    let onOpenLibrary: () -> Void
    let onOpenOrganize: () -> Void
    let onDismiss: () -> Void

    public init(
        assetCount: Int,
        destinationCount: Int,
        activeDestinationName: String,
        onOpenLibrary: @escaping () -> Void,
        onOpenOrganize: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.assetCount = assetCount
        self.destinationCount = destinationCount
        self.activeDestinationName = activeDestinationName
        self.onOpenLibrary = onOpenLibrary
        self.onOpenOrganize = onOpenOrganize
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label(tr("Files found", "Fichiers trouvés"), systemImage: "checkmark.circle.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.green)

            Text(summaryText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(tr("Nothing was moved or copied. Look through the catalog, or choose the folder they should go into later.", "Rien n’a été déplacé ni copié. Parcourez le catalogue, ou choisissez le dossier où ils iront plus tard."))
                .font(.caption)
                .foregroundStyle(.tertiary)

            HStack {
                Button(tr("Choose where they go", "Choisir où ils vont"), action: onOpenOrganize)
                    .prismClickable()
                Button(tr("Look through them", "Les parcourir"), action: onOpenLibrary)
                    .buttonStyle(.borderedProminent)
                    .prismClickable()
                Spacer()
                Button(tr("Done", "Terminé"), action: onDismiss)
                    .prismClickable()
            }
        }
        .padding(24)
        .frame(width: 440)
        .prismGlass(cornerRadius: 20, padding: 0)
    }

    /// "3 fichiers sont", "1 fichier est".
    private var frenchCount: String {
        "\(assetCount.grouped) " + frPlural(assetCount, "fichier est", "fichiers sont")
    }

    private var summaryText: String {
        if destinationCount == 0 {
            return tr("\(assetCount.grouped) files are in the catalog. They are still in their original folders.", "\(frenchCount) au catalogue, toujours dans \(frPlural(assetCount, "son dossier", "leurs dossiers")) d’origine.")
        }
        if destinationCount == 1 {
            return tr("\(assetCount.grouped) files are in the catalog. Nothing was moved. “\(activeDestinationName)” is only the folder you chose for later.", "\(frenchCount) au catalogue. Rien n’a été déplacé. « \(activeDestinationName) » n’est que le dossier choisi pour plus tard.")
        }
        let active = activeDestinationName.isEmpty ? tr("none selected yet", "pas encore choisi") : activeDestinationName
        return tr("\(assetCount.grouped) files are in the catalog. Nothing was moved. Home folder: \(active).", "\(frenchCount) au catalogue. Rien n’a été déplacé. Dossier d’accueil : \(active).")
    }
}
