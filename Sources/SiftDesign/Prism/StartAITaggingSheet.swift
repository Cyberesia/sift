import SiftCore
import SwiftUI

public struct StartAITaggingSheet: View {
    @Binding var dontAskAgain: Bool
    let pendingCount: Int
    let onLater: () -> Void
    let onStart: () -> Void

    public init(
        dontAskAgain: Binding<Bool>,
        pendingCount: Int,
        onLater: @escaping () -> Void,
        onStart: @escaping () -> Void
    ) {
        _dontAskAgain = dontAskAgain
        self.pendingCount = pendingCount
        self.onLater = onLater
        self.onStart = onStart
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Enable content search?", "Activer la recherche de contenu ?"))
                .font(.title3.weight(.semibold))
            Text(tr("Sift has cataloged the files. The next optional step analyzes \(pendingCount.grouped) remaining items on-device so searches like “cat”, “beach”, visible text, and similar photos can find their content—not only filenames.",
                    "Sift a catalogué les fichiers. L’étape suivante, facultative, analyse \(frPlural(pendingCount, "l’élément restant", "les \(pendingCount.grouped) éléments restants")) sur ce Mac. Des recherches comme « cat », « beach », un texte visible ou des photos semblables trouvent alors le contenu, pas seulement le nom."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Label(tr("Media stays on this Mac. You can keep browsing while analysis runs.", "Les médias restent sur ce Mac. Vous pouvez continuer à parcourir pendant l’analyse."), systemImage: "lock.shield")
                .font(.caption)
                .foregroundStyle(PrismTheme.textSecondary)
            Toggle(tr("Don’t ask again", "Ne plus demander"), isOn: $dontAskAgain)
            HStack {
                Button(tr("Use filename search for now", "Recherche par nom pour l’instant"), action: onLater)
                    .prismClickable()
                Spacer()
                Button(tr("Analyze for content search", "Analyser le contenu"), action: onStart)
                    .buttonStyle(.borderedProminent)
                    .prismClickable()
            }
        }
        .padding(24)
        .frame(width: 510)
        .prismGlass(cornerRadius: 20, padding: 0)
    }
}
