import SwiftUI
import SwiftData
import UniformTypeIdentifiers

private enum HomeSheetRoute: Identifiable {
    case createCollection
    case editCollection(VocabularyTopic)
    case builtInCatalog
    case sortCollections
    case quickAudioReview
    case wordDetail(VocabularyWord)

    var id: String {
        switch self {
        case .createCollection: return "createCollection"
        case .editCollection(let topic): return "edit-\(topic.id.uuidString)"
        case .builtInCatalog: return "builtInCatalog"
        case .sortCollections: return "sortCollections"
        case .quickAudioReview: return "quickAudioReview"
        case .wordDetail(let word): return "wordDetail-\(word.id.uuidString)"
        }
    }
}

private enum HomeFullScreenRoute: Identifiable {
    case dailyLearning
    case dueReview
    #if DEBUG
    case debugWordIntro(VocabularyWord)
    #endif

    var id: String {
        switch self {
        case .dailyLearning: return "dailyLearning"
        case .dueReview: return "dueReview"
        #if DEBUG
        case .debugWordIntro(let word): return "debugIntro-\(word.id.uuidString)"
        #endif
        }
    }
}

private enum HomeConfirmationRoute: Identifiable {
    case remove(VocabularyTopic)
    case delete(VocabularyTopic)

    var id: String {
        switch self {
        case .remove(let topic): return "remove-\(topic.id.uuidString)"
        case .delete(let topic): return "delete-\(topic.id.uuidString)"
        }
    }

    var title: String {
        switch self {
        case .remove: return "Gỡ bộ từ khỏi thư viện?"
        case .delete: return "Xóa bộ từ này?"
        }
    }

    var topic: VocabularyTopic {
        switch self {
        case .remove(let topic), .delete(let topic): return topic
        }
    }
}

/// Trang chủ V26.2 / V45.1 theo phong cách Cute × Minimal × Premium (Stack-Hardened):
/// Thống kê 4 cấp độ + Nút "Học tất cả" -> "+ Thêm Collection" / "Bộ từ có sẵn" -> Danh sách Collection sticker tối giản có kéo thả sắp xếp.
/// Đã tách subview cụ thể và gộp `.sheet`/`.fullScreenCover`/`.confirmationDialog` để bảo đảm giới hạn stack 1 MB trên thiết bị thật.
public struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.setScrollingoTabBarHidden) private var setTabBarHidden

    @Query(sort: \VocabularyTopic.createdAt, order: .forward) private var collections: [VocabularyTopic]
    @ObservedObject private var statsService = VocabularyStatisticsService.shared
    @ObservedObject private var accountManager = AccountSessionManager.shared

    @State private var activeFullScreenCover: HomeFullScreenRoute? = CommandLine.arguments.contains("-open_quiz") ? .dailyLearning : nil
    @State private var activeSheet: HomeSheetRoute? = CommandLine.arguments.contains("-open_quick_audio_review") ? .quickAudioReview : nil
    @State private var activeConfirmation: HomeConfirmationRoute? = nil

    @State private var sessionWords: [VocabularyWord] = []
    @State private var sessionDueReviewWords: [VocabularyWord] = []
    @State private var sessionTitleText: String = "Tiếp tục học"
    @State private var reviewSessionWords: [VocabularyWord] = []
    @State private var activeResumeSnapshot: ActiveLearningSessionSnapshot? = nil
    @State private var hasResumableSession: Bool = (ActiveLearningSessionStore.load() != nil)
    @State private var homeAvatarPath: String? = AvatarStorageService.shared.avatarPath(for: AccountSessionManager.shared.currentAccount.id)
    @State private var showingMemoryLegendPopover = false
    @State private var selectedCollectionForDetail: VocabularyTopic?
    @State private var openedSwipeCollectionID: UUID? = nil
    @State private var isReorderMode: Bool = false
    @State private var draggingCollectionID: UUID? = nil
    @State private var collectionSearchText: String = ""
    @State private var isShowingSearch: Bool = false
    @AppStorage(HomeCollectionSortOption.storageKey) private var selectedSortOptionRaw: String = HomeCollectionSortOption.manualOrder.rawValue
    @State private var isImportingCatalog: Bool = false
    @AppStorage(QuizEngine.preferredCEFRLevelStorageKey) private var preferredCEFRRaw: String = ""
    @State private var cefrSelectionNotice: String? = nil
    @State private var showingDailyNewWordsLimitAlert: Bool = false
    @State private var showingZeroDueShortcutAlert: Bool = false

    @MainActor private static var hasPerformedInitialBootstrap: Bool = false
    @MainActor private static var hasScheduledCatalogLoad: Bool = false

    public static func resetBootstrapForTesting() {
        hasPerformedInitialBootstrap = false
        hasScheduledCatalogLoad = false
    }

    public init() {}

    // MARK: - Real Vocabulary Metrics (V25.0 — Thống kê phi trùng lặp, không giữ @Query 5.000 từ)
    private var snapshot: VocabularyLibrarySnapshot { statsService.snapshot }
    private var preferredCEFRLevel: CEFRLevel? {
        CEFRLevel.parseStrict(preferredCEFRRaw)
    }
    private var hasStudyableWords: Bool {
        snapshot.actionableWordsCount > 0 || snapshot.libraryWordsCount > 0 || hasResumableSession
    }

    private var selectedSortOption: HomeCollectionSortOption {
        HomeCollectionSortOption(rawValue: selectedSortOptionRaw) ?? .manualOrder
    }

    private var selectedSortBinding: Binding<HomeCollectionSortOption> {
        Binding(
            get: { selectedSortOption },
            set: { newValue in
                selectedSortOptionRaw = newValue.rawValue
                if newValue != .manualOrder {
                    isReorderMode = false
                    draggingCollectionID = nil
                }
            }
        )
    }

    // MARK: - Ordered Collections & Integrated Offline Search
    private var myCollections: [VocabularyTopic] {
        let base = collections.filter { $0.isAddedToLibrary }
        let sorted = isReorderMode
            ? HomeCollectionSortOption.manualOrder.sort(base)
            : selectedSortOption.sort(base)

        let trimmed = collectionSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return sorted }
        return sorted.filter { VocabularySearchNormalizer.matchesCollection($0, query: trimmed) }
    }

    private var matchingSearchWords: [VocabularyWord] {
        let trimmed = collectionSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var seen = Set<UUID>()
        var matches: [VocabularyWord] = []
        for collection in collections where collection.isAddedToLibrary {
            for word in collection.words where seen.insert(word.id).inserted {
                if VocabularySearchNormalizer.matchesWord(word, query: trimmed, collectionTitle: collection.displayTitle) {
                    matches.append(word)
                    if matches.count >= 25 {
                        return matches
                    }
                }
            }
        }
        return matches
    }

    public var body: some View {
        NavigationStack {
            HomeScrollContentView(
                snapshot: snapshot,
                accountProfile: accountManager.currentAccount,
                homeAvatarPath: homeAvatarPath,
                preferredCEFRLevel: preferredCEFRLevel,
                cefrSelectionNotice: cefrSelectionNotice,
                hasStudyableWords: hasStudyableWords,
                hasResumableSession: hasResumableSession,
                orderedCollections: myCollections,
                matchingSearchWords: matchingSearchWords,
                selectedSortOption: selectedSortBinding,
                modelContext: modelContext,
                preferredCEFRRaw: $preferredCEFRRaw,
                cefrSelectionNoticeBinding: $cefrSelectionNotice,
                isShowingSearch: $isShowingSearch,
                isReorderMode: $isReorderMode,
                draggingCollectionID: $draggingCollectionID,
                openedSwipeCollectionID: $openedSwipeCollectionID,
                collectionSearchText: $collectionSearchText,
                showingMemoryLegendPopover: $showingMemoryLegendPopover,
                selectedCollectionForDetail: $selectedCollectionForDetail,
                onTapStudyAll: startContinueOrNewWordsSession,
                onTapReviewBacklog: {
                    startDueReviewSession(count: snapshot.backlogAssessment.recommendedReviewBatchSize)
                },
                onTapAddCollection: { activeSheet = .createCollection },
                onTapBuiltInCatalog: { activeSheet = .builtInCatalog },
                onTapSortCollections: { activeSheet = .sortCollections },
                onEditCollection: { activeSheet = .editCollection($0) },
                onOpenWordDetail: { activeSheet = .wordDetail($0) },
                onRequestRemoveCollection: { activeConfirmation = .remove($0) },
                onRequestDeleteCollection: { activeConfirmation = .delete($0) }
            )
            .navigationDestination(item: $selectedCollectionForDetail) { collection in
                CollectionDetailView(collection: collection)
            }
        }
        .alert("Chưa có từ đến hạn", isPresented: $showingZeroDueShortcutAlert) {
            Button("Đóng", role: .cancel) {}
        } message: {
            Text("Hiện chưa có từ nào đến hạn ôn tập. Các từ bạn vừa học sẽ xuất hiện tại đây khi tới lịch ôn.")
        }
        .modifier(
            HomePresentationsModifier(
                modelContext: modelContext,
                myCollections: myCollections,
                sessionWords: sessionWords,
                sessionDueReviewWords: sessionDueReviewWords,
                sessionTitleText: sessionTitleText,
                preferredCEFRLevel: preferredCEFRLevel,
                reviewSessionWords: reviewSessionWords,
                dailyNewWordsLimit: snapshot.dailyNewWordsLimit,
                activeResumeSnapshot: $activeResumeSnapshot,
                hasResumableSession: $hasResumableSession,
                openedSwipeCollectionID: $openedSwipeCollectionID,
                showingDailyNewWordsLimitAlert: $showingDailyNewWordsLimitAlert,
                activeSheet: $activeSheet,
                activeFullScreenCover: $activeFullScreenCover,
                activeConfirmation: $activeConfirmation,
                onStartFreshNewWords: startFreshNewWordsSession,
                onStartDueReview: { startDueReviewSession() }
            )
        )
        .modifier(
            HomeLifecycleModifier(
                modelContext: modelContext,
                collections: collections,
                statsService: statsService,
                accountManager: accountManager,
                setTabBarHidden: setTabBarHidden,
                onInitialAppearActions: handleInitialAppearActions,
                onStartLessonNotification: handleStartLessonNotification(_:),
                onOpenQuickAudioNotification: { activeSheet = .quickAudioReview },
                onStartDueReviewNotification: { maxCount, dueOnly in
                    if dueOnly {
                        startDueOnlyQuickReview(maxCount: maxCount)
                    } else {
                        startDueReviewSession(count: maxCount)
                    }
                },
                onOpenWordDetailNotification: handleOpenWordDetailNotification(_:),
                onAccountChanged: handleAccountChanged,
                onScheduleCatalogLoad: ensureForumFlashCatalogLoadedInBackground
            )
        )
    }

    private func handleInitialAppearActions() {
        setTabBarHidden(false)
        if !Self.hasPerformedInitialBootstrap {
            Self.hasPerformedInitialBootstrap = true
            ensureInitialDataSeeded()
        }
        hasResumableSession = (ActiveLearningSessionStore.load() != nil)
        homeAvatarPath = AvatarStorageService.shared.avatarPath(for: accountManager.currentAccount.id)
        VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: !statsService.hasLoadedOnce)
        if CommandLine.arguments.contains("-test_quiz") || CommandLine.arguments.contains("-test_quiz_finish") {
            sessionWords = QuizEngine.fetchWordsForNewLearningSession(context: modelContext).words
            activeFullScreenCover = .dailyLearning
        }
        #if DEBUG
        if CommandLine.arguments.contains("-open_word_intro"), activeFullScreenCover == nil {
            let allWords = (try? modelContext.fetch(FetchDescriptor<VocabularyWord>(sortBy: [SortDescriptor(\.word)]))) ?? []
            let requestedTerm: String? = {
                if let idx = CommandLine.arguments.firstIndex(of: "-open_word_intro_term"),
                   idx + 1 < CommandLine.arguments.count {
                    return CommandLine.arguments[idx + 1]
                }
                return nil
            }()
            let matchedWord: VocabularyWord? = {
                if let requestedTerm {
                    return allWords.first(where: { $0.word.caseInsensitiveCompare(requestedTerm) == .orderedSame })
                }
                return allWords.first(where: { $0.word.caseInsensitiveCompare("Book") == .orderedSame }) ?? allWords.first
            }()
            if let word = matchedWord {
                activeFullScreenCover = .debugWordIntro(word)
            }
        }
        if CommandLine.arguments.contains("-open_word_detail"), activeSheet == nil {
            let allWords = (try? modelContext.fetch(FetchDescriptor<VocabularyWord>(sortBy: [SortDescriptor(\.word)]))) ?? []
            if let word = allWords.first(where: { $0.word.caseInsensitiveCompare("Computer") == .orderedSame }) ?? allWords.first {
                activeSheet = .wordDetail(word)
            }
        }
        openFirstForumFlashCollectionIfRequested()
        #endif
    }

    #if DEBUG
    private func openFirstForumFlashCollectionIfRequested() {
        guard CommandLine.arguments.contains("-open_first_forumflash_collection"),
              selectedCollectionForDetail == nil else {
            return
        }
        let allTopics = (try? modelContext.fetch(FetchDescriptor<VocabularyTopic>(sortBy: [SortDescriptor(\.name)]))) ?? collections
        if let target = allTopics.first(where: { $0.isForumFlashCollection && $0.fastTotalWordsCount >= 100 }) {
            if !target.isAddedToLibrary {
                CollectionManagementService.addBuiltInCollectionToLibrary(target, context: modelContext)
            }
            selectedCollectionForDetail = target
        }
    }
    #endif

    private func handleOpenWordDetailNotification(_ userInfo: [AnyHashable: Any]?) {
        let targetID = userInfo?["wordId"] as? UUID
        let targetTerm = (userInfo?["term"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        if let targetID {
            let desc = FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.id == targetID })
            if let matched = (try? modelContext.fetch(desc))?.first {
                activeSheet = .wordDetail(matched)
                return
            }
        }
        if let targetTerm, !targetTerm.isEmpty {
            let exact = targetTerm
            let lower = targetTerm.lowercased()
            let cap = targetTerm.capitalized
            var fastDesc = FetchDescriptor<VocabularyWord>(
                predicate: #Predicate<VocabularyWord> { $0.word == exact || $0.word == lower || $0.word == cap }
            )
            fastDesc.fetchLimit = 5
            if let fastMatch = ((try? modelContext.fetch(fastDesc)) ?? [])
                .first(where: { $0.word.caseInsensitiveCompare(targetTerm) == .orderedSame }) {
                activeSheet = .wordDetail(fastMatch)
                return
            }
            let all = (try? modelContext.fetch(FetchDescriptor<VocabularyWord>(sortBy: [SortDescriptor(\.word)]))) ?? []
            if let matched = all.first(where: { $0.word.caseInsensitiveCompare(targetTerm) == .orderedSame }) {
                activeSheet = .wordDetail(matched)
            }
        }
    }

    private func handleStartLessonNotification(_ topicID: UUID?) {
        if case .dueReview = activeFullScreenCover {
            activeFullScreenCover = nil
        }
        let allowedNew = DailyGoalAndStreakService.effectiveNewWordsCountForSession(
            requestedPerSession: SessionPlanner.configuredCombinedNewWordsCount(),
            learnedNewToday: snapshot.todayNewWordsLearnedCount,
            dailyLimit: snapshot.dailyNewWordsLimit
        )
        guard allowedNew > 0 else {
            showingDailyNewWordsLimitAlert = true
            return
        }
        if let topicID, let chosen = collections.first(where: { $0.id == topicID }) {
            let scoped = VocabularyRecommendationEngine.selectNewWordsInCollection(
                chosen,
                count: allowedNew
            ).words
            if !scoped.isEmpty {
                activeResumeSnapshot = nil
                sessionWords = scoped
                sessionDueReviewWords = []
                sessionTitleText = chosen.displayTitle
                activeFullScreenCover = .dailyLearning
                return
            }
        }
        startFreshNewWordsSession()
    }

    private func handleAccountChanged() {
        activeResumeSnapshot = nil
        hasResumableSession = (ActiveLearningSessionStore.load() != nil)
        homeAvatarPath = AvatarStorageService.shared.avatarPath(for: accountManager.currentAccount.id)
        selectedCollectionForDetail = nil
        openedSwipeCollectionID = nil
        isReorderMode = false
        VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
    }

    private func ensureInitialDataSeeded() {
        let existingWordCount = (try? modelContext.fetchCount(FetchDescriptor<VocabularyWord>())) ?? 0
        if existingWordCount == 0 {
            let keepSampleProgress = CommandLine.arguments.contains("-seed_sample_progress")
                || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            SampleVocabularySeeder.seedDefaultWordsIfNeeded(
                context: modelContext,
                preserveSampleProgress: keepSampleProgress
            )
        }
        SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: modelContext)
        let enrichmentKey = "v18_catalog_enriched_v1"
        let didEnrichOnce = UserDefaults.standard.bool(forKey: enrichmentKey)
        for col in collections where col.isBuiltIn && !col.isForumFlashCollection && (col.fastTotalWordsCount == 0 || !didEnrichOnce) {
            SampleVocabularySeeder.ensureBuiltInWordsForCollection(col, context: modelContext)
        }
        if !didEnrichOnce && !collections.isEmpty {
            UserDefaults.standard.set(true, forKey: enrichmentKey)
        }

        let pdfLessonKey = "v31_huyforum_10topics_ipa_v1"
        if !UserDefaults.standard.bool(forKey: pdfLessonKey) {
            let reports = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: modelContext)
            if reports.contains(where: { !$0.skippedMissingCollection }) {
                UserDefaults.standard.set(true, forKey: pdfLessonKey)
            }
        } else {
            let ipaUpgradeKey = "v32_verified_ipa_lexicon_v1"
            if !UserDefaults.standard.bool(forKey: ipaUpgradeKey) {
                let updatedIPA = SampleVocabularySeeder.enrichVerifiedIPAIfMissing(context: modelContext)
                let pdfReports = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: modelContext)
                if updatedIPA > 0 || pdfReports.contains(where: { !$0.skippedMissingCollection }) {
                    UserDefaults.standard.set(true, forKey: ipaUpgradeKey)
                }
            }
        }
    }

    @MainActor
    private func ensureForumFlashCatalogLoadedInBackground() async {
        guard !Self.hasScheduledCatalogLoad else { return }
        Self.hasScheduledCatalogLoad = true
        guard !isImportingCatalog else { return }
        isImportingCatalog = true
        defer { isImportingCatalog = false }
        let report = await ForumFlashImporter.ensureCatalogSeededInBackgroundIfNeeded(container: modelContext.container)
        var didIntegratePDF = false
        let pdfLessonKey = "v31_huyforum_10topics_ipa_v1"
        let ipaUpgradeKey = "v32_verified_ipa_lexicon_v1"
        if !UserDefaults.standard.bool(forKey: pdfLessonKey) || !UserDefaults.standard.bool(forKey: ipaUpgradeKey) {
            let pdfReports = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: modelContext)
            let enrichedCount = SampleVocabularySeeder.enrichVerifiedIPAIfMissing(context: modelContext)
            if pdfReports.contains(where: { !$0.skippedMissingCollection }) {
                UserDefaults.standard.set(true, forKey: pdfLessonKey)
            }
            if VerifiedIPALexicon.entryCount > 0 {
                UserDefaults.standard.set(true, forKey: ipaUpgradeKey)
            }
            didIntegratePDF = enrichedCount > 0 || pdfReports.contains(where: { $0.insertedCount > 0 || $0.updatedExistingCount > 0 })
        }
        var didAutoEnableCatalog = false
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            let fullCatalogKey = "v52_all_5000_catalog_added_to_library"
            if !UserDefaults.standard.bool(forKey: fullCatalogKey) {
                let added = CollectionManagementService.addAllUnaddedBuiltInCollectionsToLibrary(context: modelContext)
                let allTopics = (try? modelContext.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
                let ffCount = allTopics.filter { $0.isForumFlashCollection && $0.isAddedToLibrary }.count
                if ffCount >= 25 || added > 0 {
                    UserDefaults.standard.set(true, forKey: fullCatalogKey)
                    didAutoEnableCatalog = added > 0
                }
            }

            let v53SyncKey = "v53_pdf_active_library_and_session_sync"
            if !UserDefaults.standard.bool(forKey: v53SyncKey) {
                _ = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: modelContext)
                let allTopics = (try? modelContext.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
                for col in allTopics where !col.isForumFlashCollection && !col.words.isEmpty {
                    col.recalculateCachedSummary()
                }
                let newlyEnabled = CollectionManagementService.addAllUnaddedBuiltInCollectionsToLibrary(context: modelContext)
                ActiveLearningSessionStore.clear()
                hasResumableSession = false
                UserDefaults.standard.set(true, forKey: v53SyncKey)
                if newlyEnabled > 0 {
                    didAutoEnableCatalog = true
                }
            }
        }
        VocabularyStatisticsService.shared.refreshIfNeeded(
            context: modelContext,
            force: report != nil || didIntegratePDF || didAutoEnableCatalog || !statsService.hasLoadedOnce
        )
        #if DEBUG
        openFirstForumFlashCollectionIfRequested()
        #endif
        if let pendingShortcutCount = ScrollingoShortcutPendingRequestStore.consumePendingQuickDueReviewCount() {
            startDueOnlyQuickReview(maxCount: pendingShortcutCount)
        }
    }

    private func startContinueOrNewWordsSession() {
        let totalLearnedInLibrary = snapshot.familiarCount + snapshot.solidCount + snapshot.masteredCount
        if let saved = ActiveLearningSessionStore.load(),
           saved.preferredCEFRRaw == preferredCEFRLevel?.code {
            let resolvedAll = QuizEngine.fetchWordsByIDs(saved.orderedWordIDs, context: modelContext)
            if !resolvedAll.isEmpty {
                let resolvedNew = saved.newWordIDs.isEmpty
                    ? resolvedAll
                    : QuizEngine.fetchWordsByIDs(saved.newWordIDs, context: modelContext)
                let resolvedDue = QuizEngine.fetchWordsByIDs(saved.dueReviewWordIDs, context: modelContext)
                let connectorCount = resolvedNew.filter { QuizEngine.isConnectorOrDiscourseWord($0) }.count
                let isStaleConnectorHeavySession = (resolvedNew.count >= 2 && connectorCount >= 2 && saved.learnedNewWordIDs.isEmpty)
                // Nếu thư viện đã có từ cũ đã học nhưng phiên dở cũ chưa trộn từ cũ nào, làm mới để gộp ngay từ cũ vào buổi học
                let isMissingOldReviewMix = (totalLearnedInLibrary > 0 && resolvedDue.isEmpty)
                if !isStaleConnectorHeavySession && !isMissingOldReviewMix {
                    activeResumeSnapshot = saved
                    sessionWords = resolvedNew
                    sessionDueReviewWords = resolvedDue
                    sessionTitleText = saved.title
                    activeFullScreenCover = .dailyLearning
                    return
                }
            }
        }
        ActiveLearningSessionStore.clear()
        hasResumableSession = false
        startFreshNewWordsSession()
    }

    private func startFreshNewWordsSession() {
        activeResumeSnapshot = nil
        let requestedPerSession = SessionPlanner.configuredCombinedNewWordsCount()
        let allowedNew = DailyGoalAndStreakService.effectiveNewWordsCountForSession(
            requestedPerSession: requestedPerSession,
            learnedNewToday: snapshot.todayNewWordsLearnedCount,
            dailyLimit: snapshot.dailyNewWordsLimit
        )
        let selection = QuizEngine.fetchWordsForCombinedSession(
            context: modelContext,
            preferredCEFRLevel: preferredCEFRLevel,
            maxNewCount: min(requestedPerSession, allowedNew),
            maxDueReviewCount: SessionPlanner.defaultCombinedDueReviewCount,
            includeSupplementaryLearnedIfNeeded: false
        )
        if allowedNew == 0 && selection.dueReviewWords.isEmpty {
            showingDailyNewWordsLimitAlert = true
            return
        }
        if !selection.combinedWords.isEmpty {
            sessionWords = selection.newWords
            sessionDueReviewWords = selection.dueReviewWords
            sessionTitleText = preferredCEFRLevel.map { "Học cấp \($0.code)" } ?? "Tiếp tục học"
            activeFullScreenCover = .dailyLearning
        } else if allowedNew == 0 {
            showingDailyNewWordsLimitAlert = true
        } else {
            startDueReviewSession()
        }
    }

    private func startDueReviewSession(count: Int = 5) {
        reviewSessionWords = QuizEngine.fetchWordsForReviewSession(context: modelContext, count: max(1, count)).words
        activeFullScreenCover = .dueReview
    }

    private func startDueOnlyQuickReview(maxCount: Int = 3) {
        let fetched = QuizEngine.fetchDueWordsOnlyForShortcut(context: modelContext, count: max(1, maxCount))
        if fetched.isEmpty {
            showingZeroDueShortcutAlert = true
            return
        }
        reviewSessionWords = fetched
        activeFullScreenCover = .dueReview
    }
}

// MARK: - Scroll Content & Subviews

private struct HomeScrollContentView: View {
    let snapshot: VocabularyLibrarySnapshot
    let accountProfile: AccountProfile
    let homeAvatarPath: String?
    let preferredCEFRLevel: CEFRLevel?
    let cefrSelectionNotice: String?
    let hasStudyableWords: Bool
    let hasResumableSession: Bool
    let orderedCollections: [VocabularyTopic]
    let matchingSearchWords: [VocabularyWord]
    @Binding var selectedSortOption: HomeCollectionSortOption
    let modelContext: ModelContext

    @Binding var preferredCEFRRaw: String
    @Binding var cefrSelectionNoticeBinding: String?
    @Binding var isShowingSearch: Bool
    @Binding var isReorderMode: Bool
    @Binding var draggingCollectionID: UUID?
    @Binding var openedSwipeCollectionID: UUID?
    @Binding var collectionSearchText: String
    @Binding var showingMemoryLegendPopover: Bool
    @Binding var selectedCollectionForDetail: VocabularyTopic?

    let onTapStudyAll: () -> Void
    let onTapReviewBacklog: () -> Void
    let onTapAddCollection: () -> Void
    let onTapBuiltInCatalog: () -> Void
    let onTapSortCollections: () -> Void
    let onEditCollection: (VocabularyTopic) -> Void
    let onOpenWordDetail: (VocabularyWord) -> Void
    let onRequestRemoveCollection: (VocabularyTopic) -> Void
    let onRequestDeleteCollection: (VocabularyTopic) -> Void

    var body: some View {
        GeometryReader { proxy in
            let viewportWidth = max(0, proxy.size.width)
            ScrollViewReader { scrollProxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        HomeTopHeaderAndSummaryView(
                            snapshot: snapshot,
                            accountProfile: accountProfile,
                            homeAvatarPath: homeAvatarPath,
                            preferredCEFRLevel: preferredCEFRLevel,
                            cefrSelectionNotice: cefrSelectionNotice,
                            hasStudyableWords: hasStudyableWords,
                            hasResumableSession: hasResumableSession,
                            preferredCEFRRaw: $preferredCEFRRaw,
                            cefrSelectionNoticeBinding: $cefrSelectionNoticeBinding,
                            isShowingSearch: $isShowingSearch,
                            isReorderMode: $isReorderMode,
                            draggingCollectionID: $draggingCollectionID,
                            openedSwipeCollectionID: $openedSwipeCollectionID,
                            collectionSearchText: $collectionSearchText,
                            showingMemoryLegendPopover: $showingMemoryLegendPopover,
                            onTapStudyAll: onTapStudyAll,
                            onTapReviewBacklog: onTapReviewBacklog
                        )

                        HomeCollectionToolbarRowView(
                            onTapAddCollection: onTapAddCollection,
                            onTapBuiltInCatalog: onTapBuiltInCatalog
                        )
                        .id("home_collections_anchor")
                        .padding(.horizontal, Theme.Spacing.medium)
                        .padding(.top, Theme.Spacing.medium)
                        .guidedTourTarget(.homeCollectionsToolbar)

                        // Tích hợp ô tìm kiếm & sắp xếp có nhãn trực tiếp trong khu vực Bộ từ (§6)
                        VStack(spacing: 8) {
                            SearchField(text: $collectionSearchText, placeholder: "Tìm từ vựng, nghĩa hoặc Collection")
                                .accessibilityIdentifier("home_integrated_search_field")

                            HStack(spacing: 8) {
                                Menu {
                                    ForEach(HomeCollectionSortOption.allCases) { option in
                                        Button {
                                            selectedSortOption = option
                                        } label: {
                                            if option == selectedSortOption {
                                                Label(option.title, systemImage: "checkmark")
                                            } else {
                                                Text(option.title)
                                            }
                                        }
                                    }

                                    Divider()

                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            openedSwipeCollectionID = nil
                                            isReorderMode.toggle()
                                            if !isReorderMode {
                                                draggingCollectionID = nil
                                            } else {
                                                selectedSortOption = .manualOrder
                                            }
                                        }
                                    } label: {
                                        Label(isReorderMode ? "Thoát chế độ kéo thả" : "Sắp xếp kéo thả", systemImage: "arrow.up.arrow.down")
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        ScrollingoInlineIcon("arrow.up.arrow.down", size: 12, color: Theme.Colors.prepBlue)
                                        Text("Sắp xếp: \(selectedSortOption.title)")
                                            .font(AppTypography.metadataLabel)
                                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                            .lineLimit(1)
                                        ScrollingoInlineIcon("chevron.down", size: 10, color: Theme.Colors.adaptiveSecondaryText)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Theme.Colors.surface)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                                    )
                                }
                                .accessibilityIdentifier("home_sort_menu_button")

                                Spacer()

                                if !collectionSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Button("Xóa lọc") {
                                        collectionSearchText = ""
                                    }
                                    .font(AppTypography.metadataLabel)
                                    .foregroundStyle(Theme.Colors.prepBlue)
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                        .padding(.horizontal, Theme.Spacing.medium)
                        .padding(.top, Theme.Spacing.small)

                        if isReorderMode {
                            HomeReorderModeBannerView(
                                onTapSort: onTapSortCollections,
                                onTapDone: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        isReorderMode = false
                                        draggingCollectionID = nil
                                    }
                                }
                            )
                            .padding(.horizontal, Theme.Spacing.medium)
                            .padding(.top, Theme.Spacing.small)
                        }

                        if !collectionSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !matchingSearchWords.isEmpty {
                            HomeMatchedWordsSearchSectionView(
                                words: matchingSearchWords,
                                onTapWord: onOpenWordDetail
                            )
                            .padding(.horizontal, Theme.Spacing.medium)
                            .padding(.top, Theme.Spacing.regular)
                        }

                        HomeCollectionsListSectionView(
                            orderedCollections: orderedCollections,
                            matchingWordsCount: matchingSearchWords.count,
                            collectionSearchText: collectionSearchText,
                            isReorderMode: isReorderMode,
                            modelContext: modelContext,
                            draggingCollectionID: $draggingCollectionID,
                            openedSwipeCollectionID: $openedSwipeCollectionID,
                            selectedCollectionForDetail: $selectedCollectionForDetail,
                            onClearSearch: { collectionSearchText = "" },
                            onTapBuiltInCatalog: onTapBuiltInCatalog,
                            onEditCollection: onEditCollection,
                            onRequestRemoveCollection: onRequestRemoveCollection,
                            onRequestDeleteCollection: onRequestDeleteCollection
                        )
                        .padding(.horizontal, Theme.Spacing.medium)
                        .padding(.top, Theme.Spacing.regular)
                        .padding(.bottom, 28)
                    }
                    .frame(width: viewportWidth, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .frame(width: viewportWidth, height: proxy.size.height)
                .clipped()
                .onAppear {
                    #if DEBUG
                    if CommandLine.arguments.contains("-scroll_home_collections") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            withAnimation(.none) {
                                scrollProxy.scrollTo("home_collections_anchor", anchor: .top)
                            }
                        }
                    }
                    #endif
                }
            }
        }
        .clipped()
        .safeAreaInset(edge: .top, spacing: 0) {
            Theme.Colors.background
                .frame(height: 1)
                .frame(maxWidth: .infinity)
                .background(Theme.Colors.background.ignoresSafeArea(edges: .top))
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct HomePresentationsModifier: ViewModifier {
    let modelContext: ModelContext
    let myCollections: [VocabularyTopic]
    let sessionWords: [VocabularyWord]
    let sessionDueReviewWords: [VocabularyWord]
    let sessionTitleText: String
    let preferredCEFRLevel: CEFRLevel?
    let reviewSessionWords: [VocabularyWord]
    let dailyNewWordsLimit: Int
    @Binding var activeResumeSnapshot: ActiveLearningSessionSnapshot?
    @Binding var hasResumableSession: Bool
    @Binding var openedSwipeCollectionID: UUID?
    @Binding var showingDailyNewWordsLimitAlert: Bool
    @Binding var activeSheet: HomeSheetRoute?
    @Binding var activeFullScreenCover: HomeFullScreenRoute?
    @Binding var activeConfirmation: HomeConfirmationRoute?
    let onStartFreshNewWords: () -> Void
    let onStartDueReview: () -> Void

    func body(content: Content) -> some View {
        content
            .alert("Đã đủ từ mới hôm nay", isPresented: $showingDailyNewWordsLimitAlert) {
                Button("Ôn từ đã học", action: onStartDueReview)
                Button("Đóng", role: .cancel) {}
            } message: {
                Text("Bạn đã học đủ \(dailyNewWordsLimit) từ mới trong ngày. Hãy ôn tập hoặc điều chỉnh hạn mức trong Cài đặt.")
            }
            .fullScreenCover(
                item: $activeFullScreenCover,
                onDismiss: {
                    activeResumeSnapshot = nil
                    hasResumableSession = (ActiveLearningSessionStore.load() != nil)
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                }
            ) { route in
                HomeFullScreenContentView(
                    route: route,
                    sessionWords: sessionWords,
                    sessionDueReviewWords: sessionDueReviewWords,
                    sessionTitleText: sessionTitleText,
                    preferredCEFRLevel: preferredCEFRLevel,
                    reviewSessionWords: reviewSessionWords,
                    activeResumeSnapshot: activeResumeSnapshot,
                    onDismissDueReviewAndStartNew: {
                        activeFullScreenCover = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            onStartFreshNewWords()
                        }
                    },
                    onDismissDebugIntro: {
                        activeFullScreenCover = nil
                    }
                )
            }
            .sheet(
                item: $activeSheet,
                onDismiss: {
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                }
            ) { route in
                HomeSheetContentView(
                    route: route,
                    myCollections: myCollections,
                    onStartDueReview: {
                        activeSheet = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                            onStartDueReview()
                        }
                    }
                )
            }
            .confirmationDialog(
                activeConfirmation?.title ?? "",
                isPresented: Binding(
                    get: { activeConfirmation != nil },
                    set: { if !$0 { activeConfirmation = nil } }
                ),
                titleVisibility: .visible,
                presenting: activeConfirmation
            ) { route in
                switch route {
                case .remove(let col):
                    Button("Gỡ", role: .destructive) {
                        CollectionManagementService.removeBuiltInCollectionFromLibrary(col, context: modelContext)
                        activeConfirmation = nil
                        openedSwipeCollectionID = nil
                    }
                    Button("Hủy", role: .cancel) {
                        activeConfirmation = nil
                    }
                case .delete(let col):
                    Button("Xóa", role: .destructive) {
                        CollectionManagementService.deleteUserCreatedCollection(col, context: modelContext)
                        activeConfirmation = nil
                        openedSwipeCollectionID = nil
                    }
                    Button("Hủy", role: .cancel) {
                        activeConfirmation = nil
                    }
                }
            } message: { route in
                switch route {
                case .remove(let col):
                    Text("Tiến độ học và lịch sử ôn tập của \"\(col.displayTitle)\" vẫn được giữ nguyên.")
                case .delete(let col):
                    Text("Xóa bộ \"\(col.displayTitle)\" khỏi danh sách.")
                }
            }
    }
}

private struct HomeFullScreenContentView: View {
    let route: HomeFullScreenRoute
    let sessionWords: [VocabularyWord]
    let sessionDueReviewWords: [VocabularyWord]
    let sessionTitleText: String
    let preferredCEFRLevel: CEFRLevel?
    let reviewSessionWords: [VocabularyWord]
    let activeResumeSnapshot: ActiveLearningSessionSnapshot?
    let onDismissDueReviewAndStartNew: () -> Void
    let onDismissDebugIntro: () -> Void

    var body: some View {
        switch route {
        case .dailyLearning:
            ThreeStageLearningSessionView(
                words: sessionWords,
                dueReviewWords: sessionDueReviewWords,
                title: activeResumeSnapshot?.title ?? sessionTitleText,
                mode: .combined,
                preferredCEFRLevel: preferredCEFRLevel,
                resumeSnapshot: activeResumeSnapshot
            )
        case .dueReview:
            ThreeStageLearningSessionView(
                words: reviewSessionWords,
                title: "Ôn từ đến hạn",
                mode: .review,
                onRequestFirstNewWordLesson: onDismissDueReviewAndStartNew
            )
        #if DEBUG
        case .debugWordIntro(let previewWord):
            NewWordFamiliarizationView(
                word: previewWord,
                currentStep: 0,
                totalSteps: 5,
                preferredCollectionName: previewWord.topics.first?.displayTitle,
                audioService: .shared,
                onClose: onDismissDebugIntro,
                onContinue: onDismissDebugIntro,
                onAlreadyKnow: onDismissDebugIntro
            )
        #endif
        }
    }
}

private struct HomeSheetContentView: View {
    let route: HomeSheetRoute
    let myCollections: [VocabularyTopic]
    let onStartDueReview: () -> Void

    var body: some View {
        switch route {
        case .createCollection:
            CollectionFormSheet(mode: .create)
        case .editCollection(let collection):
            CollectionFormSheet(mode: .edit(collection))
        case .builtInCatalog:
            BuiltInCatalogSheet()
        case .sortCollections:
            CollectionSortSheet(collections: myCollections)
        case .quickAudioReview:
            QuickAudioReviewSheet(
                initialMode: .rapidOneMinute,
                onStartDueReviewSession: onStartDueReview
            )
        case .wordDetail(let word):
            NavigationStack {
                WordDetailView(word: word)
            }
        }
    }
}

private struct HomeLifecycleModifier: ViewModifier {
    let modelContext: ModelContext
    let collections: [VocabularyTopic]
    let statsService: VocabularyStatisticsService
    let accountManager: AccountSessionManager
    let setTabBarHidden: (Bool) -> Void
    let onInitialAppearActions: () -> Void
    let onStartLessonNotification: (UUID?) -> Void
    let onOpenQuickAudioNotification: () -> Void
    let onStartDueReviewNotification: (Int, Bool) -> Void
    let onOpenWordDetailNotification: ([AnyHashable: Any]?) -> Void
    let onAccountChanged: () -> Void
    let onScheduleCatalogLoad: @MainActor () async -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                onInitialAppearActions()
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollingoStartFirstNewWordLesson)) { note in
                onStartLessonNotification(note.object as? UUID)
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollingoOpenQuickAudioReview)) { _ in
                onOpenQuickAudioNotification()
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollingoStartDueReviewFromNotification)) { note in
                let maxCount = (note.userInfo?["maxCount"] as? Int) ?? 5
                let dueOnly = (note.userInfo?["dueOnly"] as? Bool) ?? false
                _ = ScrollingoShortcutPendingRequestStore.consumePendingQuickDueReviewCount()
                onStartDueReviewNotification(maxCount, dueOnly)
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollingoOpenWordDetail)) { note in
                onOpenWordDetailNotification(note.userInfo)
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollingoAccountDidChange)) { _ in
                onAccountChanged()
            }
            .task {
                await onScheduleCatalogLoad()
            }
    }
}

private struct HomeReorderModeBannerView: View {
    let onTapSort: () -> Void
    let onTapDone: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ScrollingoInlineIcon(
                "arrow.up.arrow.down.circle.fill",
                size: 18,
                color: Theme.Colors.champagneGold
            )
            Text("Kéo thả để sắp xếp")
                .font(AppTypography.metadataLabel)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            Spacer()
            Button("Xếp nhanh", action: onTapSort)
                .font(AppTypography.metadataLabel)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.Colors.champagneGold.opacity(0.24))
                .clipShape(Capsule())
                .buttonStyle(.borderless)

            Button("Xong", action: onTapDone)
                .font(AppTypography.metadataLabel)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.Colors.prepBlue)
                .clipShape(Capsule())
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.Colors.champagneGold.opacity(0.6), lineWidth: 1)
        )
    }
}

// MARK: - Top Header + Hero Learning Banner + Tactile 3D CTAs

private struct HomeTopHeaderAndSummaryView: View {
    let snapshot: VocabularyLibrarySnapshot
    let accountProfile: AccountProfile
    let homeAvatarPath: String?
    let preferredCEFRLevel: CEFRLevel?
    let cefrSelectionNotice: String?
    let hasStudyableWords: Bool
    let hasResumableSession: Bool

    @Binding var preferredCEFRRaw: String
    @Binding var cefrSelectionNoticeBinding: String?
    @Binding var isShowingSearch: Bool
    @Binding var isReorderMode: Bool
    @Binding var draggingCollectionID: UUID?
    @Binding var openedSwipeCollectionID: UUID?
    @Binding var collectionSearchText: String
    @Binding var showingMemoryLegendPopover: Bool

    let onTapStudyAll: () -> Void
    let onTapReviewBacklog: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            HomeTopHeaderBarView(
                snapshot: snapshot,
                accountProfile: accountProfile,
                homeAvatarPath: homeAvatarPath,
                isShowingSearch: $isShowingSearch,
                isReorderMode: $isReorderMode,
                draggingCollectionID: $draggingCollectionID,
                openedSwipeCollectionID: $openedSwipeCollectionID,
                collectionSearchText: $collectionSearchText
            )
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 8)

            HomeSummaryWhiteCardView(
                snapshot: snapshot,
                preferredCEFRLevel: preferredCEFRLevel,
                cefrSelectionNotice: cefrSelectionNotice,
                hasStudyableWords: hasStudyableWords,
                hasResumableSession: hasResumableSession,
                preferredCEFRRaw: $preferredCEFRRaw,
                cefrSelectionNoticeBinding: $cefrSelectionNoticeBinding,
                showingMemoryLegendPopover: $showingMemoryLegendPopover,
                onTapStudyAll: onTapStudyAll,
                onTapReviewBacklog: onTapReviewBacklog
            )
            .padding(.horizontal, Theme.Spacing.medium)
        }
    }
}

private struct HomeTopHeaderBarView: View {
    let snapshot: VocabularyLibrarySnapshot
    let accountProfile: AccountProfile
    let homeAvatarPath: String?

    @Binding var isShowingSearch: Bool
    @Binding var isReorderMode: Bool
    @Binding var draggingCollectionID: UUID?
    @Binding var openedSwipeCollectionID: UUID?
    @Binding var collectionSearchText: String

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                if homeAvatarPath != nil || accountProfile.provider != .guest {
                    ScrollingoAvatarView(
                        ownerId: accountProfile.id,
                        avatarPath: homeAvatarPath,
                        displayName: accountProfile.displayName,
                        isGuest: accountProfile.provider == .guest,
                        size: 32,
                        showBorder: true,
                        borderColor: Theme.Colors.prepBlue.opacity(0.35)
                    )
                    .accessibilityLabel("Ảnh đại diện \(accountProfile.displayName)")
                } else {
                    ScrollingoLogoBadge(size: 32)
                        .accessibilityLabel("Scrollingo")
                }
                Text("Scrollingo")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
            }

            Spacer(minLength: 6)

            streakPill
        }
    }

    private var streakPill: some View {
        let protected = snapshot.isStreakProtectedByFreeze
        let activeStreakDays = snapshot.currentStreakDays
        return HStack(spacing: 5) {
            ScrollingoFlameIcon(isFrozen: protected, size: 16)
            Text("\(activeStreakDays)")
                .font(AppTypography.metadataLabel.monospacedDigit())
                .lineLimit(1)
                .foregroundStyle(protected ? Theme.Colors.prepBlue : Theme.Colors.streakOrangeDepth)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(protected ? Theme.Colors.prepBlueTint : Theme.Colors.streakOrangeTint)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke((protected ? Theme.Colors.prepBlue : Theme.Colors.streakOrange).opacity(0.32), lineWidth: 1.2)
        )
        .background(
            Capsule()
                .fill((protected ? Theme.Colors.prepBlue : Theme.Colors.streakOrange).opacity(0.28))
                .offset(y: 2)
        )
        .padding(.bottom, 2)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel(
            protected
                ? "Chuỗi \(activeStreakDays) ngày được bảo vệ bởi Streak Freeze"
                : "Chuỗi \(activeStreakDays) ngày học liên tiếp"
        )
    }
}

private struct HomeSummaryWhiteCardView: View {
    let snapshot: VocabularyLibrarySnapshot
    let preferredCEFRLevel: CEFRLevel?
    let cefrSelectionNotice: String?
    let hasStudyableWords: Bool
    let hasResumableSession: Bool
    @Binding var preferredCEFRRaw: String
    @Binding var cefrSelectionNoticeBinding: String?
    @Binding var showingMemoryLegendPopover: Bool
    let onTapStudyAll: () -> Void
    let onTapReviewBacklog: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HomeHeroBannerCardView(
                snapshot: snapshot,
                preferredCEFRLevel: preferredCEFRLevel,
                hasStudyableWords: hasStudyableWords,
                hasResumableSession: hasResumableSession,
                onTapStudyAll: onTapStudyAll
            )

            if snapshot.backlogAssessment.severity != .healthy,
               let advisoryTitle = snapshot.backlogAssessment.advisoryTitle {
                HomeBacklogAdvisoryBannerView(
                    assessment: snapshot.backlogAssessment,
                    title: advisoryTitle,
                    onTapReviewNow: onTapReviewBacklog
                )
            }

            HomeLevelsOverviewCardView(
                snapshot: snapshot,
                preferredCEFRLevel: preferredCEFRLevel,
                cefrSelectionNotice: cefrSelectionNotice,
                preferredCEFRRaw: $preferredCEFRRaw,
                cefrSelectionNoticeBinding: $cefrSelectionNoticeBinding,
                showingMemoryLegendPopover: $showingMemoryLegendPopover
            )
        }
    }
}

private struct HomeLevelsOverviewCardView: View {
    let snapshot: VocabularyLibrarySnapshot
    let preferredCEFRLevel: CEFRLevel?
    let cefrSelectionNotice: String?
    @Binding var preferredCEFRRaw: String
    @Binding var cefrSelectionNoticeBinding: String?
    @Binding var showingMemoryLegendPopover: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HomeMemoryLevelsSectionView(
                snapshot: snapshot,
                showingMemoryLegendPopover: $showingMemoryLegendPopover
            )

            Divider()
                .overlay(Theme.Colors.cardBorder)

            HomeCEFRLevelBarView(
                snapshot: snapshot,
                preferredCEFRLevel: preferredCEFRLevel,
                cefrSelectionNotice: cefrSelectionNotice,
                preferredCEFRRaw: $preferredCEFRRaw,
                cefrSelectionNoticeBinding: $cefrSelectionNoticeBinding
            )
        }
        .padding(14)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

private struct HomeMemoryLevelsSectionView: View {
    let snapshot: VocabularyLibrarySnapshot
    @Binding var showingMemoryLegendPopover: Bool

    private var totalWords: Int {
        max(1, snapshot.newCount + snapshot.familiarCount + snapshot.solidCount + snapshot.masteredCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("Bậc ghi nhớ")
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                Spacer(minLength: 6)

                Button {
                    AudioService.shared.playUISound(.uiTap)
                    showingMemoryLegendPopover = true
                } label: {
                    HStack(spacing: 4) {
                        ScrollingoInlineIcon("info.circle", size: 13, color: Theme.Colors.prepBlue)
                        Text("Giải thích")
                            .font(AppTypography.metadataLabel)
                    }
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Theme.Colors.prepBlueTint)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showingMemoryLegendPopover) {
                    HomeMemoryLegendPopoverView()
                }
            }

            // Thanh phân bổ tỷ lệ 4 bậc trực quan
            GeometryReader { geo in
                let width = max(0, geo.size.width)
                let segments: [(count: Int, color: Color)] = [
                    (snapshot.masteredCount, Theme.Colors.memoryMastered),
                    (snapshot.solidCount, Theme.Colors.memorySolid),
                    (snapshot.familiarCount, Theme.Colors.memoryFamiliar),
                    (snapshot.newCount, Theme.Colors.adaptiveTrack)
                ]
                HStack(spacing: 2) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                        if seg.count > 0 {
                            let fraction = CGFloat(seg.count) / CGFloat(totalWords)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(seg.color)
                                .frame(width: max(4, (width - 6) * fraction))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.Colors.adaptiveTrack)
                .clipShape(Capsule())
            }
            .frame(height: 8)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                HomeLevelStatPillView(
                    level: .newWord,
                    count: snapshot.newCount,
                    label: WordMemoryLevel.newWord.fullVietnameseTitle
                )
                HomeLevelStatPillView(
                    level: .familiar,
                    count: snapshot.familiarCount,
                    label: WordMemoryLevel.familiar.fullVietnameseTitle
                )
                HomeLevelStatPillView(
                    level: .solid,
                    count: snapshot.solidCount,
                    label: WordMemoryLevel.solid.fullVietnameseTitle
                )
                HomeLevelStatPillView(
                    level: .mastered,
                    count: snapshot.masteredCount,
                    label: WordMemoryLevel.mastered.fullVietnameseTitle
                )
            }
        }
    }
}

private struct HomeCEFRLevelBarView: View {
    let snapshot: VocabularyLibrarySnapshot
    let preferredCEFRLevel: CEFRLevel?
    let cefrSelectionNotice: String?
    @Binding var preferredCEFRRaw: String
    @Binding var cefrSelectionNoticeBinding: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("Lộ trình CEFR")
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                Spacer(minLength: 6)

                HomeCEFRAllButtonView(
                    isSelected: preferredCEFRLevel == nil,
                    onTap: {
                        AudioService.shared.playUISound(.uiSelect)
                        preferredCEFRRaw = ""
                        cefrSelectionNoticeBinding = nil
                    }
                )
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                spacing: 8
            ) {
                ForEach(CEFRLevel.allCases) { level in
                    let progress = snapshot.cefrProgressByLevel[level]
                    HomeCEFRGridCardView(
                        level: level,
                        totalCount: progress?.totalCount ?? 0,
                        learnedCount: progress?.learnedCount ?? 0,
                        isSelected: preferredCEFRLevel == level,
                        onTap: {
                            let count = progress?.totalCount ?? 0
                            AudioService.shared.playUISound(.uiSelect)
                            if count > 0 {
                                preferredCEFRRaw = (preferredCEFRLevel == level) ? "" : level.code
                                cefrSelectionNoticeBinding = nil
                            } else {
                                cefrSelectionNoticeBinding = "Chưa có từ cấp \(level.code) trong bộ đang bật."
                            }
                        }
                    )
                }
            }

            if let notice = cefrSelectionNotice {
                HStack(alignment: .center, spacing: 6) {
                    ScrollingoInlineIcon("info.circle.fill", size: 13, color: Theme.Colors.prepBlue)
                    Text(notice)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button {
                        AudioService.shared.playUISound(.uiTap)
                        cefrSelectionNoticeBinding = nil
                    } label: {
                        ScrollingoInlineIcon("xmark", size: 11, color: Theme.Colors.mutedLavender)
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Theme.Colors.prepBlueTint)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }
}

private struct HomeCEFRAllButtonView: View {
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text("Tất cả")
                .font(AppTypography.metadataLabel)
                .foregroundStyle(isSelected ? .white : Theme.Colors.prepBlue)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(isSelected ? Theme.Colors.prepBlue : Theme.Colors.prepBlueTint)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home_cefr_chip_auto")
    }
}

private struct HomeCEFRGridCardView: View {
    let level: CEFRLevel
    let totalCount: Int
    let learnedCount: Int
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        let accent = Color(hex: level.accentHex)
        let hasWords = totalCount > 0
        let isCompleted = hasWords && learnedCount >= totalCount
        let ratio = hasWords ? min(1.0, max(0.0, Double(learnedCount) / Double(totalCount))) : 0.0
        let displayAccent = isCompleted ? Theme.Colors.emeraldSuccess : (hasWords ? accent : Theme.Colors.mutedLavender)

        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(level.code)
                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .subheadline))
                        .foregroundStyle(isSelected ? .white : displayAccent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(isSelected ? displayAccent : displayAccent.opacity(0.14))
                        .clipShape(Capsule())

                    Spacer(minLength: 2)

                    if isCompleted {
                        ScrollingoVectorGlyph(
                            systemName: "checkmark.circle.fill",
                            size: 14,
                            primaryColor: Theme.Colors.emeraldSuccess,
                            accentColor: .white
                        )
                    } else {
                        Text(hasWords ? "\(learnedCount)/\(totalCount)" : "0")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2, monospacedDigits: true))
                            .foregroundStyle(isSelected ? displayAccent : Theme.Colors.adaptiveSecondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }

                Text(level.shortVietnameseTitle)
                    .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption))
                    .foregroundStyle(hasWords ? Theme.Colors.adaptivePrimaryText : Theme.Colors.adaptiveSecondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Theme.Colors.adaptiveTrack)
                        if ratio > 0 {
                            Capsule()
                                .fill(displayAccent)
                                .frame(width: max(5, geo.size.width * ratio))
                        }
                    }
                }
                .frame(height: 4.5)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? displayAccent.opacity(0.10) : Theme.Colors.background)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? displayAccent : Theme.Colors.cardBorder, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home_cefr_chip_\(level.code)")
        .accessibilityLabel("Cấp độ \(level.code), \(level.vietnameseTitle), đã học \(learnedCount) trên \(totalCount) từ")
    }
}

private struct HomeHeroBannerCardView: View {
    let snapshot: VocabularyLibrarySnapshot
    let preferredCEFRLevel: CEFRLevel?
    let hasStudyableWords: Bool
    let hasResumableSession: Bool
    let onTapStudyAll: () -> Void

    @State private var mascotLineIndex: Int = 0

    private let mascotLines = [
        "Học vài từ cùng mình nhé!",
        "Đọc to từ giúp nhớ siêu lâu!",
        "Mỗi ngày một chút là đủ!"
    ]

    private var heroHeadline: String {
        if let preferred = preferredCEFRLevel {
            return "Lộ trình \(preferred.code) · \(preferred.vietnameseTitle)"
        }
        return "Hôm nay học gì nhỉ?"
    }

    private var heroProgressText: String {
        if let preferred = preferredCEFRLevel {
            let p = snapshot.cefrProgressByLevel[preferred]
            return "Đã học \(p?.learnedCount ?? 0)/\(p?.totalCount ?? 0) từ \(preferred.code)"
        }
        return "Đã thuộc \(snapshot.learnedTotalCount)/\(snapshot.libraryWordsCount) từ"
    }

    private var heroProgressRatio: Double {
        if let preferred = preferredCEFRLevel {
            return snapshot.cefrProgressByLevel[preferred]?.progressFraction ?? 0.0
        }
        let total = snapshot.libraryWordsCount
        return total > 0 ? Double(snapshot.learnedTotalCount) / Double(total) : 0.0
    }

    var body: some View {
        let goalReached = snapshot.todayGoalCompletedCount >= snapshot.dailyWordGoal
        let hasDue = snapshot.dueLearnedReviewCount > 0

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(mascotLines[mascotLineIndex % mascotLines.count])
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.Colors.prepBlueTint)
                    .clipShape(Capsule())

                Spacer(minLength: 6)

                HStack(spacing: 5) {
                    ScrollingoTargetIcon(isCompleted: goalReached, size: 14)
                    Text("\(snapshot.todayGoalCompletedCount)/\(snapshot.dailyWordGoal)")
                        .font(AppTypography.metadataLabel.monospacedDigit())
                }
                .foregroundStyle(goalReached ? Theme.Colors.learningGreenDepth : Theme.Colors.adaptivePrimaryText)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(goalReached ? Theme.Colors.learningGreen.opacity(0.14) : Theme.Colors.adaptiveTrack)
                .clipShape(Capsule())
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(heroHeadline)
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(heroProgressText)
                        .font(AppTypography.metadataLabel.monospacedDigit())
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                    GlossyProgressBar(
                        progress: heroProgressRatio,
                        fillColor: Theme.Colors.learningGreen,
                        trackColor: Theme.Colors.adaptiveTrack,
                        height: 8
                    )
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    Circle()
                        .fill(Theme.Colors.prepBlueTint)
                        .frame(width: 64, height: 64)
                    ScrollingoMascotView(
                        width: 54,
                        mood: goalReached ? .proud : .cheering,
                        interactive: true
                    ) {
                        mascotLineIndex += 1
                    }
                }
            }

            Button {
                AudioService.shared.playUISound(.stepAdvance)
                onTapStudyAll()
            } label: {
                HStack(spacing: 8) {
                    ScrollingoInlineIcon("play.fill", size: 14, color: hasStudyableWords ? .white : Theme.Colors.adaptiveSecondaryText)
                    Text(
                        preferredCEFRLevel.map { "Học cấp \($0.code)" }
                            ?? (hasDue ? "Tiếp tục học · \(snapshot.dueLearnedReviewCount) từ cần ôn" : "Tiếp tục học")
                    )
                    .font(AppTypography.primaryButton)
                    .multilineTextAlignment(.center)
                }
                .foregroundStyle(hasStudyableWords ? .white : Theme.Colors.adaptiveSecondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: hasStudyableWords ? Theme.Colors.prepBlue : Theme.Colors.adaptiveTrack,
                    depthColor: hasStudyableWords ? Theme.Colors.prepBlueDepth : Theme.Colors.cardBorder,
                    cornerRadius: 14,
                    depthHeight: 0
                )
            )
            .disabled(!hasStudyableWords)
            .accessibilityIdentifier("home_study_all_button")
            .accessibilityLabel(hasResumableSession ? "Tiếp tục buổi học kết hợp đang dở" : "Bắt đầu buổi học kết hợp ôn từ và học từ mới")
            .guidedTourTarget(.homeStudyActions)
        }
        .padding(16)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 3)
        .guidedTourTarget(.homeHeroOverview)
    }
}

private struct HomeMemoryLegendPopoverView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ScrollingoMascotView(width: 34, mood: .proud)
                Text("4 bậc ghi nhớ")
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            }
            row(level: .newWord, text: "\(WordMemoryLevel.newWord.fullVietnameseTitle): Đang làm quen")
            row(level: .familiar, text: "\(WordMemoryLevel.familiar.fullVietnameseTitle): Nhớ đúng lần đầu")
            row(level: .solid, text: "\(WordMemoryLevel.solid.fullVietnameseTitle): Ôn lại đúng nhịp")
            row(level: .mastered, text: "\(WordMemoryLevel.mastered.fullVietnameseTitle): Vận dụng vững đa ngữ cảnh")
        }
        .padding(14)
        .frame(minWidth: 260, alignment: .leading)
        .presentationCompactAdaptation(.popover)
    }

    private func row(level: WordMemoryLevel, text: String) -> some View {
        HStack(spacing: 8) {
            MemoryLevelBadgeView(level: level, size: 22)
            Text(text)
                .font(AppTypography.settingsDescription)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
        }
    }
}

private struct HomeBacklogAdvisoryBannerView: View {
    let assessment: ReviewBacklogAssessment
    let title: String
    let onTapReviewNow: () -> Void

    var body: some View {
        let isHigh = assessment.severity == .high
        let accent = isHigh ? Theme.Colors.coralRed : Theme.Colors.streakOrangeDepth
        let fill = isHigh ? Theme.Colors.coralRedTint : Theme.Colors.streakOrangeTint

        HStack(alignment: .center, spacing: 8) {
            ScrollingoVectorGlyph(
                systemName: isHigh ? "exclamationmark.circle.fill" : "clock.badge.exclamationmark.fill",
                size: 18,
                primaryColor: accent,
                accentColor: .white
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle = assessment.advisorySubtitle {
                    Text(subtitle)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                AudioService.shared.playUISound(.stepAdvance)
                onTapReviewNow()
            } label: {
                Text("Ôn ngay")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityIdentifier("home_backlog_review_now_button")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(0.28), lineWidth: 1)
        )
    }
}

private struct HomeLevelStatPillView: View {
    let level: WordMemoryLevel
    let count: Int
    let label: String

    private var tileAccent: Color {
        switch level {
        case .newWord: return Theme.Colors.memoryNewWord
        case .familiar: return Theme.Colors.memoryFamiliar
        case .solid: return Theme.Colors.memorySolid
        case .mastered: return Theme.Colors.memoryMastered
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            MemoryLevelBadgeView(level: level, size: 24)

            Text(label)
                .font(AppTypography.metadataLabel)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            Text("\(count)")
                .font(AppTypography.custom(.montserratSemiBold, size: 17, relativeTo: .headline, monospacedDigits: true))
                .foregroundStyle(tileAccent)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tileAccent.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(tileAccent.opacity(0.18), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(count) từ")
    }
}

private struct HomeCollectionToolbarRowView: View {
    let onTapAddCollection: () -> Void
    let onTapBuiltInCatalog: () -> Void

    private var addButton: some View {
        Button(action: onTapAddCollection) {
            HStack(spacing: 5) {
                ScrollingoVectorGlyph(
                    systemName: "plus.circle.fill",
                    size: 15,
                    primaryColor: Theme.Colors.learningGreen,
                    accentColor: .white
                )
                Text("Thêm bộ")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .buttonStyle(
            Tactile3DButtonStyle(
                fillColor: Theme.Colors.surface,
                depthColor: Theme.Colors.tactileBorderBottom,
                borderColor: Theme.Colors.cardBorder,
                cornerRadius: 999,
                depthHeight: 2
            )
        )
        .accessibilityIdentifier("home_add_collection_button")
        .accessibilityLabel("Thêm Collection")
    }

    private var catalogButton: some View {
        Button(action: onTapBuiltInCatalog) {
            HStack(spacing: 5) {
                ScrollingoVectorGlyph(
                    systemName: "safari.fill",
                    size: 15,
                    primaryColor: Theme.Colors.prepBlue,
                    accentColor: Theme.Colors.streakOrange
                )
                Text("Bộ từ có sẵn")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .buttonStyle(
            Tactile3DButtonStyle(
                fillColor: Theme.Colors.prepBlueTint,
                depthColor: Theme.Colors.prepBlue.opacity(0.28),
                borderColor: Theme.Colors.prepBlue.opacity(0.25),
                cornerRadius: 999,
                depthHeight: 2
            )
        )
        .accessibilityIdentifier("home_builtin_catalog_button")
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                Text("Bộ từ của bạn")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 6)

                addButton
                catalogButton
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Bộ từ của bạn")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    addButton
                    catalogButton
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

private struct HomeMatchedWordsSearchSectionView: View {
    let words: [VocabularyWord]
    let onTapWord: (VocabularyWord) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Từ vựng khớp (\(words.count))")
                .font(AppTypography.cardTopicTitle)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)

            LazyVStack(spacing: 8) {
                ForEach(words) { word in
                    Button {
                        onTapWord(word)
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(word.word)
                                        .font(AppTypography.listVocabularyWord)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                        .lineLimit(1)

                                    Text(word.displayPartOfSpeech)
                                        .font(AppTypography.metadataLabel)
                                        .foregroundStyle(Theme.Colors.mutedLavender)
                                        .lineLimit(1)
                                }

                                let ipa = word.displayFormattedIPA(for: PronunciationAccent.currentPreferred, includeSlashes: true).text
                                if let ipa, !ipa.isEmpty {
                                    Text(ipa)
                                        .font(AppTypography.ipaText)
                                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                        .lineLimit(1)
                                }

                                Text(word.vietnameseMeaning)
                                    .font(AppTypography.primaryMeaning)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                _ = AudioService.shared.speak(
                                    text: word.word,
                                    accent: PronunciationAccent.currentPreferred,
                                    kind: word.isMultiWordPhrase ? .phrase : .word
                                )
                            } label: {
                                ScrollingoSpeakerIcon(isSpeaking: false, size: 15, primaryColor: Theme.Colors.prepBlue)
                                    .frame(width: 32, height: 32)
                                    .background(Theme.Colors.prepBlueTint)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Nghe từ \(word.word)")
                        }
                        .padding(12)
                        .background(Theme.Colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct HomeCollectionsListSectionView: View {
    let orderedCollections: [VocabularyTopic]
    let matchingWordsCount: Int
    let collectionSearchText: String
    let isReorderMode: Bool
    let modelContext: ModelContext

    @Binding var draggingCollectionID: UUID?
    @Binding var openedSwipeCollectionID: UUID?
    @Binding var selectedCollectionForDetail: VocabularyTopic?

    let onClearSearch: () -> Void
    let onTapBuiltInCatalog: () -> Void
    let onEditCollection: (VocabularyTopic) -> Void
    let onRequestRemoveCollection: (VocabularyTopic) -> Void
    let onRequestDeleteCollection: (VocabularyTopic) -> Void

    var body: some View {
        let isSearching = !collectionSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        LazyVStack(spacing: 10) {
            if orderedCollections.isEmpty {
                if isSearching && matchingWordsCount > 0 {
                    EmptyView()
                } else {
                    EmptyStateView(
                        icon: isSearching ? "magnifyingglass" : "folder.badge.plus",
                        title: collectionSearchText.isEmpty ? "Chưa có bộ từ nào" : "Không tìm thấy kết quả",
                        message: collectionSearchText.isEmpty
                            ? "Nhấn \"Thêm bộ\" hoặc chọn \"Bộ từ có sẵn\"."
                            : "Không có từ vựng hay Collection nào khớp với \"\(collectionSearchText)\".",
                        actionTitle: isSearching ? "Xóa tìm kiếm" : "Bộ từ có sẵn",
                        action: isSearching ? onClearSearch : onTapBuiltInCatalog
                    )
                }
            } else {
                ForEach(Array(orderedCollections.enumerated()), id: \.element.id) { index, collection in
                    let isProtectedBuiltIn = collection.isBuiltIn || collection.sourceName == ForumFlashImporter.sourceName
                    let card = HomeCollectionListRowCardView(
                        collection: collection,
                        index: index,
                        totalCountInList: orderedCollections.count,
                        orderedList: orderedCollections,
                        isReorderMode: isReorderMode,
                        modelContext: modelContext,
                        draggingCollectionID: $draggingCollectionID,
                        openedSwipeCollectionID: $openedSwipeCollectionID,
                        selectedCollectionForDetail: $selectedCollectionForDetail,
                        onEditCollection: onEditCollection,
                        onRequestRemoveCollection: onRequestRemoveCollection,
                        onRequestDeleteCollection: onRequestDeleteCollection
                    )

                    if isReorderMode && !isSearching {
                        card
                            .onDrag {
                                draggingCollectionID = collection.id
                                return NSItemProvider(object: collection.id.uuidString as NSString)
                            }
                            .onDrop(
                                of: [UTType.text],
                                delegate: CollectionReorderDropDelegate(
                                    destinationCollection: collection,
                                    orderedCollections: orderedCollections,
                                    draggingID: $draggingCollectionID,
                                    modelContext: modelContext
                                )
                            )
                    } else {
                        SwipeableCollectionRow(
                            collectionID: collection.id,
                            openedID: $openedSwipeCollectionID,
                            actionTitle: isProtectedBuiltIn ? "Gỡ" : "Xóa",
                            actionIcon: isProtectedBuiltIn ? "minus.circle.fill" : "trash.fill",
                            onTriggerAction: {
                                if isProtectedBuiltIn {
                                    onRequestRemoveCollection(collection)
                                } else {
                                    onRequestDeleteCollection(collection)
                                }
                            }
                        ) {
                            card
                        }
                    }
                }
            }
        }
    }
}

private struct HomeCollectionListRowCardView: View {
    let collection: VocabularyTopic
    let index: Int
    let totalCountInList: Int
    let orderedList: [VocabularyTopic]
    let isReorderMode: Bool
    let modelContext: ModelContext

    @Binding var draggingCollectionID: UUID?
    @Binding var openedSwipeCollectionID: UUID?
    @Binding var selectedCollectionForDetail: VocabularyTopic?

    let onEditCollection: (VocabularyTopic) -> Void
    let onRequestRemoveCollection: (VocabularyTopic) -> Void
    let onRequestDeleteCollection: (VocabularyTopic) -> Void

    var body: some View {
        let accent = Theme.Colors.adaptiveAccent(fromHex: collection.colorHex)
        let isProtectedBuiltIn = collection.isBuiltIn || collection.sourceName == ForumFlashImporter.sourceName
        let totalCount = collection.fastTotalWordsCount
        let learnedCount = collection.fastLearnedWordsCount
        let progress = collection.fastProgressFraction
        let isDragging = (draggingCollectionID == collection.id)
        let toggleBinding = Binding<Bool>(
            get: { collection.isEnabledForStudy },
            set: { newValue in
                guard draggingCollectionID == nil else { return }
                openedSwipeCollectionID = nil
                CollectionManagementService.setCollectionStudyEnabled(
                    collection,
                    enabled: newValue,
                    context: modelContext
                )
            }
        )

        HStack(spacing: 12) {
            Button {
                guard draggingCollectionID == nil else { return }
                if let openedID = openedSwipeCollectionID {
                    withAnimation(.easeOut(duration: 0.18)) {
                        openedSwipeCollectionID = nil
                    }
                    if openedID == collection.id { return }
                }
                selectedCollectionForDetail = collection
            } label: {
                HStack(spacing: 12) {
                    CollectionThumbnailView(collection: collection, size: 50)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(collection.displayTitle)
                            .font(AppTypography.cardTopicTitle)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 6) {
                            Text("\(learnedCount)/\(totalCount) từ")
                                .font(AppTypography.metadataLabel.monospacedDigit())
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                .lineLimit(1)

                            let pct = totalCount > 0 ? Int((progress * 100).rounded()) : 0
                            Text("\(pct)%")
                                .font(AppTypography.metadataLabel.monospacedDigit())
                                .foregroundStyle(accent)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(accent.opacity(0.14))
                                .clipShape(Capsule())

                            if totalCount > CollectionLevelPartitioner.defaultWordsPerLevel {
                                let levelCount = collection.fastStudyLevelsCount
                                Text("\(levelCount) cấp")
                                    .font(AppTypography.metadataLabel.monospacedDigit())
                                    .foregroundStyle(Theme.Colors.prepBlue)
                                    .lineLimit(1)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Theme.Colors.prepBlueTint)
                                    .clipShape(Capsule())
                            }
                        }

                        GlossyProgressBar(
                            progress: progress,
                            fillColor: accent,
                            trackColor: Theme.Colors.adaptiveTrack,
                            height: 9
                        )
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isReorderMode {
                ScrollingoInlineIcon("line.3.horizontal", size: 16, color: Theme.Colors.mutedLavender)
                    .padding(.horizontal, 6)
                    .accessibilityLabel("Kéo để sắp xếp \(collection.displayTitle)")
            } else {
                HStack(spacing: 6) {
                    Toggle("", isOn: toggleBinding)
                        .labelsHidden()
                        .tint(Theme.Colors.learningGreen)
                        .scaleEffect(0.88)
                        .fixedSize()
                        .accessibilityLabel("Bật học bộ \(collection.displayTitle)")

                    Menu {
                        Button {
                            openedSwipeCollectionID = nil
                            selectedCollectionForDetail = collection
                        } label: {
                            Label("Mở bộ từ", systemImage: "folder")
                        }

                        Button {
                            openedSwipeCollectionID = nil
                            onEditCollection(collection)
                        } label: {
                            Label("Chỉnh sửa bộ từ", systemImage: "pencil")
                        }

                        Button {
                            openedSwipeCollectionID = nil
                            CollectionManagementService.setCollectionStudyEnabled(
                                collection,
                                enabled: !collection.isEnabledForStudy,
                                context: modelContext
                            )
                        } label: {
                            Label(
                                collection.isEnabledForStudy ? "Tạm tắt học" : "Bật học",
                                systemImage: collection.isEnabledForStudy ? "pause.circle" : "play.circle"
                            )
                        }

                        if totalCountInList > 1 {
                            Divider()

                            if index > 0 {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        CollectionManagementService.stepMoveCollection(
                                            collection,
                                            offset: -1,
                                            in: orderedList,
                                            context: modelContext
                                        )
                                    }
                                } label: {
                                    Label("Di chuyển lên", systemImage: "arrow.up")
                                }
                            }

                            if index + 1 < totalCountInList {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        CollectionManagementService.stepMoveCollection(
                                            collection,
                                            offset: 1,
                                            in: orderedList,
                                            context: modelContext
                                        )
                                    }
                                } label: {
                                    Label("Di chuyển xuống", systemImage: "arrow.down")
                                }
                            }
                        }

                        Divider()

                        if isProtectedBuiltIn {
                            Button(role: .destructive) {
                                onRequestRemoveCollection(collection)
                            } label: {
                                Label("Gỡ bộ từ", systemImage: "minus.circle")
                            }
                        } else {
                            Button(role: .destructive) {
                                onRequestDeleteCollection(collection)
                            } label: {
                                Label("Xóa bộ từ", systemImage: "trash")
                            }
                        }
                    } label: {
                        ScrollingoInlineIcon("ellipsis", size: 15, color: Theme.Colors.mutedLavender)
                            .frame(width: 30, height: 32)
                            .background(Theme.Colors.adaptiveTrack.opacity(0.6))
                            .clipShape(Circle())
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("Tùy chọn cho \(collection.displayTitle)")
                    .accessibilityIdentifier("collection_menu_\(collection.id.uuidString)")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isDragging ? Theme.Colors.prepBlue : Theme.Colors.cardBorder, lineWidth: isDragging ? 2 : 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 5, x: 0, y: 2)
        .opacity(isDragging ? 0.86 : 1.0)
    }
}

/// Hàng hỗ trợ vuốt sang trái để lộ nút Gỡ (Collection có sẵn) hoặc Xóa (Collection tự tạo).
/// Không cản trở cuộn dọc `ScrollView` và không bao giờ xóa ngay khi mới vuốt.
private struct SwipeableCollectionRow<Content: View>: View {
    private enum SwipeAxis {
        case horizontal
        case vertical
    }

    let collectionID: UUID
    @Binding var openedID: UUID?
    let actionTitle: String
    let actionIcon: String
    let onTriggerAction: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var dragDeltaX: CGFloat = 0
    @State private var lockedAxis: SwipeAxis? = nil
    private let revealWidth: CGFloat = 82

    private var isOpen: Bool {
        openedID == collectionID
    }

    private var currentOffsetX: CGFloat {
        let base: CGFloat = isOpen ? -revealWidth : 0
        return min(0, max(-revealWidth - 12, base + dragDeltaX))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            if currentOffsetX < -4 || isOpen {
                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        openedID = nil
                    }
                    onTriggerAction()
                } label: {
                    VStack(spacing: 4) {
                        ScrollingoInlineIcon(actionIcon, size: 17, color: .white, accentColor: Color(hex: 0xFFC800))
                        Text(actionTitle)
                            .font(AppTypography.metadataLabel)
                    }
                    .foregroundStyle(.white)
                    .frame(width: revealWidth - 6)
                    .frame(maxHeight: .infinity)
                    .background(Theme.Colors.softRedError)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("swipe_action_\(collectionID.uuidString)")
                .transition(.opacity)
            }

            content()
                .frame(maxWidth: .infinity)
                .offset(x: currentOffsetX)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 22, coordinateSpace: .local)
                        .onChanged { value in
                            let dx = value.translation.width
                            let dy = value.translation.height
                            if lockedAxis == nil {
                                if abs(dx) > abs(dy) * 1.4 && (dx < 0 || isOpen) {
                                    lockedAxis = .horizontal
                                } else if abs(dy) >= abs(dx) {
                                    lockedAxis = .vertical
                                }
                            }
                            guard lockedAxis == .horizontal else { return }
                            if dx < 0 || isOpen {
                                dragDeltaX = dx
                            }
                        }
                        .onEnded { value in
                            let wasHorizontal = (lockedAxis == .horizontal)
                            lockedAxis = nil
                            let dx = value.translation.width
                            let dy = value.translation.height
                            defer { dragDeltaX = 0 }
                            guard wasHorizontal || (abs(dx) > abs(dy) * 1.4 && (dx < 0 || isOpen)) else { return }

                            let base: CGFloat = isOpen ? -revealWidth : 0
                            let predicted = base + value.predictedEndTranslation.width
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                                if predicted < -(revealWidth * 0.45) {
                                    openedID = collectionID
                                } else {
                                    if openedID == collectionID {
                                        openedID = nil
                                    }
                                }
                            }
                        }
                )
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }
}

// MARK: - V26.2 Shared Collection Sticker Thumbnail & Drag-Drop Delegate
public struct CollectionThumbnailView: View {
    public let collection: VocabularyTopic
    public var size: CGFloat = 46

    public init(collection: VocabularyTopic, size: CGFloat = 46) {
        self.collection = collection
        self.size = size
    }

    public var body: some View {
        let accent = Theme.Colors.adaptiveAccent(fromHex: collection.colorHex)
        if let assetName = collection.resolvedIllustrationAssetName {
            Image(assetName)
                .resizable()
                .interpolation(.medium)
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            TactileIconBadge(
                systemName: collection.iconName,
                color: accent,
                depthColor: TactileIconBadge.depth(for: accent),
                size: size,
                iconScale: 0.46,
                cornerRadiusRatio: 0.28,
                depthHeight: max(2.5, size * 0.065)
            )
        }
    }
}

private struct CollectionReorderDropDelegate: DropDelegate {
    let destinationCollection: VocabularyTopic
    let orderedCollections: [VocabularyTopic]
    @Binding var draggingID: UUID?
    let modelContext: ModelContext

    func dropEntered(info: DropInfo) {
        guard let draggedID = draggingID, draggedID != destinationCollection.id else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            _ = CollectionManagementService.reorderCollection(
                draggedID: draggedID,
                targetID: destinationCollection.id,
                in: orderedCollections,
                context: modelContext
            )
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingID = nil
        return true
    }
}
