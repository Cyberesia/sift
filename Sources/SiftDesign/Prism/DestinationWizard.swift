import SiftCore
import SwiftUI

public struct DestinationWizard: View {
    let destinations: [DestinationBookmark]
    let activeDestinationID: String?
    let onAddDestination: () -> Void
    let onSelectDestination: (String) -> Void
    let onRemoveDestination: (String) -> Void
    let onCancel: () -> Void
    let onDone: () -> Void

    public init(
        destinations: [DestinationBookmark],
        activeDestinationID: String?,
        onAddDestination: @escaping () -> Void,
        onSelectDestination: @escaping (String) -> Void,
        onRemoveDestination: @escaping (String) -> Void,
        onCancel: @escaping () -> Void,
        onDone: @escaping () -> Void
    ) {
        self.destinations = destinations
        self.activeDestinationID = activeDestinationID
        self.onAddDestination = onAddDestination
        self.onSelectDestination = onSelectDestination
        self.onRemoveDestination = onRemoveDestination
        self.onCancel = onCancel
        self.onDone = onDone
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Choose a home folder", "Choisir un dossier d’accueil"))
                .font(.title3.weight(.semibold))
            Text(tr("Pick the folder files should go inside. Nothing is moved or copied here. You choose move or copy on the next step.", "Choisissez le dossier où les fichiers doivent aller. Rien n’est déplacé ni copié ici. Vous choisirez déplacer ou copier à l’étape suivante."))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            DestinationsPanel(
                destinations: destinations,
                activeDestinationID: activeDestinationID,
                onSelect: onSelectDestination,
                onRemove: onRemoveDestination,
                onAdd: onAddDestination
            )

            HStack {
                Button(tr("Cancel", "Annuler"), role: .cancel, action: onCancel)
                    .prismClickable()
                Spacer()
                Button(tr("Add folder…", "Ajouter un dossier…"), action: onAddDestination)
                    .prismClickable()
                Button(tr("Done", "Terminé")) { onDone() }
                    .buttonStyle(.borderedProminent)
                    .prismClickable()
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
        .frame(minHeight: 420)
        .prismGlass(cornerRadius: 20, padding: 0)
    }
}
