import SiftCore
import SwiftUI

public struct MacScanWizard: View {
    let fullDiskAccess: Bool
    let lookingFor: String
    let savedFolderCount: Int
    let onScanMac: () -> Void
    let onChooseLocations: () -> Void
    let onScanSavedFolders: () -> Void
    let onOpenSettings: () -> Void
    let onClose: () -> Void

    public init(
        fullDiskAccess: Bool,
        lookingFor: String = ScanActivityCopy.lookingFor(Set(MediaKind.allCases)),
        savedFolderCount: Int = 0,
        onScanMac: @escaping () -> Void,
        onChooseLocations: @escaping () -> Void,
        onScanSavedFolders: @escaping () -> Void = {},
        onOpenSettings: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.fullDiskAccess = fullDiskAccess
        self.lookingFor = lookingFor
        self.savedFolderCount = savedFolderCount
        self.onScanMac = onScanMac
        self.onChooseLocations = onChooseLocations
        self.onScanSavedFolders = onScanSavedFolders
        self.onOpenSettings = onOpenSettings
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label(tr("Find files on this Mac", "Trouver des fichiers sur ce Mac"), systemImage: "sparkle.magnifyingglass")
                .font(.title2.weight(.semibold))
                .foregroundStyle(PrismTheme.textPrimary)

            Text(lookingFor)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PrismTheme.textPrimary)

            Text(tr("This only builds a catalog. Files stay in their folders. You choose later whether to move or copy them.", "Cela ne fait qu’un catalogue. Les fichiers restent dans leurs dossiers. Vous choisirez plus tard de les déplacer ou de les copier."))
                .font(.subheadline)
                .foregroundStyle(PrismTheme.textSecondary)

            VStack(alignment: .leading, spacing: 8) {
                Label(
                    fullDiskAccess ? tr("Full Disk Access detected", "Accès complet au disque activé") : tr("Full Disk Access is not enabled", "L’accès complet au disque n’est pas activé"),
                    systemImage: fullDiskAccess ? "checkmark.shield.fill" : "lock.shield"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(fullDiskAccess ? .green : .orange)
                Text(fullDiskAccess
                     ? tr("Scan this Mac checks your home folders and mounted disks.", "Scanner ce Mac parcourt vos dossiers personnels et les disques montés.")
                     : tr("Choose folders works now. To scan the whole Mac, allow Full Disk Access and come back.", "Choisir des dossiers marche déjà. Pour scanner tout le Mac, autorisez l’accès complet au disque, puis revenez."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))

            Label(
                tr("Always skipped: macOS system trees, apps, caches, .git, node_modules, DerivedData, .build, Pods, and package bundles.", "Toujours ignorés : dossiers système de macOS, apps, caches, .git, node_modules, DerivedData, .build, Pods et paquets."),
                systemImage: "checkmark.shield"
            )
            .font(.caption)
            .foregroundStyle(PrismTheme.textSecondary)

            if savedFolderCount > 0 {
                Text(tr("\(savedFolderCount) saved folder\(savedFolderCount == 1 ? "" : "s") can be scanned again without opening Finder. That picks up new files and finishes a scan you stopped.",
                        "\(savedFolderCount) \(frPlural(savedFolderCount, "dossier enregistré peut être rescanné", "dossiers enregistrés peuvent être rescannés")) sans ouvrir le Finder. Cela trouve les nouveaux fichiers et finit un scan interrompu."))
                    .font(.caption)
                    .foregroundStyle(PrismTheme.textSecondary)
            }

            HStack {
                Button(tr("Cancel", "Annuler"), action: onClose)
                    .prismClickable()
                Spacer()
                if savedFolderCount > 0 {
                    Button(tr("Scan saved folders", "Scanner les dossiers enregistrés"), action: onScanSavedFolders)
                        .buttonStyle(.borderedProminent)
                        .prismClickable()
                }
                if !fullDiskAccess {
                    Button(tr("Enable Full Disk Access", "Activer l’accès complet au disque"), action: onOpenSettings)
                        .prismClickable()
                }
                if fullDiskAccess {
                    Button(tr("Choose folders", "Choisir des dossiers"), action: onChooseLocations)
                        .buttonStyle(.bordered)
                        .prismClickable()
                    if savedFolderCount > 0 {
                        Button(tr("Scan this Mac", "Scanner ce Mac"), action: onScanMac)
                            .buttonStyle(.bordered)
                            .prismClickable()
                    } else {
                        Button(tr("Scan this Mac", "Scanner ce Mac"), action: onScanMac)
                            .buttonStyle(.borderedProminent)
                            .prismClickable()
                    }
                } else if savedFolderCount == 0 {
                    Button(tr("Choose folders", "Choisir des dossiers"), action: onChooseLocations)
                        .buttonStyle(.borderedProminent)
                        .prismClickable()
                } else {
                    Button(tr("Choose folders", "Choisir des dossiers"), action: onChooseLocations)
                        .buttonStyle(.bordered)
                        .prismClickable()
                }
            }
        }
        .padding(24)
        .frame(width: SiftLanguage.isFrench ? 760 : 640)
        .background(PrismTheme.dominantGradient)
    }
}

public struct OrganizePlanSheet: View {
    let items: [OrganizePlanItem]
    let confirmLabel: String
    let blocker: OrganizeBlocker?
    /// Moving takes files out of their folder, so the confirmation is marked as destructive.
    let movesFiles: Bool
    let onApproveSafe: () -> Void
    let onClose: () -> Void
    @State private var confirm: SiftConfirm?

    public init(
        items: [OrganizePlanItem],
        confirmLabel: String = tr("File the waiting ones", "Ranger ceux en attente"),
        blocker: OrganizeBlocker? = nil,
        movesFiles: Bool = false,
        onApproveSafe: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.items = items
        self.confirmLabel = confirmLabel
        self.blocker = blocker
        self.movesFiles = movesFiles
        self.onApproveSafe = onApproveSafe
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("What will change", "Ce qui va changer"))
                .font(.title2.weight(.semibold))
            Text(blocker == nil
                 ? tr("Nothing happens until you press the button below and confirm. Files already inside the destination, and originals that already have a copy, stay put.", "Rien n’arrive avant que vous appuyiez sur le bouton ci-dessous et confirmiez. Les fichiers déjà dans la destination, et les originaux qui ont déjà une copie, restent en place.")
                 : tr("This is a preview. \(blocker!.instruction), then come back to file.", "Ceci est un aperçu. \(blocker!.instruction), puis revenez pour ranger."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            let safe = items.filter { !$0.blocked }
            let held = items.filter(\.blocked)
            Text(tr("\(safe.count.grouped) waiting · \(held.count.grouped) left as \(held.count == 1 ? "it is" : "they are")", "\(safe.count.grouped) en attente · \(held.count.grouped) \(frPlural(held.count, "laissé", "laissés")) en place"))
                .font(.caption.monospacedDigit())
            List(items.prefix(40)) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.fileName)
                    Text(item.blocked ? (item.blockReason ?? tr("Left as it is", "Laissé en place")) : "→ \(item.proposedFolder)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 180)
            HStack {
                if let blocker {
                    Spacer()
                    Button(blocker.closeTitle, action: onClose)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .prismClickable()
                } else {
                    Button(tr("Close", "Fermer"), action: onClose)
                        .prismClickable()
                    Spacer()
                    Button(confirmLabel) {
                        confirm = SiftConfirm(
                            title: tr("Change these files?", "Changer ces fichiers ?"),
                            message: tr("\(confirmLabel). Files marked as left as they are are not touched.", "\(confirmLabel). Les fichiers laissés en place ne sont pas touchés."),
                            confirmTitle: confirmLabel,
                            destructive: movesFiles
                        ) {
                            onApproveSafe()
                        }
                    }
                        .buttonStyle(.borderedProminent)
                        .disabled(safe.isEmpty)
                        .prismClickable()
                }
            }
        }
        .padding(20)
        .frame(width: 520, height: 460)
        .siftConfirming($confirm)
    }
}
