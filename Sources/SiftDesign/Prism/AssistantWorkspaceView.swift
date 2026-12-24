import SiftCore
import SwiftUI

/// One conversational field that morphs into a scan, slice, or organization card.
public struct AssistantWorkspaceView: View {
    @Binding var text: String
    let state: AssistantUIState
    let result: AssistantResult
    let command: AssistantCommand
    let composition: CatalogComposition?
    let preview: [OrganizePlanItem]
    let onTextChange: (String) -> Void
    let onChooseIntent: (AssistantIntent) -> Void
    let onSubmit: () -> Void
    let onClear: () -> Void
    let scopeLabel: String?
    let onClearScope: () -> Void
    let find: AssistantFindResult?
    let onOpenHit: (MediaAssetSummary) -> Void
    let onScanMore: () -> Void
    @FocusState private var focused: Bool

    public init(
        text: Binding<String>,
        state: AssistantUIState,
        result: AssistantResult,
        command: AssistantCommand,
        composition: CatalogComposition?,
        preview: [OrganizePlanItem],
        onTextChange: @escaping (String) -> Void,
        onChooseIntent: @escaping (AssistantIntent) -> Void,
        onSubmit: @escaping () -> Void,
        onClear: @escaping () -> Void,
        scopeLabel: String? = nil,
        onClearScope: @escaping () -> Void = {},
        find: AssistantFindResult? = nil,
        onOpenHit: @escaping (MediaAssetSummary) -> Void = { _ in },
        onScanMore: @escaping () -> Void = {}
    ) {
        self.scopeLabel = scopeLabel
        self.onClearScope = onClearScope
        self.find = find
        self.onOpenHit = onOpenHit
        self.onScanMore = onScanMore
        _text = text
        self.state = state
        self.result = result
        self.command = command
        self.composition = composition
        self.preview = preview
        self.onTextChange = onTextChange
        self.onChooseIntent = onChooseIntent
        self.onSubmit = onSubmit
        self.onClear = onClear
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(tr("Tell Sift what to do", "Dites à Sift quoi faire"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PrismTheme.textSecondary)
                if let scopeLabel {
                    Button(action: onClearScope) {
                        HStack(spacing: 4) {
                            Image(systemName: "folder")
                            Text(tr("Only \(scopeLabel)", "Seulement \(scopeLabel)"))
                            Image(systemName: "xmark")
                        }
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(PrismTheme.accentSoft))
                    }
                    .buttonStyle(.plain)
                    .help(tr("Use the whole catalog again", "Revenir à tout le catalogue"))
                    .prismClickable()
                }
                Spacer()
            }
            HStack(spacing: 10) {
                Image(systemName: activeIntent?.icon ?? "sparkles")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(PrismTheme.accentGradient)
                    .frame(width: 30)
                TextField(
                    "",
                    text: $text,
                    prompt: Text(composition == nil
                        ? tr("For example: pictures with dogs, scan this Mac, or move videos into Videos", "Par exemple : les factures, scanner ce Mac, ou ranger les jpg dans Photos")
                        : tr("For example: only the jpg, or move these files into Photos", "Par exemple : seulement les jpg, ou déplacer ces fichiers dans Photos"))
                        .foregroundStyle(PrismTheme.textTertiary),
                    axis: .vertical
                )
                .textFieldStyle(.plain)
                .font(.title3.weight(.medium))
                .lineLimit(1...3)
                .focused($focused)
                .onChange(of: text) { _, value in onTextChange(value) }
                .onSubmit(onSubmit)

                if !text.isEmpty {
                    Button(action: onClear) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                    .buttonStyle(.plain)
                    .help(tr("Clear (Esc)", "Effacer (Échap)"))
                    .prismClickable()
                }
            }

            stateContent
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(0.88))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(PrismTheme.accent.opacity(focused ? 0.85 : 0.38), lineWidth: focused ? 1.6 : 1)
        )
        .shadow(color: PrismTheme.accent.opacity(focused ? 0.14 : 0.05), radius: 24, y: 10)
        .animation(.snappy(duration: 0.32), value: state)
        .onExitCommand(perform: onClear)
        .task { focused = true }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Sift command field", "Champ de commande de Sift"))
    }

    @ViewBuilder
    private var stateContent: some View {
        switch state {
        case .input:
            suggestions
        case .choose(let first, let second):
            VStack(alignment: .leading, spacing: 9) {
                Text(tr("Did you mean…", "Vouliez-vous dire…"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PrismTheme.textSecondary)
                HStack {
                    intentChip(first)
                    intentChip(second)
                }
            }
        case .ghost(let intent):
            intentCard(intent, ghost: true)
        case .committed(let intent, _):
            intentCard(intent, ghost: false)
        }
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(text.isEmpty
                 ? tr("Ask for files by what they show, or say how to organize them", "Demandez des fichiers par ce qu’ils montrent, ou dites comment les ranger")
                 : tr("Sift is not sure what “\(text)” should do. Keep typing, or pick one:", "Sift n’est pas sûr de ce que « \(text) » doit faire. Continuez d’écrire, ou choisissez :"))
                .font(.caption)
                .foregroundStyle(PrismTheme.textSecondary)
            FlowLayout(spacing: 7) {
                intentChip(.find)
                intentChip(.scan)
                if composition != nil { intentChip(.slice) }
                intentChip(.organizeByType)
                intentChip(.organizeByDate)
                intentChip(.review)
            }
        }
    }

    private func intentChip(_ intent: AssistantIntent) -> some View {
        Button {
            onChooseIntent(intent)
        } label: {
            Label(intent.title, systemImage: intent.icon)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(PrismTheme.wash.opacity(0.08)))
                .overlay(Capsule().strokeBorder(PrismTheme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .prismClickable()
    }

    private func intentCard(_ intent: AssistantIntent, ghost: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(intent.title, systemImage: intent.icon)
                    .font(.headline)
                Spacer()
                Text(result.engine == "jev" ? "Jev" : tr("On-device", "Sur ce Mac"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(PrismTheme.textTertiary)
                if ghost {
                    Text(tr("Preview", "Aperçu"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PrismTheme.accent)
                }
            }

            switch intent {
            case .find:
                findCard
            case .scan:
                scanCard
            case .slice:
                sliceCard
            case .organizeByType, .organizeByDate, .organizeByContent:
                planCard(intent)
            case .leaveInPlace:
                Label(tr("Files stay exactly where they are.", "Les fichiers restent exactement où ils sont."), systemImage: "hand.raised")
                    .font(.subheadline)
            case .review:
                Label(tr("Open uncertain suggestions, duplicates, and face groups.", "Ouvrir les suggestions incertaines, les doublons et les groupes de visages."), systemImage: "checklist")
                    .font(.subheadline)
            case .none:
                EmptyView()
            }

            HStack {
                Text(tr("Esc to clear", "Échap pour effacer"))
                    .font(.caption)
                    .foregroundStyle(PrismTheme.textTertiary)
                Spacer()
                if intent == .find {
                    findActions
                } else {
                    Button(intent.actionTitle, action: onSubmit)
                        .buttonStyle(.borderedProminent)
                        .disabled(ghost)
                        .prismClickable()
                }
            }
        }
        .opacity(ghost && intent != .find ? 0.67 : 1)
    }

    private var findSubject: FindSubject { FindSubject(command.kinds) }

    @ViewBuilder
    private var findCard: some View {
        let query = find?.query ?? command.searchQuery
        let searched = find?.searchedCount ?? 0
        VStack(alignment: .leading, spacing: 10) {
            Group {
                if query.isEmpty {
                    Text(tr("Say what the \(findSubject.many) show, contain, or are called. For example: dogs, beach, invoice.", "Dites ce que les \(findSubject.many) montrent ou contiennent, ou leur nom. Par exemple : facture, contrat, montgolfière."))
                } else if find == nil || (find?.searching == true && find?.hits.isEmpty == true) {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(tr("Looking through \(searched.grouped) \(findSubject.many) for “\(query)”…", "Recherche de « \(query) » dans \(searched.grouped) \(findSubject.counted(searched))…"))
                    }
                } else if let find {
                    switch find.match {
                    case .labeled:
                        Text(tr("\(find.labeledCount.grouped) of \(searched.grouped) \(findSubject.many) match “\(query)”.", "\(find.labeledCount.grouped) \(findSubject.counted(find.labeledCount)) sur \(searched.grouped) \(frPlural(find.labeledCount, "correspond", "correspondent")) à « \(query) »."))
                            .fontWeight(.semibold)
                    case .lookalike:
                        Text(findSubject.noneLabeled(query))
                            .fontWeight(.semibold)
                    case .nothing:
                        Text(searched == 0
                             ? tr("The catalog has no \(findSubject.many) yet, so there is nothing to search.", "Le catalogue n’a pas encore de \(findSubject.many) : il n’y a rien à chercher.")
                             : tr("Nothing among \(searched.grouped) \(findSubject.many) matches “\(query)”.", "Rien ne correspond à « \(query) » parmi \(searched.grouped) \(findSubject.counted(searched))."))
                            .fontWeight(.semibold)
                    }
                }
            }
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)

            if let hits = find?.hits, !hits.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(hits) { asset in
                            Button { onOpenHit(asset) } label: {
                                ThumbnailStripTile(asset: asset, size: 72)
                            }
                            .buttonStyle(.plain)
                            .help(asset.fileName)
                            .prismClickable()
                        }
                    }
                }
                .frame(height: 76)
            }

            if let find, !find.searching {
                Text(findGuidance(find))
                    .font(.caption)
                    .foregroundStyle(PrismTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func findGuidance(_ find: AssistantFindResult) -> String {
        switch find.match {
        case .labeled:
            return tr("Click a picture to open it, or show every match in the Library.", "Cliquez une image pour l’ouvrir, ou affichez tous les résultats dans la Bibliothèque.")
        case .lookalike:
            return tr("Sift did not recognize “\(find.query)” with certainty. Check them in the Library, try another word, or scan more folders.", "Sift n’a pas reconnu « \(find.query) » avec certitude. Vérifiez-les dans la Bibliothèque, essayez un autre mot, ou scannez d’autres dossiers.")
        case .nothing where find.searchedCount == 0:
            return tr("Scan a folder or this Mac first. Files stay where they are.", "Scannez d’abord un dossier ou ce Mac. Les fichiers restent où ils sont.")
        case .nothing:
            return find.visualSearchReady
                ? tr("Try another word, or scan more folders where these could be.", "Essayez un autre mot, ou scannez d’autres dossiers. Pour décrire une photo, un mot anglais marche mieux : dog, beach.")
                : tr("Visual search is still loading, so only labels, text, and names were read. Try again in a moment, or scan more folders.", "La recherche visuelle se charge encore : seuls les labels, le texte et les noms ont été lus. Réessayez dans un instant, ou scannez d’autres dossiers.")
        }
    }

    @ViewBuilder
    private var findActions: some View {
        let hasHits = !(find?.hits.isEmpty ?? true)
        if !hasHits, find?.searching == false {
            Button(tr("Scan more folders ↵", "Scanner d’autres dossiers ↵"), action: onScanMore)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .prismClickable()
        } else {
            Button(tr("Scan more folders", "Scanner d’autres dossiers"), action: onScanMore)
                .buttonStyle(.bordered)
                .prismClickable()
            Button(find?.match == .lookalike ? tr("Check them in Library ↵", "Les vérifier dans la Bibliothèque ↵") : tr("Show all in Library ↵", "Tout afficher dans la Bibliothèque ↵"), action: onSubmit)
                .buttonStyle(.borderedProminent)
                .disabled(!hasHits)
                .prismClickable()
        }
    }

    private var scanCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(
                command.scansWholeMac ? tr("Home folders and connected disks", "Dossiers personnels et disques connectés") : tr("Choose the folders or disks to catalog", "Choisissez les dossiers ou les disques à cataloguer"),
                systemImage: command.scansWholeMac ? "internaldrive" : "folder.badge.plus"
            )
            .font(.subheadline.weight(.medium))
            Text(tr("Sift catalogs files in place. Nothing is moved or copied.", "Sift catalogue les fichiers sur place. Rien n’est déplacé ni copié."))
                .font(.caption)
                .foregroundStyle(PrismTheme.textSecondary)
        }
    }

    private var sliceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let source = command.sourceLabel ?? composition?.sourceLabel {
                Label(source, systemImage: "folder")
                    .font(.subheadline.weight(.medium))
            }
            FlowLayout(spacing: 6) {
                ForEach(sliceExtensions, id: \.name) { item in
                    Text(item.count > 0 ? "\(item.name) \(item.count.grouped)" : item.name)
                        .font(.caption.monospaced())
                        .strikethrough(item.excluded)
                        .foregroundStyle(item.excluded ? PrismTheme.textTertiary : PrismTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(item.excluded ? PrismTheme.wash.opacity(0.04) : PrismTheme.accentSoft))
                }
            }
            Text(tr("This changes only the current selection. Files already in the catalog stay.", "Cela ne change que la sélection en cours. Les fichiers déjà au catalogue restent."))
                .font(.caption)
                .foregroundStyle(PrismTheme.textSecondary)
        }
    }

    private func planCard(_ intent: AssistantIntent) -> some View {
        let ready = preview.filter { !$0.blocked }
        let held = preview.filter(\.blocked)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                Label(tr("\(ready.count.grouped) ready", "\(ready.count.grouped) \(frPlural(ready.count, "prêt", "prêts"))"), systemImage: "checkmark.circle")
                    .foregroundStyle(PrismTheme.textPrimary)
                Label(tr("\(held.count.grouped) held", "\(held.count.grouped) \(frPlural(held.count, "retenu", "retenus"))"), systemImage: "pause.circle")
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            .font(.subheadline.weight(.semibold))

            ForEach(ready.prefix(4)) { item in
                HStack(spacing: 8) {
                    Image(systemName: "doc")
                        .foregroundStyle(PrismTheme.textTertiary)
                    Text(item.fileName)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .foregroundStyle(PrismTheme.textTertiary)
                    Text(item.proposedFolder)
                        .fontWeight(.medium)
                        .lineLimit(1)
                }
                .font(.caption)
            }
            if ready.count > 4 {
                Text(tr("+ \((ready.count - 4).grouped) more", "+ \((ready.count - 4).grouped) \(frPlural(ready.count - 4, "autre", "autres"))"))
                    .font(.caption)
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            if intent == .organizeByContent, held.contains(where: { $0.blockReason == OrganizePlanner.contentNotReadyReason }) {
                Text(tr("Files without complete content evidence stay in review.", "Les fichiers dont le contenu n’a pas encore été lu restent à revoir."))
                    .font(.caption)
                    .foregroundStyle(PrismTheme.textSecondary)
            }
            HStack(spacing: 6) {
                stepBadge(1, "Destination", active: false)
                Image(systemName: "chevron.right").foregroundStyle(PrismTheme.textTertiary)
                stepBadge(2, tr("Move or Copy", "Déplacer ou copier"), active: false)
                Image(systemName: "chevron.right").foregroundStyle(PrismTheme.textTertiary)
                stepBadge(3, tr("Review and file", "Revoir et ranger"), active: false)
            }
            .font(.caption)
            Text(tr("Enter opens these three steps on the Organize page, with this plan loaded. Nothing moves until step 3.", "Entrée ouvre ces trois étapes dans Organiser, avec ce plan chargé. Rien ne bouge avant l’étape 3."))
                .font(.caption)
                .foregroundStyle(PrismTheme.textSecondary)
        }
    }

    private func stepBadge(_ number: Int, _ title: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Text("\(number)")
                .font(.caption2.weight(.bold))
                .frame(width: 16, height: 16)
                .background(Circle().fill(active ? PrismTheme.accent : PrismTheme.wash.opacity(0.1)))
            Text(title)
                .fontWeight(active ? .semibold : .regular)
                .foregroundStyle(active ? PrismTheme.textPrimary : PrismTheme.textSecondary)
        }
    }

    private var activeIntent: AssistantIntent? { state.activeIntent }

    private var sliceExtensions: [(name: String, count: Int, excluded: Bool)] {
        let all = composition?.extensions ?? []
        if all.isEmpty {
            let names = command.included.union(command.excluded).sorted()
            return names.map { ($0, 0, command.excluded.contains($0)) }
        }
        return all.map { item in
            (item.fileExtension.isEmpty ? tr("no ext.", "sans ext.") : item.fileExtension, item.count, command.excluded.contains(item.fileExtension))
        }
    }
}

/// What a search is about. French needs the gender and the number of the word, English only the number.
private enum FindSubject {
    case photos, videos, audio, documents, files

    init(_ kinds: Set<MediaKind>) {
        switch kinds {
        case [.image]: self = .photos
        case [.video]: self = .videos
        case [.audio]: self = .audio
        case [.document]: self = .documents
        default: self = .files
        }
    }

    var one: String {
        switch self {
        case .photos: "photo"
        case .videos: tr("video", "vidéo")
        case .audio: tr("audio file", "fichier audio")
        case .documents: "document"
        case .files: tr("file", "fichier")
        }
    }

    var many: String {
        switch self {
        case .photos: "photos"
        case .videos: tr("videos", "vidéos")
        case .audio: tr("audio files", "fichiers audio")
        case .documents: "documents"
        case .files: tr("files", "fichiers")
        }
    }

    func counted(_ count: Int) -> String { frPlural(count, one, many) }

    func noneLabeled(_ query: String) -> String {
        let french = switch self {
        case .photos, .videos: "Aucune \(one) n’est étiquetée « \(query) ». Voici les plus ressemblantes."
        case .audio, .documents, .files: "Aucun \(one) n’est étiqueté « \(query) ». Voici les plus ressemblants."
        }
        return tr("No \(one) is labeled “\(query)”. These are the closest-looking ones.", french)
    }
}

private extension AssistantIntent {
    var title: String {
        switch self {
        case .find: tr("Find in catalog", "Chercher dans le catalogue")
        case .scan: tr("Add files to the catalog", "Ajouter au catalogue")
        case .slice: tr("Choose catalog files", "Choisir des fichiers du catalogue")
        case .organizeByType: tr("Organize by type", "Ranger par type")
        case .organizeByDate: tr("Organize by date", "Ranger par date")
        case .organizeByContent: tr("Organize by content", "Ranger par contenu")
        case .leaveInPlace: tr("Leave files in place", "Laisser les fichiers en place")
        case .review: tr("Review first", "Revoir d’abord")
        case .none: "Sift"
        }
    }

    var icon: String {
        switch self {
        case .find: "magnifyingglass"
        case .scan: "sparkle.magnifyingglass"
        case .slice: "line.3.horizontal.decrease.circle"
        case .organizeByType: "folder.badge.gearshape"
        case .organizeByDate: "calendar"
        case .organizeByContent: "sparkles.rectangle.stack"
        case .leaveInPlace: "hand.raised"
        case .review: "checklist"
        case .none: "sparkles"
        }
    }

    var actionTitle: String {
        switch self {
        case .find: tr("Show all in Library ↵", "Tout afficher dans la Bibliothèque ↵")
        case .scan: tr("Choose and scan ↵", "Choisir et scanner ↵")
        case .slice: tr("Show these files ↵", "Afficher ces fichiers ↵")
        case .organizeByType, .organizeByDate, .organizeByContent: tr("Continue in Organize ↵", "Continuer dans Organiser ↵")
        case .leaveInPlace: tr("Keep files here ↵", "Laisser les fichiers ici ↵")
        case .review: tr("Open review ↵", "Ouvrir la revue ↵")
        case .none: tr("Continue ↵", "Continuer ↵")
        }
    }
}
