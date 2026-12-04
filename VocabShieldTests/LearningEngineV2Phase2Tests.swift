import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("Learning Engine V2 — Phase 2 Adaptive Learning Tests")
@MainActor
struct LearningEngineV2Phase2Tests {

    private func makeInMemoryContainer() throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: VocabularyWord.self,
            VocabularyTopic.self,
            ReviewRecord.self,
            configurations: config
        )
    }

    // MARK: - P2-T01 & P2-T02. Unassessed Default & Targeted Multi-Skill Tracking (§6)

    @Test("P2-T01-T02: Skills start unassessed and only the exercise's target skills are updated")
    func testP2_01_and_02_MultiSkillProfileTargetedUpdates() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let day0 = Date(timeIntervalSince1970: 1_781_000_000)

        let word = VocabularyWord(
            word: "mitigate",
            partOfSpeech: "verb",
            ipa: "/ˈmɪt.ɪ.ɡeɪt/",
            vietnameseMeaning: "giảm nhẹ",
            exampleSentence: "Trees help mitigate heat waves.",
            exampleTranslation: "Cây xanh giúp giảm nhẹ đợt nắng nóng."
        )
        context.insert(word)

        // Chưa đánh giá ban đầu -> không mặc định yếu (score == nil)
        let initialProfile = word.skillProfile
        for skill in VocabularySkillKind.allCases {
            #expect(initialProfile[skill].isAssessed == false)
            #expect(initialProfile[skill].score == nil)
            #expect(initialProfile[skill].displayScoreText == "Chưa đánh giá")
        }

        // Xem flashcard -> không tự chấm điểm kỹ năng
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .familiarization, result: .correctFirstTry, at: day0, sessionID: UUID())
        #expect(word.skillProfile.assessedSkillsCount == 0)

        // Multiple Choice -> CHỈ cập nhật Recognition
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recognitionMeaning, result: .correctFirstTry, at: day0, sessionID: UUID())
        let afterMC = word.skillProfile
        #expect(afterMC.recognition.isAssessed == true)
        #expect((afterMC.recognition.score ?? 0) >= 80)
        #expect(afterMC.activeRecall.isAssessed == false)
        #expect(afterMC.listening.isAssessed == false)
        #expect(afterMC.contextUsage.isAssessed == false)
        #expect(afterMC.pronunciation.isAssessed == false)

        // Recall Typing -> CHỈ cập nhật Active Recall
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: UUID())
        let afterTyping = word.skillProfile
        #expect(afterTyping.activeRecall.isAssessed == true)
        #expect(afterTyping.listening.isAssessed == false)
        #expect(afterTyping.contextUsage.isAssessed == false)

        // Context Cloze với đáp án thay thế hợp lệ (.validAlternativeNotTarget) -> CHỈ cập nhật Context Usage, KHÔNG tăng Active Recall
        let recallScoreBeforeAlt = afterTyping.activeRecall.score
        let recallAttemptsBeforeAlt = afterTyping.activeRecall.attempts
        _ = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .recallCloze,
            result: .correctWithHint,
            at: day0.addingTimeInterval(60),
            sessionID: UUID(),
            errorType: .validAlternativeNotTarget
        )
        let afterAlt = word.skillProfile
        #expect(afterAlt.contextUsage.isAssessed == true)
        #expect(afterAlt.contextUsage.score == 65)
        #expect(afterAlt.activeRecall.attempts == recallAttemptsBeforeAlt)
        #expect(afterAlt.activeRecall.score == recallScoreBeforeAlt)

        // Listening Dictation -> cập nhật Listening + Active Recall
        _ = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .listeningDictation,
            result: .correctFirstTry,
            at: day0.addingTimeInterval(86400),
            sessionID: UUID()
        )
        let afterDictation = word.skillProfile
        #expect(afterDictation.listening.isAssessed == true)
        #expect(afterDictation.pronunciation.isAssessed == false)

        // Speaking với lỗi STT/audio -> KHÔNG trừ điểm phát âm; Speaking thật -> cập nhật chính xác accuracyPercent
        _ = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .speaking,
            result: .incorrect,
            at: day0.addingTimeInterval(86400),
            sessionID: UUID(),
            errorType: .audioOrSpeechIssue
        )
        #expect(word.skillProfile.pronunciation.isAssessed == false)

        _ = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .speaking,
            result: .correctFirstTry,
            at: day0.addingTimeInterval(86400),
            sessionID: UUID(),
            pronunciationAccuracy: 92
        )
        #expect(word.skillProfile.pronunciation.isAssessed == true)
        #expect(word.skillProfile.pronunciation.score == 92)
    }

    // MARK: - P2-T03 & P2-T04. Legacy Compatibility & Cloud Sync Profile Merge (§6 & §18)

    @Test("P2-T03-T04: Legacy nil skillProfileJSON derives only proven skills and CloudSync merges per-skill data")
    func testP2_03_and_04_LegacySkillDerivationAndCloudSyncMerge() {
        let legacyWord = VocabularyWord(
            word: "coherent",
            partOfSpeech: "adjective",
            ipa: "/kəʊˈhɪə.rənt/",
            vietnameseMeaning: "mạch lạc",
            multipleChoicePassed: true,
            writingPassed: false,
            speakingPassed: false
        )
        #expect(legacyWord.skillProfileJSON == nil)
        let derived = legacyWord.skillProfile
        #expect(derived.recognition.isAssessed == true)
        #expect(derived.activeRecall.isAssessed == false)
        #expect(derived.listening.isAssessed == false)
        #expect(derived.contextUsage.isAssessed == false)
        #expect(derived.pronunciation.isAssessed == false)

        var deviceA = WordSkillProfile()
        deviceA.listening = SkillEvidenceRecord(attempts: 2, successes: 2, score: 88, lastUpdatedAt: Date())
        var deviceB = WordSkillProfile()
        deviceB.pronunciation = SkillEvidenceRecord(attempts: 1, successes: 1, score: 91, lastUpdatedAt: Date())

        let mergedJSON = SkillTracker.mergeProfilesJSON(
            SkillTracker.encode(deviceA),
            SkillTracker.encode(deviceB)
        )
        let merged = SkillTracker.decode(mergedJSON)
        #expect(merged?.listening.score == 88)
        #expect(merged?.pronunciation.score == 91)
        #expect(merged?.contextUsage.isAssessed == false)
    }

    // MARK: - P2-T05 & P2-T06. Adaptive Exercise Selector & Smart Word Balancing (§9 & §12)

    @Test("P2-T05-T06: ExerciseSelector targets weakest skill and WordSelector balances conjunctions & meanings")
    func testP2_05_and_06_AdaptiveExerciseSelectionAndWordBalancing() {
        // 1. Hay nhầm nghĩa -> Recognition Meaning
        let confusedMeaningWord = VocabularyWord(
            word: "ambiguous",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "mơ hồ",
            mcFailCount: 3,
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue
        )
        #expect(ExerciseSelector.selectAdaptiveReviewMode(for: confusedMeaningWord, slotIndex: 0, hasAudio: false) == .recognitionMeaning)

        // 2. Biết nghĩa nhưng yếu Active Recall -> Recall Typing (hoặc Dictation khi có audio luân phiên)
        var recallWeakProfile = WordSkillProfile()
        recallWeakProfile.recognition = SkillEvidenceRecord(attempts: 2, successes: 2, score: 85, lastUpdatedAt: Date())
        recallWeakProfile.activeRecall = SkillEvidenceRecord(attempts: 2, successes: 0, score: 30, lastUpdatedAt: Date())
        let recallWeakWord = VocabularyWord(
            word: "meticulous",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "tỉ mỉ",
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            skillProfileJSON: SkillTracker.encode(recallWeakProfile)
        )
        #expect(ExerciseSelector.selectAdaptiveReviewMode(for: recallWeakWord, slotIndex: 0, hasAudio: true) == .recallTyping)
        #expect(ExerciseSelector.selectAdaptiveReviewMode(for: recallWeakWord, slotIndex: 1, hasAudio: true) == .listeningDictation)

        // 3. Cân bằng danh sách từ mới: tối đa 1 liên từ & tránh trùng nghĩa khi còn ứng viên khác
        let link1 = VocabularyWord(word: "however", partOfSpeech: "conjunction", ipa: "", vietnameseMeaning: "tuy nhiên")
        let link2 = VocabularyWord(word: "moreover", partOfSpeech: "conjunction", ipa: "", vietnameseMeaning: "hơn nữa")
        let syn1 = VocabularyWord(word: "fast", partOfSpeech: "adjective", ipa: "", vietnameseMeaning: "nhanh chóng")
        let syn2 = VocabularyWord(word: "rapid", partOfSpeech: "adjective", ipa: "", vietnameseMeaning: "nhanh chóng")
        let noun1 = VocabularyWord(word: "bridge", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "cây cầu")
        let verb1 = VocabularyWord(word: "build", partOfSpeech: "verb", ipa: "", vietnameseMeaning: "xây dựng")

        let balanced = WordSelector.balanceNewWordBatch([link1, link2, syn1, syn2, noun1, verb1], count: 3)
        #expect(balanced.count == 3)
        let linkersCount = balanced.filter { WordSelector.isConjunctionOrLinker($0) }.count
        #expect(linkersCount <= 1)
        let meaningsSet = Set(balanced.map(\.vietnameseMeaning))
        #expect(meaningsSet.count == 3)
    }

    // MARK: - P2-T07 & P2-T08. Review Backlog Manager & Learning Analytics (§13 & §16)

    @Test("P2-T07-T08: Backlog Manager advises without locking; LearningAnalytics handles missing vs sufficient samples")
    func testP2_07_and_08_BacklogManagementAndLearningAnalytics() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let now = Date(timeIntervalSince1970: 1_781_200_000)

        // Tạo 12 từ đã học đến hạn (3 từ quá hạn > 24h, 9 từ đến hạn trong ngày) -> severity == .moderate
        var learnedList: [VocabularyWord] = []
        for idx in 0..<12 {
            let dueOffset: TimeInterval = idx < 3 ? -48 * 3600 : -2 * 3600
            let w = VocabularyWord(
                word: "term\(idx)",
                partOfSpeech: "noun",
                ipa: "",
                vietnameseMeaning: "từ \(idx)",
                learningStatusRaw: "reviewing",
                repetitionLevel: 4,
                intervalDays: 7,
                learnedAt: now.addingTimeInterval(-35 * 86400),
                memoryLevelRaw: WordMemoryLevel.solid.rawValue,
                nextReviewAt: now.addingTimeInterval(dueOffset)
            )
            context.insert(w)
            learnedList.append(w)
        }

        // Chỉ có 1 lần ôn -> các chỉ số tỷ lệ < 3 mẫu phải trả nil ("Đang thu thập dữ liệu")
        _ = srs.applyLearningAttempt(
            to: learnedList[0],
            exerciseKind: .recallTyping,
            result: .correctFirstTry,
            timeTakenSeconds: 4,
            at: now.addingTimeInterval(-100),
            sessionID: UUID(),
            contextFingerprint: "ctx-0"
        )
        learnedList[0].nextReviewAt = now.addingTimeInterval(-48 * 3600)
        try context.save()

        let partialReviews = try context.fetch(FetchDescriptor<ReviewRecord>())
        let sparseReport = LearningAnalytics.buildReport(libraryWords: learnedList, reviews: partialReviews, now: now)
        #expect(sparseReport.firstTryActiveRecallRate == nil)
        #expect(sparseReport.retention7DayRate == nil)
        #expect(sparseReport.retention30DayRate == nil)
        #expect(LearningAnalyticsReport.formattedRate(sparseReport.retention7DayRate) == "Đang thu thập dữ liệu")

        let moderateBacklog = ReviewBacklogManager.assess(
            learnedWords: learnedList,
            recentReviewRecords: partialReviews,
            currentDailyNewWordsLimit: 5,
            now: now
        )
        #expect(moderateBacklog.severity == .moderate)
        #expect(moderateBacklog.dueCount == 12)
        #expect(moderateBacklog.overdueCount == 3)
        #expect(moderateBacklog.recommendedReviewBatchSize == 8)
        #expect(moderateBacklog.estimatedReviewMinutes >= 4)
        #expect(SessionPlanner.defaultCombinedNewWordsCount == 3)
        #expect(SessionPlanner.defaultCombinedDueReviewCount == 2)

        // Khi >= 10 từ quá hạn > 24h -> nâng cảnh báo lên .high (batch 10, nhưng vẫn KHÔNG khóa từ mới)
        for idx in 0..<10 {
            learnedList[idx].nextReviewAt = now.addingTimeInterval(-48 * 3600)
        }
        let highBacklog = ReviewBacklogManager.assess(
            learnedWords: learnedList,
            recentReviewRecords: partialReviews,
            currentDailyNewWordsLimit: 5,
            now: now
        )
        #expect(highBacklog.severity == .high)
        #expect(highBacklog.recommendedReviewBatchSize == 10)

        // Thêm các ReviewRecord cách quãng >= 7 ngày & >= 30 ngày cho đủ >= 3 mẫu
        let s2 = UUID()
        for i in 1...3 {
            let rec7 = ReviewRecord(
                reviewedAt: now.addingTimeInterval(Double(-i * 60)),
                resultTypeRaw: i <= 2 ? ReviewResultType.correctFirstTry.rawValue : ReviewResultType.incorrect.rawValue,
                timeTakenSeconds: 12,
                stageRaw: LearningStageType.writing.rawValue,
                sessionTypeRaw: "reviewSession",
                sessionID: s2,
                exerciseTypeRaw: LearningExerciseKind.recallCloze.rawValue,
                previousIntervalDays: 7,
                isScheduledReview: true,
                word: learnedList[i]
            )
            context.insert(rec7)
        }
        for i in 4...6 {
            let rec30 = ReviewRecord(
                reviewedAt: now.addingTimeInterval(Double(-i * 60)),
                resultTypeRaw: ReviewResultType.correctFirstTry.rawValue,
                timeTakenSeconds: 15,
                stageRaw: LearningStageType.writing.rawValue,
                sessionTypeRaw: "reviewSession",
                sessionID: UUID(),
                exerciseTypeRaw: LearningExerciseKind.recallTyping.rawValue,
                previousIntervalDays: 30,
                isScheduledReview: true,
                word: learnedList[i]
            )
            context.insert(rec30)
        }
        try context.save()

        let richReviews = try context.fetch(FetchDescriptor<ReviewRecord>())
        let richReport = LearningAnalytics.buildReport(libraryWords: learnedList, reviews: richReviews, now: now)
        #expect(richReport.firstTryActiveRecallRate != nil)
        #expect(richReport.retention7DayRate != nil)
        #expect(richReport.retention30DayRate == 1.0)
        #expect(richReport.totalStudySeconds > 0)
        #expect(richReport.completedSessionsCount >= 4)
    }
}
