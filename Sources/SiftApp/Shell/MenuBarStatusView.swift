#if os(macOS)
import SiftCore
import SiftDesign
import SwiftUI

struct MenuBarStatusView: View {
    @ObservedObject private var session: SiftRootSession
    // Observed here too: with the window closed, the session itself has nothing to announce when a rule keeps a file.
    @ObservedObject private var folderRules: FolderRuleEngine
    @ObservedObject private var jobCenter: BackgroundJobCenter
    @ObservedObject private var indexer: IndexingCoordinator

    init(session: SiftRootSession) {
        self.session = session
        _folderRules = ObservedObject(wrappedValue: session.folderRules)
        _jobCenter = ObservedObject(wrappedValue: session.jobCenter)
        _indexer = ObservedObject(wrappedValue: session.indexingCoordinator)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Section {
                Text(jobCenter.progress.title)
                    .font(.headline)
                Text(jobCenter.progress.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            Section {
                let rulesOn = folderRules.enabledCount
                Text(rulesOn == 0 ? tr("All rules paused", "Toutes les règles en pause") : tr("\(rulesOn) active rule(s) · read by \(session.intelligence.status.readerName)", "\(rulesOn) \(frPlural(rulesOn, "règle active", "règles actives")) · lu par \(session.intelligence.status.readerName)"))
                    .font(.caption)
                if !folderRules.pending.isEmpty {
                    Button(tr("Apply \(folderRules.pending.count) to review", folderRules.pending.count == 1 ? "Appliquer le fichier à valider" : "Appliquer les \(folderRules.pending.count) à valider")) {
                        folderRules.filePending()
                    }
                    Button(tr("Open To review…", "Ouvrir À valider…")) {
                        session.openRulesReview()
                    }
                }
            }
            Divider()
            Button(tr("Open Sift", "Ouvrir Sift")) {
                MainWindow.shared.show()
            }
            if indexer.showsTransportControls {
                Button("Pause") { session.pauseIndexing() }
                Button(tr("Resume", "Reprendre")) { session.resumeIndexing() }
                Button("Stop") { session.stopIndexing() }
            } else if indexer.showsRecoveryControls {
                Button(tr("Continue indexing", "Continuer l’indexation")) { session.continueIndexing() }
                Button(tr("Reset AI tags", "Effacer les tags IA")) { session.resetAIProcessing() }
                Button(tr("Clear status", "Effacer le message")) { session.dismissIndexingStatus() }
            }
            Divider()
            Button(tr("Settings…", "Réglages…")) {
                session.openSettings()
            }
            Button(tr("Quit", "Quitter Sift")) {
                NSApp.terminate(nil)
            }
        }
        .padding(8)
    }
}
#endif
