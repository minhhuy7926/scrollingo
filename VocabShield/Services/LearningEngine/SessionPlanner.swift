import Foundation

/// Điều phối lập lịch hàng đợi thống nhất cho Combined Session V2 & Smart Screen Time Quiz (§10 & §11).
public enum SessionPlanner {
    /// Mặc định Combined Session V2: 3 từ mới + tối đa 2 từ cũ đã đến hạn (§10).
    public static let defaultCombinedNewWordsCount = 3
    public static let defaultCombinedDueReviewCount = 2

    /// Kiểm tra xem người dùng đã chủ động chỉnh cấu hình "Số từ mới mỗi lượt" trong Cài đặt hay chưa.
    /// Nếu chưa từng đổi, Combined Session V2 giữ chuẩn mặc định 3 từ mới (§10).
    public static func configuredCombinedNewWordsCount(defaults: UserDefaults = .standard) -> Int {
        guard defaults.object(forKey: "newWordsPerSessionLimit") != nil else {
            return defaultCombinedNewWordsCount
        }
        let raw = defaults.integer(forKey: "newWordsPerSessionLimit")
        guard raw > 0 else { return defaultCombinedNewWordsCount }
        return min(
            SRSSchedulingConfig.default.allowedNewWordsRange.upperBound,
            max(SRSSchedulingConfig.default.allowedNewWordsRange.lowerBound, raw)
        )
    }

    /// Xây hàng đợi Combined Session V2 (§10):
    /// - Giai đoạn 1 (Micro-interleaved): Làm quen từ mới A -> Nhận diện/Nghe khóa nghĩa từ A -> Ôn từ cũ X -> Làm quen B -> Nhận diện/Nghe B -> Ôn cũ Y -> ...
    /// - Giai đoạn 2 (Active Recall cuối buổi): Kiểm tra tự nhớ toàn bộ từ mới bằng ngữ cảnh KHÁC câu ví dụ ở flashcard làm quen.
    /// - Giữ khoảng cách giáp ranh giữa câu cuối Phase 1 và câu đầu Phase 2 để không lộ đáp án ngay trước câu kiểm tra.
    public static func buildCombinedSessionQueue(
        newWords: [VocabularyWord],
        dueReviewWords: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        hasAudio: Bool = true,
        includeSpeaking: Bool = false,
        seed: UInt64? = nil
    ) -> (queue: [ContextualExerciseItem], checkpointStartIndex: Int?, contextHistory: SessionContextHistory) {
        let poolSource = allPoolWords.isEmpty ? (newWords + dueReviewWords) : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredContextTerms = QuizEngine.contextualPeerTerms(from: newWords + dueReviewWords + poolSource)
        let baseSeed = seed ?? 47
        let history = SessionContextHistory()

        // 1. Tạo câu ôn từ cũ thích ứng theo hồ sơ 5 kỹ năng, ưu tiên ngữ cảnh chưa lặp lại trong phiên
        var oldItems: [ContextualExerciseItem] = dueReviewWords.enumerated().map { idx, word in
            ExerciseSelector.makeAdaptiveReviewItem(
                for: word,
                slotIndex: idx,
                hasAudio: hasAudio,
                preferredEnglishDistractors: preferredContextTerms,
                poolWords: poolSource,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: baseSeed &+ UInt64(idx * 31 + 7),
                contextHistory: history,
                isDueReviewItem: true
            )
        }

        // 2. Giai đoạn 1: Thẻ Làm quen -> Nhận diện / Nghe -> Xen kẽ từ cũ
        var phase1Queue: [ContextualExerciseItem] = []
        for (idx, word) in newWords.enumerated() {
            if word.needsFamiliarization {
                let introItem = QuizEngine.makeFamiliarizationItem(for: word, contextHistory: history)
                phase1Queue.append(introItem)
            }

            var recognitionItem: ContextualExerciseItem
            if hasAudio && idx == 1 {
                recognitionItem = QuizEngine.makeListeningItem(
                    for: word,
                    variant: .listeningChooseMeaning,
                    preferredEnglishDistractors: preferredContextTerms,
                    poolMeanings: poolMeanings,
                    poolEnglishTerms: poolEnglish,
                    seed: baseSeed &+ UInt64(idx * 29 + 11),
                    contextHistory: history
                )
            } else {
                recognitionItem = QuizEngine.makeRecognitionItem(
                    for: word,
                    preferredEnglishDistractors: preferredContextTerms,
                    poolMeanings: poolMeanings,
                    poolEnglishTerms: poolEnglish,
                    seed: baseSeed &+ UInt64(idx * 23 + (idx % 2 == 0 ? 4 : 5)),
                    preferReverseOrClozeVariant: true,
                    contextHistory: history
                )
            }
            recognitionItem.isDueReviewItem = false
            phase1Queue.append(recognitionItem)

            if !oldItems.isEmpty {
                phase1Queue.append(oldItems.removeFirst())
            }
        }
        phase1Queue.append(contentsOf: oldItems)

        // 3. Giai đoạn 2: Active Recall cho các từ mới với câu ngữ cảnh KHÁC câu làm quen (hoặc recallTyping nếu hết câu)
        var phase2Recall: [ContextualExerciseItem] = newWords.map { word in
            var item = QuizEngine.makeRecallItem(
                for: word,
                quickCheck: false,
                contextHistory: history,
                purpose: .activeRecall
            )
            item.isDueReviewItem = false
            return item
        }

        // Tránh lộ đáp án ngay giáp ranh Phase 1 -> Phase 2 (câu cuối Phase 1 không cùng wordID với câu đầu Phase 2)
        if phase2Recall.count >= 2,
           let lastPhase1ID = phase1Queue.last?.wordID,
           phase2Recall[0].wordID == lastPhase1ID {
            let rotated = phase2Recall.removeFirst()
            phase2Recall.append(rotated)
        }

        let speakings: [ContextualExerciseItem] = includeSpeaking
            ? dueReviewWords.prefix(2).map { QuizEngine.makeSpeakingItem(for: $0, isDueReviewItem: true) }
            : []

        let checkpointIndex: Int? = (!phase1Queue.isEmpty && !phase2Recall.isEmpty) ? phase1Queue.count : nil
        return (phase1Queue + phase2Recall + speakings, checkpointIndex, history)
    }

    /// Xây hàng đợi Smart Screen Time Quiz (§11):
    /// - Tuyệt đối chỉ từ đã học (Familiar / Solid / Mastered); lọc bỏ New Word ở mọi tình huống.
    /// - Cấu trúc chuẩn 3 câu khi đủ từ: Câu 1 Recognition/Listening -> Câu 2 Active Recall -> Câu 3 Context Usage.
    /// - Tự co giãn an toàn khi chỉ có 1–2 từ đã học; né câu vừa xuất hiện ở phiên học chính.
    public static func buildSmartScreenTimeQuizQueue(
        for words: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        preferSilentShortMode: Bool = true,
        includeSpeaking: Bool = false,
        seed: UInt64? = nil
    ) -> [ContextualExerciseItem] {
        var seen = Set<UUID>()
        let learnedWords = words.filter { $0.memoryLevel != .newWord && seen.insert($0.id).inserted }
        guard !learnedWords.isEmpty else { return [] }

        let poolSource = allPoolWords.isEmpty ? learnedWords : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredContextTerms = QuizEngine.contextualPeerTerms(from: learnedWords + poolSource)
        let baseSeed = seed ?? 42
        let history = SessionContextHistory()

        let coreItems: [ContextualExerciseItem] = learnedWords.enumerated().map { idx, word in
            let role = idx % 3
            let profile = word.skillProfile
            var item: ContextualExerciseItem
            switch role {
            case 0:
                // Câu 1: Recognition (hoặc Listening nếu không ở chế độ im lặng); thích ứng dạng câu theo độ vững Recognition
                if !preferSilentShortMode {
                    item = QuizEngine.makeListeningItem(
                        for: word,
                        variant: .listeningChooseMeaning,
                        preferredEnglishDistractors: preferredContextTerms,
                        poolMeanings: poolMeanings,
                        poolEnglishTerms: poolEnglish,
                        seed: baseSeed &+ UInt64(idx * 29 + 3),
                        contextHistory: history
                    )
                } else {
                    let preferReverse = profile.recognition.isAssessed && (profile.recognition.score ?? 0) >= 80
                    item = QuizEngine.makeRecognitionItem(
                        for: word,
                        preferredEnglishDistractors: preferredContextTerms,
                        poolMeanings: poolMeanings,
                        poolEnglishTerms: poolEnglish,
                        seed: baseSeed &+ UInt64(idx * 29 + 5),
                        preferReverseOrClozeVariant: preferReverse,
                        contextHistory: history
                    )
                }
            case 1:
                // Câu 2: Active Recall (Tự nhớ gõ từ)
                item = QuizEngine.makeRecallItem(
                    for: word,
                    quickCheck: true,
                    contextHistory: history,
                    purpose: .shieldUnlock
                )
            default:
                // Câu 3: Context Usage (Điền từ vào ngữ cảnh mới hoặc chuyển Cloze chọn đáp án / tự gõ an toàn)
                item = QuizEngine.makeRecallItem(
                    for: word,
                    quickCheck: false,
                    contextHistory: history,
                    purpose: .shieldUnlock
                )
            }
            item.isDueReviewItem = true
            return item
        }

        guard includeSpeaking else { return coreItems }
        let speakingItems = learnedWords.prefix(2).map { QuizEngine.makeSpeakingItem(for: $0, isDueReviewItem: true) }
        return coreItems + speakingItems
    }
}
