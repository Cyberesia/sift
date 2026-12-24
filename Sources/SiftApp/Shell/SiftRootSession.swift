import Combine
import SiftCore
import SiftDesign
import SwiftUI

@MainActor
public final class SiftRootSession: ObservableObject {
    public let indexStore: MediaIndexStore
    public let bookmarkStore: BookmarkStore
    public let destinationStore: DestinationStore
    public let indexingCoordinator: IndexingCoordinator
    public let collectionSuggester: CollectionSuggester
    public let clusterEngine: ClusterEngine
    public let jobCenter = BackgroundJobCenter()
    public let notchChrome = NotchChrome()
    public let fileTransfer = FileTransferCoordinator()
    public let transferJournal: TransferJournal
    public let organizeRulesEngine: OrganizeRulesEngine
    public let intelligence: IntelligenceCenter
    public let folderRules: FolderRuleEngine

    #if os(macOS)
    let islandController = SiftIslandController()
    #endif
    private var semanticSearchTask: Task<Void, Never>?
    private var organizeRefineTask: Task<Void, Never>?
    private var assistantJevTask: Task<Void, Never>?
    private var rerankNextSearch = false
    private let libraryPageSize = 160
    private var libraryFetchOffset = 0

    @Published public var appMode: AppMode = .library
    @Published public var selectedPipeline: MediaPipeline = .all
    @Published public var palette: ExtractedPalette = .defaultPalette
    @Published public var displayedAssets: [MediaAssetSummary] = []
    @Published public private(set) var hasMoreLibraryAssets = false
    @Published public private(set) var isLoadingLibraryPage = false
    @Published public var collections: [StratumCollectionRecord] = []
    @Published public var commandOrbPresented = false
    @Published public var commandQuery = ""
    @Published public var includeFileNamesInSearch = SiftRuntime.defaults.bool(forKey: "sift.search.includeFileNames")
    @Published public var selectedAsset: MediaAssetSummary?
    @Published public var relatedAssets: [MediaAssetSummary] = []
    @Published public var libraryViewMode: LibraryViewMode =
        LibraryViewMode(rawValue: SiftRuntime.defaults.string(forKey: "sift.library.viewMode") ?? "") ?? .grid {
        didSet { SiftRuntime.defaults.set(libraryViewMode.rawValue, forKey: "sift.library.viewMode") }
    }
    @Published public var visualDirections: Set<VisualDirection> = []
    @Published public var browseScope: LibraryBrowseScope = .allSources
    @Published public var librarySort: LibraryAssetSort = .dateModifiedNewest
    @Published public var libraryKindFilter: LibraryKindFilter = .all
    @Published public var scanKinds: Set<MediaKind> = ScanKindStore.load()
    @Published public var scanDocumentExtensions: Set<String> = ScanKindStore.loadExtensions()
    @Published public var commandRouteTitle: String?
    @Published public private(set) var browseSubfolderOptions: [LibraryBrowseFilter.SubfolderOption] = []
    @Published public var selectedPersonCollectionID: String?
    @Published public private(set) var personCollections: [StratumCollectionRecord] = []
    @Published public private(set) var personReviewGroups: [PersonReviewGroup] = []
    @Published public private(set) var inboxCount: Int = 0
    @Published public private(set) var duplicateGroups: [DuplicateGroup] = []
    @Published public private(set) var isScanningDuplicates = false
    @Published public private(set) var duplicateScanLabel = ""
    @Published public private(set) var duplicateScanFraction: Double = 0
    @Published public var selectedAssetIDs: Set<String> = []

    #if os(macOS)
    private var sourceFolderWatcher: SourceFolderWatcher?
    private var rulesObserver: AnyCancellable?
    private var skinObserver: AnyCancellable?
    #endif

    public var watchSourceFolders: Bool {
        get {
            SiftRuntime.defaults.object(forKey: "sift.watchSourceFolders") as? Bool ?? true
        }
        set {
            SiftRuntime.defaults.set(newValue, forKey: "sift.watchSourceFolders")
            #if os(macOS)
            if newValue {
                startSourceFolderWatcher()
            } else {
                stopSourceFolderWatcher()
            }
            #endif
        }
    }

    /// Settings open over the window, with a Back button.
    @Published public var showSettings = false
    /// Asks the Rules page to open on To review. The page clears it.
    @Published public var opensRulesReview = false
    @Published public var settingsPage: SettingsPage = .general
    /// Lets the demo tour move the setup to a step.
    @Published public var setupStepRequest: Int?
    /// The first-run setup, also reachable from Settings and the Help menu.
    @Published public var showSetup = !SiftRuntime.defaults.bool(forKey: SiftRootSession.setupDoneKey)
    nonisolated static let setupDoneKey = "sift.setup.completed"

    @Published public var pendingFolderURL: URL?
    @Published public var showFolderIntakeWizard = false
    @Published public var folderEstimate: FolderTreeEstimate?
    @Published public var selectedSubfolderPaths: Set<String> = []
    @Published public var pendingIncludeSubfolders = true
    /// Folders picked together, shown one intake at a time so each can skip subfolders.
    private var pendingIntakeURLs: [URL] = []
    private var intakeAddedAny = false
    @Published public var showMacScanWizard = false
    @Published public var showOrganizePlan = false
    @Published public var showCatalogStructureWizard = false
    @Published public var organizePlan: [OrganizePlanItem] = []
    /// True once the list has been worked out, even when it is empty.
    @Published public private(set) var organizePlanReviewed = false
    private var suggestStructureAfterDiscovery = false
    /// Scans already announced by a notification.
    private var announcedRuns = 0
    @Published public private(set) var catalogCompositions: [String: CatalogComposition] = [:]
    @Published public var assistantText = ""
    @Published public private(set) var assistantMemory = AssistantMemory()
    @Published public private(set) var assistantCommand = AssistantCommand()
    @Published public private(set) var assistantResult = AssistantResult(probabilities: [.none: 1])
    @Published public private(set) var assistantSlice = CatalogSlice.everything
    @Published public private(set) var assistantSliceActive = false
    @Published public private(set) var assistantPreview: [OrganizePlanItem] = []
    @Published public private(set) var assistantFind: AssistantFindResult?
    private var assistantFindTask: Task<Void, Never>?
    private var activeAssistantRule: OrganizePlanRule?

    @Published public var showDestinationWizard = false
    @Published public var showStartAITagging = false
    @Published public var showClipWeightSplash = false
    @Published public var clipWeightProgress = ClipWeightProgress.starting
    @Published public var clipWeightError: String?
    @Published public var showPostOrganizeSuccess = false
    @Published public var showConfirmDeleteOrigins = false
    @Published public var pendingDeleteSourcePaths: [String] = []
    @Published public var skipAITaggingPrompt: Bool = SiftRuntime.defaults.bool(forKey: "sift.skipAITaggingPrompt") {
        didSet { SiftRuntime.defaults.set(skipAITaggingPrompt, forKey: "sift.skipAITaggingPrompt") }
    }

    @Published public var previewAssets: [MediaAssetSummary] = []
    @Published public var previewIndex: Int = 0
    @Published public var previewIsFullscreen = false
    @Published public var showAssetPreview = false
    @Published public var previewPanelSize: CGSize = .zero

    public var previewAsset: MediaAssetSummary? {
        guard previewIndex >= 0, previewIndex < previewAssets.count else { return nil }
        return previewAssets[previewIndex]
    }
    @Published public private(set) var windowContentSize: CGSize = CGSize(width: 1200, height: 780)

    public var fileTransferMode: FileTransferMode {
        get { FileTransferMode(rawValue: SiftRuntime.defaults.string(forKey: "sift.fileTransferMode") ?? "") ?? .move }
        set {
            SiftRuntime.defaults.set(newValue.rawValue, forKey: "sift.fileTransferMode")
            SiftRuntime.defaults.set(true, forKey: "sift.fileTransferModeChosen")
            objectWillChange.send()
        }
    }

    /// False until the user picks Move or Copy in the organize step. A saved mode is not treated as a choice.
    public var transferChoiceConfirmed: Bool {
        SiftRuntime.defaults.bool(forKey: "sift.fileTransferModeChosen")
    }

    @Published public var structureFolders: Set<String> = Set(FileTransferCoordinator.suggestedCatalogFolders)
    @Published public private(set) var filingSummary = CatalogFilingSummary.empty

    public var activeDestination: DestinationBookmark? {
        destinationStore.activeDestination
    }

    public var activeDestinationName: String {
        activeDestination?.displayName ?? ""
    }

    public var activeDestinationPath: String {
        guard let activeDestination else { return "" }
        return (try? destinationStore.resolvedDirectory(for: activeDestination).path) ?? ""
    }

    public var isIndexing: Bool {
        indexingCoordinator.isRunning
    }

    public init() {
        let store = MediaIndexStore()
        let bookmarks = BookmarkStore()
        let destinations = DestinationStore()
        self.indexStore = store
        self.bookmarkStore = bookmarks
        self.destinationStore = destinations
        self.transferJournal = TransferJournal(store: store)
        self.indexingCoordinator = IndexingCoordinator(store: store, bookmarkStore: bookmarks)
        self.collectionSuggester = CollectionSuggester(store: store)
        self.clusterEngine = ClusterEngine(store: store)
        self.organizeRulesEngine = OrganizeRulesEngine(store: store)
        let intelligence = IntelligenceCenter()
        self.intelligence = intelligence
        self.folderRules = FolderRuleEngine(
            bookmarkStore: bookmarks,
            destinationStore: destinations,
            indexStore: store,
            journal: transferJournal,
            intelligence: intelligence
        )

        indexingCoordinator.onLibraryChanged = { [weak self] in
            Task { @MainActor in
                self?.reloadLibrary()
            }
        }
        indexingCoordinator.onProgress = { [weak self] in
            guard let self else { return }
            self.notchChrome.clipEmbeddedCount = (try? self.indexStore.clipEmbeddedCount()) ?? 0
        }

        folderRules.onFilesMoved = { [weak self] in
            self?.reloadLibrary()
        }
        #if os(macOS)
        // A new skin changes the calm default the background blends with.
        skinObserver = PrismAppearanceStore.shared.$skin
            .dropFirst()
            .sink { [weak self] _ in
                Task { @MainActor in self?.updatePalette() }
            }
        // Turning a rule on needs the folder watcher, even when catalog watching is off.
        rulesObserver = folderRules.$rules
            .map { $0.contains(where: \.isEnabled) }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] anyOn in
                guard let self, anyOn else { return }
                Task { @MainActor in self.startSourceFolderWatcher(force: true) }
            }
        #endif
        #if os(macOS)
        folderRules.onFilesWaiting = { count, ruleName in
            guard !NSApp.isActive else { return }
            SiftNotificationService.notify(
                title: tr("\(count) file(s) to review", "\(count) \(frPlural(count, "fichier", "fichiers")) à valider"),
                body: tr("\(ruleName) matched a new file. Open Sift › Rules › To review.", "\(ruleName) a retenu un nouveau fichier. Ouvrez Sift › Règles › À valider.")
            )
        }
        #endif

        #if DEBUG
        applyDebugLaunchArguments()
        #endif

        reloadLibrary()
        catalogCompositions = (try? indexStore.compositions()) ?? [:]
        #if os(macOS)
        if watchSourceFolders || folderRules.enabledCount > 0 {
            startSourceFolderWatcher()
        }
        #endif
    }

    #if DEBUG
    /// Debug builds only, for screenshots and screen recordings:
    /// `-siftSetup YES`, `-siftSettings general|folders|reading|…`, `-siftMode rules|library|…`.
    /// Launch arguments land in UserDefaults' argument domain, so nothing is saved.
    private func applyDebugLaunchArguments() {
        let defaults = SiftRuntime.defaults
        if let mode = defaults.string(forKey: "siftMode").flatMap(AppMode.init(rawValue:)) {
            appMode = mode
            showSetup = false
        }
        if let page = defaults.string(forKey: "siftSettings").flatMap(SettingsPage.init(rawValue:)) {
            settingsPage = page
            showSettings = true
            showSetup = false
        }
        if defaults.object(forKey: "siftSetup") != nil {
            showSetup = defaults.bool(forKey: "siftSetup")
        }
        if SiftRuntime.isDemo {
            seedDemoFolders()
            if defaults.bool(forKey: "siftDemoTour") {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(1))
                    // The recording tour lives in a local file outside the repository; without it, nothing runs.
                    if let self, let runner = NSClassFromString("SiftDemoTour") as? SiftDemoTourRunning.Type {
                        await runner.run(self)
                    }
                }
            }
        }
    }

    /// Demo runs only: `-siftDemoHome <folder>` saves its subfolders as sources and `Sorted` as the destination,
    /// without the open panel, so a recording needs no clicks.
    private func seedDemoFolders() {
        guard let home = SiftRuntime.defaults.string(forKey: "siftDemoHome") else { return }
        let root = URL(fileURLWithPath: home, isDirectory: true)
        if bookmarkStore.folders.isEmpty {
            for name in ["Pictures", "Downloads", "Desktop", "Documents"] {
                let url = root.appendingPathComponent(name, isDirectory: true)
                if FileManager.default.fileExists(atPath: url.path) {
                    _ = try? bookmarkStore.add(url: url, includeSubfolders: name != "Downloads")
                }
            }
        }
        if destinationStore.destinations.isEmpty {
            let sorted = root.appendingPathComponent("Sorted", isDirectory: true)
            try? FileManager.default.createDirectory(at: sorted, withIntermediateDirectories: true)
            _ = try? destinationStore.add(url: sorted)
        }
        if SiftRuntime.defaults.bool(forKey: "siftDemoRules") { seedDemoRules() }
    }

    /// The three starter rules on the demo Downloads, switched on and asking first.
    func seedDemoRules() {
        guard folderRules.rules.isEmpty,
              let downloads = bookmarkStore.folders.first(where: { $0.displayName == "Downloads" }) else { return }
        for template in [FolderRuleTemplate.invoices, .screenshots, .installers] {
            var rule = template.make(watchedFolderID: downloads.id, destinationID: destinationStore.activeDestinationID)
            rule.isEnabled = true
            rule.mode = .askFirst
            folderRules.addRule(rule)
        }
    }

    #endif

    // MARK: - Settings and setup

    public func openSettings(_ page: SettingsPage = .general) {
        settingsPage = page
        showSetup = false
        showSettings = true
        #if os(macOS)
        MainWindow.shared.show()
        #endif
    }

    public func openSetup() {
        showSettings = false
        showSetup = true
        #if os(macOS)
        MainWindow.shared.show()
        #endif
    }

    public func finishSetup(startScan: Bool, openMode: AppMode?) {
        SiftRuntime.defaults.set(true, forKey: Self.setupDoneKey)
        showSetup = false
        if let openMode { appMode = openMode }
        if startScan, !bookmarkStore.folders.isEmpty {
            startDiscoverOnly()
        }
    }

    /// Asks for one folder, opening the panel on the suggested place so a single click grants it.
    public func addSourceFolder(suggested: URL?) async -> FolderBookmark? {
        #if os(macOS)
        guard let url = await BookmarkStore.pickFolder(
            startingAt: suggested,
            message: tr("Sift catalogs this folder. Nothing is moved.", "Sift catalogue ce dossier. Rien n’est déplacé."),
            prompt: tr("Add", "Ajouter")
        ) else { return nil }
        let bookmark = try? bookmarkStore.add(url: url, includeSubfolders: true)
        startSourceFolderWatcher(force: true)
        return bookmark
        #else
        return nil
        #endif
    }

    public func addDestinationFolder(suggested: URL?) async -> DestinationBookmark? {
        #if os(macOS)
        guard let url = await DestinationStore.pickFolder(
            startingAt: suggested,
            message: tr("Tidied files go inside this folder. You can create a new one here.",
                        "Les fichiers rangés vont dans ce dossier. Vous pouvez en créer un ici.")
        ) else { return nil }
        return try? destinationStore.add(url: url)
        #else
        return nil
        #endif
    }

    // MARK: - Folder rules

    /// Picks a folder for a rule to watch. It becomes a saved source, so the sandbox lets Sift read it.
    public func addWatchedFolderForRule() async -> String? {
        #if os(macOS)
        guard let url = await BookmarkStore.pickFolder(),
              let bookmark = try? bookmarkStore.add(url: url, includeSubfolders: false) else { return nil }
        startSourceFolderWatcher(force: true)
        return bookmark.id
        #else
        return nil
        #endif
    }

    /// Picks a destination for a rule's moves.
    public func addDestinationForRule() async -> String? {
        #if os(macOS)
        guard let url = await DestinationStore.pickFolder(),
              let destination = try? destinationStore.add(url: url) else { return nil }
        return destination.id
        #else
        return nil
        #endif
    }

    public func revealInFinder(_ path: String) {
        #if os(macOS)
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        #endif
    }

    public func reloadLibrary() {
        do {
            try? indexStore.normalizePipelinesByKind()
            personReviewGroups = (try? indexStore.personReviewGroups()) ?? []
            collections = try indexStore.fetchCollections()
            personCollections = try indexStore.fetchPersonCollections().filter {
                guard let title = $0.userTitle?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                    return false
                }
                return !title.isEmpty
            }
            let personNames = try indexStore.buildPersonNameLookup()
            try loadLibraryPage(reset: true, personNames: personNames)
            if browseScope == .inbox {
                inboxCount = displayedAssets.count
            }
            refreshBrowseSubfolderOptions()
            indexStore.refreshCounts()
            refreshFilingSummary()
            catalogCompositions = (try? indexStore.compositions()) ?? [:]
            refreshNotchLinks()
            updatePalette()
            jobCenter.sync(from: indexingCoordinator.phase)
            updateIslandVisibility()
        } catch {
            displayedAssets = []
            browseSubfolderOptions = []
            personCollections = []
        }
    }

    public func loadNextLibraryPage() {
        guard hasMoreLibraryAssets, !isLoadingLibraryPage, !notchChrome.searchActive else { return }
        do {
            try loadLibraryPage(reset: false, personNames: indexStore.buildPersonNameLookup())
        } catch {
            hasMoreLibraryAssets = false
        }
    }

    private func loadLibraryPage(
        reset: Bool,
        personNames: [String: String]
    ) throws {
        guard !isLoadingLibraryPage else { return }
        isLoadingLibraryPage = true
        defer { isLoadingLibraryPage = false }
        if reset {
            libraryFetchOffset = 0
            displayedAssets = []
        }

        if let personID = selectedPersonCollectionID,
           let collection = personCollections.first(where: { $0.id == personID }) {
            let sorted = LibraryBrowseFilter.sortRecords(collection.assets ?? [], by: librarySort)
            let end = min(libraryFetchOffset + libraryPageSize, sorted.count)
            guard libraryFetchOffset < end else {
                hasMoreLibraryAssets = false
                return
            }
            let page = sorted[libraryFetchOffset..<end]
            displayedAssets.append(contentsOf: page.map {
                MediaAssetSummary(record: $0, personDisplayName: personNames[$0.id])
            })
            libraryFetchOffset = end
            hasMoreLibraryAssets = end < sorted.count
            return
        }

        let chunkSize = libraryPageSize
        let roots = browseScope == .inbox ? resolvedSourceRoots() : []
        let destination = browseScope == .inbox ? try resolvedDestinationRoot() : nil
        let sourceLabel = browseSourceLabel
        let sourceRoot = try browseSourceRootURL()
        var accepted: [MediaAssetRecord] = []
        var moreRawRecords = true
        var chunksRead = 0

        while accepted.count < libraryPageSize, moreRawRecords, chunksRead < 12 {
            let raw = try indexStore.fetchAssetsPage(
                pipeline: selectedPipeline,
                sort: librarySort,
                offset: libraryFetchOffset,
                limit: chunkSize
            )
            libraryFetchOffset += raw.count
            chunksRead += 1
            moreRawRecords = raw.count == chunkSize
            let filtered = raw.filter { record in
                if let sourceLabel, record.sourceLabel != sourceLabel { return false }
                if browseScope == .inbox,
                   !InboxFilter.isInbox(
                    assetURL: record.fileURL,
                    sourceRoots: roots,
                    destinationRoot: destination
                   ) { return false }
                if let sourceRoot,
                   !LibraryBrowseFilter.matchesSubfolder(
                    fileURL: record.fileURL,
                    sourceRoot: sourceRoot,
                    subfolder: browseSubfolderPath
                   ) { return false }
                if !libraryKindFilter.matches(
                    kind: record.kind,
                    isScreenshotOrDocument: record.isScreenshotOrDocument,
                    faceCount: record.faceCount
                ) { return false }
                if assistantSliceActive, !assistantSlice.contains(CompositionFile(record: record)) {
                    return false
                }
                return true
            }
            accepted.append(contentsOf: filtered.prefix(libraryPageSize - accepted.count))
        }

        let existing = Set(displayedAssets.map(\.id))
        displayedAssets.append(contentsOf: accepted.compactMap { record in
            guard !existing.contains(record.id) else { return nil }
            return MediaAssetSummary(record: record, personDisplayName: personNames[record.id])
        })
        hasMoreLibraryAssets = moreRawRecords
    }

    public func setPersonLabel(assetID: String, name: String) {
        try? indexStore.setPersonLabel(assetID: assetID, name: name)
        reloadLibrary()
        if showAssetPreview, let asset = previewAsset {
            selectAsset(asset, updateAmbientPalette: false)
        }
    }

    public func selectPersonCollection(id: String?) {
        selectedPersonCollectionID = id
        if id != nil {
            selectedPipeline = .people
        }
        reloadLibrary()
    }

    public var browseSourceLabel: String? {
        switch browseScope {
        case .inbox, .allSources, .entireCatalog:
            return nil
        case .source(let id, _):
            return bookmarkStore.bookmark(id: id)?.displayName
        }
    }

    public func resolvedSourceRoots() -> [URL] {
        bookmarkStore.folders.compactMap { try? bookmarkStore.resolve($0) }
    }

    public func resolvedDestinationRoot() throws -> URL? {
        guard let dest = destinationStore.activeDestination else { return nil }
        return try destinationStore.resolvedDirectory(for: dest)
    }

    public func refreshFilingSummary() {
        let records = (try? indexStore.fetchAssets()) ?? []
        let transfers = (try? transferJournal.activeTransfers()) ?? []
        let roots: [String]
        if let active = destinationStore.activeDestination,
           let path = try? destinationStore.resolvedDirectory(for: active).path {
            roots = [path]
        } else {
            roots = []
        }
        filingSummary = CatalogFilingClassifier.summarize(
            files: records.map {
                CatalogFile(id: $0.id, path: $0.fileURLString, contentHash: $0.contentHash)
            },
            destinationRoots: roots,
            transfers: transfers.map {
                CatalogTransfer(sourcePath: $0.sourcePath, destinationPath: $0.destinationPath)
            }
        )
    }

    private func computeInboxCount() -> Int {
        do {
            let roots = resolvedSourceRoots()
            let dest = try resolvedDestinationRoot()
            let records = try indexStore.fetchAssets()
            return InboxFilter.filterInbox(records, sourceRoots: roots, destinationRoot: dest).count
        } catch {
            return 0
        }
    }

    public var browseSubfolderPath: String? {
        guard case .source(_, let sub) = browseScope else { return nil }
        return sub
    }

    public func browseSourceRootURL() throws -> URL? {
        guard case .source(let id, _) = browseScope,
              let bookmark = bookmarkStore.bookmark(id: id) else { return nil }
        return try bookmarkStore.resolve(bookmark)
    }

    /// Opens the folder a file sits in: one of the sources, or a destination once the file was moved there.
    public func mediaAccess(for asset: MediaAssetSummary) async -> MediaAccess? {
        let folders = bookmarkStore.folders.map { SavedFolder(label: $0.displayName, bookmarkData: $0.bookmarkData) }
            + destinationStore.destinations.map { SavedFolder(label: $0.displayName, bookmarkData: $0.bookmarkData) }
        return await MediaAccessOpener.shared.open(file: asset.fileURL, sourceLabel: asset.sourceLabel, folders: folders)
    }

    public func refreshBrowseSubfolderOptions() {
        guard let label = browseSourceLabel,
              let root = try? browseSourceRootURL() else {
            browseSubfolderOptions = []
            return
        }
        do {
            let records = try indexStore.fetchAssets(pipeline: selectedPipeline, sourceLabel: label)
            browseSubfolderOptions = LibraryBrowseFilter.subfolderOptions(records: records, sourceRoot: root)
        } catch {
            browseSubfolderOptions = []
        }
    }

    public func setBrowseScope(_ scope: LibraryBrowseScope) {
        browseScope = scope
        selectedAssetIDs = []
        reloadLibrary()
    }

    public func toggleAssetSelection(_ assetID: String, rangeAssets: [MediaAssetSummary], extendRange: Bool) {
        if extendRange, let lastID = selectedAssetIDs.first,
           let lastIndex = rangeAssets.firstIndex(where: { $0.id == lastID }),
           let index = rangeAssets.firstIndex(where: { $0.id == assetID }) {
            let lo = min(lastIndex, index)
            let hi = max(lastIndex, index)
            for i in lo...hi {
                selectedAssetIDs.insert(rangeAssets[i].id)
            }
            return
        }
        if selectedAssetIDs.contains(assetID) {
            selectedAssetIDs.remove(assetID)
        } else {
            selectedAssetIDs.insert(assetID)
        }
    }

    public func clearAssetSelection() {
        selectedAssetIDs = []
    }

    public func setLibrarySort(_ sort: LibraryAssetSort) {
        librarySort = sort
        reloadLibrary()
    }

    public func pipelineCounts() -> [MediaPipeline: Int] {
        var counts: [MediaPipeline: Int] = [:]
        for pipeline in MediaPipeline.allCases {
            counts[pipeline] = (try? indexStore.fetchAssets(pipeline: pipeline).count) ?? 0
        }
        return counts
    }

    public func addFolder() async {
        #if os(macOS)
        appMode = .sources
        let resumeAfterPicker = indexingCoordinator.isRunning && !indexingCoordinator.isPaused
        if resumeAfterPicker { pauseIndexing() }
        guard let url = await BookmarkStore.pickFolder() else {
            if resumeAfterPicker { resumeIndexing() }
            return
        }
        await beginFolderIntake(url: url)
        #endif
    }

    public func addLocations() async {
        #if os(macOS)
        appMode = .sources
        let resumeAfterPicker = indexingCoordinator.isRunning && !indexingCoordinator.isPaused
        if resumeAfterPicker { pauseIndexing() }
        let urls = await BookmarkStore.pickFolders()
        guard !urls.isEmpty else {
            if resumeAfterPicker { resumeIndexing() }
            return
        }
        showMacScanWizard = false
        pendingIntakeURLs = urls
        intakeAddedAny = false
        await presentNextIntake()
        #endif
    }

    public func replaceFolderSource(id: String) async {
        #if os(macOS)
        guard let old = bookmarkStore.bookmark(id: id),
              let replacement = await BookmarkStore.pickFolder() else { return }
        cancelIndexing()
        bookmarkStore.remove(id: id)
        _ = try? indexStore.removeAssets(sourceLabel: old.displayName)
        _ = try? bookmarkStore.add(
            url: replacement,
            includeSubfolders: old.includeSubfolders,
            includedSubfolderPaths: nil
        )
        suggestStructureAfterDiscovery = true
        startDiscoverOnly()
        #endif
    }

    public func chooseCatalogStructureDestination() async {
        #if os(macOS)
        guard let url = await DestinationStore.pickFolder() else { return }
        await addDestination(from: url)
        #endif
    }

    public func createSuggestedCatalogStructure() async {
        guard let destination = destinationStore.activeDestination else {
            await chooseCatalogStructureDestination()
            return
        }
        let names = FileTransferCoordinator.suggestedCatalogFolders.filter { structureFolders.contains($0) }
        guard !names.isEmpty else {
            indexingCoordinator.reportFailure(tr("Choose at least one folder to create.", "Choisissez au moins un dossier à créer."))
            return
        }
        do {
            try await destinationStore.withSecurityScopedAccessAsync(destination) { root in
                try await fileTransfer.ensureSuggestedCatalogLayout(at: root, folders: names)
            }
            showCatalogStructureWizard = false
            appMode = .organize
            refreshOrganizePlan()
        } catch {
            indexingCoordinator.reportFailure(error.localizedDescription)
        }
    }

    public func scanStandardMacLocations() {
        showMacScanWizard = false
        for url in MacScanLocations.standard where FileManager.default.isReadableFile(atPath: url.path) {
            _ = try? bookmarkStore.add(url: url, includeSubfolders: true, includedSubfolderPaths: nil)
        }
        startDiscoverOnly()
    }

    public func openFullDiskAccessSettings() {
        #if os(macOS)
        NSWorkspace.shared.open(FullDiskAccessProbe.settingsURL)
        #endif
    }

    public func browseEntireCatalog() {
        browseScope = .entireCatalog
        focus(mode: .library)
        runSearch()
    }

    /// The first Organize step still missing, so no screen offers a button the user cannot act on.
    public var organizeBlocker: OrganizeBlocker? {
        OrganizeBlocker.first(hasDestination: activeDestination != nil, transferChosen: transferChoiceConfirmed)
    }

    /// Only an explicit "Review the list" presents the sheet. Navigation never does.
    public func reviewOrganizePlan() {
        refreshOrganizePlan()
        showOrganizePlan = true
    }

    public func refreshOrganizePlan() {
        refreshFilingSummary()
        let filing = filingSummary
        organizePlan = OrganizePlanner.preview(
            candidates: organizeCandidates(),
            inDestinationPaths: filing.inDestinationPaths,
            originPaths: filing.originPaths,
            outsidePaths: filing.outsidePaths,
            rule: activeAssistantRule
        )
        organizePlanReviewed = true
        notchChrome.planCount = organizePlan.filter { !$0.blocked }.count
        notchChrome.blockedPlanCount = organizePlan.filter(\.blocked).count
        refineOrganizePlanWithJev()
    }

    private func organizeCandidates() -> [OrganizeCandidate] {
        ((try? indexStore.fetchAssets()) ?? []).map {
            OrganizeCandidate(
                id: $0.id,
                path: $0.fileURL.path,
                pipelineName: $0.pipeline.displayName,
                sourceLabel: $0.sourceLabel,
                kind: $0.kind,
                fileExtension: $0.fileExtension ?? $0.fileURL.pathExtension,
                date: $0.captureDate ?? $0.modifiedAt,
                evidenceComplete: $0.isAnalyzed && $0.evidenceVersion >= EvidenceCard.currentVersion,
                undoneFolder: $0.undoneFolder
            )
        }
    }

    public func clearAssistantScope() {
        assistantSlice = .everything
        assistantSliceActive = false
        updateAssistantText(assistantText)
    }

    /// Points the command field at one catalog and the extensions still selected.
    public func setAssistantSlice(_ slice: CatalogSlice) {
        assistantSlice = slice
        assistantSliceActive = true
        let composition = slice.sourceLabel.flatMap { catalogCompositions[$0] }
        let kept = composition?.extensions.filter { !slice.excludedExtensions.contains($0.fileExtension) } ?? []
        let names = kept.map(\.fileExtension).filter { !$0.isEmpty }
        let source = slice.sourceLabel ?? tr("this catalog", "ce catalogue")
        let prompt: String
        if names.isEmpty {
            prompt = tr("Organize the files in \(source)", "Ranger les fichiers de \(source)")
        } else if !slice.excludedExtensions.isEmpty {
            let wanted = names.joined(separator: ", ")
            let unwanted = slice.excludedExtensions.sorted().joined(separator: ", ")
            prompt = tr("Organize \(wanted) in \(source), leave out \(unwanted)", "Ranger \(wanted) de \(source), laisser \(unwanted)")
        } else {
            prompt = tr("Organize the files in \(source)", "Ranger les fichiers de \(source)")
        }
        updateAssistantText(prompt)
        appMode = .sources
    }

    public func updateAssistantText(_ text: String) {
        assistantText = text
        let knownExtensions = Set(catalogCompositions.values.flatMap { $0.extensions.map(\.fileExtension) })
        let sources = bookmarkStore.folders.map(\.displayName)
        let destinations = FileTransferCoordinator.suggestedCatalogFolders
        assistantCommand = AssistantParser.parse(
            text,
            knownExtensions: knownExtensions,
            sources: sources,
            folders: destinations
        )
        if assistantCommand.sourceLabel == nil, let source = assistantSlice.sourceLabel {
            assistantCommand.sourceLabel = source
        }
        if assistantCommand.included.isEmpty, assistantCommand.excluded.isEmpty,
           !assistantSlice.includedExtensions.isEmpty || !assistantSlice.excludedExtensions.isEmpty {
            assistantCommand.included = assistantSlice.includedExtensions
            assistantCommand.excluded = assistantSlice.excludedExtensions
        }
        let local = AssistantOfflineClassifier.classify(text, command: assistantCommand)
        applyAssistantResult(local)
        scheduleJevAssistant(for: text)
    }

    public func chooseAssistantIntent(_ intent: AssistantIntent) {
        assistantMemory = AssistantDecide.force(intent, text: assistantText)
        rebuildAssistantPreview()
    }

    public func clearAssistant() {
        assistantJevTask?.cancel()
        assistantText = ""
        assistantMemory = AssistantMemory()
        assistantCommand = AssistantCommand()
        assistantResult = AssistantResult(probabilities: [.none: 1])
        assistantSlice = .everything
        assistantSliceActive = false
        assistantPreview = []
        assistantFindTask?.cancel()
        assistantFind = nil
        activeAssistantRule = nil
    }

    public func openAssistantHit(_ asset: MediaAssetSummary) {
        commandQuery = assistantCommand.searchQuery
        focus(mode: .library)
        runSearch()
        openPreview(asset)
    }

    public func submitAssistant() {
        if assistantMemory.ui.activeIntent == .find {
            if let find = assistantFind, !find.searching, find.hits.isEmpty {
                Task { await addLocations() }
            } else {
                showAssistantFindInLibrary()
            }
            return
        }
        guard case .committed(let intent, _) = assistantMemory.ui else { return }
        switch intent {
        case .find:
            showAssistantFindInLibrary()
        case .scan:
            if assistantCommand.scansWholeMac {
                showMacScanWizard = true
            } else {
                Task { await addLocations() }
            }
        case .slice:
            assistantSlice = assistantCommand.slice
            assistantSliceActive = true
            focus(mode: .library)
            reloadLibrary()
        case .organizeByType, .organizeByDate, .organizeByContent:
            activeAssistantRule = makeAssistantRule(intent)
            refreshOrganizePlan()
            appMode = .organize
        case .leaveInPlace:
            assistantPreview = []
        case .review:
            focus(mode: .review)
        case .none:
            break
        }
    }

    private func applyAssistantResult(_ result: AssistantResult) {
        assistantResult = result
        assistantMemory = AssistantDecide.decide(assistantMemory, result: result, text: assistantText)
        rebuildAssistantPreview()
    }

    private func makeAssistantRule(_ intent: AssistantIntent) -> OrganizePlanRule {
        var slice = assistantCommand.slice
        if slice.isEverything, !assistantSlice.isEverything { slice = assistantSlice }
        return OrganizePlanRule(
            intent: intent,
            slice: slice,
            destinationFolder: assistantCommand.folder,
            grouping: assistantCommand.grouping
        )
    }

    private func rebuildAssistantPreview() {
        if assistantMemory.ui.activeIntent == .find {
            scheduleAssistantFind()
        } else {
            assistantFindTask?.cancel()
            assistantFind = nil
        }
        guard let intent = assistantMemory.ui.activeIntent, intent.isPlan else {
            assistantPreview = []
            return
        }
        let filing = filingSummary
        assistantPreview = OrganizePlanner.preview(
            candidates: organizeCandidates(),
            inDestinationPaths: filing.inDestinationPaths,
            originPaths: filing.originPaths,
            outsidePaths: filing.outsidePaths,
            rule: makeAssistantRule(intent)
        )
    }

    private func scheduleAssistantFind() {
        let command = assistantCommand
        let query = command.searchQuery
        guard !query.isEmpty else {
            assistantFindTask?.cancel()
            assistantFind = nil
            return
        }
        if assistantFind?.query == query, assistantFind?.searching == false { return }
        var slice = command.slice
        if slice.sourceLabel == nil { slice.sourceLabel = assistantSlice.sourceLabel }
        let searched = catalogCompositions.values
            .filter { slice.sourceLabel == nil || $0.sourceLabel == slice.sourceLabel }
            .reduce(0) { $0 + slice.kept(in: $1).reduce(0) { $0 + $1.count } }
        let visualReady = ClipEmbeddingStore.status == .ready
        assistantFind = AssistantFindResult(query: query, hits: assistantFind?.hits ?? [], searchedCount: searched, visualSearchReady: visualReady)
        assistantFindTask?.cancel()
        assistantFindTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(220))
            guard let self, !Task.isCancelled else { return }
            let keeps: (MediaAssetRecord) -> Bool = { slice.contains(CompositionFile(record: $0)) }
            var seen = Set<String>()
            var labeled: [MediaAssetRecord] = []
            let probes = [query] + (command.searchTerms.count > 1 ? command.searchTerms : [])
            for probe in probes {
                let records = (try? indexStore.searchAssets(query: probe, includeFileNames: true, includeRecognizedText: true, limit: 60)) ?? []
                labeled += records.filter { keeps($0) && seen.insert($0.id).inserted }
            }
            var lookalikes: [MediaAssetRecord] = []
            if visualReady, labeled.count < 12 {
                do {
                    let text = try await ClipEmbeddingStore.shared.embedText(query)
                    let photo = try await ClipEmbeddingStore.shared.embedText("a photo of \(query)")
                    let semantic = try await SemanticCatalogSearch.shared.topHits(query: text, limit: 40, also: [photo], preferPhotographs: true)
                    let records = try indexStore.fetchAssets(ids: semantic.map(\.id))
                    let byID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
                    lookalikes = semantic.compactMap { byID[$0.id] }.filter { keeps($0) && seen.insert($0.id).inserted }
                } catch {
                    // Label and text matches stay usable when the visual model fails.
                }
            }
            guard !Task.isCancelled, assistantCommand.searchQuery == query else { return }
            let people = (try? indexStore.buildPersonNameLookup()) ?? [:]
            let hits = (labeled + lookalikes).prefix(12).map { MediaAssetSummary(record: $0, personDisplayName: people[$0.id]) }
            assistantFind = AssistantFindResult(
                query: query,
                hits: Array(hits),
                labeledCount: labeled.count,
                searchedCount: searched,
                searching: false,
                visualSearchReady: visualReady
            )
        }
    }

    /// Opens the Library on the same words, so the full result list is one click from the field.
    private func showAssistantFindInLibrary() {
        commandQuery = assistantCommand.searchQuery
        focus(mode: .library)
        runSearch()
    }

    private func scheduleJevAssistant(for text: String) {
        assistantJevTask?.cancel()
        guard JevCredential.isConfigured, text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 4 else { return }
        let source = assistantCommand.sourceLabel.flatMap { catalogCompositions[$0] }
        let summary = source.map {
            "\($0.sourceLabel): \($0.extensions.prefix(12).map { "\($0.fileExtension) \($0.count)" }.joined(separator: ", "))"
        } ?? "No source composition selected."
        let command = assistantCommand
        assistantJevTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            do {
                let state = """
                User command: \(text)
                Parsed by deterministic code: include \(command.included.sorted()), exclude \(command.excluded.sorted()), source \(command.sourceLabel ?? "none"), destination \(command.folder ?? "none"), grouping \(command.grouping?.rawValue ?? "none").
                Catalog summary: \(summary)
                Nothing has moved. Choose an intent only; do not extract values.
                """
                guard let result = try await JevClient.askAssistant(state: state), !Task.isCancelled else { return }
                self?.applyAssistantResult(result)
            } catch {
                // The local result remains visible and actionable.
            }
        }
    }

    /// Asks Jev once per small local group. The sheet already shows the local folders; a failure leaves them as they are.
    private func refineOrganizePlanWithJev() {
        organizeRefineTask?.cancel()
        guard JevCredential.isConfigured else { return }
        let snapshot = organizePlan
        let records = Dictionary(uniqueKeysWithValues: ((try? indexStore.fetchAssets()) ?? []).map { ($0.id, $0) })
        organizeRefineTask = Task { [weak self] in
            let groups = Dictionary(grouping: snapshot.filter { !$0.blocked && $0.proposedFolder.isEmpty == false }) {
                $0.proposedFolder
            }
            var replacements: [String: String] = [:]
            for (folder, items) in groups where items.count <= JevAdvisor.maxGroupSize {
                if Task.isCancelled { return }
                let evidence = items.prefix(5).compactMap { item in records[item.id].map(EvidenceCard.init(record:)) }
                guard let proposed = await JevAdvisor.proposeFolder(localFolder: folder, evidence: evidence) else { continue }
                for item in items {
                    replacements[item.id] = proposed
                }
            }
            guard let self, !replacements.isEmpty, !Task.isCancelled else { return }
            organizePlan = organizePlan.map { item in
                guard let folder = replacements[item.id], !item.blocked else { return item }
                return OrganizePlanItem(
                    id: item.id,
                    fileName: item.fileName,
                    sourcePath: item.sourcePath,
                    proposedFolder: folder,
                    reason: tr("Jev suggested \(folder) from catalog evidence. Nothing is moved until you approve.", "Jev propose \(folder) d’après le catalogue. Rien n’est déplacé sans votre accord."),
                    blocked: false,
                    blockReason: nil
                )
            }
            notchChrome.planCount = organizePlan.filter { !$0.blocked }.count
        }
    }

    public func approveSafeOrganization() async {
        guard transferChoiceConfirmed else { return }
        guard let destination = destinationStore.activeDestination else {
            showDestinationWizard = true
            return
        }
        let safe = organizePlan.filter { !$0.blocked }
        guard !safe.isEmpty else { return }
        let records = (try? indexStore.fetchAssets()) ?? []
        let byID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
        do {
            var lastURL: URL?
            for item in safe {
                guard let record = byID[item.id] else { continue }
                let asset = MediaAssetSummary(record: record)
                guard FileManager.default.fileExists(atPath: asset.fileURL.path) else { continue }
                let newURL = try await performTransfer(
                    asset: asset,
                    to: destination,
                    folderName: item.proposedFolder
                )
                try transferJournal.record(
                    assetID: item.id,
                    sourcePath: asset.fileURL.path,
                    destinationPath: newURL.path,
                    mode: fileTransferMode
                )
                try indexStore.updateAssetPath(assetID: item.id, newURL: newURL)
                if fileTransferMode == .copyThenConfirmDelete, asset.fileURL.path != newURL.path {
                    pendingDeleteSourcePaths.append(asset.fileURL.path)
                }
                lastURL = newURL
            }
            if fileTransferMode == .copyThenConfirmDelete, !pendingDeleteSourcePaths.isEmpty {
                showConfirmDeleteOrigins = true
            }
            reloadLibrary()
            #if os(macOS)
            if let lastURL {
                NSWorkspace.shared.activateFileViewerSelecting([lastURL])
            }
            #endif
        } catch {
            indexingCoordinator.reportFailure(error.localizedDescription)
        }
    }

    public func ingestDropped(_ urls: [URL]) {
        #if os(macOS)
        let folder = urls.first(where: \.hasDirectoryPath) ?? urls.first?.deletingLastPathComponent()
        guard let folder else { return }
        Task { await beginFolderIntake(url: folder) }
        #endif
    }

    private func beginFolderIntake(url: URL, focusOrganize: Bool = true) async {
        #if os(macOS)
        MainWindow.shared.show()
        pendingFolderURL = url
        pendingIncludeSubfolders = true
        selectedSubfolderPaths = []
        let started = url.startAccessingSecurityScopedResource()
        folderEstimate = (try? await FolderTreeScanner.estimate(at: url))
            ?? FolderTreeEstimate(rootName: url.lastPathComponent, totalImages: 0, totalVideos: 0, totalBytes: 0, nodes: [])
        if started { url.stopAccessingSecurityScopedResource() }
        showFolderIntakeWizard = true
        if focusOrganize {
            appMode = .organize
        }
        #endif
    }

    public func focus(mode: AppMode) {
        appMode = mode
        #if os(macOS)
        MainWindow.shared.show()
        #endif
    }

    /// Shows the files that wait for a yes, whatever the window was showing.
    public func openRulesReview() {
        showSettings = false
        commandOrbPresented = false
        opensRulesReview = true
        focus(mode: .rules)
    }

    public func activateIslandStatus() {
        #if os(macOS)
        MainWindow.shared.show()
        #endif
        switch jobCenter.progress.kind {
        case .analyze, .cluster:
            appMode = .review
        case .discover, .transfer:
            appMode = .library
        case .idle:
            appMode = duplicateGroups.isEmpty ? .library : .review
        }
    }

    public func openGarden() {
        libraryViewMode = .orbit
        selectedPersonCollectionID = nil
        focus(mode: .library)
    }

    public func openInbox() {
        browseScope = .inbox
        selectedPersonCollectionID = nil
        focus(mode: .library)
        reloadLibrary()
    }

    public func openDuplicates() {
        focus(mode: .review)
        runDuplicateScan()
    }

    public func focusSearch() {
        showSettings = false
        commandOrbPresented = true
        #if os(macOS)
        MainWindow.shared.show()
        #endif
    }

    #if os(macOS)
    /// ⌘K: opens the search, or closes it when it is on screen.
    func toggleSearch() {
        if commandOrbPresented, !showSettings, MainWindow.shared.isOpen {
            commandOrbPresented = false
        } else {
            focusSearch()
        }
    }
    #endif

    public func noteNotchQuery(_ query: String) {
        if commandQuery != query {
            commandQuery = query
        }
    }

    public func submitNotchSearch(_ query: String) {
        commandQuery = query
        focus(mode: .library)
        runSearch()
    }

    public func clearNotchSearch() {
        commandQuery = ""
        notchChrome.query = ""
        notchChrome.searchActive = false
        notchChrome.hits = []
        reloadLibrary()
    }

    public func selectNotchSavedSearch(id: String) {
        guard let record = (try? indexStore.fetchSavedSearches())?.first(where: { $0.id == id }) else { return }
        focus(mode: .library)
        applySavedSearch(record)
    }

    public func selectNotchPerson(id: String) {
        focus(mode: .library)
        selectPersonCollection(id: id)
    }

    public func openNotchHit(_ asset: MediaAssetSummary) {
        focus(mode: .library)
        openPreview(asset)
    }

    private func refreshNotchLinks() {
        let saved = (try? indexStore.fetchSavedSearches()) ?? []
        notchChrome.saved = saved.prefix(5).map {
            NotchLink(id: $0.id, title: $0.name, subtitle: $0.query)
        }
        notchChrome.people = personCollections.filter { collection in
            if let userTitle = collection.userTitle, !userTitle.isEmpty { return true }
            return !collection.title.hasPrefix("Person ")
        }
        .prefix(5)
        .map { NotchLink(id: $0.id, title: $0.displayTitle, subtitle: "") }
        notchChrome.assetCount = indexStore.assetCount
        notchChrome.folderCount = bookmarkStore.folders.count
        notchChrome.inboxCount = inboxCount
        let otherSuggestions = collections.filter {
            $0.isSuggested && !$0.isAccepted && $0.collectionKind != .person
        }.count
        notchChrome.suggestionCount = otherSuggestions + personReviewGroups.count
        notchChrome.duplicateCount = duplicateGroups.count
        notchChrome.pipelineName = selectedPipeline.displayName
        notchChrome.latest = Array(displayedAssets.prefix(5))
        notchChrome.photoCount = (try? indexStore.count(kind: .image)) ?? 0
        notchChrome.videoCount = (try? indexStore.count(kind: .video)) ?? 0
        notchChrome.audioCount = (try? indexStore.count(kind: .audio)) ?? 0
        let snapshot = ScanStats.shared.snapshot()
        if snapshot.skippedTrees > 0 {
            ScanSessionStore.save(skippedTrees: snapshot.skippedTrees)
        }
        notchChrome.skippedTrees = max(snapshot.skippedTrees, ScanSessionStore.load()?.skippedTrees ?? 0)
        notchChrome.fullDiskAccess = FullDiskAccessProbe.isGranted()
        notchChrome.clipReady = ClipEmbeddingStore.status == .ready
        notchChrome.clipEmbeddedCount = (try? indexStore.clipEmbeddedCount()) ?? 0
        notchChrome.planCount = organizePlan.filter { !$0.blocked }.count
        notchChrome.blockedPlanCount = organizePlan.filter(\.blocked).count
    }

    public func confirmFolderIntake() {
        guard pendingFolderURL != nil else { return }
        showFolderIntakeWizard = false
        let paths: [String]? = pendingIncludeSubfolders
            ? Array(selectedSubfolderPaths)
            : [""]
        if let url = pendingFolderURL {
            _ = try? bookmarkStore.add(
                url: url,
                includeSubfolders: pendingIncludeSubfolders,
                includedSubfolderPaths: paths
            )
            intakeAddedAny = true
            #if os(macOS)
            startSourceFolderWatcher()
            #endif
        }
        pendingFolderURL = nil
        continueIntakeOrScan()
    }

    public func cancelFolderIntake() {
        pendingFolderURL = nil
        folderEstimate = nil
        pendingIntakeURLs = []
        showFolderIntakeWizard = false
        if intakeAddedAny {
            intakeAddedAny = false
            startDiscoverOnly()
        }
    }

    public func setFolderIncludesSubfolders(id: String, include: Bool) {
        bookmarkStore.setIncludeSubfolders(id: id, include: include)
    }

    /// Walks one saved folder again, using its subfolder setting. Files stay where they are.
    public func rescanFolderSource(id: String) {
        guard let bookmark = bookmarkStore.bookmark(id: id) else { return }
        let extensions = scanDocumentExtensions.isEmpty ? DocumentFormats.extensions : scanDocumentExtensions
        let kinds = scanKinds.isEmpty ? Set(MediaKind.allCases) : scanKinds
        Task {
            await indexingCoordinator.scanBookmarks(
                [bookmark],
                runAnalysis: false,
                kinds: kinds,
                documentExtensions: extensions
            )
        }
    }

    private func presentNextIntake() async {
        guard let url = pendingIntakeURLs.first else {
            if intakeAddedAny {
                intakeAddedAny = false
                startDiscoverOnly()
            }
            return
        }
        pendingIntakeURLs.removeFirst()
        await beginFolderIntake(url: url, focusOrganize: false)
    }

    private func continueIntakeOrScan() {
        if pendingIntakeURLs.isEmpty {
            if intakeAddedAny {
                intakeAddedAny = false
                startDiscoverOnly()
            }
            return
        }
        Task { await presentNextIntake() }
    }

    public func addDestination() async {
        #if os(macOS)
        guard let url = await DestinationStore.pickFolder() else { return }
        await addDestination(from: url)
        #endif
    }

    public func addDestination(from url: URL) async {
        do {
            _ = try destinationStore.add(url: url)
            refreshFilingSummary()
            objectWillChange.send()
        } catch {
            indexingCoordinator.reportFailure(error.localizedDescription)
        }
    }

    public func selectDestination(id: String) {
        destinationStore.setActive(id: id)
        refreshFilingSummary()
        objectWillChange.send()
    }

    public func removeDestination(id: String) {
        destinationStore.remove(id: id)
        objectWillChange.send()
    }

    public func finishDestinationSetup() {
        showDestinationWizard = false
        appMode = .organize
    }

    public func startDiscoverOnly() {
        let extensions = scanDocumentExtensions.isEmpty ? DocumentFormats.extensions : scanDocumentExtensions
        indexingCoordinator.startFolderIndexing(
            scanAllSavedSources: true,
            runAnalysis: false,
            kinds: scanKinds.isEmpty ? Set(MediaKind.allCases) : scanKinds,
            documentExtensions: extensions
        )
    }

    public func setScanDocumentExtension(_ ext: String, enabled: Bool) {
        var next = scanDocumentExtensions
        if enabled {
            next.insert(ext)
        } else if next.count > 1 {
            next.remove(ext)
        }
        scanDocumentExtensions = next
        ScanKindStore.saveExtensions(next)
    }

    public func setScanKind(_ kind: MediaKind, enabled: Bool) {
        var next = scanKinds
        if enabled {
            next.insert(kind)
        } else if next.count > 1 {
            next.remove(kind)
        }
        scanKinds = next
        ScanKindStore.save(next)
    }

    public func promptAITaggingIfNeeded() {
        guard !skipAITaggingPrompt else {
            startBackgroundAnalysis()
            return
        }
        showStartAITagging = true
    }

    public func prepareInteractiveLaunch() {
        let needsDownload = ClipEmbeddingStore.status != .ready
        if needsDownload {
            showClipWeightSplash = true
            clipWeightProgress = .starting
            clipWeightError = nil
        }
        Task { @MainActor in
            if needsDownload {
                await downloadClipWeightsForSplash()
            } else {
                notchChrome.clipReady = true
            }
            try? await Task.sleep(for: .seconds(2))
            startDeferredClipIndexing()
        }
    }

    public func retryClipWeightDownload() {
        clipWeightError = nil
        clipWeightProgress = .starting
        Task { await downloadClipWeightsForSplash() }
    }

    public func dismissClipWeightSplash() {
        showClipWeightSplash = false
    }

    private func downloadClipWeightsForSplash() async {
        clipWeightError = nil
        do {
            try await ClipEmbeddingStore.shared.ensureWeights { progress in
                Task { @MainActor in
                    self.clipWeightProgress = progress
                }
            }
            notchChrome.clipReady = ClipEmbeddingStore.status == .ready
            showClipWeightSplash = false
        } catch {
            notchChrome.clipReady = false
            clipWeightError = tr("The download did not finish. You can try again, or keep going with file names and on-device Vision labels.", "Le téléchargement n’est pas allé au bout. Vous pouvez réessayer, ou continuer avec les noms de fichiers et les labels Vision de ce Mac.")
        }
    }

    public func setIncludeFileNamesInSearch(_ include: Bool) {
        guard includeFileNamesInSearch != include else { return }
        includeFileNamesInSearch = include
        SiftRuntime.defaults.set(include, forKey: "sift.search.includeFileNames")
        if !commandQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            runSearch()
        }
    }

    public func startDeferredClipIndexing() {
        guard ClipEmbeddingStore.status == .ready, !indexingCoordinator.isRunning else { return }
        guard ((try? indexStore.unanalyzedCount()) ?? 0) == 0 else { return }
        let pending = (try? indexStore.clipPendingCount()) ?? 0
        guard pending > 0 else { return }
        indexingCoordinator.startClipIndexingOnly()
    }

    public func startBackgroundAnalysis() {
        showStartAITagging = false
        guard !indexingCoordinator.isRunning else { return }
        indexingCoordinator.startAnalysisPassOnly()
        SiftNotificationService.requestAuthorizationIfNeeded()
    }

    /// Asset targeted by organize actions: preview carousel wins when open.
    public var assetForOrganizeActions: MediaAssetSummary? {
        if showAssetPreview, let preview = previewAsset { return preview }
        return selectedAsset
    }

    public func moveSelectedAsset(to bucket: StagingBucket) async {
        guard let asset = assetForOrganizeActions else { return }
        await moveAsset(asset, to: bucket)
    }

    public func moveAsset(_ asset: MediaAssetSummary, to bucket: StagingBucket) async {
        guard transferChoiceConfirmed else { return }
        guard let destination = destinationStore.activeDestination else { return }

        let sourcePath = asset.fileURL.path
        guard FileManager.default.fileExists(atPath: sourcePath) else {
            indexingCoordinator.reportFailure(tr("File not found at \(sourcePath). Try rescanning the source folder.", "Fichier introuvable : \(sourcePath). Essayez de rescanner le dossier source."))
            return
        }

        do {
            let newURL = try await performTransfer(asset: asset, to: destination, bucket: bucket)
            try transferJournal.record(
                assetID: asset.id,
                sourcePath: sourcePath,
                destinationPath: newURL.path,
                mode: fileTransferMode
            )
            try indexStore.updateAssetPath(assetID: asset.id, newURL: newURL)
            if fileTransferMode == .copyThenConfirmDelete, sourcePath != newURL.path {
                pendingDeleteSourcePaths.append(sourcePath)
                showConfirmDeleteOrigins = true
            }
            refreshAfterAssetMoved(movedAssetID: asset.id)
            #if os(macOS)
            NSWorkspace.shared.activateFileViewerSelecting([newURL])
            #endif
        } catch {
            indexingCoordinator.reportFailure(error.localizedDescription)
        }
    }

    private func performTransfer(
        asset: MediaAssetSummary,
        to destination: DestinationBookmark,
        bucket: StagingBucket
    ) async throws -> URL {
        let source = asset.fileURL
        if let sourceBookmark = bookmarkStore.folders.first(where: { $0.displayName == asset.sourceLabel }) {
            return try await bookmarkStore.withSecurityScopedAccessAsync(sourceBookmark) { _ in
                try await destinationStore.withSecurityScopedAccessAsync(destination) { destinationRoot in
                    try await fileTransfer.transfer(
                        from: source,
                        to: destinationRoot,
                        bucket: bucket,
                        mode: fileTransferMode
                    )
                }
            }
        }
        return try await destinationStore.withSecurityScopedAccessAsync(destination) { destinationRoot in
            try await fileTransfer.transfer(
                from: source,
                to: destinationRoot,
                bucket: bucket,
                mode: fileTransferMode
            )
        }
    }

    private func performTransfer(
        asset: MediaAssetSummary,
        to destination: DestinationBookmark,
        folderName: String
    ) async throws -> URL {
        let source = asset.fileURL
        if let sourceBookmark = bookmarkStore.folders.first(where: { $0.displayName == asset.sourceLabel }) {
            return try await bookmarkStore.withSecurityScopedAccessAsync(sourceBookmark) { _ in
                try await destinationStore.withSecurityScopedAccessAsync(destination) { destinationRoot in
                    try await fileTransfer.transfer(
                        from: source,
                        to: destinationRoot,
                        folderName: folderName,
                        mode: fileTransferMode
                    )
                }
            }
        }
        return try await destinationStore.withSecurityScopedAccessAsync(destination) { destinationRoot in
            try await fileTransfer.transfer(
                from: source,
                to: destinationRoot,
                folderName: folderName,
                mode: fileTransferMode
            )
        }
    }

    private func refreshAfterAssetMoved(movedAssetID: String) {
        reloadLibrary()
        if showAssetPreview {
            previewAssets = displayedAssets
            if let idx = previewAssets.firstIndex(where: { $0.id == movedAssetID }) {
                previewIndex = idx
            } else if !previewAssets.isEmpty {
                previewIndex = min(previewIndex, previewAssets.count - 1)
            } else {
                closePreview()
            }
            if let asset = previewAsset {
                selectAsset(asset, updateAmbientPalette: false)
            }
        }
    }

    public func syncPreviewSelection() {
        guard showAssetPreview, let asset = previewAsset else { return }
        selectedAsset = asset
    }

    public func enablePhotosLibrary() async {
        let granted = await indexingCoordinator.requestPhotoLibraryAccess()
        guard granted else { return }
        indexingCoordinator.scanPhotoLibraryIfEnabled()
    }

    public func pauseIndexing() { indexingCoordinator.pauseIndexing() }
    public func resumeIndexing() { indexingCoordinator.resumeIndexing() }
    public func stopIndexing() {
        showStartAITagging = false
        indexingCoordinator.stopIndexing()
    }
    public func cancelIndexing() {
        showStartAITagging = false
        indexingCoordinator.cancelIndexing()
    }

    public func continueIndexing() {
        indexingCoordinator.continueInterruptedIndexing()
    }

    public func resetAIProcessing() {
        try? indexingCoordinator.resetAIProcessing()
        reloadLibrary()
    }

    public func dismissIndexingStatus() {
        indexingCoordinator.dismissIndexingStatus()
    }

    public var pendingAnalysisCount: Int {
        (try? indexStore.unanalyzedCount()) ?? 0
    }

    public func removeFolderSource(id: String) {
        guard let bookmark = bookmarkStore.bookmark(id: id) else { return }
        cancelIndexing()
        bookmarkStore.remove(id: id)
        _ = try? indexStore.removeAssets(sourceLabel: bookmark.displayName)
        #if os(macOS)
        sourceFolderWatcher?.refreshBookmarkPaths()
        #endif
        reloadLibrary()
    }

    public func undoTransfer(_ record: TransferRecord) async {
        do {
            try transferJournal.undo(record: record)
            let destinationParent = URL(fileURLWithPath: record.destinationPath).deletingLastPathComponent()
            let folder: String
            if let root = try? resolvedDestinationRoot() {
                let rootPath = root.standardizedFileURL.path + "/"
                let parentPath = destinationParent.standardizedFileURL.path
                folder = parentPath.hasPrefix(rootPath) ? String(parentPath.dropFirst(rootPath.count)) : destinationParent.lastPathComponent
            } else {
                folder = destinationParent.lastPathComponent
            }
            try indexStore.recordUndoneTransfer(assetID: record.assetID, folder: folder)
            reloadLibrary()
        } catch {
            indexingCoordinator.reportFailure(error.localizedDescription)
        }
    }

    public func rejectLabel(assetID: String, label: String) {
        do {
            try indexStore.rejectLabel(assetID: assetID, label: label)
            let names = try indexStore.buildPersonNameLookup()
            if let record = try indexStore.fetchAsset(id: assetID) {
                let updated = MediaAssetSummary(record: record, personDisplayName: names[assetID])
                if let index = previewAssets.firstIndex(where: { $0.id == assetID }) {
                    previewAssets[index] = updated
                }
                selectedAsset = updated
            }
            reloadLibrary()
            rebuildAssistantPreview()
        } catch {
            indexingCoordinator.reportFailure(error.localizedDescription)
        }
    }

    public func saveCurrentSearchAsBookmark(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try? indexStore.saveSearch(
            name: trimmed,
            query: commandQuery,
            pipeline: selectedPipeline,
            scope: browseScope,
            sort: librarySort
        )
    }

    public func applySavedSearch(_ record: SavedSearchRecord) {
        commandQuery = record.query
        selectedPipeline = MediaPipeline(rawValue: record.pipelineRaw) ?? .all
        librarySort = LibraryAssetSort(rawValue: record.sortRaw) ?? .dateModifiedNewest
        browseScope = decodeBrowseScope(record.browseScopeRaw)
        runSearch()
    }

    private func decodeBrowseScope(_ raw: String) -> LibraryBrowseScope {
        if raw == "all" { return .allSources }
        if raw == "catalog" { return .entireCatalog }
        if raw == "inbox" { return .inbox }
        if raw.hasPrefix("source|") {
            let parts = raw.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            if parts.count >= 2 {
                let sub = parts.count > 2 && !parts[2].isEmpty ? parts[2] : nil
                return .source(bookmarkID: parts[1], subfolder: sub)
            }
        }
        return .allSources
    }

    public func rescanAllFolderSources() {
        startDiscoverOnly()
        promptAITaggingIfNeeded()
    }

    /// Return in the command field. A confident navigation answer opens that screen. Otherwise this is a normal search.
    public func commitCommand() {
        let query = commandQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        if let surface = JevAdvisor.localSurface(for: query) {
            commandRouteTitle = nil
            applyJevSurface(surface)
            commandOrbPresented = false
            return
        }
        Task { [weak self] in
            guard let self else { return }
            if let surface = await JevAdvisor.route(query: query),
               commandQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query {
                applyJevSurface(surface)
                commandOrbPresented = false
                return
            }
            rerankNextSearch = true
            runSearch()
        }
    }

    private func applyJevSurface(_ surface: JevSurface) {
        switch surface {
        case .search:
            runSearch()
        case .library:
            libraryViewMode = .grid
            focus(mode: .library)
        case .garden:
            openGarden()
        case .sources:
            focus(mode: .sources)
        case .inbox:
            openInbox()
        case .organize:
            focus(mode: .organize)
        case .review:
            focus(mode: .review)
        case .duplicates:
            openDuplicates()
        }
    }

    public func runSearch() {
        semanticSearchTask?.cancel()
        let shouldRerank = rerankNextSearch
        rerankNextSearch = false
        let trimmedQuery = commandQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if let surface = JevAdvisor.localSurface(for: trimmedQuery) {
            commandRouteTitle = JevAdvisor.routeTitle(for: surface)
            return
        }
        commandRouteTitle = nil
        do {
            let personNames = try indexStore.buildPersonNameLookup()
            let visualOnly = !includeFileNamesInSearch
            let keywordRecords = try indexStore.searchAssets(
                query: commandQuery,
                includeFileNames: includeFileNamesInSearch,
                includeRecognizedText: !visualOnly
            )
            var results = keywordRecords
                .map { MediaAssetSummary(record: $0, personDisplayName: personNames[$0.id]) }
            results = applyBrowseScope(to: results)
            displayedAssets = results
            notchChrome.query = commandQuery
            let trimmed = commandQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            notchChrome.searchActive = !trimmed.isEmpty
            notchChrome.hits = Array(results.prefix(6))
            if notchChrome.searchActive {
                appMode = .library
            }
            guard !trimmed.isEmpty, ClipEmbeddingStore.status == .ready else { return }
            let query = trimmed
            let keywordIDs = keywordRecords.map(\.id)
            let includeNames = includeFileNamesInSearch
            semanticSearchTask = Task { [weak self] in
                guard let self else { return }
                do {
                    let queryVector = try await ClipEmbeddingStore.shared.embedText(query)
                    let photoVector = try await ClipEmbeddingStore.shared.embedText("a photo of \(query)")
                    guard !Task.isCancelled, commandQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query else {
                        return
                    }
                    let semantic = try await SemanticCatalogSearch.shared.topHits(
                        query: queryVector,
                        also: [photoVector],
                        preferPhotographs: !includeNames
                    )
                    let documentIDs = Set(keywordRecords.filter { $0.kind == .document }.map(\.id))
                    let orderedIDs = SemanticRanker.blend(
                        keywordIDs: keywordIDs,
                        semantic: semantic,
                        limit: 100,
                        semanticFirst: !includeNames,
                        documentIDs: documentIDs
                    )
                    let records = try indexStore.fetchAssets(ids: orderedIDs)
                    let byID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
                    var blended = orderedIDs.compactMap { id -> MediaAssetSummary? in
                        guard let record = byID[id] else { return nil }
                        return MediaAssetSummary(record: record, personDisplayName: personNames[id])
                    }
                    blended = applyBrowseScope(to: blended)
                    guard !Task.isCancelled, commandQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query else {
                        return
                    }
                    displayedAssets = blended
                    notchChrome.hits = Array(blended.prefix(6))
                    if shouldRerank {
                        let documents = blended.filter { $0.kind == .document }
                        let others = blended.filter { $0.kind != .document }
                        let candidates = (documents.prefix(4) + others).prefix(8).map { item in
                            let labels = item.kind == .document
                                ? DocumentTags.sanitized(fileName: item.fileName, stored: item.topCategories)
                                : item.topCategories + item.detectedAnimals
                            return JevCandidate(
                                id: item.id,
                                fileName: item.fileName,
                                labels: Array(labels.prefix(6))
                            )
                        }
                        if let best = await JevAdvisor.promotedID(query: query, candidates: candidates),
                           !Task.isCancelled,
                           commandQuery.trimmingCharacters(in: .whitespacesAndNewlines) == query,
                           let picked = blended.first(where: { $0.id == best }) {
                            blended.removeAll { $0.id == best }
                            blended.insert(picked, at: 0)
                            displayedAssets = blended
                            notchChrome.hits = Array(blended.prefix(6))
                        }
                    }
                } catch {
                    // Keyword/Vision results remain usable if Core ML fails.
                }
            }
        } catch {
            reloadLibrary()
        }
    }

    private func applyBrowseScope(to input: [MediaAssetSummary]) -> [MediaAssetSummary] {
        var results = input
        if browseScope == .inbox {
            let roots = resolvedSourceRoots()
            let dest = try? resolvedDestinationRoot()
            results = results.filter {
                InboxFilter.isInbox(
                    assetURL: $0.fileURL,
                    sourceRoots: roots,
                    destinationRoot: dest
                )
            }
        } else if let label = browseSourceLabel {
            results = results.filter { $0.sourceLabel == label }
        }
        if let root = try? browseSourceRootURL() {
            results = results.filter {
                LibraryBrowseFilter.matchesSubfolder(
                    fileURL: $0.fileURL,
                    sourceRoot: root,
                    subfolder: browseSubfolderPath
                )
            }
        }
        return results
    }

    public func selectAsset(_ asset: MediaAssetSummary, updateAmbientPalette: Bool = true) {
        selectedAsset = asset
        let personNames = (try? indexStore.buildPersonNameLookup()) ?? [:]
        relatedAssets = (try? clusterEngine.relatedAssets(to: asset.id, limit: 8))?
            .map { MediaAssetSummary(record: $0, personDisplayName: personNames[$0.id]) } ?? []
        guard updateAmbientPalette else { return }
        Task {
            if let path = asset.thumbnailPath {
                palette = await ColorExtractor.extract(from: URL(fileURLWithPath: path))
            }
        }
    }

    public func renameCollection(id: String, to name: String) {
        let title = name.isEmpty ? nil : name
        if personReviewGroups.contains(where: { $0.id == id }) {
            try? indexStore.renamePersonGroup(id: id, userTitle: title)
        } else {
            try? indexStore.renameCollection(id: id, userTitle: title)
        }
        reloadLibrary()
    }

    public func dismissPostOrganizeSuccess() {
        showPostOrganizeSuccess = false
    }

    public func onDiscoverCompleteForOrganize() {
        guard indexStore.assetCount > 0 else { return }
        browseScope = .entireCatalog
        appMode = .library
        if suggestStructureAfterDiscovery {
            suggestStructureAfterDiscovery = false
            showCatalogStructureWizard = true
        } else {
            showPostOrganizeSuccess = true
        }
    }

    public func keepCopiedOrigins() {
        pendingDeleteSourcePaths = []
        showConfirmDeleteOrigins = false
    }

    public func deleteCopiedOrigins() {
        let urls = pendingDeleteSourcePaths.map { URL(fileURLWithPath: $0) }
        pendingDeleteSourcePaths = []
        showConfirmDeleteOrigins = false
        #if os(macOS)
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.recycle(urls) { _, _ in }
        #endif
    }

    public func updateWindowContentSize(_ size: CGSize) {
        guard size.width > 100, size.height > 100 else { return }
        windowContentSize = size
    }

    public func openPreview(_ asset: MediaAssetSummary) {
        let pool = displayedAssets.isEmpty ? [asset] : displayedAssets
        let index = pool.firstIndex(where: { $0.id == asset.id }) ?? 0
        presentPreview(pool, index: index)
        selectAsset(asset, updateAmbientPalette: false)
    }

    /// Gives the carousel a real size. A zero panel is only the dimmed backdrop.
    private func presentPreview(_ assets: [MediaAssetSummary], index: Int) {
        guard !assets.isEmpty else { return }
        if previewPanelSize.width < 200 || previewPanelSize.height < 200 {
            previewPanelSize = CGSize(
                width: max(windowContentSize.width, 960) * 0.88,
                height: max(windowContentSize.height, 640) * 0.88
            )
        }
        previewAssets = assets
        previewIndex = min(max(index, 0), assets.count - 1)
        previewIsFullscreen = false
        showAssetPreview = true
    }

    public func restoreLibraryIfSearchEmptiedIt() {
        let command = JevAdvisor.localSurface(for: commandQuery) != nil
        let emptied = notchChrome.searchActive && displayedAssets.isEmpty
        guard command || emptied else { return }
        commandQuery = ""
        commandRouteTitle = nil
        notchChrome.query = ""
        notchChrome.searchActive = false
        notchChrome.hits = []
        reloadLibrary()
    }

    public func stepPreview(by delta: Int) {
        guard !previewAssets.isEmpty else { return }
        let next = min(max(previewIndex + delta, 0), previewAssets.count - 1)
        guard next != previewIndex else { return }
        previewIndex = next
        if let asset = previewAsset {
            selectAsset(asset, updateAmbientPalette: false)
        }
    }

    public func selectPreview(at index: Int) {
        guard index >= 0, index < previewAssets.count else { return }
        previewIndex = index
        syncPreviewSelection()
    }

    public func closePreview() {
        showAssetPreview = false
        previewAssets = []
        previewIndex = 0
        previewIsFullscreen = false
        previewPanelSize = .zero
    }

    public func clearSelection() {
        selectedAsset = nil
        relatedAssets = []
        updatePalette()
    }

    private func updatePalette() {
        guard let first = displayedAssets.first,
              let path = first.thumbnailPath else {
            palette = .defaultPalette
            return
        }
        Task {
            palette = await ColorExtractor.extract(from: URL(fileURLWithPath: path))
        }
    }

    #if os(macOS)
    /// Folder rules need the watcher even when catalog watching is off; `force` is for them.
    public func startSourceFolderWatcher(force: Bool = false) {
        guard watchSourceFolders || force || folderRules.enabledCount > 0 else { return }
        if sourceFolderWatcher == nil {
            let watcher = SourceFolderWatcher(bookmarkStore: bookmarkStore)
            watcher.onFoldersChanged = { [weak self] bookmarks, paths in
                guard let self else { return }
                Task { @MainActor in
                    self.folderRules.handleArrivals(bookmarks: bookmarks, paths: paths)
                    if self.watchSourceFolders {
                        await self.indexingCoordinator.ingestChangedFiles(bookmarks: bookmarks, paths: paths)
                    }
                }
            }
            sourceFolderWatcher = watcher
        }
        sourceFolderWatcher?.refreshBookmarkPaths()
        sourceFolderWatcher?.start()
    }

    public func stopSourceFolderWatcher() {
        // Rules that are on keep the watcher running; only catalog updates stop.
        guard folderRules.enabledCount == 0 else { return }
        sourceFolderWatcher?.stop()
    }
    #endif

    public func runDuplicateScan() {
        guard !isScanningDuplicates else { return }
        isScanningDuplicates = true
        duplicateScanFraction = 0.02
        duplicateScanLabel = tr("Reading the catalog…", "Lecture du catalogue…")
        Task { [weak self] in
            guard let self else { return }
            await Task.yield()
            let records = (try? indexStore.fetchAssets()) ?? []
            duplicateScanLabel = tr("Comparing \(records.count.grouped) photos…", "Comparaison de \(records.count.grouped) \(frPlural(records.count, "photo", "photos"))…")
            duplicateScanFraction = 0.08
            let groups = await DuplicateFinderEngine.findGroupsAsync(in: records) { [weak self] done, total in
                Task { @MainActor in
                    self?.noteDuplicateProgress(done: done, total: total)
                }
            }
            duplicateGroups = groups
            notchChrome.duplicateCount = groups.count
            duplicateScanFraction = 1
            duplicateScanLabel = groups.isEmpty ? tr("No duplicate groups", "Aucun doublon") : tr("\(groups.count) groups", "\(groups.count) \(frPlural(groups.count, "groupe", "groupes"))")
            isScanningDuplicates = false
        }
    }

    private func noteDuplicateProgress(done: Int, total: Int) {
        let fraction = 0.08 + 0.92 * Double(done) / Double(max(total, 1))
        duplicateScanFraction = min(1, fraction)
        duplicateScanLabel = tr("Comparing \(done.grouped) of \(total.grouped)", "Comparaison : \(done.grouped) sur \(total.grouped)")
    }

    public func openDuplicateGroupInPreview(_ group: DuplicateGroup) {
        let personNames = (try? indexStore.buildPersonNameLookup()) ?? [:]
        let records = (try? indexStore.fetchAssets(ids: group.memberIDs)) ?? []
        let order = Dictionary(uniqueKeysWithValues: group.memberIDs.enumerated().map { ($1, $0) })
        let assets = records
            .sorted { (order[$0.id] ?? 0) < (order[$1.id] ?? 0) }
            .map { MediaAssetSummary(record: $0, personDisplayName: personNames[$0.id]) }
        let index = assets.firstIndex(where: { $0.id == group.suggestedKeepID }) ?? 0
        presentPreview(assets, index: index)
    }

    /// Moves every file in the group except the suggested keep into the Trash, then drops those catalog rows.
    public func trashDuplicateExtras(_ group: DuplicateGroup) {
        let extraIDs = group.extraIDs
        guard !extraIDs.isEmpty else { return }
        let records = (try? indexStore.fetchAssets(ids: extraIDs)) ?? []
        let urls = records.map(\.fileURL).filter { FileManager.default.fileExists(atPath: $0.path) }
        #if os(macOS)
        NSWorkspace.shared.recycle(urls) { _, error in
            Task { @MainActor in
                guard error == nil else { return }
                try? self.indexStore.forgetAssets(ids: extraIDs)
                self.duplicateGroups.removeAll { $0.id == group.id }
                self.notchChrome.duplicateCount = self.duplicateGroups.count
                self.reloadLibrary()
            }
        }
        #else
        try? indexStore.forgetAssets(ids: extraIDs)
        duplicateGroups.removeAll { $0.id == group.id }
        reloadLibrary()
        #endif
    }

    public func acceptCollection(id: String) {
        if let group = personReviewGroups.first(where: { $0.id == id }) {
            try? indexStore.acceptPersonGroup(id: group.id, title: group.title)
        } else {
            try? indexStore.acceptCollection(id: id)
        }
        reloadLibrary()
    }

    public func acceptPersonGroup(_ group: PersonReviewGroup) {
        try? indexStore.acceptPersonGroup(id: group.id, title: group.title)
        reloadLibrary()
    }

    public func openPersonGroup(_ group: PersonReviewGroup) {
        let personNames = (try? indexStore.buildPersonNameLookup()) ?? [:]
        let records = (try? indexStore.fetchAssets(ids: group.assetIDs)) ?? []
        let order = Dictionary(uniqueKeysWithValues: group.assetIDs.enumerated().map { ($1, $0) })
        let assets = records
            .sorted { (order[$0.id] ?? 0) < (order[$1.id] ?? 0) }
            .map { MediaAssetSummary(record: $0, personDisplayName: personNames[$0.id]) }
        presentPreview(assets, index: 0)
    }

    public func rejectCollection(id: String) {
        try? indexStore.rejectCollection(id: id)
        reloadLibrary()
    }

    public func moveSelectedAssets(to bucket: StagingBucket) async {
        if selectedAssetIDs.isEmpty {
            await moveSelectedAsset(to: bucket)
            return
        }
        let targets = displayedAssets.filter { selectedAssetIDs.contains($0.id) }
        for asset in targets {
            await moveAsset(asset, to: bucket)
        }
        clearAssetSelection()
    }

    public func performFactoryReset(library: Bool, settings: Bool) {
        guard library || settings else { return }
        #if os(macOS)
        if settings { stopSourceFolderWatcher() }
        #endif
        try? LibraryResetCoordinator.reset(
            library: library,
            settings: settings,
            indexStore: indexStore,
            bookmarkStore: bookmarkStore,
            destinationStore: destinationStore
        )
        if settings {
            scanKinds = ScanKindStore.load()
            scanDocumentExtensions = ScanKindStore.loadExtensions()
        }
        if library {
            duplicateGroups = []
            clearAssetSelection()
        }
        reloadLibrary()
    }

    private func updateIslandVisibility() {
        #if os(macOS)
        islandController.install(
            jobs: jobCenter,
            chrome: notchChrome,
            onOpenMode: { [weak self] mode in self?.focus(mode: mode) },
            onActivateStatus: { [weak self] in self?.activateIslandStatus() },
            onOpenGarden: { [weak self] in self?.openGarden() },
            onOpenInbox: { [weak self] in self?.openInbox() },
            onOpenDuplicates: { [weak self] in self?.openDuplicates() },
            onFocusSearch: { [weak self] in self?.focusSearch() },
            onBrowseCatalog: { [weak self] in self?.browseEntireCatalog() },
            onPreviewPlan: { [weak self] in
                self?.refreshOrganizePlan()
                self?.focus(mode: .organize)
            },
            onStop: { [weak self] in self?.stopIndexing() },
            onSubmitSearch: { [weak self] query in self?.submitNotchSearch(query) },
            onQueryEdited: { [weak self] query in self?.noteNotchQuery(query) },
            onOpenHit: { [weak self] asset in self?.openNotchHit(asset) },
            onClearSearch: { [weak self] in self?.clearNotchSearch() },
            onDropURLs: { [weak self] urls in self?.ingestDropped(urls) },
            onPause: { [weak self] in self?.pauseIndexing() },
            onResume: { [weak self] in self?.resumeIndexing() },
            onQuit: {
                #if os(macOS)
                NSApp.terminate(nil)
                #endif
            }
        )
        if !isIndexing, case .complete = indexingCoordinator.phase, indexingCoordinator.finishedRuns > announcedRuns {
            announcedRuns = indexingCoordinator.finishedRuns
            SiftNotificationService.notify(
                title: "Sift",
                body: tr("Indexing finished — your library is ready.", "Indexation terminée : votre bibliothèque est prête.")
            )
        }
        #endif
    }
}

private enum ScanKindStore {
    private static let key = "sift.scan.kinds"

    static func load() -> Set<MediaKind> {
        guard let raw = SiftRuntime.defaults.stringArray(forKey: key) else {
            return Set(MediaKind.allCases)
        }
        let kinds = Set(raw.compactMap(MediaKind.init(rawValue:)))
        return kinds.isEmpty ? Set(MediaKind.allCases) : kinds
    }

    static func save(_ kinds: Set<MediaKind>) {
        SiftRuntime.defaults.set(kinds.map(\.rawValue).sorted(), forKey: key)
    }

    private static let extensionsKey = "sift.scan.documentExtensions"

    static func loadExtensions() -> Set<String> {
        guard let raw = SiftRuntime.defaults.stringArray(forKey: extensionsKey) else {
            return DocumentFormats.extensions
        }
        let known = Set(raw.filter { DocumentFormats.extensions.contains($0) })
        return known.isEmpty ? DocumentFormats.extensions : known
    }

    static func saveExtensions(_ extensions: Set<String>) {
        SiftRuntime.defaults.set(extensions.sorted(), forKey: extensionsKey)
    }
}

#if DEBUG
/// Implemented by a local, untracked file that films the launch video. Looked up by name at run time.
@MainActor
protocol SiftDemoTourRunning: AnyObject {
    static func run(_ session: SiftRootSession) async
}
#endif
