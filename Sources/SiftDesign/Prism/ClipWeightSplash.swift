import SiftCore
import SwiftUI

/// First-launch card shown while the visual-search weights download.
public struct ClipWeightSplash: View {
    let progress: ClipWeightProgress
    let errorMessage: String?
    let onRetry: () -> Void
    let onContinue: () -> Void

    public init(
        progress: ClipWeightProgress,
        errorMessage: String?,
        onRetry: @escaping () -> Void,
        onContinue: @escaping () -> Void
    ) {
        self.progress = progress
        self.errorMessage = errorMessage
        self.onRetry = onRetry
        self.onContinue = onContinue
    }

    public var body: some View {
        ZStack {
            PrismTheme.dominant.opacity(0.94)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text(tr("Setting up visual search", "Mise en place de la recherche visuelle"))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(PrismTheme.textPrimary)
                Text(tr("Sift is downloading a local model once, about 289 MB. It matches a phrase with what is in a photo or video — “red bicycle”, “beach at sunset” — instead of only the file name.", "Sift télécharge une seule fois un modèle local, environ 289 Mo. Il rapproche une phrase de ce que montre une photo ou une vidéo, comme « red bicycle » ou « beach at sunset », et pas seulement du nom du fichier. Il comprend mieux l’anglais que le français."))
                    .font(.body)
                    .foregroundStyle(PrismTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Label(tr("Your photos, videos, and searches stay on this Mac. This download is only the model.", "Vos photos, vos vidéos et vos recherches restent sur ce Mac. Seul le modèle est téléchargé."), systemImage: "lock.shield")
                    .font(.callout)
                    .foregroundStyle(PrismTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let errorMessage {
                    Text(errorMessage)
                        .font(.callout)
                        .foregroundStyle(PrismTheme.accentSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button(tr("Continue without visual search", "Continuer sans recherche visuelle"), action: onContinue)
                            .prismClickable()
                        Spacer()
                        Button(tr("Try again", "Réessayer"), action: onRetry)
                            .buttonStyle(.borderedProminent)
                            .prismClickable()
                    }
                } else {
                    ProgressView(value: progress.fraction)
                        .tint(PrismTheme.accent)
                        .accessibilityLabel(tr("Visual model download", "Téléchargement du modèle visuel"))
                    Text(progress.statusLine)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(PrismTheme.textPrimary)
                    Text(tr("You can keep this window open. Search by file name still works after the download.", "Vous pouvez laisser cette fenêtre ouverte. La recherche par nom de fichier marche aussi après le téléchargement."))
                        .font(.caption)
                        .foregroundStyle(PrismTheme.textTertiary)
                }
            }
            .padding(28)
            .frame(maxWidth: 520)
            .prismGlass(cornerRadius: 28, padding: 0)
        }
    }
}
