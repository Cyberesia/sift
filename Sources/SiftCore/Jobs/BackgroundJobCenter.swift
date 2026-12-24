import Foundation

@MainActor
public final class BackgroundJobCenter: ObservableObject {
    public enum JobKind: String, Sendable {
        case idle
        case discover
        case transfer
        case analyze
        case cluster
    }

    public struct Progress: Sendable, Equatable {
        public var kind: JobKind
        public var title: String
        public var subtitle: String
        public var current: Int
        public var total: Int

        public var fraction: Double? {
            guard total > 0 else { return nil }
            return Double(current) / Double(total)
        }
    }

    @Published public private(set) var progress = Progress(
        kind: .idle,
        title: tr("Ready", "Prêt"),
        subtitle: "",
        current: 0,
        total: 0
    )

    @Published public var islandExpanded = false

    public init() {}

    public func sync(from phase: IndexingCoordinator.Phase) {
        switch phase {
        case .idle:
            progress = Progress(kind: .idle, title: tr("Ready", "Prêt"), subtitle: tr("On-device", "Sur ce Mac"), current: 0, total: 0)
        case .scanning(let folder, let count):
            progress = Progress(
                kind: .discover,
                title: tr("Discovering", "Scan en cours"),
                subtitle: folder,
                current: count,
                total: max(count, 1)
            )
        case .thumbnailing(let current, let total, let name):
            progress = Progress(
                kind: .discover,
                title: tr("Previews", "Aperçus"),
                subtitle: name,
                current: current,
                total: total
            )
        case .analyzing(let current, let total, let name):
            progress = Progress(
                kind: .analyze,
                title: tr("AI tagging", "Étiquetage IA"),
                subtitle: name,
                current: current,
                total: total
            )
        case .embedding(let current, let total, let name):
            progress = Progress(
                kind: .analyze,
                title: tr("Visual search", "Recherche visuelle"),
                subtitle: name,
                current: current,
                total: total
            )
        case .clustering:
            progress = Progress(kind: .cluster, title: tr("Smart groups", "Groupes intelligents"), subtitle: tr("Clustering", "Regroupement"), current: 0, total: 1)
        case .complete:
            progress = Progress(kind: .idle, title: tr("Complete", "Terminé"), subtitle: tr("Ready to browse", "Prêt à parcourir"), current: 1, total: 1)
        case .paused:
            progress.title = tr("Paused", "En pause")
        case .stopped, .cancelled:
            progress = Progress(kind: .idle, title: tr("Stopped", "Arrêté"), subtitle: "", current: 0, total: 0)
        case .failed(let message):
            progress = Progress(kind: .idle, title: tr("Failed", "Échec"), subtitle: message, current: 0, total: 0)
        }
    }
}
