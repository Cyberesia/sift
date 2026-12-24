import SiftCore
import SwiftUI

/// A change that waits for an explicit yes. Cancel leaves everything as it is.
public struct SiftConfirm: Identifiable {
    public let id = UUID()
    public var title: String
    public var message: String
    public var confirmTitle: String
    public var destructive: Bool
    public var run: () -> Void

    public init(
        title: String,
        message: String,
        confirmTitle: String,
        destructive: Bool = true,
        run: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.destructive = destructive
        self.run = run
    }
}

extension View {
    public func siftConfirming(_ confirm: Binding<SiftConfirm?>) -> some View {
        alert(
            confirm.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { confirm.wrappedValue != nil },
                set: { if !$0 { confirm.wrappedValue = nil } }
            ),
            presenting: confirm.wrappedValue
        ) { pending in
            Button(pending.confirmTitle, role: pending.destructive ? .destructive : nil) {
                pending.run()
            }
            Button(tr("Cancel", "Annuler"), role: .cancel) {}
        } message: { pending in
            Text(pending.message)
        }
    }
}

/// Reset asks which side to clear. Both start off, so a click cannot wipe anything by itself.
public struct SiftResetSheet: View {
    @Binding var resetLibrary: Bool
    @Binding var resetSettings: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void

    public init(
        resetLibrary: Binding<Bool>,
        resetSettings: Binding<Bool>,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        _resetLibrary = resetLibrary
        _resetSettings = resetSettings
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Reset", "Réinitialiser"))
                .font(.title2.weight(.semibold))
                .foregroundStyle(PrismTheme.textPrimary)
            Text(tr("Choose what to clear. Nothing is erased until you confirm. Files already on this Mac are not deleted.", "Choisissez ce qu’il faut effacer. Rien n’est effacé avant votre confirmation. Les fichiers de ce Mac ne sont pas supprimés."))
                .font(.subheadline)
                .foregroundStyle(PrismTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle(isOn: $resetLibrary) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("Library", "Bibliothèque"))
                        .font(.body.weight(.semibold))
                    Text(tr("Erases the catalog, thumbnails, and transfer history. Photos, audio, video, and documents stay in their folders. Discover is empty until you scan again.", "Efface le catalogue, les vignettes et l’historique des transferts. Photos, audio, vidéos et documents restent dans leurs dossiers. Découvrir est vide jusqu’au prochain scan."))
                        .font(.caption)
                        .foregroundStyle(PrismTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.switch)
            .prismClickable()

            Toggle(isOn: $resetSettings) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("Settings", "Réglages"))
                        .font(.body.weight(.semibold))
                    Text(tr("Forgets source folders, destinations, what to look for, and the move-or-copy choice. The Jev key stays in the Keychain.", "Oublie les dossiers sources, les destinations, quoi chercher et le choix déplacer ou copier. La clé Jev reste dans le trousseau."))
                        .font(.caption)
                        .foregroundStyle(PrismTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.switch)

            HStack {
                Button(tr("Cancel", "Annuler"), action: onCancel)
                    .prismClickable()
                Spacer()
                Button(tr("Reset what I chose", "Effacer ce que j’ai choisi"), action: onConfirm)
                    .buttonStyle(.borderedProminent)
                    .disabled(!resetLibrary && !resetSettings)
                    .prismClickable()
            }
        }
        .padding(24)
        .frame(width: 520)
        .background(PrismTheme.dominantGradient)
    }
}
