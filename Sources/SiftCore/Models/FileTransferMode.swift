import Foundation

public enum FileTransferMode: String, CaseIterable, Identifiable, Sendable, Codable {
    case move
    case copy
    case copyThenConfirmDelete

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .move: tr("Move (remove from source)", "Déplacer (retirer de la source)")
        case .copy: tr("Copy (keep originals)", "Copier (garder les originaux)")
        case .copyThenConfirmDelete: tr("Copy, then remove originals", "Copier, puis retirer les originaux")
        }
    }

    /// Short label for segmented controls in the main window.
    public var shortLabel: String {
        switch self {
        case .move: tr("Move", "Déplacer")
        case .copy: tr("Copy", "Copier")
        case .copyThenConfirmDelete: tr("Copy + confirm", "Copier + confirmer")
        }
    }

    public var detail: String {
        switch self {
        case .move: tr("Files leave their original location.", "Les fichiers quittent leur emplacement d’origine.")
        case .copy: tr("Originals stay untouched; duplicates use disk space.", "Les originaux restent ; les doubles prennent de l’espace disque.")
        case .copyThenConfirmDelete: tr("Copies first; you choose when to delete originals.", "Copie d’abord ; vous choisissez quand supprimer les originaux.")
        }
    }

    public var stepTitle: String {
        switch self {
        case .move: tr("Move", "Déplacer")
        case .copy: tr("Copy", "Copier")
        case .copyThenConfirmDelete: tr("Copy, then ask", "Copier, puis demander")
        }
    }

    public var stepDetail: String {
        switch self {
        case .move: tr("Originals leave their current folder. They exist only inside the destination.", "Les originaux quittent leur dossier. Ils n’existent plus que dans la destination.")
        case .copy: tr("Originals stay where they are. You will have a second copy inside the destination.", "Les originaux restent où ils sont. Vous aurez une seconde copie dans la destination.")
        case .copyThenConfirmDelete: tr("A copy is made first. Sift asks before removing the originals.", "Une copie est faite d’abord. Sift demande avant de retirer les originaux.")
        }
    }

    /// The button that files the reviewed list: "Copy 12 files into Archive".
    public func fileTitle(count: Int, folderName: String) -> String {
        let folder = folderName.isEmpty ? tr("the folder", "le dossier") : folderName
        let files = count.grouped + " " + tr(count == 1 ? "file" : "files", frPlural(count, "fichier", "fichiers"))
        switch self {
        case .move: return tr("Move \(files) into \(folder)", "Déplacer \(files) dans \(folder)")
        case .copy: return tr("Copy \(files) into \(folder)", "Copier \(files) dans \(folder)")
        case .copyThenConfirmDelete: return tr("Copy \(files) into \(folder), then ask", "Copier \(files) dans \(folder), puis demander")
        }
    }
}

public enum StagingBucket: String, CaseIterable, Sendable, Codable {
    case photos = "Photos"
    case videos = "Videos"
    case gather = "Gather"

    public var folderName: String { rawValue }
}
