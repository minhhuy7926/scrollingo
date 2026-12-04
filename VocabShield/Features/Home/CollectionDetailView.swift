import SwiftUI
import SwiftData

private enum CollectionDetailSheetRoute: Identifiable {
    case bulkAddWords
    case editCollection
    case editWord(VocabularyWord)

    var id: String {
        switch self {
        case .bulkAddWords: return "bulkAddWords"
        case .editCollection: return "editCollection"
        case .editWord(let word): return "editWord-\(word.id.uuidString)"
        }
    }
}

private enum CollectionDetailConfirmationRoute: Identifiable {
    case removeBuiltIn
    case deleteCustom

    var id: String {
        switch self {
        case .removeBuiltIn: return "removeBuiltIn"
        case .deleteCustom: return "deleteCustom"
        }
    }

    var title: String {
        switch self {
        case .removeBuiltIn: return "Gỡ bộ từ khỏi Trang chủ?"
        case .deleteCustom: return "Xóa bộ từ này?"
        }
    }
}

public struct CollectionDetailView: View {
    public enum MemoryFilter: String, CaseIterable, Identifiable {
        case all      = "All"
        case newWord  = "New Word"
        case familiar = "Familiar"
        case solid    = "Solid"
        case mastered = "Mastered"

        public var id: String { rawValue }

        public var vietnameseTitle: String {
            switch self {
            case .all:      return "Tất cả"
            case .newWord:  return "Từ mới"
            case .familiar: return "Làm quen"
            case .solid:    return "Nhớ vững"
            case .mastered: return "Thành thạo"
            }
        }

        public var matchedMemoryLevel: WordMemoryLevel? {
            switch self {
            case .all:      return nil
            case .newWord:  return .newWord
            case .familiar: return .familiar
            case .solid:    return .solid
            case .mastered: return .mastered
            }
        }
    }

    public static let defaultPageSize: Int = 40

    public static func paginatedSlice(
        from words: [VocabularyWord],
        page: Int,
        pageSize: Int = defaultPageSize
    ) -> [VocabularyWord] {
        guard page >= 1, pageSize > 0, !words.isEmpty else { return [] }
        return Array(words.prefix(page * pageSize))
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.setScrollingoTabBarHidden) private var setTabBarHidden

    @Bindable public var collection: VocabularyTopic

    @State private var studyLevels: [CollectionStudyLevel] = []
    @State private var selectedLevelID: String? = nil
    @State private var hasAppliedInitialLevelSelection: Bool = false

    @State private var selectedFilter: MemoryFilter = .all
    @State private var wordSortOption: CollectionWordSortOption = .studyOrder
    @State private var searchText: String = ""
    @State private var sortedFilteredWords: [VocabularyWord] = []
    @State private var visibleLimit: Int = CollectionDetailView.defaultPageSize

    @State private var activeSheet: CollectionDetailSheetRoute? = nil
    @State private var activeConfirmation: CollectionDetailConfirmationRoute? = nil
    @State private var showingCollectionStudySession: Bool = false

    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue
    private let audioService = AudioService.shared

    private var selectedAccent: PronunciationAccent {
        PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
    }

    private var activeStudyLevel: CollectionStudyLevel? {
        guard let selectedLevelID else { return nil }
        return studyLevels.first(where: { $0.id == selectedLevelID })
    }

    private var nextIncompleteLevel: CollectionStudyLevel? {
        guard let active = activeStudyLevel else { return nil }
        let afterCurrent = studyLevels.filter { $0.index > active.index && $0.newCount > 0 }
        return afterCurrent.first ?? studyLevels.first(where: { $0.id != active.id && $0.newCount > 0 })
    }

    public init(collection: VocabularyTopic) {
        self.collection = collection
    }

    public var body: some View {
        CollectionDetailScrollContentView(
            collection: collection,
            studyLevels: studyLevels,
            activeStudyLevel: activeStudyLevel,
            nextIncompleteLevel: nextIncompleteLevel,
            selectedLevelID: $selectedLevelID,
            selectedFilter: $selectedFilter,
            wordSortOption: $wordSortOption,
            searchText: $searchText,
            sortedFilteredWords: sortedFilteredWords,
            visibleLimit: visibleLimit,
            selectedAccent: selectedAccent,
            audioService: audioService,
            onTapAddWords: { activeSheet = .bulkAddWords },
            onEditWord: { activeSheet = .editWord($0) },
            onLoadNextBatchIfNeeded: loadNextBatchIfNeeded(currentWord:),
            onLoadMoreTap: {
                visibleLimit = min(sortedFilteredWords.count, visibleLimit + Self.defaultPageSize)
            }
        )
        .background(Theme.Colors.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CollectionDetailToolbarMenuView(
                    collection: collection,
                    onTapEdit: { activeSheet = .editCollection },
                    onToggleStudyEnabled: {
                        CollectionManagementService.setCollectionStudyEnabled(
                            collection,
                            enabled: !collection.isEnabledForStudy,
                            context: modelContext
                        )
                    },
                    onRequestRemoveBuiltIn: { activeConfirmation = .removeBuiltIn },
                    onRequestDeleteCustom: { activeConfirmation = .deleteCustom }
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            CollectionFixedBottomStudyBarView(
                collection: collection,
                activeStudyLevel: activeStudyLevel,
                onTapStudy: { showingCollectionStudySession = true }
            )
        }
        .modifier(
            CollectionDetailLifecycleModifier(
                collection: collection,
                selectedLevelID: selectedLevelID,
                selectedFilter: selectedFilter,
                wordSortOption: wordSortOption,
                searchText: searchText,
                hasExistingRows: !sortedFilteredWords.isEmpty,
                modelContext: modelContext,
                setTabBarHidden: setTabBarHidden,
                onRebuildAll: { rebuildLevelsAndWords(resetPagination: $0) },
                onRefilterWords: { recomputeFilteredWords(resetPagination: $0) }
            )
        )
        .modifier(
            CollectionDetailPresentationsModifier(
                collection: collection,
                activeStudyLevel: activeStudyLevel,
                modelContext: modelContext,
                activeSheet: $activeSheet,
                activeConfirmation: $activeConfirmation,
                showingCollectionStudySession: $showingCollectionStudySession,
                onDismissAfterRemoval: { dismiss() },
                onDataMutated: {
                    collection.recalculateCachedSummary()
                    try? modelContext.save()
                    rebuildLevelsAndWords(resetPagination: false)
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                },
                onMetadataEdited: {
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                }
            )
        )
    }

    private func rebuildLevelsAndWords(resetPagination: Bool) {
        let computedLevels = CollectionLevelPartitioner.buildLevels(from: collection.words)
        studyLevels = computedLevels

        if !hasAppliedInitialLevelSelection {
            hasAppliedInitialLevelSelection = true
            selectedLevelID = CollectionLevelPartitioner.defaultSelectedLevelID(in: computedLevels)
        } else if let currentID = selectedLevelID,
                  !computedLevels.contains(where: { $0.id == currentID }) {
            selectedLevelID = CollectionLevelPartitioner.defaultSelectedLevelID(in: computedLevels)
        }

        recomputeFilteredWords(resetPagination: resetPagination)
    }

    private func recomputeFilteredWords(resetPagination: Bool) {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<UUID>()

        var result: [VocabularyWord]
        if !q.isEmpty || activeStudyLevel == nil {
            result = collection.words.filter { seen.insert($0.id).inserted }
        } else if let level = activeStudyLevel {
            result = level.words.filter { seen.insert($0.id).inserted }
        } else {
            result = []
        }

        if let targetLevel = selectedFilter.matchedMemoryLevel {
            result = result.filter { $0.memoryLevel == targetLevel }
        }

        if !q.isEmpty {
            result = result.filter {
                VocabularySearchNormalizer.matchesWord($0, query: q, collectionTitle: collection.displayTitle)
            }
        }

        if wordSortOption != .studyOrder {
            result = wordSortOption.sort(result)
        } else if !q.isEmpty || activeStudyLevel == nil {
            result = CollectionWordSortOption.alphabetical.sort(result)
        }

        sortedFilteredWords = result
        if resetPagination {
            visibleLimit = Self.defaultPageSize
        } else {
            visibleLimit = max(Self.defaultPageSize, visibleLimit)
        }
    }

    private func loadNextBatchIfNeeded(currentWord: VocabularyWord) {
        let visibleCount = min(visibleLimit, sortedFilteredWords.count)
        guard visibleCount < sortedFilteredWords.count else { return }
        let visiblePrefix = sortedFilteredWords.prefix(visibleCount)
        let thresholdIndex = max(0, visiblePrefix.count - 8)
        if let idx = visiblePrefix.firstIndex(where: { $0.id == currentWord.id }), idx >= thresholdIndex {
            visibleLimit = min(sortedFilteredWords.count, visibleLimit + Self.defaultPageSize)
        }
    }
}

// MARK: - Lifecycle & Presentation Modifiers

private struct CollectionDetailLifecycleModifier: ViewModifier {
    let collection: VocabularyTopic
    let selectedLevelID: String?
    let selectedFilter: CollectionDetailView.MemoryFilter
    let wordSortOption: CollectionWordSortOption
    let searchText: String
    let hasExistingRows: Bool
    let modelContext: ModelContext
    let setTabBarHidden: (Bool) -> Void
    let onRebuildAll: (Bool) -> Void
    let onRefilterWords: (Bool) -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                setTabBarHidden(true)
                if collection.cachedTotalWordsCount == nil || collection.summaryUpdatedAt == nil {
                    collection.recalculateCachedSummary()
                    try? modelContext.save()
                }
                onRebuildAll(!hasExistingRows)
            }
            .onChange(of: selectedLevelID) { _, _ in
                onRefilterWords(true)
            }
            .onChange(of: selectedFilter) { _, _ in
                onRefilterWords(true)
            }
            .onChange(of: wordSortOption) { _, _ in
                onRefilterWords(true)
            }
            .onChange(of: searchText) { _, _ in
                onRefilterWords(true)
            }
            .onDisappear {
                setTabBarHidden(false)
            }
    }
}

private struct CollectionDetailPresentationsModifier: ViewModifier {
    let collection: VocabularyTopic
    let activeStudyLevel: CollectionStudyLevel?
    let modelContext: ModelContext

    @Binding var activeSheet: CollectionDetailSheetRoute?
    @Binding var activeConfirmation: CollectionDetailConfirmationRoute?
    @Binding var showingCollectionStudySession: Bool

    let onDismissAfterRemoval: () -> Void
    let onDataMutated: () -> Void
    let onMetadataEdited: () -> Void

    func body(content: Content) -> some View {
        content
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
                case .removeBuiltIn:
                    Button("Gỡ bộ từ", role: .destructive) {
                        CollectionManagementService.removeBuiltInCollectionFromLibrary(collection, context: modelContext)
                        onDismissAfterRemoval()
                    }
                    Button("Hủy", role: .cancel) {}
                case .deleteCustom:
                    Button("Xóa bộ từ", role: .destructive) {
                        CollectionManagementService.deleteUserCreatedCollection(collection, context: modelContext)
                        onDismissAfterRemoval()
                    }
                    Button("Hủy", role: .cancel) {}
                }
            } message: { route in
                switch route {
                case .removeBuiltIn:
                    Text("Bộ \"\(collection.displayTitle)\" sẽ được gỡ khỏi Trang chủ. Tiến độ học vẫn được giữ nguyên.")
                case .deleteCustom:
                    Text("Chỉ xóa thư mục \"\(collection.displayTitle)\". Các từ vựng và tiến độ học đã có vẫn được giữ lại an toàn.")
                }
            }
            .sheet(
                item: $activeSheet,
                onDismiss: onDataMutated
            ) { route in
                CollectionDetailSheetContentView(collection: collection, route: route)
            }
            .fullScreenCover(
                isPresented: $showingCollectionStudySession,
                onDismiss: onDataMutated
            ) {
                CollectionScopedStudyCoverView(
                    collection: collection,
                    activeStudyLevel: activeStudyLevel,
                    modelContext: modelContext
                )
            }
    }
}

private struct CollectionDetailSheetContentView: View {
    let collection: VocabularyTopic
    let route: CollectionDetailSheetRoute

    var body: some View {
        switch route {
        case .bulkAddWords:
            AddWordSheet(initialTopic: collection)
        case .editCollection:
            CollectionFormSheet(mode: .edit(collection))
        case .editWord(let word):
            EditWordSheet(word: word)
        }
    }
}

private struct CollectionScopedStudyCoverView: View {
    let collection: VocabularyTopic
    let activeStudyLevel: CollectionStudyLevel?
    let modelContext: ModelContext

    var body: some View {
        let sessionSpec = resolvedSessionSpec()
        ThreeStageLearningSessionView(
            words: sessionSpec.words,
            dueReviewWords: sessionSpec.reviewWords,
            title: sessionSpec.title,
            mode: sessionSpec.mode,
            scopeCollectionID: collection.id
        )
    }

    private func resolvedSessionSpec() -> (words: [VocabularyWord], reviewWords: [VocabularyWord], title: String, mode: LearningSessionMode) {
        let stats = VocabularyStatisticsService.shared.snapshot
        let limit = SessionPlanner.configuredCombinedNewWordsCount()
        let allowedNew = DailyGoalAndStreakService.effectiveNewWordsCountForSession(
            requestedPerSession: limit,
            learnedNewToday: stats.todayNewWordsLearnedCount,
            dailyLimit: DailyGoalAndStreakService.currentDailyNewWordsLimit()
        )
        if let activeLevel = activeStudyLevel {
            if allowedNew > 0 {
                let scoped = CollectionLevelPartitioner.selectWordsForStudySession(
                    in: activeLevel,
                    limit: allowedNew
                )
                if !scoped.words.isEmpty {
                    if scoped.mode == .newWords {
                        let duePool = WordSelector.selectDueAndReviewWords(
                            learnedWords: collection.words.filter { $0.memoryLevel != .newWord && !Set(scoped.words.map(\.id)).contains($0.id) },
                            activeCollections: [collection],
                            count: SessionPlanner.defaultCombinedDueReviewCount,
                            includeSupplementaryIfNeeded: false
                        ).words
                        return (scoped.words, duePool, "\(collection.displayTitle) · \(activeLevel.shortTitle)", .combined)
                    }
                    return (scoped.words, [], "\(collection.displayTitle) · \(activeLevel.shortTitle)", scoped.mode)
                }
            } else {
                let reviewOnly = VocabularyRecommendationEngine.selectReviewFromFlatPool(
                    activeLevel.words,
                    count: 5
                ).words
                if !reviewOnly.isEmpty {
                    return (reviewOnly, [], "\(collection.displayTitle) · \(activeLevel.shortTitle)", .review)
                }
            }
        }

        let scopedNew = allowedNew > 0
            ? QuizEngine.fetchWordsForNewLearningSession(
                context: modelContext,
                scopeCollection: collection,
                count: allowedNew
            ).words
            : []
        if !scopedNew.isEmpty {
            let newIDs = Set(scopedNew.map(\.id))
            let duePool = WordSelector.selectDueAndReviewWords(
                learnedWords: collection.words.filter { $0.memoryLevel != .newWord && !newIDs.contains($0.id) },
                activeCollections: [collection],
                count: SessionPlanner.defaultCombinedDueReviewCount,
                includeSupplementaryIfNeeded: false
            ).words
            return (scopedNew, duePool, collection.displayTitle, .combined)
        }
        let scopedReview = QuizEngine.fetchWordsForReviewSession(
            context: modelContext,
            scopeCollection: collection,
            count: 5
        ).words
        return (scopedReview, [], collection.displayTitle, .review)
    }
}

// MARK: - Subviews

private struct CollectionDetailToolbarMenuView: View {
    let collection: VocabularyTopic
    let onTapEdit: () -> Void
    let onToggleStudyEnabled: () -> Void
    let onRequestRemoveBuiltIn: () -> Void
    let onRequestDeleteCustom: () -> Void

    private var isProtectedBuiltIn: Bool {
        collection.isBuiltIn || collection.sourceName == ForumFlashImporter.sourceName
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTapEdit) {
                ScrollingoInlineIcon("pencil", size: 16, color: Theme.Colors.adaptivePrimaryText)
            }
            .accessibilityLabel("Sửa bộ từ")

            Menu {
                let studyToggleLabel = collection.isEnabledForStudy ? "Tạm tắt khỏi bài học" : "Bật vào bài học"
                Button(action: onToggleStudyEnabled) {
                    Label(studyToggleLabel, systemImage: collection.isEnabledForStudy ? "pause.circle" : "play.circle")
                }

                if isProtectedBuiltIn {
                    Button(role: .destructive, action: onRequestRemoveBuiltIn) {
                        Label("Gỡ bộ từ khỏi Trang chủ", systemImage: "minus.circle")
                    }
                } else {
                    Button(role: .destructive, action: onRequestDeleteCustom) {
                        Label("Xóa bộ từ", systemImage: "trash")
                    }
                }
            } label: {
                ScrollingoInlineIcon("ellipsis.circle", size: 18, color: Theme.Colors.adaptivePrimaryText)
            }
        }
    }
}

private struct CollectionDetailScrollContentView: View {
    let collection: VocabularyTopic
    let studyLevels: [CollectionStudyLevel]
    let activeStudyLevel: CollectionStudyLevel?
    let nextIncompleteLevel: CollectionStudyLevel?

    @Binding var selectedLevelID: String?
    @Binding var selectedFilter: CollectionDetailView.MemoryFilter
    @Binding var wordSortOption: CollectionWordSortOption
    @Binding var searchText: String

    let sortedFilteredWords: [VocabularyWord]
    let visibleLimit: Int
    let selectedAccent: PronunciationAccent
    let audioService: AudioService

    let onTapAddWords: () -> Void
    let onEditWord: (VocabularyWord) -> Void
    let onLoadNextBatchIfNeeded: (VocabularyWord) -> Void
    let onLoadMoreTap: () -> Void

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var visibleWords: [VocabularyWord] {
        Array(sortedFilteredWords.prefix(visibleLimit))
    }

    private var hasMoreWords: Bool {
        visibleWords.count < sortedFilteredWords.count
    }

    var body: some View {
        let scopeTotal = (!isSearching ? activeStudyLevel?.totalCount : nil) ?? collection.fastTotalWordsCount

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                CollectionDetailHeaderView(
                    collection: collection,
                    studyLevelsCount: studyLevels.count,
                    activeStudyLevel: activeStudyLevel,
                    onTapAddWords: onTapAddWords
                )

                if studyLevels.count > 1 && !isSearching {
                    CollectionLevelSelectorBarView(
                        studyLevels: studyLevels,
                        totalWordsCount: collection.fastTotalWordsCount,
                        selectedLevelID: $selectedLevelID,
                        activeStudyLevel: activeStudyLevel,
                        nextIncompleteLevel: nextIncompleteLevel
                    )
                }

                if collection.fastTotalWordsCount > 0 {
                    VStack(spacing: 8) {
                        SearchField(text: $searchText, placeholder: "Tìm từ vựng, nghĩa, từ loại, CEFR...")
                            .accessibilityIdentifier("collection_detail_search_field")

                        HStack {
                            Menu {
                                ForEach(CollectionWordSortOption.allCases) { option in
                                    Button {
                                        wordSortOption = option
                                    } label: {
                                        if option == wordSortOption {
                                            Label(option.title, systemImage: "checkmark")
                                        } else {
                                            Text(option.title)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    ScrollingoInlineIcon("arrow.up.arrow.down", size: 12, color: Theme.Colors.prepBlue)
                                    Text("Sắp xếp: \(wordSortOption.title)")
                                        .font(AppTypography.metadataLabel)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                        .lineLimit(1)
                                    ScrollingoInlineIcon("chevron.down", size: 10, color: Theme.Colors.adaptiveSecondaryText)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Theme.Colors.surface)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                                )
                            }
                            .accessibilityIdentifier("collection_word_sort_menu")

                            Spacer()

                            if isSearching {
                                Button("Xóa tìm kiếm") {
                                    searchText = ""
                                }
                                .font(AppTypography.metadataLabel)
                                .foregroundStyle(Theme.Colors.prepBlue)
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                CollectionMemoryLevelsStripView(
                    collection: collection,
                    activeStudyLevel: isSearching ? nil : activeStudyLevel,
                    totalCountForAll: scopeTotal,
                    selectedFilter: $selectedFilter
                )

                CollectionWordListSectionView(
                    collectionTotalCount: collection.fastTotalWordsCount,
                    selectedFilter: selectedFilter,
                    sortedFilteredWords: sortedFilteredWords,
                    visibleWords: visibleWords,
                    hasMoreWords: hasMoreWords,
                    selectedAccent: selectedAccent,
                    audioService: audioService,
                    onTapAddWords: onTapAddWords,
                    onResetFilter: {
                        selectedFilter = .all
                        searchText = ""
                    },
                    onEditWord: onEditWord,
                    onLoadNextBatchIfNeeded: onLoadNextBatchIfNeeded,
                    onLoadMoreTap: onLoadMoreTap
                )
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
    }
}

private struct CollectionDetailHeaderView: View {
    let collection: VocabularyTopic
    let studyLevelsCount: Int
    let activeStudyLevel: CollectionStudyLevel?
    let onTapAddWords: () -> Void

    private var subtitleText: String {
        if let level = activeStudyLevel {
            return "\(level.badgeCEFRCode)\(level.partBadgeText.map { " · \($0)" } ?? "") · \(level.learnedCount)/\(level.totalCount) từ"
        }
        return "\(collection.fastLearnedWordsCount)/\(collection.fastTotalWordsCount) từ đã học"
    }

    private var progressFraction: Double {
        if let level = activeStudyLevel {
            return level.progressFraction
        }
        return collection.fastProgressFraction
    }

    var body: some View {
        let accent = Theme.Colors.adaptiveAccent(fromHex: collection.colorHex)

        HStack(alignment: .center, spacing: 12) {
            CollectionThumbnailView(collection: collection, size: 48)

            VStack(alignment: .leading, spacing: 4) {
                Text(collection.displayTitle)
                    .font(AppTypography.screenTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitleText)
                    .font(AppTypography.metadataLabel.monospacedDigit())
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                GlossyProgressBar(
                    progress: progressFraction,
                    fillColor: accent,
                    trackColor: Theme.Colors.adaptiveTrack,
                    height: 6
                )
                .padding(.top, 1)
            }

            Spacer(minLength: 8)

            Button(action: onTapAddWords) {
                HStack(spacing: 5) {
                    ScrollingoInlineIcon("plus", size: 12, color: Theme.Colors.midnightIndigo)
                    Text("Thêm từ")
                        .font(AppTypography.metadataLabel)
                }
                .foregroundStyle(Theme.Colors.midnightIndigo)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(Theme.Colors.champagneGold)
                .clipShape(Capsule())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("collection_add_words_button")
        }
    }
}

private struct CollectionLevelSelectorBarView: View {
    let studyLevels: [CollectionStudyLevel]
    let totalWordsCount: Int
    @Binding var selectedLevelID: String?
    let activeStudyLevel: CollectionStudyLevel?
    let nextIncompleteLevel: CollectionStudyLevel?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("Chặng học theo cấp độ")
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                Spacer(minLength: 6)

                Button {
                    AudioService.shared.playUISound(.uiSelect)
                    selectedLevelID = nil
                } label: {
                    let showingAll = (selectedLevelID == nil)
                    Text("Tất cả (\(totalWordsCount))")
                        .font(AppTypography.metadataLabel.monospacedDigit())
                        .foregroundStyle(showingAll ? .white : Theme.Colors.prepBlue)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(showingAll ? Theme.Colors.prepBlue : Theme.Colors.prepBlueTint)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("collection_level_all_chip")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(studyLevels) { level in
                        CollectionLevelChipView(
                            level: level,
                            isSelected: selectedLevelID == level.id,
                            onSelect: { selectedLevelID = level.id }
                        )
                    }
                }
                .padding(.vertical, 2)
            }

            if let active = activeStudyLevel, active.isCompleted, let next = nextIncompleteLevel {
                HStack(spacing: 8) {
                    ScrollingoInlineIcon("checkmark.seal.fill", size: 15, color: Theme.Colors.emeraldSuccess)
                    Text("Đã hoàn thành \(active.shortTitle)!")
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Spacer()
                    Button("Sang \(next.shortTitle)") {
                        selectedLevelID = next.id
                    }
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Theme.Colors.learningGreen)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Theme.Colors.emeraldSuccess.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(14)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 5, x: 0, y: 2)
    }
}

private struct CollectionLevelChipView: View {
    let level: CollectionStudyLevel
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        let baseAccent: Color = level.cefrLevel.map { Color(hex: $0.accentHex) } ?? Theme.Colors.prepBlue
        let accent: Color = level.isCompleted ? Theme.Colors.emeraldSuccess : baseAccent
        let ratio = min(1.0, max(0.0, level.progressFraction))

        Button {
            AudioService.shared.playUISound(.uiSelect)
            onSelect()
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(level.badgeCEFRCode)
                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .subheadline))
                        .foregroundStyle(isSelected ? .white : accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(isSelected ? accent : accent.opacity(0.15))
                        .clipShape(Capsule())

                    if let part = level.partBadgeText {
                        Text(part)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption))
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if level.isCompleted {
                        ScrollingoVectorGlyph(
                            systemName: "checkmark.circle.fill",
                            size: 14,
                            primaryColor: Theme.Colors.emeraldSuccess,
                            accentColor: .white
                        )
                    }
                }

                Text(level.subtitle)
                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .subheadline))
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Theme.Colors.adaptiveTrack)
                            if ratio > 0 {
                                Capsule()
                                    .fill(accent)
                                    .frame(width: max(6, geo.size.width * ratio))
                            }
                        }
                    }
                    .frame(height: 5)

                    Text("\(level.learnedCount)/\(level.totalCount) từ")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption, monospacedDigits: true))
                        .foregroundStyle(isSelected ? accent : Theme.Colors.adaptiveSecondaryText)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minWidth: 126, alignment: .leading)
            .background(isSelected ? accent.opacity(0.10) : Theme.Colors.background)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? accent : Theme.Colors.cardBorder, lineWidth: isSelected ? 2 : 1.1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("collection_level_chip_\(level.id)")
    }
}

private struct CollectionMemoryLevelsStripView: View {
    let collection: VocabularyTopic
    let activeStudyLevel: CollectionStudyLevel?
    let totalCountForAll: Int
    @Binding var selectedFilter: CollectionDetailView.MemoryFilter

    var body: some View {
        let levels: [(filter: CollectionDetailView.MemoryFilter, level: WordMemoryLevel, color: Color)] = [
            (.newWord, .newWord, Theme.Colors.memoryNewWord),
            (.familiar, .familiar, Theme.Colors.memoryFamiliar),
            (.solid, .solid, Theme.Colors.memorySolid),
            (.mastered, .mastered, Theme.Colors.memoryMastered)
        ]

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    AudioService.shared.playUISound(.uiTap)
                    selectedFilter = .all
                } label: {
                    let isAllSelected = (selectedFilter == .all)
                    Text("Tất cả (\(totalCountForAll))")
                        .font(AppTypography.metadataLabel.monospacedDigit())
                        .foregroundStyle(isAllSelected ? .white : Theme.Colors.adaptivePrimaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(isAllSelected ? Theme.Colors.prepBlue : Theme.Colors.surface)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isAllSelected ? Color.clear : Theme.Colors.cardBorder, lineWidth: 1.1)
                        )
                }
                .buttonStyle(.plain)

                ForEach(levels, id: \.filter.id) { entry in
                    let isSelected = (selectedFilter == entry.filter)
                    let itemCount = activeStudyLevel?.count(for: entry.level) ?? collection.fastWordCount(for: entry.level)

                    Button {
                        AudioService.shared.playUISound(.uiTap)
                        selectedFilter = isSelected ? .all : entry.filter
                    } label: {
                        HStack(spacing: 6) {
                            MemoryLevelBadgeView(level: entry.level, size: 16)
                            Text("\(entry.level.fullVietnameseTitle) (\(itemCount))")
                                .font(AppTypography.metadataLabel.monospacedDigit())
                                .foregroundStyle(isSelected ? .white : Theme.Colors.adaptivePrimaryText)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(isSelected ? entry.color : Theme.Colors.surface)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? Color.clear : Theme.Colors.cardBorder, lineWidth: 1.1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

private struct CollectionWordListSectionView: View {
    let collectionTotalCount: Int
    let selectedFilter: CollectionDetailView.MemoryFilter
    let sortedFilteredWords: [VocabularyWord]
    let visibleWords: [VocabularyWord]
    let hasMoreWords: Bool
    let selectedAccent: PronunciationAccent
    let audioService: AudioService

    let onTapAddWords: () -> Void
    let onResetFilter: () -> Void
    let onEditWord: (VocabularyWord) -> Void
    let onLoadNextBatchIfNeeded: (VocabularyWord) -> Void
    let onLoadMoreTap: () -> Void

    var body: some View {
        if sortedFilteredWords.isEmpty {
            EmptyStateView(
                icon: "character.book.closed",
                title: collectionTotalCount == 0 ? "Chưa có từ nào trong bộ này" : "Không có từ ở mức \(selectedFilter.vietnameseTitle)",
                message: collectionTotalCount == 0
                    ? "Nhấn \"+ Thêm từ\" để thêm từ mới."
                    : "Chạm \"Xem tất cả\" hoặc chọn mức khác.",
                actionTitle: collectionTotalCount == 0 ? "+ Thêm từ" : "Xem tất cả"
            ) {
                if collectionTotalCount == 0 {
                    onTapAddWords()
                } else {
                    onResetFilter()
                }
            }
        } else {
            LazyVStack(spacing: 10) {
                ForEach(visibleWords) { word in
                    NavigationLink(destination: WordDetailView(word: word)) {
                        CollectionReferenceWordCardView(
                            word: word,
                            selectedAccent: selectedAccent,
                            audioService: audioService,
                            onEditWord: { onEditWord(word) }
                        )
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        onLoadNextBatchIfNeeded(word)
                    }
                }

                if hasMoreWords {
                    HStack(spacing: 10) {
                        Text("Đang hiển thị \(visibleWords.count)/\(sortedFilteredWords.count) từ")
                            .font(AppTypography.settingsDescription)
                            .foregroundStyle(Theme.Colors.mutedLavender)
                        Spacer()
                        Button("Tải thêm \(min(CollectionDetailView.defaultPageSize, sortedFilteredWords.count - visibleWords.count)) từ", action: onLoadMoreTap)
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(Theme.Colors.adaptiveGoldText)
                            .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                }
            }
        }
    }
}

private struct CollectionReferenceWordCardView: View {
    let word: VocabularyWord
    let selectedAccent: PronunciationAccent
    let audioService: AudioService
    let onEditWord: () -> Void

    private var levelColor: Color {
        switch word.memoryLevel {
        case .newWord:  return Theme.Colors.memoryNewWord
        case .familiar: return Theme.Colors.memoryFamiliar
        case .solid:    return Theme.Colors.memorySolid
        case .mastered: return Theme.Colors.memoryMastered
        }
    }

    var body: some View {
        let ipaInfo = word.displayFormattedIPA(for: selectedAccent, includeSlashes: true)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Text(word.word)
                    .font(AppTypography.listVocabularyWord)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    let kind: AudioPlaybackKind = word.isMultiWordPhrase ? .phrase : .word
                    _ = audioService.speak(text: word.word, accent: selectedAccent, kind: kind)
                } label: {
                    ScrollingoSpeakerIcon(
                        isSpeaking: false,
                        size: 15,
                        primaryColor: Theme.Colors.prepBlue
                    )
                    .frame(width: 30, height: 26)
                    .background(Theme.Colors.prepBlueTint)
                    .clipShape(Capsule())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(word.isMultiWordPhrase ? "Nghe phát âm cụm từ \(word.word)" : "Nghe phát âm từ \(word.word)")

                Spacer(minLength: 4)

                Text(word.memoryLevel.fullVietnameseTitle)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(levelColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(levelColor.opacity(0.14))
                    .clipShape(Capsule())

                Button(action: onEditWord) {
                    ScrollingoInlineIcon("pencil", size: 12, color: Theme.Colors.mutedLavender)
                        .frame(width: 26, height: 26)
                        .background(Theme.Colors.adaptiveTrack)
                        .clipShape(Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Sửa từ \(word.word)")
            }

            if let ipaText = ipaInfo.text, !ipaText.isEmpty {
                Text(ipaText)
                    .font(AppTypography.ipaText)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Chưa có phiên âm")
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.mutedLavender)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 6) {
                Text(word.displayPartOfSpeech)
                    .font(AppTypography.partOfSpeech)
                    .foregroundStyle(Theme.Colors.mutedLavender)
                    .fixedSize(horizontal: false, vertical: true)

                let resolvedCEFR = CEFRLevelClassifier.effectiveCEFRLevel(for: word)
                let cefrColor = Color(hex: resolvedCEFR.accentHex)
                Text(resolvedCEFR.code)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(cefrColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(cefrColor.opacity(0.14))
                    .clipShape(Capsule())
            }

            Text(word.vietnameseMeaning)
                .font(AppTypography.primaryMeaning)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 5, x: 0, y: 2)
    }
}

private struct CollectionFixedBottomStudyBarView: View {
    let collection: VocabularyTopic
    let activeStudyLevel: CollectionStudyLevel?
    let onTapStudy: () -> Void

    private var ctaTitle: String {
        if collection.fastTotalWordsCount == 0 {
            return "Chưa có từ để học"
        }
        if let active = activeStudyLevel {
            if active.newCount > 0 {
                return "Học \(active.shortTitle) · \(active.newCount) từ mới"
            }
            return "Ôn tập \(active.shortTitle)"
        }
        return "Học bộ từ này"
    }

    var body: some View {
        let isEmpty = collection.fastTotalWordsCount == 0
        VStack(spacing: 0) {
            Divider()
                .overlay(Theme.Colors.cardBorder)

            Button(action: onTapStudy) {
                HStack(spacing: 8) {
                    ScrollingoInlineIcon("play.fill", size: 15, color: isEmpty ? Theme.Colors.adaptiveSecondaryText : .white)
                    Text(ctaTitle)
                        .font(AppTypography.primaryButton)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(isEmpty ? Theme.Colors.adaptiveSecondaryText : .white)
                .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: isEmpty ? Theme.Colors.adaptiveTrack : Theme.Colors.prepBlue,
                    depthColor: isEmpty ? Theme.Colors.cardBorder : Theme.Colors.prepBlueDepth,
                    cornerRadius: 14,
                    depthHeight: 0
                )
            )
            .disabled(isEmpty)
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.vertical, 10)
            .accessibilityIdentifier("collection_fixed_study_button")
        }
        .background(Theme.Colors.surface.ignoresSafeArea(edges: .bottom))
    }
}
