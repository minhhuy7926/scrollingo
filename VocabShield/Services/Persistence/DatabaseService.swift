import Foundation
import Combine
import SwiftData

@MainActor
public final class DatabaseService {
    public static let shared = DatabaseService()

    public let modelContainer: ModelContainer

    public var mainContext: ModelContext {
        modelContainer.mainContext
    }

    public init(inMemory: Bool = false) {
        do {
            let schema = Schema([
                VocabularyWord.self,
                VocabularyTopic.self,
                ReviewRecord.self,
                AppLimitRule.self,
                NotificationPreference.self,
                UnlockSession.self
            ])
            let config = ModelConfiguration(
                "VocabShieldStore",
                schema: schema,
                isStoredInMemoryOnly: inMemory
            )
            self.modelContainer = try ModelContainer(for: schema, configurations: config)
            self.seedDefaultTopicsIfNeeded()
            self.seedDefaultNotificationPreferencesIfNeeded()
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }

    /// Seeds 10 mandatory default topics if they do not exist with luxury palette hex accents.
    public func seedDefaultTopicsIfNeeded() {
        let context = mainContext
        var descriptor = FetchDescriptor<VocabularyTopic>()
        descriptor.fetchLimit = 1

        do {
            let existing = try context.fetch(descriptor)
            guard existing.isEmpty else { return }

            let defaultTopics: [(name: String, icon: String, hex: String)] = [
                ("Daily Life", "sun.max.fill", "D4AF37"), // Champagne Gold
                ("Work", "briefcase.fill", "18181B"),       // Obsidian Slate
                ("Technology", "laptopcomputer", "6366F1"),  // Tech Indigo
                ("Education", "graduationcap.fill", "059669"), // Emerald
                ("Health", "heart.fill", "E11D48"),         // Crimson
                ("Travel", "airplane", "D97706"),          // Warm Amber
                ("Communication", "bubble.left.and.bubble.right.fill", "0D9488"), // Teal
                ("Business", "chart.line.uptrend.xyaxis", "2563EB"), // Royal Sapphire
                ("Architecture", "building.2.fill", "52525B"), // Zinc Platinum
                ("IELTS / TOEIC", "star.circle.fill", "B45309") // Rich Bronze
            ]

            for item in defaultTopics {
                // Ba bộ từ chuyên đề (Communication, Business, IELTS / TOEIC) khởi tạo sẵn ở mục "Khám phá bộ từ" (Explore)
                // để người dùng có thể nhấn "Thêm bộ từ" vào thư viện cá nhân ngay lập tức (§3.3 & §3.4).
                let isExploreInitial = (item.name == "Communication" || item.name == "Business" || item.name == "IELTS / TOEIC")
                let topic = VocabularyTopic(
                    name: item.name,
                    iconName: item.icon,
                    colorHex: item.hex,
                    isDefault: true,
                    isEnabled: true,
                    isInMyLibrary: !isExploreInitial,
                    sourceTypeRaw: CollectionSourceType.builtIn.rawValue
                )
                context.insert(topic)
            }
            try context.save()
        } catch {
            print("Failed to seed default topics: \(error)")
        }
    }

    /// Seeds default notification preferences (07:30, 12:15, 22:30).
    public func seedDefaultNotificationPreferencesIfNeeded() {
        let context = mainContext
        var descriptor = FetchDescriptor<NotificationPreference>()
        descriptor.fetchLimit = 1

        do {
            let existing = try context.fetch(descriptor)
            guard existing.isEmpty else { return }

            let pref = NotificationPreference()
            context.insert(pref)
            try context.save()
        } catch {
            print("Failed to seed notification preference: \(error)")
        }
    }
}

// MARK: - V25.0 Real Statistics & Weekly Activity Service (Deduplicated & Off-Body)

public struct WeeklyDayActivity: Identifiable, Sendable, Equatable {
    public let id: Date
    public let dayStart: Date
    public let weekdayLabel: String
    public let wordsLearnedCount: Int
    public let reviewCount: Int
    public let isToday: Bool

    public init(
        dayStart: Date,
        weekdayLabel: String,
        wordsLearnedCount: Int,
        reviewCount: Int,
        isToday: Bool
    ) {
        self.id = dayStart
        self.dayStart = dayStart
        self.weekdayLabel = weekdayLabel
        self.wordsLearnedCount = wordsLearnedCount
        self.reviewCount = reviewCount
        self.isToday = isToday
    }
}

public struct CEFRLevelProgress: Sendable, Equatable, Identifiable {
    public let level: CEFRLevel
    public let totalCount: Int
    public let learnedCount: Int
    public let eligibleNewCount: Int

    public var id: Int { level.id }

    public var progressFraction: Double {
        totalCount > 0 ? Double(learnedCount) / Double(totalCount) : 0.0
    }

    public init(level: CEFRLevel, totalCount: Int, learnedCount: Int, eligibleNewCount: Int) {
        self.level = level
        self.totalCount = totalCount
        self.learnedCount = learnedCount
        self.eligibleNewCount = eligibleNewCount
    }
}

public struct VocabularyLibrarySnapshot: Sendable, Equatable {
    public let totalUniqueWords: Int
    public let libraryWordsCount: Int
    public let newCount: Int
    public let familiarCount: Int
    public let solidCount: Int
    public let masteredCount: Int
    public let learnedTotalCount: Int
    public let dueReviewCount: Int
    public let actionableWordsCount: Int
    public let todayReviewedCount: Int
    public let currentStreakDays: Int
    public let weeklyActivity: [WeeklyDayActivity]
    public let totalCollectionsCount: Int
    public let myLibraryCollectionsCount: Int
    public let enabledCollectionsCount: Int
    public let builtInCollectionsCount: Int
    public let builtInAddedCount: Int
    public let userCollectionsCount: Int
    public let activeFocusCEFRLevel: CEFRLevel?
    public let dueLearnedReviewCount: Int
    public let eligibleNewWordsCount: Int
    public let eligibleLearnedWordsCount: Int
    public let extraReviewCount: Int
    public let todayGoalCompletedCount: Int
    public let dailyWordGoal: Int
    public let todayNewWordsLearnedCount: Int
    public let dailyNewWordsLimit: Int
    public let isStreakProtectedByFreeze: Bool
    public let streakFreezeTokensRemaining: Int
    public let cefrAuditReport: CEFRDataAuditReport
    public let cefrProgressByLevel: [CEFRLevel: CEFRLevelProgress]
    public let recentActiveDayKeys: [String]
    public let backlogAssessment: ReviewBacklogAssessment
    public let learningAnalytics: LearningAnalyticsReport
    public let updatedAt: Date

    public var remainingNewWordsToday: Int? {
        DailyGoalAndStreakService.remainingNewWordsQuotaToday(
            learnedNewToday: todayNewWordsLearnedCount,
            limit: dailyNewWordsLimit
        )
    }

    public var isDailyNewWordsLimitReached: Bool {
        guard let remaining = remainingNewWordsToday else { return false }
        return remaining == 0
    }

    public init(
        totalUniqueWords: Int,
        libraryWordsCount: Int,
        newCount: Int,
        familiarCount: Int,
        solidCount: Int,
        masteredCount: Int,
        learnedTotalCount: Int,
        dueReviewCount: Int,
        actionableWordsCount: Int,
        todayReviewedCount: Int,
        currentStreakDays: Int,
        weeklyActivity: [WeeklyDayActivity],
        totalCollectionsCount: Int,
        myLibraryCollectionsCount: Int,
        enabledCollectionsCount: Int,
        builtInCollectionsCount: Int,
        builtInAddedCount: Int,
        userCollectionsCount: Int,
        activeFocusCEFRLevel: CEFRLevel? = nil,
        dueLearnedReviewCount: Int = 0,
        eligibleNewWordsCount: Int = 0,
        eligibleLearnedWordsCount: Int = 0,
        extraReviewCount: Int = 0,
        todayGoalCompletedCount: Int = 0,
        dailyWordGoal: Int = DailyGoalAndStreakService.defaultDailyWordGoal,
        todayNewWordsLearnedCount: Int = 0,
        dailyNewWordsLimit: Int = DailyGoalAndStreakService.defaultDailyNewWordsLimit,
        isStreakProtectedByFreeze: Bool = false,
        streakFreezeTokensRemaining: Int = DailyGoalAndStreakService.maxFreezeTokens,
        cefrAuditReport: CEFRDataAuditReport = .empty,
        cefrProgressByLevel: [CEFRLevel: CEFRLevelProgress] = [:],
        recentActiveDayKeys: [String] = [],
        backlogAssessment: ReviewBacklogAssessment = .empty,
        learningAnalytics: LearningAnalyticsReport = .empty,
        updatedAt: Date
    ) {
        self.totalUniqueWords = totalUniqueWords
        self.libraryWordsCount = libraryWordsCount
        self.newCount = newCount
        self.familiarCount = familiarCount
        self.solidCount = solidCount
        self.masteredCount = masteredCount
        self.learnedTotalCount = learnedTotalCount
        self.dueReviewCount = dueReviewCount
        self.actionableWordsCount = actionableWordsCount
        self.todayReviewedCount = todayReviewedCount
        self.currentStreakDays = currentStreakDays
        self.weeklyActivity = weeklyActivity
        self.totalCollectionsCount = totalCollectionsCount
        self.myLibraryCollectionsCount = myLibraryCollectionsCount
        self.enabledCollectionsCount = enabledCollectionsCount
        self.builtInCollectionsCount = builtInCollectionsCount
        self.builtInAddedCount = builtInAddedCount
        self.userCollectionsCount = userCollectionsCount
        self.activeFocusCEFRLevel = activeFocusCEFRLevel
        self.dueLearnedReviewCount = dueLearnedReviewCount
        self.eligibleNewWordsCount = eligibleNewWordsCount
        self.eligibleLearnedWordsCount = eligibleLearnedWordsCount
        self.extraReviewCount = extraReviewCount
        self.todayGoalCompletedCount = todayGoalCompletedCount
        self.dailyWordGoal = dailyWordGoal
        self.todayNewWordsLearnedCount = todayNewWordsLearnedCount
        self.dailyNewWordsLimit = dailyNewWordsLimit
        self.isStreakProtectedByFreeze = isStreakProtectedByFreeze
        self.streakFreezeTokensRemaining = streakFreezeTokensRemaining
        self.cefrAuditReport = cefrAuditReport
        self.cefrProgressByLevel = cefrProgressByLevel
        self.recentActiveDayKeys = recentActiveDayKeys
        self.backlogAssessment = backlogAssessment
        self.learningAnalytics = learningAnalytics
        self.updatedAt = updatedAt
    }

    public static let empty = VocabularyLibrarySnapshot(
        totalUniqueWords: 0,
        libraryWordsCount: 0,
        newCount: 0,
        familiarCount: 0,
        solidCount: 0,
        masteredCount: 0,
        learnedTotalCount: 0,
        dueReviewCount: 0,
        actionableWordsCount: 0,
        todayReviewedCount: 0,
        currentStreakDays: 0,
        weeklyActivity: [],
        totalCollectionsCount: 0,
        myLibraryCollectionsCount: 0,
        enabledCollectionsCount: 0,
        builtInCollectionsCount: 0,
        builtInAddedCount: 0,
        userCollectionsCount: 0,
        activeFocusCEFRLevel: nil,
        dueLearnedReviewCount: 0,
        eligibleNewWordsCount: 0,
        eligibleLearnedWordsCount: 0,
        cefrAuditReport: .empty,
        cefrProgressByLevel: [:],
        updatedAt: .distantPast
    )
}

/// Dịch vụ thống kê tập trung cho Home & Cài đặt (V25.0):
/// - Không giữ `@Query` hàng nghìn model trong View root.
/// - Không đếm trùng từ nằm ở nhiều Collection (dedupe theo `VocabularyWord.id`).
/// - Chỉ tính số liệu thật từ SwiftData, tự động đồng bộ lại cache summary của `VocabularyTopic` khi cần.
@MainActor
public final class VocabularyStatisticsService: ObservableObject {
    public static let shared = VocabularyStatisticsService()

    @Published public private(set) var snapshot: VocabularyLibrarySnapshot = .empty
    @Published public private(set) var hasLoadedOnce: Bool = false

    private var lastComputeDate: Date = .distantPast

    public init() {}

    @discardableResult
    public func refreshIfNeeded(
        context: ModelContext,
        force: Bool = false,
        triggerCloudSync: Bool = true,
        now: Date = Date()
    ) -> VocabularyLibrarySnapshot {
        if !force, hasLoadedOnce, now.timeIntervalSince(lastComputeDate) < 30.0 {
            return snapshot
        }
        let fresh = Self.computeSnapshot(context: context, now: now)
        snapshot = fresh
        hasLoadedOnce = true
        lastComputeDate = now
        Self.syncWidgetPayload(context: context, snapshot: fresh, now: now)
        if force {
            NotificationScheduler.shared.refreshScheduledWordsIfAuthorized(context: context, now: now)
        }
        if force && triggerCloudSync {
            AccountSessionManager.shared.recordLocalWorkspaceMutation(at: now)
            ScrollingoCloudSyncService.shared.scheduleAutoSyncIfEligible(
                context: context,
                reason: .studyProgressUpdated,
                force: false
            )
        }
        return fresh
    }

    public static func refreshWidgetDeck(
        context: ModelContext,
        snapshot: VocabularyLibrarySnapshot? = nil,
        now: Date = Date()
    ) {
        let resolvedSnapshot = snapshot ?? shared.snapshot
        syncWidgetPayload(context: context, snapshot: resolvedSnapshot, now: now)
    }

    private static func syncWidgetPayload(
        context: ModelContext,
        snapshot: VocabularyLibrarySnapshot,
        now: Date
    ) {
        let existingDeck = ScrollingoSharedWidgetStore.shared.loadDeckSnapshot().resolvedSnapshot(at: now)
        let prefs = existingDeck.preferences
        let previousActiveWordID = existingDeck.words.indices.contains(existingDeck.currentIndex)
            ? existingDeck.words[existingDeck.currentIndex].id
            : nil

        var learnedDescriptor = FetchDescriptor<VocabularyWord>(
            predicate: #Predicate<VocabularyWord> { $0.learnedAt != nil },
            sortBy: [SortDescriptor(\.nextReviewAt, order: .forward)]
        )
        learnedDescriptor.fetchLimit = 40
        let learnedWords = (try? context.fetch(learnedDescriptor)) ?? []

        var curatedDescriptor = FetchDescriptor<VocabularyWord>(
            predicate: #Predicate<VocabularyWord> { $0.sourceName == nil },
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        curatedDescriptor.fetchLimit = 40
        let curatedWords = (try? context.fetch(curatedDescriptor)) ?? []

        var libraryDescriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.nextReviewAt, order: .forward)]
        )
        libraryDescriptor.fetchLimit = 50
        let libraryWords = (try? context.fetch(libraryDescriptor)) ?? []

        var mergedByID: [UUID: VocabularyWord] = [:]
        var orderedCandidates: [VocabularyWord] = []

        func appendUnique(_ words: [VocabularyWord]) {
            for w in words where mergedByID[w.id] == nil {
                mergedByID[w.id] = w
                orderedCandidates.append(w)
            }
        }

        let dueLearned = learnedWords.filter { $0.isLearned && $0.nextReviewAt <= now }
        let otherLearned = learnedWords.filter { $0.isLearned && $0.nextReviewAt > now }

        switch prefs.wordSource {
        case .dueOnly:
            appendUnique(dueLearned)
            if orderedCandidates.isEmpty {
                appendUnique(otherLearned)
            }
            if orderedCandidates.isEmpty {
                appendUnique(curatedWords)
            }
            if orderedCandidates.isEmpty {
                appendUnique(libraryWords)
            }
        case .smartReview:
            appendUnique(dueLearned)
            appendUnique(otherLearned)
            appendUnique(curatedWords)
            appendUnique(libraryWords)
        case .allLibrary:
            appendUnique(curatedWords)
            appendUnique(dueLearned)
            appendUnique(otherLearned)
            appendUnique(libraryWords)
        }

        let chosen = Array(orderedCandidates.prefix(24))
        guard !chosen.isEmpty else {
            var fallbackDeck = ScrollingoWidgetDeckSnapshot.fallback
            fallbackDeck.preferences = prefs
            fallbackDeck.streakDays = snapshot.currentStreakDays
            fallbackDeck.isStreakProtected = snapshot.isStreakProtectedByFreeze
            fallbackDeck.freezeTokensRemaining = snapshot.streakFreezeTokensRemaining
            fallbackDeck.todayGoalCompleted = snapshot.todayGoalCompletedCount
            fallbackDeck.dailyWordGoal = snapshot.dailyWordGoal
            fallbackDeck.newCount = snapshot.newCount
            fallbackDeck.familiarCount = snapshot.familiarCount
            fallbackDeck.solidCount = snapshot.solidCount
            fallbackDeck.masteredCount = snapshot.masteredCount
            fallbackDeck.dueReviewCount = snapshot.dueReviewCount
            fallbackDeck.libraryWordsCount = snapshot.libraryWordsCount
            fallbackDeck.activeStudyDayKeys = snapshot.recentActiveDayKeys
            fallbackDeck.updatedAt = now
            ScrollingoSharedWidgetStore.shared.saveDeckSnapshot(fallbackDeck)
            return
        }

        let accent = PronunciationAccent.currentPreferred
        let deckItems: [ScrollingoWidgetWordItem] = chosen.map { item in
            let ipa = item.displayFormattedIPA(for: accent, includeSlashes: true).text
                ?? IPAFormatter.format(item.ipa, includeSlashes: true)
            let levelLabel: String
            switch item.memoryLevel {
            case .newWord: levelLabel = "Mới"
            case .familiar: levelLabel = "Làm quen"
            case .solid: levelLabel = "Nhớ vững"
            case .mastered: levelLabel = "Thành thạo"
            }
            return ScrollingoWidgetWordItem(
                id: item.id,
                word: item.word,
                ipa: ipa,
                partOfSpeech: item.partOfSpeech,
                vietnameseMeaning: item.vietnameseMeaning,
                exampleSentence: item.exampleSentence,
                memoryLevelLabel: levelLabel,
                cefrLevel: CEFRLevel.parseStrict(item.cefrLevel)?.code
            )
        }

        let preservedIndex: Int
        let preservedReveal: Bool
        let preservedUpdatedAt: Date
        let currentHourStart = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        if let prevID = previousActiveWordID,
           let matchedIdx = deckItems.firstIndex(where: { $0.id == prevID }) {
            preservedIndex = matchedIdx
            preservedReveal = existingDeck.isMeaningRevealed
            if existingDeck.updatedAt != .distantPast && existingDeck.updatedAt <= now {
                preservedUpdatedAt = existingDeck.updatedAt
            } else {
                preservedUpdatedAt = currentHourStart
            }
        } else {
            let dayOrdinal = Calendar.current.ordinality(of: .day, in: .year, for: now) ?? 0
            preservedIndex = dayOrdinal % deckItems.count
            preservedReveal = false
            preservedUpdatedAt = currentHourStart
        }

        let updatedSnapshot = ScrollingoWidgetDeckSnapshot(
            words: deckItems,
            currentIndex: preservedIndex,
            isMeaningRevealed: preservedReveal,
            preferences: prefs,
            streakDays: snapshot.currentStreakDays,
            isStreakProtected: snapshot.isStreakProtectedByFreeze,
            freezeTokensRemaining: snapshot.streakFreezeTokensRemaining,
            todayGoalCompleted: snapshot.todayGoalCompletedCount,
            dailyWordGoal: snapshot.dailyWordGoal,
            newCount: snapshot.newCount,
            familiarCount: snapshot.familiarCount,
            solidCount: snapshot.solidCount,
            masteredCount: snapshot.masteredCount,
            dueReviewCount: snapshot.dueReviewCount,
            libraryWordsCount: snapshot.libraryWordsCount,
            updatedAt: preservedUpdatedAt,
            activeStudyDayKeys: snapshot.recentActiveDayKeys
        )
        ScrollingoSharedWidgetStore.shared.saveDeckSnapshot(updatedSnapshot)
    }

    public static func computeSnapshot(
        context: ModelContext,
        now: Date = Date(),
        calendar baseCalendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> VocabularyLibrarySnapshot {
        var mondayCalendar = baseCalendar
        mondayCalendar.firstWeekday = 2 // Thứ 2 đầu tuần (T2..CN)

        let totalPersistedWordsCount = (try? context.fetchCount(FetchDescriptor<VocabularyWord>())) ?? 0
        let topics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        var didBackfillSummary = false
        for topic in topics {
            if topic.cachedTotalWordsCount == nil
                || topic.summaryUpdatedAt == nil
                || !topic.hasCurrentCEFRSummaryCache {
                topic.recalculateCachedSummary(now: now)
                didBackfillSummary = true
            }
        }
        if didBackfillSummary {
            try? context.save()
        }

        var libraryTopicWordIDs = Set<UUID>()
        var enabledTopicWordIDs = Set<UUID>()
        var allTopicWordIDs = Set<UUID>()
        var inspectedWordsByID: [UUID: VocabularyWord] = [:]

        var myLibraryCollectionsCount = 0
        var enabledCollectionsCount = 0
        var builtInCollectionsCount = 0
        var builtInAddedCount = 0
        var userCollectionsCount = 0

        for topic in topics {
            let inLib = topic.isAddedToLibrary
            let isEnabled = inLib && topic.isEnabledForStudy
            if inLib { myLibraryCollectionsCount += 1 }
            if isEnabled { enabledCollectionsCount += 1 }
            if topic.isBuiltIn {
                builtInCollectionsCount += 1
                if inLib { builtInAddedCount += 1 }
            } else {
                userCollectionsCount += 1
            }

            // Chỉ nạp mảng `topic.words` cho các bộ không phải ForumFlash (~chục từ) để tránh fault 5.000 từ ForumFlash mỗi lần làm mới thống kê.
            if !topic.isForumFlashCollection {
                for word in topic.words {
                    inspectedWordsByID[word.id] = word
                    allTopicWordIDs.insert(word.id)
                    if inLib {
                        libraryTopicWordIDs.insert(word.id)
                    }
                    if isEnabled {
                        enabledTopicWordIDs.insert(word.id)
                    }
                }
            }
        }

        let reviews = (try? context.fetch(FetchDescriptor<ReviewRecord>(sortBy: [SortDescriptor(\.reviewedAt, order: .reverse)]))) ?? []

        let todayStart = mondayCalendar.startOfDay(for: now)
        let weekday = mondayCalendar.component(.weekday, from: todayStart)
        let offsetFromMonday = (weekday + 5) % 7
        let mondayStart = mondayCalendar.date(byAdding: .day, value: -offsetFromMonday, to: todayStart) ?? todayStart

        var activeStudyDays = Set<Date>()
        var wordIDsWithReviews = Set<UUID>()
        var reviewCountByDayStart: [Date: Int] = [:]
        var todayPracticedWordIDs = Set<UUID>()

        for review in reviews {
            let dayStart = mondayCalendar.startOfDay(for: review.reviewedAt)
            activeStudyDays.insert(dayStart)
            if dayStart >= mondayStart {
                reviewCountByDayStart[dayStart, default: 0] += 1
            }
            if let reviewedWord = review.word {
                wordIDsWithReviews.insert(reviewedWord.id)
                inspectedWordsByID[reviewedWord.id] = reviewedWord
                if mondayCalendar.isDate(dayStart, inSameDayAs: todayStart) {
                    todayPracticedWordIDs.insert(reviewedWord.id)
                }
            }
        }

        // Chỉ query các từ ngoài ForumFlash HOẶC các từ ForumFlash đã từng luyện tập / có gắn CEFR (tách thành #Predicate đơn để thực thi tức thì).
        let newStatus = "new"
        let ffSource = ForumFlashImporter.sourceName
        let targetedDescriptors: [FetchDescriptor<VocabularyWord>] = [
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.sourceName == nil }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.sourceName != nil && $0.sourceName != ffSource }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.learningStatusRaw != newStatus }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.correctCount > 0 || $0.incorrectCount > 0 }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.repetitionLevel > 0 || $0.learnedAt != nil }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.lastReviewedAt != nil }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.memoryLevelRaw != nil }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.cefrLevel != nil })
        ]
        for descriptor in targetedDescriptors {
            if let batch = try? context.fetch(descriptor) {
                for word in batch {
                    inspectedWordsByID[word.id] = word
                }
            }
        }

        var libraryWordsCount = 0
        var newCount = 0
        var familiarCount = 0
        var solidCount = 0
        var masteredCount = 0
        var dueReviewCount = 0
        var actionableWordsCount = 0
        var eligibleNewWordsCount = 0
        var eligibleLearnedWordsCount = 0
        var extraReviewCount = 0
        var minNewCEFR: CEFRLevel? = nil
        var minLearnedCEFR: CEFRLevel? = nil
        var cefrTotals: [CEFRLevel: Int] = [:]
        var cefrLearnedCounts: [CEFRLevel: Int] = [:]
        var cefrEligibleNewCounts: [CEFRLevel: Int] = [:]
        var learnedWordIDsByDayStart: [Date: Set<UUID>] = [:]
        var inspectedCountByFFTopicID: [UUID: Int] = [:]
        var inspectedCEFRByFFTopicID: [UUID: [CEFRLevel: Int]] = [:]
        var libraryInspectedWords: [VocabularyWord] = []
        var activeEligibleLearnedWords: [VocabularyWord] = []

        for word in inspectedWordsByID.values {
            let effectiveCEFR = CEFRLevelClassifier.effectiveCEFRLevel(for: word)
            for topic in word.topics where topic.isForumFlashCollection {
                allTopicWordIDs.insert(word.id)
                inspectedCountByFFTopicID[topic.id, default: 0] += 1
                inspectedCEFRByFFTopicID[topic.id, default: [:]][effectiveCEFR, default: 0] += 1
                if topic.isAddedToLibrary {
                    libraryTopicWordIDs.insert(word.id)
                    if topic.isEnabledForStudy {
                        enabledTopicWordIDs.insert(word.id)
                    }
                }
            }

            let scalarPracticed = word.completedStageCount > 0
                || word.correctCount > 0
                || word.incorrectCount > 0
                || word.repetitionLevel > 0
                || word.isLearned
            let hasAnyPractice = scalarPracticed || wordIDsWithReviews.contains(word.id)

            if let learnedAt = word.learnedAt {
                let learnedDay = mondayCalendar.startOfDay(for: learnedAt)
                activeStudyDays.insert(learnedDay)
                if learnedDay >= mondayStart {
                    learnedWordIDsByDayStart[learnedDay, default: []].insert(word.id)
                }
                if mondayCalendar.isDate(learnedDay, inSameDayAs: todayStart) {
                    todayPracticedWordIDs.insert(word.id)
                }
            } else if let lastReviewed = word.lastReviewedAt {
                let reviewedDay = mondayCalendar.startOfDay(for: lastReviewed)
                activeStudyDays.insert(reviewedDay)
                if mondayCalendar.isDate(reviewedDay, inSameDayAs: todayStart) {
                    todayPracticedWordIDs.insert(word.id)
                }
            }

            let isOrphan = !allTopicWordIDs.contains(word.id) && word.sourceName != ffSource
            let includeInLibraryStats = libraryTopicWordIDs.contains(word.id) || isOrphan || hasAnyPractice
            if (includeInLibraryStats || enabledTopicWordIDs.contains(word.id)) && word.isFlaggedForExtraReview {
                extraReviewCount += 1
            }
            if includeInLibraryStats {
                libraryInspectedWords.append(word)
                libraryWordsCount += 1
                switch word.memoryLevel {
                case .newWord:
                    newCount += 1
                case .familiar:
                    familiarCount += 1
                case .solid:
                    solidCount += 1
                case .mastered:
                    masteredCount += 1
                }
                cefrTotals[effectiveCEFR, default: 0] += 1
                if word.isLearned {
                    cefrLearnedCounts[effectiveCEFR, default: 0] += 1
                }
            }

            let isActiveEligible = enabledTopicWordIDs.contains(word.id) || isOrphan
            if isActiveEligible {
                if !word.isLearned {
                    eligibleNewWordsCount += 1
                    actionableWordsCount += 1
                    cefrEligibleNewCounts[effectiveCEFR, default: 0] += 1
                    if let level = word.parsedCEFRLevel {
                        if minNewCEFR == nil || level < minNewCEFR! {
                            minNewCEFR = level
                        }
                    }
                } else {
                    eligibleLearnedWordsCount += 1
                    activeEligibleLearnedWords.append(word)
                    if word.nextReviewAt <= now {
                        dueReviewCount += 1
                        actionableWordsCount += 1
                    }
                    if let level = word.parsedCEFRLevel {
                        if minLearnedCEFR == nil || level < minLearnedCEFR! {
                            minLearnedCEFR = level
                        }
                    }
                }
            }
        }

        // Bổ sung số lượng từ New chưa luyện trong các bộ ForumFlash đang có ở thư viện cá nhân từ cache O(1) của VocabularyTopic.
        var uninspectedFFMissingLevelCount = 0
        for topic in topics where topic.isForumFlashCollection {
            let uninspectedInTopic = max(0, topic.fastTotalWordsCount - (inspectedCountByFFTopicID[topic.id] ?? 0))
            uninspectedFFMissingLevelCount += uninspectedInTopic
            let cachedCEFRMap = topic.cachedCEFRTotals
            let inspectedCEFRMap = inspectedCEFRByFFTopicID[topic.id] ?? [:]

            if topic.isAddedToLibrary {
                libraryWordsCount += uninspectedInTopic
                newCount += uninspectedInTopic
                for level in CEFRLevel.allCases {
                    let uninspectedForLevel = max(0, (cachedCEFRMap[level] ?? 0) - (inspectedCEFRMap[level] ?? 0))
                    cefrTotals[level, default: 0] += uninspectedForLevel
                    if topic.isEnabledForStudy {
                        cefrEligibleNewCounts[level, default: 0] += uninspectedForLevel
                    }
                }
                if topic.isEnabledForStudy {
                    actionableWordsCount += uninspectedInTopic
                    eligibleNewWordsCount += uninspectedInTopic
                }
            }
        }

        var cefrAudit = VocabularyRecommendationEngine.auditCEFRLevels(words: Array(inspectedWordsByID.values))
        cefrAudit.missingLevelCount += uninspectedFFMissingLevelCount
        let activeFocusCEFRLevel = minNewCEFR ?? minLearnedCEFR
        var cefrProgressMap: [CEFRLevel: CEFRLevelProgress] = [:]
        for level in CEFRLevel.allCases {
            cefrProgressMap[level] = CEFRLevelProgress(
                level: level,
                totalCount: cefrTotals[level] ?? 0,
                learnedCount: cefrLearnedCounts[level] ?? 0,
                eligibleNewCount: cefrEligibleNewCounts[level] ?? 0
            )
        }

        // Streak thực tế từ ngày có ReviewRecord / learnedAt + Streak Freeze khi lỡ đúng 1 ngày
        let streakOutcome = DailyGoalAndStreakService.evaluateStreakWithFreeze(
            activeStudyDays: activeStudyDays,
            todayStart: todayStart,
            calendar: mondayCalendar,
            defaults: defaults
        )
        let dailyGoal = DailyGoalAndStreakService.currentDailyWordGoal(defaults: defaults)
        let dailyNewWordsLimit = DailyGoalAndStreakService.currentDailyNewWordsLimit(defaults: defaults)
        let todayNewWordsLearned = learnedWordIDsByDayStart[todayStart]?.count ?? 0

        // Hoạt động trong tuần hiện tại (T2 .. CN)
        let weekdayLabels = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
        var weekly: [WeeklyDayActivity] = []
        weekly.reserveCapacity(7)
        for dayOffset in 0..<7 {
            let dayStart = mondayCalendar.date(byAdding: .day, value: dayOffset, to: mondayStart) ?? mondayStart
            let learnedToday = learnedWordIDsByDayStart[dayStart]?.count ?? 0
            let revToday = reviewCountByDayStart[dayStart] ?? 0
            weekly.append(
                WeeklyDayActivity(
                    dayStart: dayStart,
                    weekdayLabel: weekdayLabels[dayOffset],
                    wordsLearnedCount: learnedToday,
                    reviewCount: revToday,
                    isToday: mondayCalendar.isDate(dayStart, inSameDayAs: todayStart)
                )
            )
        }

        let twoWeeksAgo = mondayCalendar.date(byAdding: .day, value: -13, to: todayStart) ?? todayStart
        var recentKeysSet = Set(
            activeStudyDays
                .filter { $0 >= twoWeeksAgo }
                .map { DailyGoalAndStreakService.dayKey(for: $0, calendar: mondayCalendar) }
        )
        for frozenKey in DailyGoalAndStreakService.usedFreezeDayKeys(defaults: defaults) {
            recentKeysSet.insert(frozenKey)
        }
        let recentKeys = Array(recentKeysSet).sorted()
        let backlogAssessment = ReviewBacklogManager.assess(
            learnedWords: activeEligibleLearnedWords,
            recentReviewRecords: reviews,
            currentDailyNewWordsLimit: dailyNewWordsLimit,
            now: now
        )
        let analyticsReport = LearningAnalytics.buildReport(
            libraryWords: libraryInspectedWords,
            reviews: reviews,
            now: now
        )

        return VocabularyLibrarySnapshot(
            totalUniqueWords: max(inspectedWordsByID.count, totalPersistedWordsCount),
            libraryWordsCount: libraryWordsCount,
            newCount: newCount,
            familiarCount: familiarCount,
            solidCount: solidCount,
            masteredCount: masteredCount,
            learnedTotalCount: familiarCount + solidCount + masteredCount,
            dueReviewCount: dueReviewCount,
            actionableWordsCount: actionableWordsCount,
            todayReviewedCount: reviewCountByDayStart[todayStart] ?? 0,
            currentStreakDays: streakOutcome.streak,
            weeklyActivity: weekly,
            totalCollectionsCount: topics.count,
            myLibraryCollectionsCount: myLibraryCollectionsCount,
            enabledCollectionsCount: enabledCollectionsCount,
            builtInCollectionsCount: builtInCollectionsCount,
            builtInAddedCount: builtInAddedCount,
            userCollectionsCount: userCollectionsCount,
            activeFocusCEFRLevel: activeFocusCEFRLevel,
            dueLearnedReviewCount: dueReviewCount,
            eligibleNewWordsCount: eligibleNewWordsCount,
            eligibleLearnedWordsCount: eligibleLearnedWordsCount,
            extraReviewCount: extraReviewCount,
            todayGoalCompletedCount: todayPracticedWordIDs.count,
            dailyWordGoal: dailyGoal,
            todayNewWordsLearnedCount: todayNewWordsLearned,
            dailyNewWordsLimit: dailyNewWordsLimit,
            isStreakProtectedByFreeze: streakOutcome.isProtectedToday,
            streakFreezeTokensRemaining: streakOutcome.tokensRemaining,
            cefrAuditReport: cefrAudit,
            cefrProgressByLevel: cefrProgressMap,
            recentActiveDayKeys: recentKeys,
            backlogAssessment: backlogAssessment,
            learningAnalytics: analyticsReport,
            updatedAt: now
        )
    }
}

// MARK: - V25.0 Safe Collection Remove / Delete / Study Toggle Service (P1)

public struct CollectionDeleteOutcome: Sendable, Equatable {
    public let didDeleteCollection: Bool
    public let unlinkedWordsCount: Int
    public let retainedWordsCount: Int
    public let reason: String?
}

@MainActor
public enum CollectionManagementService {
    /// Thêm một bộ từ có sẵn vào thư viện cá nhân ("Bộ từ của tôi").
    /// Nếu là bộ từ có sẵn từng được gỡ trước đó, toàn bộ tiến độ học & ReviewRecord được giữ nguyên.
    /// Chỉ gán `sortOrder` nối tiếp ở cuối nếu bộ từ chưa từng có `sortOrder`, tránh làm xáo trộn thứ tự các bộ từ khác.
    public static func addBuiltInCollectionToLibrary(
        _ collection: VocabularyTopic,
        context: ModelContext,
        now: Date = Date()
    ) {
        if collection.sortOrder == nil {
            let existing = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
            let maxOrder = existing.compactMap(\.sortOrder).max() ?? -1
            collection.sortOrder = maxOrder + 1
        }
        collection.isAddedToLibrary = true
        collection.isEnabledForStudy = true
        if collection.words.isEmpty && collection.sourceName != ForumFlashImporter.sourceName {
            SampleVocabularySeeder.ensureBuiltInWordsForCollection(collection, context: context)
        }
        collection.recalculateCachedSummary(now: now)
        try? context.save()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true, now: now)
    }

    /// Thêm đồng loạt toàn bộ các bộ từ có sẵn (bao gồm 25 bộ ForumFlash 5.000 từ) vào Thư viện học tập cá nhân trong một lần lưu duy nhất.
    @discardableResult
    public static func addAllUnaddedBuiltInCollectionsToLibrary(
        context: ModelContext,
        now: Date = Date()
    ) -> Int {
        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        var nextOrder = (allTopics.compactMap(\.sortOrder).max() ?? -1) + 1
        var addedCount = 0

        for col in allTopics where (col.isBuiltIn || col.isForumFlashCollection) && !col.isAddedToLibrary && col.fastTotalWordsCount > 0 {
            if col.sortOrder == nil {
                col.sortOrder = nextOrder
                nextOrder += 1
            }
            col.isAddedToLibrary = true
            col.isEnabledForStudy = true
            if col.words.isEmpty && !col.isForumFlashCollection {
                SampleVocabularySeeder.ensureBuiltInWordsForCollection(col, context: context)
            }
            if !col.hasCurrentCEFRSummaryCache || col.cachedTotalWordsCount == nil {
                col.recalculateCachedSummary(now: now)
            }
            addedCount += 1
        }

        if addedCount > 0 {
            try? context.save()
            VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true, now: now)
        }
        return addedCount
    }

    /// Lưu thứ tự sắp xếp Collection cá nhân bền vững vào `sortOrder` (V26.2 §3.1).
    public static func persistCollectionOrder(
        _ orderedCollections: [VocabularyTopic],
        context: ModelContext
    ) {
        for (index, col) in orderedCollections.enumerated() {
            if col.sortOrder != index {
                col.sortOrder = index
            }
        }
        try? context.save()
    }

    /// Di chuyển một Collection sang vị trí của Collection đích (dùng cho kéo thả `.onDrop`).
    @discardableResult
    public static func reorderCollection(
        draggedID: UUID,
        targetID: UUID,
        in currentOrdered: [VocabularyTopic],
        context: ModelContext
    ) -> [VocabularyTopic] {
        guard draggedID != targetID,
              let fromIndex = currentOrdered.firstIndex(where: { $0.id == draggedID }),
              let toIndex = currentOrdered.firstIndex(where: { $0.id == targetID }) else {
            return currentOrdered
        }
        var updated = currentOrdered
        let item = updated.remove(at: fromIndex)
        updated.insert(item, at: toIndex)
        persistCollectionOrder(updated, context: context)
        return updated
    }

    /// Di chuyển Collection theo bước (+1 xuống / -1 lên) phục vụ nút Accessibility trong Menu.
    public static func stepMoveCollection(
        _ collection: VocabularyTopic,
        offset: Int,
        in currentOrdered: [VocabularyTopic],
        context: ModelContext
    ) {
        guard let currentIndex = currentOrdered.firstIndex(where: { $0.id == collection.id }) else { return }
        let targetIndex = max(0, min(currentOrdered.count - 1, currentIndex + offset))
        guard targetIndex != currentIndex else { return }
        var updated = currentOrdered
        let item = updated.remove(at: currentIndex)
        updated.insert(item, at: targetIndex)
        persistCollectionOrder(updated, context: context)
    }

    /// Gỡ bộ từ có sẵn khỏi Trang chủ ("Bộ từ của tôi").
    /// Tuyệt đối KHÔNG xóa bản ghi VocabularyWord, ReviewRecord, hay tiến độ SRS; người dùng có thể thêm lại bất cứ lúc nào.
    public static func removeBuiltInCollectionFromLibrary(
        _ collection: VocabularyTopic,
        context: ModelContext,
        now: Date = Date()
    ) {
        collection.isAddedToLibrary = false
        collection.isEnabledForStudy = false
        collection.recalculateCachedSummary(now: now)
        try? context.save()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true, now: now)
    }

    /// Bật/tắt đưa bộ từ vào buổi học hằng ngày.
    public static func setCollectionStudyEnabled(
        _ collection: VocabularyTopic,
        enabled: Bool,
        context: ModelContext,
        now: Date = Date()
    ) {
        collection.isEnabledForStudy = enabled
        collection.recalculateCachedSummary(now: now)
        try? context.save()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true, now: now)
    }

    /// Xóa an toàn một Collection do người dùng tự tạo:
    /// - Từ chối xóa cứng bộ từ built-in (dùng `removeBuiltInCollectionFromLibrary` thay thế).
    /// - Chỉ xóa bản ghi `VocabularyTopic` và gỡ liên kết N:M khỏi `VocabularyWord.topics`.
    /// - Giữ nguyên toàn bộ `VocabularyWord` (kể cả từ chỉ nằm trong collection này hay dùng chung ở collection khác), `ReviewRecord` và hình minh họa.
    @discardableResult
    public static func deleteUserCreatedCollection(
        _ collection: VocabularyTopic,
        context: ModelContext,
        now: Date = Date()
    ) -> CollectionDeleteOutcome {
        let isProtectedBuiltIn = collection.isBuiltIn || collection.sourceName == ForumFlashImporter.sourceName
        guard !isProtectedBuiltIn else {
            return CollectionDeleteOutcome(
                didDeleteCollection: false,
                unlinkedWordsCount: 0,
                retainedWordsCount: collection.fastTotalWordsCount,
                reason: "Bộ từ có sẵn không thể xóa vĩnh viễn; hãy dùng Gỡ bộ từ."
            )
        }

        let linkedWords = collection.words
        var touchedOtherTopics: [UUID: VocabularyTopic] = [:]

        for word in linkedWords {
            for other in word.topics where other.id != collection.id {
                touchedOtherTopics[other.id] = other
            }
            word.topics.removeAll { $0.id == collection.id }
        }

        collection.words = []
        context.delete(collection)

        for other in touchedOtherTopics.values {
            other.recalculateCachedSummary(now: now)
        }

        try? context.save()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true, now: now)

        return CollectionDeleteOutcome(
            didDeleteCollection: true,
            unlinkedWordsCount: linkedWords.count,
            retainedWordsCount: linkedWords.count,
            reason: nil
        )
    }
}

