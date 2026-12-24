import SiftCore
import SwiftUI

public struct ReorganizeWorkspaceView: View {
    @Binding var transferMode: FileTransferMode
    let destinations: [DestinationBookmark]
    let activeDestinationID: String?
    let activeDestinationName: String
    let pendingCount: Int
    let hasSelectedAsset: Bool
    let batchSelectionCount: Int
    let ruleSuggestions: [OrganizeRuleSuggestion]
    let onSelectDestination: (String) -> Void
    let onRemoveDestination: (String) -> Void
    let onAddDestination: () -> Void
    let onMoveToPhotos: () -> Void
    let onMoveToVideos: () -> Void
    let onMoveToGather: () -> Void
    let onStartDiscover: () -> Void
    let planItems: [OrganizePlanItem]
    let onPreviewPlan: () -> Void
    let onApproveSafe: () -> Void
    @State private var confirm: SiftConfirm?
    let destinationPath: String
    let filingNote: String
    let transferChoiceConfirmed: Bool

    public init(
        transferMode: Binding<FileTransferMode>,
        destinations: [DestinationBookmark],
        activeDestinationID: String?,
        activeDestinationName: String,
        pendingCount: Int,
        hasSelectedAsset: Bool,
        batchSelectionCount: Int = 0,
        ruleSuggestions: [OrganizeRuleSuggestion] = [],
        onSelectDestination: @escaping (String) -> Void,
        onRemoveDestination: @escaping (String) -> Void,
        onAddDestination: @escaping () -> Void,
        onMoveToPhotos: @escaping () -> Void,
        onMoveToVideos: @escaping () -> Void,
        onMoveToGather: @escaping () -> Void,
        onStartDiscover: @escaping () -> Void,
        planItems: [OrganizePlanItem] = [],
        onPreviewPlan: @escaping () -> Void = {},
        onApproveSafe: @escaping () -> Void = {},
        destinationPath: String = "",
        filingNote: String = "",
        transferChoiceConfirmed: Bool = false
    ) {
        _transferMode = transferMode
        self.destinations = destinations
        self.activeDestinationID = activeDestinationID
        self.activeDestinationName = activeDestinationName
        self.pendingCount = pendingCount
        self.hasSelectedAsset = hasSelectedAsset
        self.batchSelectionCount = batchSelectionCount
        self.ruleSuggestions = ruleSuggestions
        self.onSelectDestination = onSelectDestination
        self.onRemoveDestination = onRemoveDestination
        self.onAddDestination = onAddDestination
        self.onMoveToPhotos = onMoveToPhotos
        self.onMoveToVideos = onMoveToVideos
        self.onMoveToGather = onMoveToGather
        self.onStartDiscover = onStartDiscover
        self.planItems = planItems
        self.onPreviewPlan = onPreviewPlan
        self.onApproveSafe = onApproveSafe
        self.destinationPath = destinationPath
        self.filingNote = filingNote
        self.transferChoiceConfirmed = transferChoiceConfirmed
    }

    private var blocker: OrganizeBlocker? {
        OrganizeBlocker.first(hasDestination: activeDestinationID != nil, transferChosen: transferChoiceConfirmed)
    }

    private var canTransfer: Bool {
        activeDestinationID != nil && (hasSelectedAsset || batchSelectionCount > 0)
    }

    private var selectionLabel: String {
        if batchSelectionCount > 0 {
            return tr("\(batchSelectionCount) selected in Library (⌘-click)", frPlural(batchSelectionCount, "l’élément sélectionné", "les \(batchSelectionCount) éléments sélectionnés"))
        }
        if hasSelectedAsset {
            return tr("1 item selected", "l’élément sélectionné")
        }
        return tr("Select items in Library (⌘-click) or pick one asset", "la sélection")
    }

    private var readyCount: Int {
        planItems.filter { !$0.blocked }.count
    }

    private var heldCount: Int {
        planItems.filter(\.blocked).count
    }

    private var approveTitle: String {
        let name = activeDestinationName.isEmpty ? tr("the folder", "le dossier") : activeDestinationName
        if let blocker { return blocker.instruction }
        guard readyCount > 0 else { return tr("Nothing new to file", "Rien de nouveau à ranger") }
        switch transferMode {
        case .move:
            return tr("Move \(readyCount.grouped) files into \(name)", "Déplacer \(readyCount.grouped) \(frPlural(readyCount, "fichier", "fichiers")) dans \(name)")
        case .copy:
            return tr("Copy \(readyCount.grouped) files into \(name)", "Copier \(readyCount.grouped) \(frPlural(readyCount, "fichier", "fichiers")) dans \(name)")
        case .copyThenConfirmDelete:
            return tr("Copy \(readyCount.grouped) files into \(name), then ask", "Copier \(readyCount.grouped) \(frPlural(readyCount, "fichier", "fichiers")) dans \(name), puis demander")
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("Organize", "Organiser"))
                        .font(.title2.weight(.semibold))
                    Text(tr("Three steps. Nothing is moved or copied until you press the button at the end.", "Trois étapes. Rien n’est déplacé ni copié avant que vous appuyiez sur le bouton de la fin."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                stepHeader("1", tr("Where should the files go?", "Où doivent aller les fichiers ?"))
                DestinationsPanel(
                    destinations: destinations,
                    activeDestinationID: activeDestinationID,
                    onSelect: onSelectDestination,
                    onRemove: onRemoveDestination,
                    onAdd: onAddDestination
                )
                if activeDestinationName.isEmpty {
                    Text(tr("Add a folder. Files will go inside it, not in the folder above.", "Ajoutez un dossier. Les fichiers iront dedans, pas dans le dossier du dessus."))
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else {
                    Text(destinationPath.isEmpty
                         ? tr("Inside “\(activeDestinationName)”.", "Dans « \(activeDestinationName) ».")
                         : tr("Inside “\(activeDestinationName)” — \(destinationPath)", "Dans « \(activeDestinationName) » — \(destinationPath)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                stepHeader("2", tr("What should happen to the originals?", "Que doit-il arriver aux originaux ?"))
                Text(transferChoiceConfirmed
                     ? transferMode.stepDetail
                     : tr("Pick one. Copy is not assumed.", "Choisissez une carte. Rien n’est choisi d’avance."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(FileTransferMode.allCases) { option in
                        transferChoice(option)
                    }
                }

                stepHeader("3", tr("Review, then file", "Revoir, puis ranger"))
                if !filingNote.isEmpty {
                    Text(filingNote)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(planItems.isEmpty
                     ? tr("Review the list before anything changes.", "Revoyez la liste avant que quoi que ce soit ne change.")
                     : tr("\(readyCount.grouped) waiting · \(heldCount.grouped) left as they are.", "\(readyCount.grouped) en attente · \(heldCount.grouped) \(frPlural(heldCount, "laissé", "laissés")) en place."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if readyCount > 0 {
                    inlinePlan
                }
                if !ruleSuggestions.isEmpty {
                    Text(tr("\(ruleSuggestions.count.grouped) inbox items match a rule you already saved.", "\(ruleSuggestions.count.grouped) \(frPlural(ruleSuggestions.count, "élément de l’Inbox correspond", "éléments de l’Inbox correspondent")) à une règle déjà enregistrée."))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                HStack(spacing: 10) {
                    Button(tr("Review the list", "Revoir la liste"), action: onPreviewPlan)
                        .prismClickable()
                    Button(approveTitle) {
                        confirm = SiftConfirm(
                            title: tr("Change these files?", "Changer ces fichiers ?"),
                            message: tr("\(approveTitle). Nothing else is touched. A recent transfer can be undone from Settings while the file is still at the destination.", "\(approveTitle). Rien d’autre n’est touché. Un transfert récent peut s’annuler dans les Réglages tant que le fichier est encore dans la destination."),
                            confirmTitle: approveTitle,
                            destructive: transferMode == .move
                        ) {
                            onApproveSafe()
                        }
                    }
                        .buttonStyle(.borderedProminent)
                        .disabled(blocker != nil || readyCount == 0)
                        .prismClickable()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Or place only the files you selected", "Ou ne placer que les fichiers sélectionnés"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(selectionCaption)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    HStack(spacing: 14) {
                        dropZone(title: "Photos", icon: "photo", bucket: "Photos", action: onMoveToPhotos)
                        dropZone(title: "Videos", icon: "film", bucket: "Videos", action: onMoveToVideos)
                        dropZone(title: "Gather", icon: "tray", bucket: "Gather", action: onMoveToGather)
                    }
                }

                HStack {
                    Text(tr("\(pendingCount.grouped) files in the catalog", "\(pendingCount.grouped) \(frPlural(pendingCount, "fichier", "fichiers")) au catalogue"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(tr("Find more files", "Trouver d’autres fichiers"), action: onStartDiscover)
                        .buttonStyle(.bordered)
                        .prismClickable()
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .siftConfirming($confirm)
    }

    private var selectionCaption: String {
        guard transferChoiceConfirmed else {
            return tr("Choose move or copy above before placing a selection.", "Choisissez déplacer ou copier ci-dessus avant de placer une sélection.")
        }
        if activeDestinationName.isEmpty {
            return tr("Choose a destination folder first.", "Choisissez d’abord un dossier de destination.")
        }
        let moves = transferMode == .move
        let verb = moves ? tr("Move", "Déplacer") : tr("Copy", "Copier")
        if !canTransfer {
            return tr("Select files in Library, then \(verb.lowercased()) them into a folder inside “\(activeDestinationName)”.",
                      "Sélectionnez des fichiers dans la Bibliothèque, puis \(moves ? "déplacez" : "copiez")-les dans un dossier de « \(activeDestinationName) ».")
        }
        return tr("\(verb) \(selectionLabel) into “\(activeDestinationName)”.", "\(verb) \(selectionLabel) dans « \(activeDestinationName) ».")
    }

    private func stepHeader(_ number: String, _ title: String) -> some View {
        HStack(spacing: 8) {
            Text(number)
                .font(.caption.weight(.bold).monospacedDigit())
                .frame(width: 22, height: 22)
                .background(PrismTheme.accent, in: Circle())
                .foregroundStyle(.white)
            Text(title)
                .font(.headline)
            if blocker?.step == Int(number) {
                Text(tr("Next", "À faire"))
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.orange.opacity(0.25)))
                    .foregroundStyle(.orange)
            }
        }
    }

    private var inlinePlan: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(planItems.filter { !$0.blocked }.prefix(5)) { item in
                HStack(spacing: 8) {
                    Text(item.fileName)
                        .lineLimit(1)
                    Image(systemName: "arrow.right")
                        .foregroundStyle(.tertiary)
                    Text(item.proposedFolder)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Spacer()
                }
                .font(.caption)
            }
            if readyCount > 5 {
                Text(tr("+ \((readyCount - 5).grouped) more in Review the list", "+ \((readyCount - 5).grouped) \(frPlural(readyCount - 5, "autre", "autres")) dans Revoir la liste"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(PrismTheme.wash.opacity(0.04)))
    }

    private func transferChoice(_ option: FileTransferMode) -> some View {
        let selected = transferChoiceConfirmed && transferMode == option
        return Button {
            transferMode = option
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(option.stepTitle)
                    .font(.subheadline.weight(.semibold))
                Text(option.stepDetail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(selected ? PrismTheme.accentSoft : PrismTheme.wash.opacity(0.05))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(selected ? PrismTheme.accent : PrismTheme.wash.opacity(0.08), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .prismClickable()
    }

    private func dropZone(
        title: String,
        icon: String,
        bucket: String,
        action: @escaping () -> Void
    ) -> some View {
        let enabled = canTransfer && transferChoiceConfirmed
        let verb = transferMode == .move ? tr("Move", "Déplacer") : tr("Copy", "Copier")
        return Button {
            confirm = SiftConfirm(
                title: tr("\(verb) the selected files?", "\(verb) les fichiers sélectionnés ?"),
                message: tr("\(verb) the selection into \(bucket), inside \(activeDestinationName). Other files stay where they are.", "\(verb) la sélection dans \(bucket), à l’intérieur de \(activeDestinationName). Les autres fichiers restent où ils sont."),
                confirmTitle: tr("\(verb) into \(bucket)", "\(verb) dans \(bucket)"),
                destructive: transferMode == .move,
                run: action
            )
        } label: {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title)
                Text(title)
                    .font(.headline)
                Text(activeDestinationName.isEmpty ? tr("Choose a folder first", "Choisissez d’abord un dossier") : tr("\(verb) into \(bucket)", "\(verb) dans \(bucket)"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 18).fill(PrismTheme.wash.opacity(enabled ? 0.1 : 0.04)))
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .prismClickable()
    }
}
