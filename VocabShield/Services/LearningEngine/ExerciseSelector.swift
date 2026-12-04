import Foundation

/// Thành phần chọn dạng bài tập thích ứng theo bậc ghi nhớ, hồ sơ 5 kỹ năng và dữ liệu thực tế của từ (§9 Adaptive Exercise Selection).
public enum ExerciseSelector {
    /// Chọn dạng bài ôn tập tối ưu dựa trên `memoryLevel`, `skillProfile`, lịch sử lỗi và dữ liệu câu ví dụ hiện có của từ.
    public static func selectAdaptiveReviewMode(
        for word: VocabularyWord,
        slotIndex: Int = 0,
        hasAudio: Bool = true,
        contextHistory: SessionContextHistory? = nil
    ) -> ContextualExerciseMode {
        let profile = word.skillProfile
        let auditReport = LexicalContentValidator.auditWord(word)
        let allowAudioModes = hasAudio && auditReport.tier != .blockingError
        let hasSentence = !word.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasSingleCloze = ContextSelector.selectExample(
            for: word,
            purpose: .activeRecall,
            sessionHistory: contextHistory,
            requireSingleCloze: true
        ) != nil
        let forumGuide = HuyForumPDFWorkbookCatalog.contextualGuide(for: word)
        let hasForumPractice = (forumGuide?.mistakeTrap != nil)
            || (HuyForumPDFWorkbookCatalog.primaryPassageBlank(for: word) != nil)

        // 1. Hay quên hoặc nhầm nghĩa: ưu tiên Recognition / Nghe chọn nghĩa để khóa nghĩa trước khi tự nhớ sâu
        if (word.mcFailCount ?? 0) >= 2 || (profile.recognition.isAssessed && (profile.recognition.score ?? 100) < 55) {
            return allowAudioModes && slotIndex % 2 == 1 ? .listeningChooseMeaning : .recognitionMeaning
        }

        // 2. Nhớ nghĩa nhưng yếu tự nhớ / sai chính tả: ưu tiên Recall Typing hoặc Dictation
        let knowsMeaning = !profile.recognition.isAssessed || (profile.recognition.score ?? 0) >= 65
        let recallWeak = (word.writingFailCount ?? 0) > 0
            || (profile.activeRecall.isAssessed && (profile.activeRecall.score ?? 100) < 65)
        if knowsMeaning && recallWeak {
            if allowAudioModes && slotIndex % 2 == 1 {
                return .listeningDictation
            }
            return .recallTyping
        }

        // 3. Yếu hoặc chưa đánh giá Nghe hiểu (khi thiết bị có giọng đọc và mục từ không bị lỗi chặn)
        let listeningScore = profile.listening.score ?? 0
        if allowAudioModes && (!profile.listening.isAssessed || listeningScore < 65) && slotIndex % 3 == 1 {
            if word.memoryLevel == .solid || word.memoryLevel == .mastered {
                return .listeningDictation
            }
            return hasSentence ? .listeningSentenceChooseWord : .listeningChooseMeaning
        }

        // 4. Yếu hoặc chưa đánh giá Dùng ngữ cảnh / Ghép collocation tự nhiên / Thành thạo cần thử thách ngữ cảnh mới
        if hasForumPractice && (word.memoryLevel == .solid || word.memoryLevel == .mastered) && slotIndex % 3 == 2 {
            if HuyForumPDFWorkbookCatalog.primaryPassageBlank(for: word) != nil {
                return .passageContextChoice
            }
            if forumGuide?.mistakeTrap != nil {
                return .errorCorrectionChoice
            }
        }

        if word.memoryLevel != .newWord,
           (!profile.contextUsage.isAssessed || (profile.contextUsage.score ?? 0) < 75),
           slotIndex % 3 == 2,
           CollocationEngine.canMakeCollocationExercise(for: word) {
            return .collocationChoice
        }

        if hasSingleCloze && (!profile.contextUsage.isAssessed || (profile.contextUsage.score ?? 0) < 75 || slotIndex % 2 == 0) {
            return .recallCloze
        }

        // 5. Fallback theo dữ liệu thực có, ưu tiên Active Recall để đủ điều kiện xét nâng bậc SRS
        if word.memoryLevel == .mastered && allowAudioModes && slotIndex % 3 == 1 {
            return .listeningDictation
        }
        return .recallTyping
    }

    /// Tạo bài ôn thích ứng hoàn chỉnh cho từ đã học, luôn đồng bộ lịch sử ngữ cảnh và gắn `isDueReviewItem = true`.
    public static func makeAdaptiveReviewItem(
        for word: VocabularyWord,
        slotIndex: Int = 0,
        hasAudio: Bool = true,
        preferredEnglishDistractors: [String] = [],
        poolWords: [VocabularyWord] = [],
        poolMeanings: [String],
        poolEnglishTerms: [String],
        seed: UInt64,
        contextHistory: SessionContextHistory? = nil,
        isDueReviewItem: Bool = true
    ) -> ContextualExerciseItem {
        let chosenMode = selectAdaptiveReviewMode(
            for: word,
            slotIndex: slotIndex,
            hasAudio: hasAudio,
            contextHistory: contextHistory
        )

        var item: ContextualExerciseItem
        switch chosenMode {
        case .collocationChoice:
            if let collocationItem = CollocationEngine.makeCollocationExerciseItem(
                for: word,
                preferredDistractors: preferredEnglishDistractors,
                poolWords: poolWords,
                poolEnglishTerms: poolEnglishTerms,
                seed: seed,
                isDueReviewItem: isDueReviewItem
            ) {
                item = collocationItem
            } else {
                item = QuizEngine.makeRecallItem(
                    for: word,
                    quickCheck: false,
                    contextHistory: contextHistory,
                    purpose: .activeRecall
                )
            }

        case .passageContextChoice:
            if let passageInfo = HuyForumPDFWorkbookCatalog.primaryPassageBlank(for: word) {
                item = QuizEngine.makePassageContextItem(
                    for: word,
                    passageInfo: passageInfo,
                    poolEnglishTerms: poolEnglishTerms,
                    seed: seed,
                    isDueReviewItem: isDueReviewItem
                )
            } else {
                item = QuizEngine.makeRecallItem(
                    for: word,
                    quickCheck: false,
                    contextHistory: contextHistory,
                    purpose: .activeRecall
                )
            }

        case .errorCorrectionChoice:
            if let trap = HuyForumPDFWorkbookCatalog.contextualGuide(for: word)?.mistakeTrap {
                item = QuizEngine.makeErrorCorrectionItem(
                    for: word,
                    trap: trap,
                    seed: seed,
                    isDueReviewItem: isDueReviewItem
                )
            } else {
                item = QuizEngine.makeRecallItem(
                    for: word,
                    quickCheck: false,
                    contextHistory: contextHistory,
                    purpose: .activeRecall
                )
            }

        case .recallCloze:
            item = QuizEngine.makeRecallItem(
                for: word,
                quickCheck: false,
                contextHistory: contextHistory,
                purpose: .activeRecall
            )

        case .recallTyping, .quickRecall:
            item = QuizEngine.makeRecallItem(
                for: word,
                quickCheck: true,
                contextHistory: contextHistory,
                purpose: .activeRecall
            )

        case .listeningDictation, .listeningChooseMeaning, .listeningChooseWord, .listeningSentenceChooseWord:
            item = QuizEngine.makeListeningItem(
                for: word,
                variant: chosenMode,
                preferredEnglishDistractors: preferredEnglishDistractors,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglishTerms,
                seed: seed,
                contextHistory: contextHistory
            )

        default:
            item = QuizEngine.makeRecognitionItem(
                for: word,
                preferredEnglishDistractors: preferredEnglishDistractors,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglishTerms,
                seed: seed,
                preferReverseOrClozeVariant: (chosenMode == .recognitionReverseWord || chosenMode == .recognitionClozeChoice),
                contextHistory: contextHistory
            )
        }

        item.isDueReviewItem = isDueReviewItem
        return item
    }
}
