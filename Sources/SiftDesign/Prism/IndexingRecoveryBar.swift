import SiftCore
import SwiftUI

public struct IndexingRecoveryBar: View {
    let phaseLabel: String
    let pendingAnalysisCount: Int
    let onContinue: () -> Void
    let onResetAI: () -> Void
    let onDismiss: () -> Void
    @State private var confirm: SiftConfirm?

    public init(
        phaseLabel: String,
        pendingAnalysisCount: Int,
        onContinue: @escaping () -> Void,
        onResetAI: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.phaseLabel = phaseLabel
        self.pendingAnalysisCount = pendingAnalysisCount
        self.onContinue = onContinue
        self.onResetAI = onResetAI
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: 10) {
            recoveryButton(
                continueTitle,
                icon: "play.fill",
                prominent: true,
                action: onContinue
            )
            recoveryButton(tr("Reset AI tags", "Effacer les tags IA"), icon: "arrow.counterclockwise", prominent: false) {
                confirm = SiftConfirm(
                    title: tr("Clear the tags?", "Effacer les tags ?"),
                    message: tr("Saved tags and suggested groups are cleared. The files stay in the catalog, and tagging can run again.", "Les tags enregistrés et les groupes suggérés sont retirés. Les fichiers restent au catalogue, et l’étiquetage peut recommencer."),
                    confirmTitle: tr("Clear tags", "Effacer les tags"),
                    run: onResetAI
                )
            }
            recoveryButton(tr("Clear", "Effacer"), icon: "xmark", prominent: false) {
                confirm = SiftConfirm(
                    title: tr("Dismiss this status?", "Fermer ce message ?"),
                    message: tr("The status bar goes away. The catalog is not changed.", "La barre disparaît. Le catalogue n’est pas modifié."),
                    confirmTitle: tr("Dismiss", "Fermer"),
                    destructive: false,
                    run: onDismiss
                )
            }
        }
        .siftConfirming($confirm)
    }

    private var continueTitle: String {
        if pendingAnalysisCount > 0 {
            return tr("Continue AI (\(pendingAnalysisCount))", "Continuer l’IA (\(pendingAnalysisCount))")
        }
        return tr("Continue", "Continuer")
    }

    private func recoveryButton(
        _ title: String,
        icon: String,
        prominent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 32)
                .contentShape(Capsule())
        }
        #if os(macOS)
        .buttonStyle(.bordered)
        .tint(prominent ? PrismTheme.accent : nil)
        #endif
        .prismClickable()
    }
}
