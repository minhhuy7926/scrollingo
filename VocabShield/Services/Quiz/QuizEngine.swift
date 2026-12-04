import Foundation
import SwiftData

/// Các cấp độ gợi ý lũy tiến (4-tier progressive hints)
public enum HintLevel: Int, CaseIterable, Comparable, Sendable {
    case none    = 0
    case masked  = 1 // Ký tự ẩn: hiển thị chữ đầu, chữ cuối và độ dài
    case audio   = 2 // Nghe phát âm tiếng Anh
    case context = 3 // Ngữ cảnh: câu ví dụ ẩn từ
    case reveal  = 4 // Tiết lộ toàn bộ đáp án

    public static func < (lhs: HintLevel, rhs: HintLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var title: String {
        switch self {
        case .none:    return "Không có gợi ý"
        case .masked:  return "Gợi ý ký tự"
        case .audio:   return "Nghe phát âm"
        case .context: return "Câu ví dụ"
        case .reveal:  return "Xem đáp án"
        }
    }
}

/// Bộ đánh giá và tạo câu hỏi kiểm tra từ vựng
public struct QuizEngine: Sendable {

    public init() {}

    /// Chuẩn hóa chuỗi văn bản cho đánh giá cổ điển (loại dấu, lowercase, bỏ dấu câu ở hai đầu)
    public static func normalize(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let punctuationStripped = trimmed.trimmingCharacters(in: .punctuationCharacters)
        return punctuationStripped.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    /// Chuẩn hóa chuỗi cho bài nhập/điền theo ngữ cảnh:
    /// - Chuẩn hóa chữ hoa/thường và gộp khoảng trắng thừa liên tiếp thành 1 khoảng trắng.
    /// - Giữ nguyên giới từ, trật tự từ và dấu gạch nối nội bộ cụm từ để không nhận sai cấu trúc.
    public static func normalizeContextualAnswer(_ text: String) -> String {
        let trimmed = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet.punctuationCharacters)
            .lowercased()
        return trimmed
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .joined(separator: " ")
    }

    /// Đánh giá câu tự nhớ nhập/điền theo ngữ cảnh:
    /// - Phân biệt rõ `.correctFirstTry`, `.correctWithHint`, `.correctAfterReveal`, `.incorrect`.
    /// - Chuẩn hóa chữ hoa/thường & khoảng trắng nhưng giữ đúng giới từ, cấu trúc và danh sách đáp án tương đương đã kiểm tra.
    public static func evaluateContextualRecall(
        userAnswer: String,
        expectedAnswer: String,
        acceptedAnswers: [String] = [],
        hintLevel: HintLevel = .none,
        isAfterReveal: Bool = false
    ) -> ReviewResultType {
        AnswerEvaluator.evaluateContextualRecallDetailed(
            userAnswer: userAnswer,
            expectedAnswer: expectedAnswer,
            acceptedAnswers: acceptedAnswers,
            hintLevel: hintLevel,
            isAfterReveal: isAfterReveal
        ).resultType
    }

    /// Đánh giá câu trả lời của người dùng so với từ mục tiêu
    public static func evaluate(
        userAnswer: String,
        targetWord: String,
        hintLevel: HintLevel = .none
    ) -> ReviewResultType {
        let normUser = normalize(userAnswer)
        let normTarget = normalize(targetWord)

        guard !normUser.isEmpty else {
            return hintLevel == .reveal ? .revealed : .incorrect
        }

        let isMatch = (normUser == normTarget) ||
            (normUser.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "") ==
             normTarget.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: ""))

        if isMatch {
            if hintLevel == .none {
                return .correctFirstTry
            } else if hintLevel == .reveal {
                return .revealed
            } else {
                return .correctWithHint
            }
        } else {
            return .incorrect
        }
    }

    /// Tạo gợi ý ký tự ẩn (Masked text)
    /// Ví dụ: "apple" -> "a _ _ _ e", "cat" -> "c _ t", "go" -> "g _"
    public static func generateMaskedHint(for word: String) -> String {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 1 else { return trimmed }

        let characters = Array(trimmed)
        let length = characters.count

        if length == 2 {
            return "\(characters[0]) _"
        }

        var result: [String] = []
        for (index, char) in characters.enumerated() {
            if index == 0 || index == length - 1 {
                result.append(String(char))
            } else if char == " " || char == "-" {
                result.append(String(char))
            } else {
                result.append("_")
            }
        }

        return result.joined(separator: " ")
    }

    /// Tạo câu ví dụ ẩn từ mục tiêu (Cloze Sentence)
    public static func generateClozeSentence(sentence: String, targetWord: String) -> String {
        guard !sentence.isEmpty, !targetWord.isEmpty else { return sentence }

        // Thay thế không phân biệt hoa thường
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: targetWord) + "\\b"
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
            let range = NSRange(sentence.startIndex..., in: sentence)
            return regex.stringByReplacingMatches(in: sentence, options: [], range: range, withTemplate: "[ ______ ]")
        }

        return sentence
    }

    // MARK: - V15.0 Three-Stage Learning Engine (Multiple Choice, Writing, Speaking & Queue Scheduler)

    /// Một mục bài tập trong hàng đợi học 3 bước (mỗi từ cần hoàn thành đủ 3 stage: Multiple Choice, Writing, Speaking)
    public struct ThreeStageQueueItem: Identifiable, Equatable, Sendable {
        public let id: UUID
        public let wordID: UUID
        public let targetWord: String
        public let vietnameseMeaning: String
        public let ipa: String
        public let partOfSpeech: String
        public var exampleSentence: String
        public var exampleTranslation: String
        public let stage: LearningStageType
        public let multipleChoiceOptions: [String]
        public var attemptNumber: Int
        public var showVisualHint: Bool

        public init(
            id: UUID = UUID(),
            wordID: UUID,
            targetWord: String,
            vietnameseMeaning: String,
            ipa: String,
            partOfSpeech: String,
            exampleSentence: String,
            exampleTranslation: String,
            stage: LearningStageType,
            multipleChoiceOptions: [String] = [],
            attemptNumber: Int = 1,
            showVisualHint: Bool = false
        ) {
            self.id = id
            self.wordID = wordID
            self.targetWord = targetWord
            self.vietnameseMeaning = vietnameseMeaning
            self.ipa = ipa
            self.partOfSpeech = partOfSpeech
            self.exampleSentence = exampleSentence
            self.exampleTranslation = exampleTranslation
            self.stage = stage
            self.multipleChoiceOptions = multipleChoiceOptions
            self.attemptNumber = attemptNumber
            self.showVisualHint = showVisualHint
        }
    }

    /// Bộ sinh số ngẫu nhiên có seed phục vụ trộn hàng đợi deterministic (V19.0 §5.1, TC09)
    public struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
        private var state: UInt64

        public init(seed: UInt64) {
            self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
        }

        public mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    /// Tạo 4 phương án trắc nghiệm tiếng Việt cho Stage 1 (Multiple Choice — §5 Stage 1):
    /// - Luôn có đúng 1 đáp án chính xác (`word.vietnameseMeaning`).
    /// - 3 phương án nhiễu không trùng nghĩa với đáp án đúng và không trùng nhau.
    public static func generateMultipleChoiceOptions(
        for targetMeaning: String,
        poolMeanings: [String],
        seed: UInt64? = nil
    ) -> [String] {
        let fallbackDistractors = [
            "Nội thất", "Sức khỏe", "Công việc", "Du lịch",
            "Máy tính", "Bệnh viện", "Kiến trúc sư", "Chiến lược",
            "Thuật toán", "Cơ sở dữ liệu", "Bền vững", "Đàm phán"
        ]
        let normalizedTarget = normalize(targetMeaning)
        var candidates: [String] = []
        var seenNormalized: Set<String> = [normalizedTarget]

        let orderedPool: [String]
        if let seed {
            var rng = SeededRandomNumberGenerator(seed: seed)
            if poolMeanings.count > 60 {
                // Lấy mẫu ngẫu nhiên có seed khi pool lớn (5.000 từ ForumFlash) để giữ O(1) không làm treo UI
                var sampled: [String] = []
                let maxAttempts = min(80, poolMeanings.count)
                for _ in 0..<maxAttempts {
                    let idx = Int(rng.next() % UInt64(poolMeanings.count))
                    sampled.append(poolMeanings[idx])
                }
                orderedPool = sampled + fallbackDistractors
            } else {
                orderedPool = poolMeanings.shuffled(using: &rng) + fallbackDistractors
            }
        } else {
            if poolMeanings.count > 60 {
                var sampled: [String] = []
                for _ in 0..<40 {
                    if let randomItem = poolMeanings.randomElement() {
                        sampled.append(randomItem)
                    }
                }
                orderedPool = sampled + fallbackDistractors
            } else {
                orderedPool = poolMeanings.shuffled() + fallbackDistractors
            }
        }

        for item in orderedPool {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = normalize(trimmed)
            guard !trimmed.isEmpty, !seenNormalized.contains(norm) else { continue }
            seenNormalized.insert(norm)
            candidates.append(trimmed)
            if candidates.count == 3 { break }
        }

        var options = candidates + [targetMeaning.trimmingCharacters(in: .whitespacesAndNewlines)]
        if let seed {
            var rng = SeededRandomNumberGenerator(seed: seed ^ 0xA5A5A5A5A5A5A5A5)
            options.shuffle(using: &rng)
        } else {
            options.shuffle()
        }
        return options
    }

    /// Đánh giá câu trả lời Multiple Choice (§5 Stage 1)
    public static func evaluateMultipleChoice(selectedOption: String, correctMeaning: String) -> Bool {
        let normSelected = normalize(selectedOption)
        let normCorrect = normalize(correctMeaning)
        return !normSelected.isEmpty && normSelected == normCorrect
    }

    /// Đánh giá transcript nhận diện giọng nói cho Stage 3 (Speaking MVP — §5 Stage 3):
    /// - Hỗ trợ cả từ đơn lẫn cụm từ nhiều tiếng (VD: "artificial intelligence").
    /// - Kiểm tra xem transcript có chứa đúng chuỗi token liên tiếp của cụm từ mục tiêu hay không.
    /// - Không tuyên bố chấm IPA hay chấm điểm âm vị học bằng STT.
    public static func evaluateSpeakingTranscript(transcript: String, targetWord: String) -> Bool {
        let normTranscript = normalize(transcript)
        let normTarget = normalize(targetWord)
        guard !normTranscript.isEmpty, !normTarget.isEmpty else { return false }

        if normTranscript == normTarget {
            return true
        }

        let tokens = normTranscript
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let targetTokens = normTarget
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        guard !targetTokens.isEmpty else { return false }

        if targetTokens.count == 1 {
            if tokens.contains(targetTokens[0]) {
                return true
            }
        } else if tokens.count >= targetTokens.count {
            let maxStart = tokens.count - targetTokens.count
            for start in 0...maxStart {
                if Array(tokens[start..<(start + targetTokens.count)]) == targetTokens {
                    return true
                }
            }
        }

        // Trường hợp từ ghép (như hairdryer / hair dryer)
        let compactTranscript = tokens.joined()
        let compactTarget = targetTokens.joined()
        return compactTranscript == compactTarget
    }

    /// Xây dựng hàng đợi học 3 bước cho danh sách từ được chọn (V19.0 §5 & §10):
    /// - Với từ chưa đạt đủ 3 bước (`!hasCompletedAllThreeStages`), tạo bài tập cho từng stage còn thiếu.
    /// - Với từ đã đạt Familiar+ đến hạn ôn tập SRS (`hasCompletedAllThreeStages`), cá nhân hóa bài ôn (§10):
    ///   ưu tiên stage thường làm sai (ví dụ Writing nếu `writingFailCount >= mcFailCount`) + củng cố phản xạ.
    /// - Trộn xen kẽ Multiple Choice và Writing có kiểm soát bằng `seed` (deterministic khi truyền `seed` — TC09),
    ///   không xếp 2 câu của cùng một từ liền kề nhau nếu còn từ khác, và luôn đặt Speaking ở cuối buổi học (TC10).
    public static func buildThreeStageQueue(
        for words: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        includeSpeaking: Bool = true,
        seed: UInt64? = nil
    ) -> [ThreeStageQueueItem] {
        let poolMeanings = (allPoolWords.isEmpty ? words : allPoolWords).map(\.vietnameseMeaning)
        var stageBuckets: [LearningStageType: [ThreeStageQueueItem]] = [
            .multipleChoice: [],
            .writing: [],
            .speaking: []
        ]

        let effectiveSeed = seed ?? 19

        for (wordIndex, word) in words.enumerated() {
            let stagesForWord: [LearningStageType]
            if word.hasCompletedAllThreeStages {
                // §10: Cá nhân hóa hình thức ôn tập dựa trên điểm yếu trước đó
                let writeFails = word.writingFailCount ?? 0
                let mcFails = word.mcFailCount ?? 0
                var reviewStages: [LearningStageType] = writeFails > mcFails
                    ? [.writing, .multipleChoice]
                    : [.multipleChoice, .writing]
                if includeSpeaking {
                    reviewStages.append(.speaking)
                }
                stagesForWord = reviewStages
            } else {
                let remaining = word.remainingStages.filter { includeSpeaking || $0 != .speaking }
                stagesForWord = remaining.isEmpty ? [.multipleChoice, .writing] : remaining
            }

            for stage in stagesForWord {
                let itemSeed = effectiveSeed &+ UInt64(wordIndex * 31 + 7)
                let mcOptions = stage == .multipleChoice
                    ? generateMultipleChoiceOptions(
                        for: word.vietnameseMeaning,
                        poolMeanings: poolMeanings,
                        seed: itemSeed
                    )
                    : []
                let useVisualHint: Bool = {
                    guard word.hasActiveIllustration else { return false }
                    if word.repetitionLevel <= 2 {
                        return stage == .multipleChoice || stage == .writing
                    }
                    if word.repetitionLevel == 3 {
                        return stage == .multipleChoice && wordIndex.isMultiple(of: 2)
                    }
                    return false
                }()
                let item = ThreeStageQueueItem(
                    wordID: word.id,
                    targetWord: word.word,
                    vietnameseMeaning: word.vietnameseMeaning,
                    ipa: word.ipa,
                    partOfSpeech: word.partOfSpeech,
                    exampleSentence: word.exampleSentence,
                    exampleTranslation: word.exampleTranslation,
                    stage: stage,
                    multipleChoiceOptions: mcOptions,
                    attemptNumber: 1,
                    showVisualHint: useVisualHint
                )
                stageBuckets[stage, default: []].append(item)
            }
        }

        // V19.0 §5.1 (TC09 & TC10):
        // Trộn xen kẽ deterministic giữa Multiple Choice và Writing; Speaking luôn ở cuối buổi học.
        var mcItems = stageBuckets[.multipleChoice] ?? []
        var writingItems = stageBuckets[.writing] ?? []
        var speakingItems = stageBuckets[.speaking] ?? []

        var rng = SeededRandomNumberGenerator(seed: effectiveSeed)
        if seed != nil {
            mcItems.shuffle(using: &rng)
            writingItems.shuffle(using: &rng)
            speakingItems.shuffle(using: &rng)
        } else if writingItems.count > 1 {
            // Dịch vòng Writing 1 vị trí để Word1-MC đi cùng Word2-Writing thay vì cặp trùng liên tiếp
            let first = writingItems.removeFirst()
            writingItems.append(first)
        }

        var interleaved: [ThreeStageQueueItem] = []
        var mcIdx = 0
        var wIdx = 0
        var pickMCNext = !mcItems.isEmpty

        while mcIdx < mcItems.count || wIdx < writingItems.count {
            if pickMCNext {
                if mcIdx < mcItems.count {
                    // Tránh lặp cùng 1 wordID ngay sau item trước đó nếu còn lựa chọn khác trong mcItems
                    if let lastID = interleaved.last?.wordID,
                       mcItems[mcIdx].wordID == lastID,
                       let swapIdx = ((mcIdx + 1)..<mcItems.count).first(where: { mcItems[$0].wordID != lastID }) {
                        mcItems.swapAt(mcIdx, swapIdx)
                    }
                    interleaved.append(mcItems[mcIdx])
                    mcIdx += 1
                }
                pickMCNext = (wIdx >= writingItems.count) ? true : false
            } else {
                if wIdx < writingItems.count {
                    if let lastID = interleaved.last?.wordID,
                       writingItems[wIdx].wordID == lastID,
                       let swapIdx = ((wIdx + 1)..<writingItems.count).first(where: { writingItems[$0].wordID != lastID }) {
                        writingItems.swapAt(wIdx, swapIdx)
                    }
                    interleaved.append(writingItems[wIdx])
                    wIdx += 1
                }
                pickMCNext = (mcIdx < mcItems.count)
            }
        }

        // Hậu kiểm lần cuối: nếu vẫn còn 2 item liên tiếp cùng wordID, hoán đổi với vị trí khác xa nhất hợp lệ
        if interleaved.count > 2 {
            for idx in 1..<interleaved.count {
                if interleaved[idx].wordID == interleaved[idx - 1].wordID,
                   let swapIdx = ((idx + 1)..<interleaved.count).first(where: {
                       interleaved[$0].wordID != interleaved[idx - 1].wordID
                   }) {
                    interleaved.swapAt(idx, swapIdx)
                }
            }
        }

        return interleaved + speakingItems
    }

    /// Khi người dùng trả lời SAI một stage (§6):
    /// - Chỉ stage bị sai được đưa lại vào hàng đợi luyện lại với `attemptNumber + 1`.
    /// - Không xóa thành tích của các stage khác đã Passed.
    /// - Không đưa lại ngay lập tức ở câu kế tiếp nếu trong hàng đợi còn câu của từ khác (chèn cách ít nhất 2 vị trí hoặc cuối hàng đợi).
    public static func reinsertFailedStageItem(
        _ failedItem: ThreeStageQueueItem,
        into queue: inout [ThreeStageQueueItem],
        currentIndex: Int,
        poolMeanings: [String]
    ) {
        let refreshedOptions = failedItem.stage == .multipleChoice
            ? generateMultipleChoiceOptions(for: failedItem.vietnameseMeaning, poolMeanings: poolMeanings)
            : failedItem.multipleChoiceOptions

        let retryItem = ThreeStageQueueItem(
            wordID: failedItem.wordID,
            targetWord: failedItem.targetWord,
            vietnameseMeaning: failedItem.vietnameseMeaning,
            ipa: failedItem.ipa,
            partOfSpeech: failedItem.partOfSpeech,
            exampleSentence: failedItem.exampleSentence,
            exampleTranslation: failedItem.exampleTranslation,
            stage: failedItem.stage,
            multipleChoiceOptions: refreshedOptions,
            attemptNumber: failedItem.attemptNumber + 1,
            showVisualHint: failedItem.showVisualHint
        )

        let remainingCount = queue.count - (currentIndex + 1)
        if remainingCount <= 0 {
            queue.append(retryItem)
        } else {
            // Chèn sau ít nhất 2 câu khác (hoặc cuối hàng đợi) để tránh hiện lại ngay lập tức (§6)
            let targetInsertIndex = min(queue.count, currentIndex + 3)
            queue.insert(retryItem, at: targetInsertIndex)
        }
    }

    /// Lọc danh sách từ cho buổi học hằng ngày từ các Collection đang được bật:
    /// - Áp dụng cùng bộ xếp ưu tiên CEFR `A1 -> A2 -> B1 -> B2 -> C1 -> C2` + luân phiên Collection.
    /// - `dueToReview` chỉ lấy từ đã học (`memoryLevel != .newWord`), ưu tiên đến hạn lâu hơn -> lịch sử sai/gợi ý -> luân phiên Collection.
    /// - `newToLearn` lấy từ chưa đạt `Familiar` theo `A1 -> C2` và luân phiên giữa các Collection đang bật.
    public static func selectWordsForDailySession(
        allWords: [VocabularyWord],
        maxReviewCount: Int = 12,
        maxNewCount: Int = 5,
        now: Date = Date()
    ) -> (dueToReview: [VocabularyWord], newToLearn: [VocabularyWord], combined: [VocabularyWord]) {
        // Loại trùng theo ID ổn định và chỉ giữ từ thuộc Collection đang bật (hoặc từ tự do không gắn Collection)
        var seenIDs = Set<UUID>()
        var eligible: [VocabularyWord] = []
        var activeCollectionByID: [UUID: VocabularyTopic] = [:]
        var standaloneWords: [VocabularyWord] = []

        for word in allWords where word.isEligibleForActiveStudy {
            if seenIDs.insert(word.id).inserted {
                eligible.append(word)
                let enabledTopics = word.topics.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
                if enabledTopics.isEmpty {
                    standaloneWords.append(word)
                } else {
                    for topic in enabledTopics {
                        activeCollectionByID[topic.id] = topic
                    }
                }
            }
        }

        let orderedCollections = VocabularyRecommendationEngine.canonicalCollections(Array(activeCollectionByID.values))
        let reviewPick = VocabularyRecommendationEngine.selectReviewAndQuizWordsFromLoadedPool(
            learnedWords: eligible.filter { $0.memoryLevel != .newWord },
            activeCollections: orderedCollections,
            count: maxReviewCount,
            now: now,
            includeSupplementaryIfNeeded: false
        )
        let newPick = VocabularyRecommendationEngine.selectNewWordsFromLoadedPool(
            candidateNewWords: eligible.filter { $0.memoryLevel == .newWord },
            activeCollections: orderedCollections,
            standaloneWords: standaloneWords.filter { $0.memoryLevel == .newWord },
            count: maxNewCount
        )

        var seenCombined = Set<UUID>()
        var combined: [VocabularyWord] = []
        for word in newPick.words + reviewPick.words where seenCombined.insert(word.id).inserted {
            combined.append(word)
        }
        return (reviewPick.words, newPick.words, combined)
    }

    /// Chia bộ từ lớn (VD: 200 từ ForumFlash) thành phiên học nhỏ 3–5 từ (hoặc theo `maxSessionSize`)
    /// ưu tiên CEFR A1 → C2, các từ chưa đạt Familiar trước để học trong Collection đang mở.
    public static func selectWordsForCollectionSession(
        collectionWords: [VocabularyWord],
        maxSessionSize: Int = 5,
        now: Date = Date()
    ) -> [VocabularyWord] {
        guard maxSessionSize > 0, !collectionWords.isEmpty else { return [] }

        var seenIDs = Set<UUID>()
        var uniqueWords: [VocabularyWord] = []
        for w in collectionWords where seenIDs.insert(w.id).inserted {
            uniqueWords.append(w)
        }

        let newPick = VocabularyRecommendationEngine.selectNewWordsFromFlatPool(
            uniqueWords,
            count: maxSessionSize
        )
        if !newPick.isEmpty {
            return newPick
        }
        // Nếu cả bộ đều đã đạt Familiar+, chuyển sang chọn ôn theo cùng quy tắc A1 -> C2
        return VocabularyRecommendationEngine.selectReviewFromFlatPool(
            uniqueWords,
            count: maxSessionSize,
            now: now
        ).words
    }

    /// Chọn tối đa `count` từ phục vụ Shield Unlock Quiz & Ôn tập:
    /// - CHỈ lấy từ đã học (`Familiar`, `Solid`, `Mastered` — tức `word.memoryLevel != .newWord`).
    /// - Tuyệt đối KHÔNG lấy `New Word` (kể cả khi kho đã học có ít hơn `count` từ hoặc rỗng).
    /// - Chỉ lấy trong Collection đang bật (hoặc từ tự do không thuộc Collection nào).
    /// - Thứ tự ưu tiên: Nhóm đến hạn (`A1 -> C2`, quá hạn lâu hơn, lịch sử sai/gợi ý, luân phiên Collection, ID ổn định),
    ///   sau đó mới bổ sung từ đã học chưa đến hạn (`A1 -> C2`, lâu chưa gặp hơn, luân phiên Collection).
    public static func selectWordsForShieldUnlock(
        from allWords: [VocabularyWord],
        count: Int = 3,
        now: Date = Date()
    ) -> [VocabularyWord] {
        guard count > 0, !allWords.isEmpty else { return [] }

        var seenWordIDs = Set<UUID>()
        var eligibleLearned: [VocabularyWord] = []
        var activeCollectionsByID: [UUID: VocabularyTopic] = [:]

        for word in allWords where word.isEligibleForActiveStudy && word.memoryLevel != .newWord {
            guard seenWordIDs.insert(word.id).inserted else { continue }
            eligibleLearned.append(word)
            for topic in word.topics where topic.isAddedToLibrary && topic.isEnabledForStudy {
                activeCollectionsByID[topic.id] = topic
            }
        }

        let orderedCollections = VocabularyRecommendationEngine.canonicalCollections(Array(activeCollectionsByID.values))
        return VocabularyRecommendationEngine.selectReviewAndQuizWordsFromLoadedPool(
            learnedWords: eligibleLearned,
            activeCollections: orderedCollections,
            count: count,
            now: now,
            includeSupplementaryIfNeeded: true
        ).words
    }

    // MARK: - V25.0 & V30.0 Targeted SwiftData Fetches (No Root 5,000-Word @Query)

    /// Khóa lưu cấp độ CEFR ưu tiên của người dùng (rỗng / nil = tự động A1 -> C2).
    public static let preferredCEFRLevelStorageKey = "preferredStudyCEFRLevel"

    /// Cấp độ CEFR người dùng chủ động chọn ở Trang chủ (`nil` = tự động A1 -> C2).
    public static func configuredPreferredCEFRLevel(defaults: UserDefaults = .standard) -> CEFRLevel? {
        CEFRLevel.parseStrict(defaults.string(forKey: preferredCEFRLevelStorageKey))
    }

    /// Số từ mới mỗi lượt trong phạm vi cấu hình 3–5 từ (mặc định 5).
    public static func configuredNewWordsPerSessionLimit(defaults: UserDefaults = .standard) -> Int {
        let configured = defaults.integer(forKey: "newWordsPerSessionLimit")
        if configured == 0 {
            return SRSSchedulingConfig.default.defaultNewWordsPerSession
        }
        return min(
            SRSSchedulingConfig.default.allowedNewWordsRange.upperBound,
            max(SRSSchedulingConfig.default.allowedNewWordsRange.lowerBound, configured)
        )
    }

    /// Truy vấn có giới hạn phục vụ Shield Unlock Quiz & Ôn tập từ SwiftData:
    /// - CHỈ lấy từ đã học (`Familiar`, `Solid`, `Mastered`) trong các Collection đang bật (hoặc từ tự do).
    /// - Tuyệt đối KHÔNG lấy `New Word`; nếu chưa đủ `count`, trả ít hơn hoặc mảng rỗng để UI xử lý an toàn.
    @MainActor
    public static func fetchWordsForShieldUnlock(
        context: ModelContext,
        count: Int = 3,
        now: Date = Date()
    ) -> [VocabularyWord] {
        fetchWordsForReviewSession(context: context, scopeCollection: nil, count: count, now: now).words
    }

    /// Truy vấn dùng chung cho cả Ôn tập trong app và Quiz sau giải trí.
    @MainActor
    public static func fetchWordsForReviewSession(
        context: ModelContext,
        scopeCollection: VocabularyTopic? = nil,
        count: Int = 5,
        now: Date = Date()
    ) -> (words: [VocabularyWord], dueCount: Int, supplementaryCount: Int, audit: CEFRDataAuditReport) {
        guard count > 0 else { return ([], 0, 0, .empty) }

        if let scopeCollection {
            let scoped = VocabularyRecommendationEngine.selectReviewFromFlatPool(
                scopeCollection.words,
                count: count,
                now: now
            )
            return (scoped.words, scoped.dueCount, scoped.supplementaryCount, scoped.audit)
        }

        let familiarRaw = WordMemoryLevel.familiar.rawValue
        let solidRaw = WordMemoryLevel.solid.rawValue
        let masteredRaw = WordMemoryLevel.mastered.rawValue

        let descriptors: [FetchDescriptor<VocabularyWord>] = [
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> {
                $0.learningStatusRaw == "reviewing" || $0.learningStatusRaw == "mastered"
            }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> {
                $0.repetitionLevel >= 3
            }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> {
                $0.memoryLevelRaw == familiarRaw || $0.memoryLevelRaw == solidRaw || $0.memoryLevelRaw == masteredRaw
            })
        ]

        var seenWordIDs = Set<UUID>()
        var eligibleLearned: [VocabularyWord] = []
        for desc in descriptors {
            let batch = (try? context.fetch(desc)) ?? []
            for word in batch where word.memoryLevel != .newWord && word.isEligibleForActiveStudy {
                if seenWordIDs.insert(word.id).inserted {
                    eligibleLearned.append(word)
                }
            }
        }

        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let activeTopics = VocabularyRecommendationEngine.canonicalCollections(
            allTopics.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
        )

        return VocabularyRecommendationEngine.selectReviewAndQuizWordsFromLoadedPool(
            learnedWords: eligibleLearned,
            activeCollections: activeTopics,
            count: count,
            now: now
        )
    }

    /// Truy vấn nghiêm ngặt cho Shortcut / Action "Ôn nhanh 3 từ đến hạn":
    /// CHỈ trả về các từ ĐÃ HỌC đang thực sự đến hạn (`isDue`), KHÔNG BAO GIỜ chèn `New Word` hay tự cộng SRS.
    @MainActor
    public static func fetchDueWordsOnlyForShortcut(
        context: ModelContext,
        count: Int = 3,
        now: Date = Date()
    ) -> [VocabularyWord] {
        guard count > 0 else { return [] }
        let familiarRaw = WordMemoryLevel.familiar.rawValue
        let solidRaw = WordMemoryLevel.solid.rawValue
        let masteredRaw = WordMemoryLevel.mastered.rawValue

        let descriptors: [FetchDescriptor<VocabularyWord>] = [
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> {
                $0.learningStatusRaw == "reviewing" || $0.learningStatusRaw == "mastered"
            }),
            FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> {
                $0.memoryLevelRaw == familiarRaw || $0.memoryLevelRaw == solidRaw || $0.memoryLevelRaw == masteredRaw
            })
        ]

        var seenIDs = Set<UUID>()
        var dueWords: [VocabularyWord] = []
        for desc in descriptors {
            let batch = (try? context.fetch(desc)) ?? []
            for word in batch where word.memoryLevel != .newWord && word.isEligibleForActiveStudy && (word.nextReviewAt <= now || word.needsExtraReview == true) {
                if seenIDs.insert(word.id).inserted {
                    dueWords.append(word)
                }
            }
        }

        let sorted = dueWords.sorted { lhs, rhs in
            let lExtra = lhs.needsExtraReview ?? false
            let rExtra = rhs.needsExtraReview ?? false
            if lExtra != rExtra {
                return lExtra && !rExtra
            }
            if lhs.nextReviewAt != rhs.nextReviewAt {
                return lhs.nextReviewAt < rhs.nextReviewAt
            }
            return lhs.word.localizedCaseInsensitiveCompare(rhs.word) == .orderedAscending
        }
        return Array(sorted.prefix(count))
    }

    /// Truy vấn có giới hạn cho lượt Học từ mới (`A1 -> C2`, luân phiên Collection đang bật hoặc giới hạn trong 1 Collection / 1 cấp CEFR).
    @MainActor
    public static func fetchWordsForNewLearningSession(
        context: ModelContext,
        scopeCollection: VocabularyTopic? = nil,
        preferredCEFRLevel: CEFRLevel? = nil,
        count: Int? = nil,
        now: Date = Date()
    ) -> (words: [VocabularyWord], audit: CEFRDataAuditReport) {
        let effectiveCount = max(1, count ?? configuredNewWordsPerSessionLimit())

        if let scopeCollection {
            return VocabularyRecommendationEngine.selectNewWordsInCollection(
                scopeCollection,
                count: effectiveCount,
                now: now
            )
        }

        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let activeTopics = VocabularyRecommendationEngine.canonicalCollections(
            allTopics.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
        )

        // Ưu tiên truy vấn nhanh các từ có CEFR trước để tránh fault 5.000 từ ForumFlash nếu tầng A1..C2 đã đủ `effectiveCount`.
        let cefrDescriptor = FetchDescriptor<VocabularyWord>(predicate: #Predicate<VocabularyWord> { $0.cefrLevel != nil })
        let cefrWords = ((try? context.fetch(cefrDescriptor)) ?? []).filter {
            $0.memoryLevel == .newWord && $0.isEligibleForActiveStudy
        }

        if let targetCEFR = preferredCEFRLevel {
            var matchedByID: Set<UUID> = []
            var matchingCEFR: [VocabularyWord] = []
            for word in cefrWords where word.parsedCEFRLevel == targetCEFR {
                if matchedByID.insert(word.id).inserted {
                    matchingCEFR.append(word)
                }
            }
            if matchingCEFR.count < effectiveCount {
                for topic in activeTopics {
                    var topicAdded = 0
                    for word in topic.words where word.memoryLevel == .newWord
                        && CEFRLevelClassifier.effectiveCEFRLevel(for: word) == targetCEFR {
                        if matchedByID.insert(word.id).inserted {
                            matchingCEFR.append(word)
                            topicAdded += 1
                            if topicAdded >= effectiveCount { break }
                        }
                    }
                }
            }
            if !matchingCEFR.isEmpty {
                let standaloneMatching = matchingCEFR.filter { $0.topics.isEmpty }
                let focusedPick = VocabularyRecommendationEngine.selectNewWordsFromLoadedPool(
                    candidateNewWords: matchingCEFR,
                    activeCollections: activeTopics,
                    standaloneWords: standaloneMatching,
                    count: effectiveCount
                )
                if !focusedPick.words.isEmpty {
                    return focusedPick
                }
            }
        }

        let standaloneCEFR = cefrWords.filter { $0.topics.isEmpty }
        let rankedFirstPass = VocabularyRecommendationEngine.selectNewWordsFromLoadedPool(
            candidateNewWords: cefrWords,
            activeCollections: activeTopics,
            standaloneWords: standaloneCEFR,
            count: effectiveCount
        )

        if rankedFirstPass.words.count >= effectiveCount {
            return rankedFirstPass
        }

        // Nếu A1..C2 chưa đủ lượt, lấy thêm từ chưa xếp level trong các Collection đang bật (và từ tự do).
        var seenIDs = Set(cefrWords.map(\.id))
        var combinedPool = cefrWords
        for topic in activeTopics {
            for word in topic.words where word.memoryLevel == .newWord {
                if seenIDs.insert(word.id).inserted {
                    combinedPool.append(word)
                }
            }
        }
        if combinedPool.isEmpty {
            var standaloneDesc = FetchDescriptor<VocabularyWord>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
            standaloneDesc.fetchLimit = max(effectiveCount * 4, 24)
            let rows = (try? context.fetch(standaloneDesc)) ?? []
            for word in rows where word.memoryLevel == .newWord && word.topics.isEmpty {
                if seenIDs.insert(word.id).inserted {
                    combinedPool.append(word)
                }
            }
        }
        let standaloneAll = combinedPool.filter { $0.topics.isEmpty }
        return VocabularyRecommendationEngine.selectNewWordsFromLoadedPool(
            candidateNewWords: combinedPool,
            activeCollections: activeTopics,
            standaloneWords: standaloneAll,
            count: effectiveCount
        )
    }

    /// Truy vấn có giới hạn cho phiên học/ôn từ Trang chủ.
    @MainActor
    public static func fetchWordsForDailySession(
        context: ModelContext,
        maxReviewCount: Int = 12,
        maxNewCount: Int? = nil,
        now: Date = Date()
    ) -> (dueToReview: [VocabularyWord], newToLearn: [VocabularyWord], combined: [VocabularyWord]) {
        let effectiveNewLimit = maxNewCount ?? configuredNewWordsPerSessionLimit()
        let reviewPick = fetchWordsForReviewSession(context: context, scopeCollection: nil, count: maxReviewCount, now: now)
        let newPick = fetchWordsForNewLearningSession(context: context, scopeCollection: nil, count: effectiveNewLimit, now: now)

        var seenIDs = Set<UUID>()
        var combined: [VocabularyWord] = []
        for word in newPick.words + reviewPick.words where seenIDs.insert(word.id).inserted {
            combined.append(word)
        }
        return (reviewPick.words, newPick.words, combined)
    }

    /// Lấy nhanh một mẫu nhỏ từ vựng làm phương án nhiễu cho Multiple Choice mà không load toàn bộ 5.000 từ vào RAM.
    @MainActor
    public static func fetchDistractorPoolWords(
        context: ModelContext,
        limit: Int = 60
    ) -> [VocabularyWord] {
        var descriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        descriptor.fetchLimit = max(12, limit)
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Lấy lại các `VocabularyWord` khớp danh sách ID đã lưu của một phiên học dở (tránh đổi câu giữa chừng).
    @MainActor
    public static func fetchWordsByIDs(_ ids: [UUID], context: ModelContext) -> [VocabularyWord] {
        guard !ids.isEmpty else { return [] }
        var resolved: [UUID: VocabularyWord] = [:]
        for id in ids {
            var desc = FetchDescriptor<VocabularyWord>(predicate: #Predicate { $0.id == id })
            desc.fetchLimit = 1
            if let word = try? context.fetch(desc).first {
                resolved[id] = word
            }
        }
        return ids.compactMap { resolved[$0] }
    }
}

// MARK: - V30.0 CEFR A1-C2 Priority Recommendation Engine, Contextual Queue & Session Resume

public struct CEFRLevelAnomaly: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let wordText: String
    public let rawValue: String?

    public init(wordID: UUID, wordText: String, rawValue: String?) {
        self.id = wordID
        self.wordText = wordText
        self.rawValue = rawValue
    }
}

public struct CEFRDataAuditReport: Sendable, Equatable {
    public var missingLevelCount: Int
    public var unrecognizedLevelCount: Int
    public var countByLevel: [CEFRLevel: Int]
    public var sampleAnomalies: [CEFRLevelAnomaly]

    public init(
        missingLevelCount: Int = 0,
        unrecognizedLevelCount: Int = 0,
        countByLevel: [CEFRLevel: Int] = [:],
        sampleAnomalies: [CEFRLevelAnomaly] = []
    ) {
        self.missingLevelCount = missingLevelCount
        self.unrecognizedLevelCount = unrecognizedLevelCount
        self.countByLevel = countByLevel
        self.sampleAnomalies = sampleAnomalies
    }

    public static let empty = CEFRDataAuditReport()
}

/// Bộ xếp ưu tiên tập trung dùng chung cho Học từ mới, Ôn tập trong app và Quiz sau giải trí.
public enum VocabularyRecommendationEngine {

    public static func canonicalCollections(_ collections: [VocabularyTopic]) -> [VocabularyTopic] {
        collections.sorted { lhs, rhs in
            if lhs.effectiveSortOrder != rhs.effectiveSortOrder {
                return lhs.effectiveSortOrder < rhs.effectiveSortOrder
            }
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt < rhs.createdAt
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    /// Kiểm tra phân bố CEFR và ghi nhận từ thiếu hoặc có giá trị level lạ (tuyệt đối không tự gán level).
    public static func auditCEFRLevels(words: [VocabularyWord], sampleLimit: Int = 20) -> CEFRDataAuditReport {
        var seen = Set<UUID>()
        var missing = 0
        var unrecognized = 0
        var counts: [CEFRLevel: Int] = [:]
        var samples: [CEFRLevelAnomaly] = []

        for word in words where seen.insert(word.id).inserted {
            if let level = word.parsedCEFRLevel {
                counts[level, default: 0] += 1
            } else {
                let rawTrimmed = word.cefrLevel?.trimmingCharacters(in: .whitespacesAndNewlines)
                if let rawTrimmed, !rawTrimmed.isEmpty {
                    unrecognized += 1
                } else {
                    missing += 1
                }
                if samples.count < sampleLimit {
                    samples.append(CEFRLevelAnomaly(wordID: word.id, wordText: word.word, rawValue: word.cefrLevel))
                }
            }
        }
        return CEFRDataAuditReport(
            missingLevelCount: missing,
            unrecognizedLevelCount: unrecognized,
            countByLevel: counts,
            sampleAnomalies: samples
        )
    }

    /// Chọn từ mới chưa đạt Familiar từ các Collection đang bật:
    /// - Thứ tự level: A1 -> A2 -> B1 -> B2 -> C1 -> C2 (bỏ qua level trống, nhóm thiếu/lạ xếp sau C2 mà không tự gán level).
    /// - Trong cùng level, luân phiên (round-robin) giữa các Collection còn từ để bộ ít từ vẫn có lượt xuất hiện.
    /// - Không trùng cùng `word.id` khi từ nằm ở nhiều Collection; không gộp 2 từ khác nghĩa dù trùng chữ.
    public static func selectNewWordsToLearn(
        from collections: [VocabularyTopic],
        standaloneWords: [VocabularyWord] = [],
        count: Int = SRSSchedulingConfig.default.defaultNewWordsPerSession,
        now: Date = Date()
    ) -> (words: [VocabularyWord], audit: CEFRDataAuditReport) {
        let _ = now
        let enabledCollections = canonicalCollections(
            collections.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
        )
        var seenAudit = Set<UUID>()
        var allCandidates: [VocabularyWord] = []
        for col in enabledCollections {
            for word in col.words where word.memoryLevel == .newWord && seenAudit.insert(word.id).inserted {
                allCandidates.append(word)
            }
        }
        for word in standaloneWords where word.memoryLevel == .newWord && word.topics.isEmpty && seenAudit.insert(word.id).inserted {
            allCandidates.append(word)
        }
        return selectNewWordsFromLoadedPool(
            candidateNewWords: allCandidates,
            activeCollections: enabledCollections,
            standaloneWords: standaloneWords.filter { $0.topics.isEmpty && $0.memoryLevel == .newWord },
            count: count
        )
    }

    /// Giới hạn nguồn từ học mới trong đúng 1 Collection cụ thể (khi người dùng chủ động mở một bộ để học).
    public static func selectNewWordsInCollection(
        _ collection: VocabularyTopic,
        count: Int = SRSSchedulingConfig.default.defaultNewWordsPerSession,
        now: Date = Date()
    ) -> (words: [VocabularyWord], audit: CEFRDataAuditReport) {
        let _ = now
        let candidates = collection.words.filter { $0.memoryLevel == .newWord }
        return selectNewWordsFromLoadedPool(
            candidateNewWords: candidates,
            activeCollections: [collection],
            standaloneWords: [],
            count: count
        )
    }

    public static func selectNewWordsFromFlatPool(
        _ words: [VocabularyWord],
        count: Int = SRSSchedulingConfig.default.defaultNewWordsPerSession
    ) -> [VocabularyWord] {
        let uniqueNew = deduplicated(words.filter { $0.memoryLevel == .newWord })
        return selectNewWordsFromLoadedPool(
            candidateNewWords: uniqueNew,
            activeCollections: [],
            standaloneWords: uniqueNew,
            count: count
        ).words
    }

    public static func selectNewWordsFromLoadedPool(
        candidateNewWords: [VocabularyWord],
        activeCollections: [VocabularyTopic],
        standaloneWords: [VocabularyWord],
        count: Int
    ) -> (words: [VocabularyWord], audit: CEFRDataAuditReport) {
        let uniqueCandidates = deduplicated(candidateNewWords.filter { $0.memoryLevel == .newWord })
        let audit = auditCEFRLevels(words: uniqueCandidates)
        guard count > 0, !uniqueCandidates.isEmpty else { return ([], audit) }

        let orderedCollections = canonicalCollections(activeCollections)
        let activeIDSet = Set(orderedCollections.map(\.id))

        let levelTiers: [CEFRLevel?] = CEFRLevel.allCases.map { Optional($0) } + [nil]
        var pickedIDs = Set<UUID>()
        var selected: [VocabularyWord] = []

        for tier in levelTiers {
            guard selected.count < count else { break }
            let tierWords = uniqueCandidates.filter { !pickedIDs.contains($0.id) && $0.parsedCEFRLevel == tier }
            guard !tierWords.isEmpty else { continue }

            // Xây hàng đợi từng Collection trong level này từ `tierWords` (không fault `col.words` dư thừa khi lọc fast-path)
            var bucketByCollectionID: [UUID: [VocabularyWord]] = [:]
            var standaloneBucket: [VocabularyWord] = []
            for word in tierWords {
                var matchedAnyActive = false
                for topic in word.topics where activeIDSet.contains(topic.id) {
                    bucketByCollectionID[topic.id, default: []].append(word)
                    matchedAnyActive = true
                }
                if !matchedAnyActive && (word.topics.isEmpty || orderedCollections.isEmpty) {
                    standaloneBucket.append(word)
                }
            }

            var buckets: [[VocabularyWord]] = orderedCollections.compactMap { col in
                guard let list = bucketByCollectionID[col.id], !list.isEmpty else { return nil }
                return sortNewCandidates(list)
            }
            if !standaloneBucket.isEmpty {
                buckets.append(sortNewCandidates(standaloneBucket))
            }

            guard !buckets.isEmpty else { continue }
            var cursors = [Int](repeating: 0, count: buckets.count)
            while selected.count < count {
                var madeProgress = false
                for idx in buckets.indices {
                    while cursors[idx] < buckets[idx].count, pickedIDs.contains(buckets[idx][cursors[idx]].id) {
                        cursors[idx] += 1
                    }
                    if cursors[idx] < buckets[idx].count {
                        let chosen = buckets[idx][cursors[idx]]
                        cursors[idx] += 1
                        if pickedIDs.insert(chosen.id).inserted {
                            selected.append(chosen)
                            madeProgress = true
                            if selected.count == count { break }
                        }
                    }
                }
                if !madeProgress { break }
            }
        }

        return (selected, audit)
    }

    /// Chọn danh sách từ đã học (`Familiar` / `Solid` / `Mastered`) cho cả Ôn tập trong app và Quiz sau giải trí:
    /// - TUYỆT ĐỐI loại trừ `New Word`.
    /// - Nhóm chính (`due`: `nextReviewAt <= now`): `A1 -> C2` -> quá hạn lâu hơn -> có lịch sử sai/gợi ý -> luân phiên Collection -> ID ổn định.
    /// - Nhóm bổ sung (`notDue`: `nextReviewAt > now`), chỉ xét khi nhóm chính chưa đủ `count`: `A1 -> C2` -> lâu chưa gặp nhất -> luân phiên Collection -> ID ổn định.
    public static func selectReviewAndQuizWords(
        from collections: [VocabularyTopic],
        standaloneWords: [VocabularyWord] = [],
        count: Int = 5,
        now: Date = Date(),
        includeSupplementaryIfNeeded: Bool = true
    ) -> (words: [VocabularyWord], dueCount: Int, supplementaryCount: Int, audit: CEFRDataAuditReport) {
        let enabledCollections = canonicalCollections(
            collections.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
        )
        var seen = Set<UUID>()
        var learnedPool: [VocabularyWord] = []
        for col in enabledCollections {
            for word in col.words where word.memoryLevel != .newWord && seen.insert(word.id).inserted {
                learnedPool.append(word)
            }
        }
        for word in standaloneWords where word.memoryLevel != .newWord && word.topics.isEmpty && seen.insert(word.id).inserted {
            learnedPool.append(word)
        }
        return selectReviewAndQuizWordsFromLoadedPool(
            learnedWords: learnedPool,
            activeCollections: enabledCollections,
            count: count,
            now: now,
            includeSupplementaryIfNeeded: includeSupplementaryIfNeeded
        )
    }

    public static func selectReviewFromFlatPool(
        _ words: [VocabularyWord],
        count: Int = 5,
        now: Date = Date(),
        includeSupplementaryIfNeeded: Bool = true
    ) -> (words: [VocabularyWord], dueCount: Int, supplementaryCount: Int, audit: CEFRDataAuditReport) {
        let uniqueLearned = deduplicated(words.filter { $0.memoryLevel != .newWord })
        return selectReviewAndQuizWordsFromLoadedPool(
            learnedWords: uniqueLearned,
            activeCollections: [],
            count: count,
            now: now,
            includeSupplementaryIfNeeded: includeSupplementaryIfNeeded
        )
    }

    public static func selectReviewAndQuizWordsFromLoadedPool(
        learnedWords: [VocabularyWord],
        activeCollections: [VocabularyTopic],
        count: Int,
        now: Date = Date(),
        includeSupplementaryIfNeeded: Bool = true
    ) -> (words: [VocabularyWord], dueCount: Int, supplementaryCount: Int, audit: CEFRDataAuditReport) {
        WordSelector.selectDueAndReviewWords(
            learnedWords: learnedWords,
            activeCollections: activeCollections,
            count: count,
            now: now,
            includeSupplementaryIfNeeded: includeSupplementaryIfNeeded
        )
    }

    private static func deduplicated(_ words: [VocabularyWord]) -> [VocabularyWord] {
        var seen = Set<UUID>()
        var result: [VocabularyWord] = []
        result.reserveCapacity(words.count)
        for w in words where seen.insert(w.id).inserted {
            result.append(w)
        }
        return result
    }

    private static func sortNewCandidates(_ words: [VocabularyWord]) -> [VocabularyWord] {
        words.sorted { lhs, rhs in
            if lhs.isFlaggedForExtraReview != rhs.isFlaggedForExtraReview {
                return lhs.isFlaggedForExtraReview && !rhs.isFlaggedForExtraReview
            }
            if lhs.needsFamiliarization != rhs.needsFamiliarization {
                return !lhs.needsFamiliarization && rhs.needsFamiliarization
            }
            let lRow = lhs.sourceRowID ?? Int.max
            let rRow = rhs.sourceRowID ?? Int.max
            if lRow != rRow { return lRow < rRow }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    private static func roundRobinByCollectionSlot(
        _ words: [VocabularyWord],
        slotForWord: (VocabularyWord) -> Int
    ) -> [VocabularyWord] {
        guard words.count > 1 else { return words }
        var bucketsBySlot: [Int: [VocabularyWord]] = [:]
        for w in words {
            bucketsBySlot[slotForWord(w), default: []].append(w)
        }
        let sortedSlots = bucketsBySlot.keys.sorted()
        let orderedBuckets: [[VocabularyWord]] = sortedSlots.map { slot in
            (bucketsBySlot[slot] ?? []).sorted { $0.id.uuidString < $1.id.uuidString }
        }
        var cursors = [Int](repeating: 0, count: orderedBuckets.count)
        var result: [VocabularyWord] = []
        result.reserveCapacity(words.count)

        while result.count < words.count {
            var progressed = false
            for idx in orderedBuckets.indices where cursors[idx] < orderedBuckets[idx].count {
                result.append(orderedBuckets[idx][cursors[idx]])
                cursors[idx] += 1
                progressed = true
            }
            if !progressed { break }
        }
        return result
    }
}

// MARK: - V30.0 Contextual Learning Exercises & Resumable Session Snapshot

public enum ContextualExerciseMode: String, Codable, Equatable, Sendable {
    case familiarization
    case recognitionMeaning
    case recognitionReverseWord
    case recognitionContext
    case recognitionClozeChoice
    case collocationChoice
    case errorCorrectionChoice
    case passageContextChoice
    case listeningChooseMeaning
    case listeningChooseWord
    case listeningSentenceChooseWord
    case listeningDictation
    case recallTyping
    case recallCloze
    case quickRecall
    case deepSentenceBuilder
    case speakingPronunciation

    public var exerciseKind: LearningExerciseKind {
        switch self {
        case .familiarization:
            return .familiarization
        case .recognitionMeaning, .recognitionReverseWord:
            return .recognitionMeaning
        case .recognitionContext, .recognitionClozeChoice, .errorCorrectionChoice, .passageContextChoice:
            return .recognitionContext
        case .collocationChoice:
            return .collocationChoice
        case .listeningChooseMeaning, .listeningChooseWord, .listeningSentenceChooseWord:
            return .listeningRecognition
        case .listeningDictation:
            return .listeningDictation
        case .recallTyping:
            return .recallTyping
        case .recallCloze:
            return .recallCloze
        case .quickRecall:
            return .quickRecall
        case .deepSentenceBuilder:
            return .deepSentenceBuilder
        case .speakingPronunciation:
            return .speaking
        }
    }

    public var isRecall: Bool {
        self == .recallTyping || self == .recallCloze || self == .quickRecall || self == .listeningDictation
    }

    public var isSpeaking: Bool {
        self == .speakingPronunciation
    }

    public var isListening: Bool {
        self == .listeningChooseMeaning
            || self == .listeningChooseWord
            || self == .listeningSentenceChooseWord
            || self == .listeningDictation
    }

    public var isMultipleChoice: Bool {
        self != .familiarization && !isRecall && !isSelfCheckedSentence && !isSpeaking
    }

    public var isSelfCheckedSentence: Bool {
        self == .deepSentenceBuilder
    }

    public var expectsEnglishChoice: Bool {
        self == .recognitionReverseWord
            || self == .recognitionContext
            || self == .recognitionClozeChoice
            || self == .collocationChoice
            || self == .errorCorrectionChoice
            || self == .passageContextChoice
            || self == .listeningChooseWord
            || self == .listeningSentenceChooseWord
    }

    /// True nếu câu hỏi PHẢI ẩn từ/cụm tiếng Anh và phiên âm IPA trước khi người dùng nộp đáp án
    public var hidesTargetAndIPABeforeSubmit: Bool {
        isRecall
            || isListening
            || self == .recognitionReverseWord
            || self == .recognitionContext
            || self == .recognitionClozeChoice
            || self == .collocationChoice
            || self == .errorCorrectionChoice
            || self == .passageContextChoice
    }

    public var headerLabel: String {
        switch self {
        case .familiarization: return "Làm quen từ mới"
        case .recognitionMeaning: return "Nhìn từ chọn nghĩa"
        case .recognitionReverseWord: return "Nhìn nghĩa chọn từ"
        case .recognitionContext: return "Chọn theo tình huống"
        case .recognitionClozeChoice: return "Chọn từ điền câu"
        case .collocationChoice: return "Ghép cụm từ"
        case .errorCorrectionChoice: return "Sửa lỗi ngữ cảnh"
        case .passageContextChoice: return "Hoàn thành đoạn văn"
        case .listeningChooseMeaning: return "Nghe chọn nghĩa"
        case .listeningChooseWord: return "Nghe chọn từ"
        case .listeningSentenceChooseWord: return "Nghe câu chọn từ"
        case .listeningDictation: return "Nghe và gõ từ"
        case .recallTyping: return "Tự nhớ"
        case .recallCloze: return "Điền vào câu"
        case .quickRecall: return "Kiểm tra nhanh"
        case .deepSentenceBuilder: return "Tự đặt câu"
        case .speakingPronunciation: return "Kiểm tra phát âm"
        }
    }
}

public struct ContextualExerciseItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let wordID: UUID
    public let targetWord: String
    public let vietnameseMeaning: String
    public let ipa: String
    public var ipaUK: String?
    public var ipaUS: String?
    public let partOfSpeech: String
    public let mode: ContextualExerciseMode
    public let promptTitle: String
    public let questionDisplay: String
    public var clozeSentence: String?
    public var audioPromptText: String?
    public var exampleTranslation: String?
    public var completedSentence: String?
    public var completedSentenceTranslation: String?
    public var highlightedAnswerInSentence: String?
    public var extraExampleSentence: String?
    public var extraExampleTranslation: String?
    public var modelExampleSentence: String?
    public var usagePatternHint: String?
    public var explanationHint: String?
    public var comparisonNote: String?
    public var inSentenceExplanation: String?
    public let expectedAnswer: String
    public let acceptedAnswers: [String]
    public var multipleChoiceOptions: [String]
    public let maskedHint: String
    public var isRetryAfterReveal: Bool
    public var attemptNumber: Int
    public var showVisualHint: Bool
    public var isDueReviewItem: Bool
    public var exampleID: String?
    public var contextFingerprint: String?
    public var isNovelContext: Bool

    public init(
        id: UUID = UUID(),
        wordID: UUID,
        targetWord: String,
        vietnameseMeaning: String,
        ipa: String,
        ipaUK: String? = nil,
        ipaUS: String? = nil,
        partOfSpeech: String,
        mode: ContextualExerciseMode,
        promptTitle: String,
        questionDisplay: String,
        clozeSentence: String? = nil,
        audioPromptText: String? = nil,
        exampleTranslation: String? = nil,
        completedSentence: String? = nil,
        completedSentenceTranslation: String? = nil,
        highlightedAnswerInSentence: String? = nil,
        extraExampleSentence: String? = nil,
        extraExampleTranslation: String? = nil,
        modelExampleSentence: String? = nil,
        usagePatternHint: String? = nil,
        explanationHint: String? = nil,
        comparisonNote: String? = nil,
        inSentenceExplanation: String? = nil,
        expectedAnswer: String,
        acceptedAnswers: [String] = [],
        multipleChoiceOptions: [String] = [],
        maskedHint: String,
        isRetryAfterReveal: Bool = false,
        attemptNumber: Int = 1,
        showVisualHint: Bool = false,
        isDueReviewItem: Bool = false,
        exampleID: String? = nil,
        contextFingerprint: String? = nil,
        isNovelContext: Bool = true
    ) {
        self.id = id
        self.wordID = wordID
        self.targetWord = targetWord
        self.vietnameseMeaning = vietnameseMeaning
        self.ipa = ipa
        self.ipaUK = ipaUK
        self.ipaUS = ipaUS
        self.partOfSpeech = partOfSpeech
        self.mode = mode
        self.promptTitle = promptTitle
        self.questionDisplay = questionDisplay
        self.clozeSentence = clozeSentence
        self.audioPromptText = audioPromptText
        self.exampleTranslation = exampleTranslation
        self.completedSentence = completedSentence
        self.completedSentenceTranslation = completedSentenceTranslation
        self.highlightedAnswerInSentence = highlightedAnswerInSentence
        self.extraExampleSentence = extraExampleSentence
        self.extraExampleTranslation = extraExampleTranslation
        self.modelExampleSentence = modelExampleSentence
        self.usagePatternHint = usagePatternHint
        self.explanationHint = explanationHint
        self.comparisonNote = comparisonNote
        self.inSentenceExplanation = inSentenceExplanation
        self.expectedAnswer = expectedAnswer
        self.acceptedAnswers = acceptedAnswers
        self.multipleChoiceOptions = multipleChoiceOptions
        self.maskedHint = maskedHint
        self.isRetryAfterReveal = isRetryAfterReveal
        self.attemptNumber = attemptNumber
        self.showVisualHint = showVisualHint
        self.isDueReviewItem = isDueReviewItem
        self.exampleID = exampleID
        self.contextFingerprint = contextFingerprint
        self.isNovelContext = isNovelContext
    }

    private enum CodingKeys: String, CodingKey {
        case id, wordID, targetWord, vietnameseMeaning, ipa, ipaUK, ipaUS, partOfSpeech
        case mode, promptTitle, questionDisplay, clozeSentence, audioPromptText
        case exampleTranslation, completedSentence, completedSentenceTranslation
        case highlightedAnswerInSentence, extraExampleSentence, extraExampleTranslation
        case modelExampleSentence, usagePatternHint
        case explanationHint, comparisonNote, inSentenceExplanation
        case expectedAnswer, acceptedAnswers, multipleChoiceOptions, maskedHint
        case isRetryAfterReveal, attemptNumber, showVisualHint, isDueReviewItem
        case exampleID, contextFingerprint, isNovelContext
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        wordID = try c.decode(UUID.self, forKey: .wordID)
        targetWord = try c.decode(String.self, forKey: .targetWord)
        vietnameseMeaning = try c.decode(String.self, forKey: .vietnameseMeaning)
        ipa = try c.decode(String.self, forKey: .ipa)
        ipaUK = try c.decodeIfPresent(String.self, forKey: .ipaUK)
        ipaUS = try c.decodeIfPresent(String.self, forKey: .ipaUS)
        partOfSpeech = try c.decode(String.self, forKey: .partOfSpeech)
        mode = try c.decode(ContextualExerciseMode.self, forKey: .mode)
        promptTitle = try c.decode(String.self, forKey: .promptTitle)
        questionDisplay = try c.decode(String.self, forKey: .questionDisplay)
        clozeSentence = try c.decodeIfPresent(String.self, forKey: .clozeSentence)
        audioPromptText = try c.decodeIfPresent(String.self, forKey: .audioPromptText)
        exampleTranslation = try c.decodeIfPresent(String.self, forKey: .exampleTranslation)
        completedSentence = try c.decodeIfPresent(String.self, forKey: .completedSentence)
        completedSentenceTranslation = try c.decodeIfPresent(String.self, forKey: .completedSentenceTranslation)
        highlightedAnswerInSentence = try c.decodeIfPresent(String.self, forKey: .highlightedAnswerInSentence)
        extraExampleSentence = try c.decodeIfPresent(String.self, forKey: .extraExampleSentence)
        extraExampleTranslation = try c.decodeIfPresent(String.self, forKey: .extraExampleTranslation)
        modelExampleSentence = try c.decodeIfPresent(String.self, forKey: .modelExampleSentence)
        usagePatternHint = try c.decodeIfPresent(String.self, forKey: .usagePatternHint)
        explanationHint = try c.decodeIfPresent(String.self, forKey: .explanationHint)
        comparisonNote = try c.decodeIfPresent(String.self, forKey: .comparisonNote)
        inSentenceExplanation = try c.decodeIfPresent(String.self, forKey: .inSentenceExplanation)
        expectedAnswer = try c.decode(String.self, forKey: .expectedAnswer)
        acceptedAnswers = try c.decodeIfPresent([String].self, forKey: .acceptedAnswers) ?? []
        multipleChoiceOptions = try c.decodeIfPresent([String].self, forKey: .multipleChoiceOptions) ?? []
        maskedHint = try c.decode(String.self, forKey: .maskedHint)
        isRetryAfterReveal = try c.decodeIfPresent(Bool.self, forKey: .isRetryAfterReveal) ?? false
        attemptNumber = try c.decodeIfPresent(Int.self, forKey: .attemptNumber) ?? 1
        showVisualHint = try c.decodeIfPresent(Bool.self, forKey: .showVisualHint) ?? false
        isDueReviewItem = try c.decodeIfPresent(Bool.self, forKey: .isDueReviewItem) ?? false
        exampleID = try c.decodeIfPresent(String.self, forKey: .exampleID)
        contextFingerprint = try c.decodeIfPresent(String.self, forKey: .contextFingerprint)
        isNovelContext = try c.decodeIfPresent(Bool.self, forKey: .isNovelContext) ?? true
    }
}

public extension QuizEngine {

    /// Điền đáp án vào câu cloze `[ ______ ]` để tạo câu tiếng Anh hoàn chỉnh hiển thị sau khi nộp bài.
    static func completedClozeSentence(from cloze: String, filledWith answer: String) -> String {
        let trimmedCloze = cloze.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAnswer = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCloze.isEmpty, !trimmedAnswer.isEmpty else { return trimmedCloze }

        let placeholderTokens = ["[ ______ ]", "[______]", "______"]
        for token in placeholderTokens {
            if let range = trimmedCloze.range(of: token) {
                let startsSentence = (range.lowerBound == trimmedCloze.startIndex)
                let replacement: String
                if startsSentence, let first = trimmedAnswer.first {
                    replacement = String(first).uppercased() + trimmedAnswer.dropFirst()
                } else {
                    replacement = trimmedAnswer
                }
                return trimmedCloze.replacingCharacters(in: range, with: replacement)
            }
        }
        return trimmedCloze
    }

    /// Ghép cặp câu tiếng Anh hoàn chỉnh + bản dịch tiếng Việt đúng của chính câu đó, và câu ví dụ bổ sung khác (nếu có).
    static func resolveFeedbackSentences(
        for word: VocabularyWord,
        primarySentence: String?,
        answerHighlight: String
    ) -> (completed: String?, completedTranslation: String?, extra: String?, extraTranslation: String?) {
        let _ = answerHighlight
        let trimmedPrimary = primarySentence?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackPrimary = word.englishExamples.first
        let chosenCompleted: String? = (trimmedPrimary?.isEmpty == false) ? trimmedPrimary : fallbackPrimary

        let completedTranslation = chosenCompleted.flatMap { word.resolvedTranslation(forExampleSentence: $0) }
        let completedKey = chosenCompleted.map { VerifiedExampleTranslationCatalog.normalizeSentenceKey($0) }

        let chosenExtra = word.englishExamples.first { candidate in
            let key = VerifiedExampleTranslationCatalog.normalizeSentenceKey(candidate)
            return !key.isEmpty && key != completedKey
        }
        let extraTranslation = chosenExtra.flatMap { word.resolvedTranslation(forExampleSentence: $0) }

        return (chosenCompleted, completedTranslation, chosenExtra, extraTranslation)
    }

    /// Tạo phương án chọn cụm tiếng Anh phù hợp ngữ cảnh cho 4 lựa chọn (A/B/C/D).
    static func generateEnglishContextOptions(
        for targetPhrase: String,
        preferredDistractors: [String] = [],
        poolTerms: [String],
        seed: UInt64? = nil
    ) -> [String] {
        let normalizedTarget = normalizeContextualAnswer(targetPhrase)
        var seen: Set<String> = [normalizedTarget]
        var distractors: [String] = []
        let fallbackTerms = ["have time for", "make time for", "can afford", "have access to", "be within reach", "be out of reach"]

        let candidateSource: [String]
        if let seed {
            var rng = SeededRandomNumberGenerator(seed: seed)
            let preferredSample = preferredDistractors.shuffled(using: &rng)
            let generalSample: [String]
            if poolTerms.count > 80 {
                var picked: [String] = []
                picked.reserveCapacity(80)
                for _ in 0..<80 {
                    let idx = Int(rng.next() % UInt64(poolTerms.count))
                    picked.append(poolTerms[idx])
                }
                generalSample = picked
            } else {
                generalSample = poolTerms.shuffled(using: &rng)
            }
            candidateSource = preferredSample + generalSample + fallbackTerms
        } else {
            candidateSource = preferredDistractors.shuffled() + Array(poolTerms.prefix(60)).shuffled() + fallbackTerms
        }

        for raw in candidateSource {
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = normalizeContextualAnswer(clean)
            guard !clean.isEmpty, !seen.contains(norm) else { continue }
            seen.insert(norm)
            distractors.append(clean)
            if distractors.count == 3 { break }
        }

        var options = distractors + [targetPhrase.trimmingCharacters(in: .whitespacesAndNewlines)]
        if let seed {
            var rng = SeededRandomNumberGenerator(seed: seed ^ 0x5A5A5A5A5A5A5A5A)
            options.shuffle(using: &rng)
        } else {
            options.shuffle()
        }
        return options
    }

    /// Chọn nhanh từ gây nhiễu hợp lý trên kho 5.000 từ: loại bỏ từ trùng mặt chữ (homograph) và ưu tiên cùng từ loại / độ dài cụm.
    static func selectSmartDistractorTerms(
        for word: VocabularyWord,
        poolWords: [VocabularyWord],
        limit: Int = 24,
        seed: UInt64 = 37
    ) -> [String] {
        guard !poolWords.isEmpty, limit > 0 else { return [] }
        let targetNorm = normalizeContextualAnswer(word.word)
        let targetPOS = MultiSenseCoordinator.normalizedPOSFamily(word.partOfSpeech)
        let targetPhrase = word.isMultiWordPhrase

        var rng = SeededRandomNumberGenerator(seed: seed)
        let sampled: [VocabularyWord]
        if poolWords.count > 120 {
            var bucket: [VocabularyWord] = []
            bucket.reserveCapacity(120)
            for _ in 0..<120 {
                let idx = Int(rng.next() % UInt64(poolWords.count))
                bucket.append(poolWords[idx])
            }
            sampled = bucket
        } else {
            sampled = poolWords.shuffled(using: &rng)
        }

        var samePOS: [String] = []
        var sameShape: [String] = []
        var seen = Set<String>([targetNorm])

        for candidate in sampled {
            let clean = candidate.word.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = normalizeContextualAnswer(clean)
            guard !clean.isEmpty, seen.insert(norm).inserted else { continue }
            if MultiSenseCoordinator.normalizedPOSFamily(candidate.partOfSpeech) == targetPOS
                && candidate.isMultiWordPhrase == targetPhrase {
                samePOS.append(clean)
            } else if candidate.isMultiWordPhrase == targetPhrase {
                sameShape.append(clean)
            }
        }

        return Array((samePOS + sameShape).prefix(limit))
    }

    /// Tạo bài tập sửa lỗi cấu trúc / ý định diễn đạt (tích hợp từ Mục 12 & 10 nhóm The Forum PDF).
    static func makeErrorCorrectionItem(
        for word: VocabularyWord,
        trap: HuyForumCommonMistakeItem,
        seed: UInt64,
        isDueReviewItem: Bool = false
    ) -> ContextualExerciseItem {
        var rng = SeededRandomNumberGenerator(seed: seed ^ 0x4D12A9C3)
        var rawOptions = [trap.correctedSentence]
        for cand in trap.distractors + [trap.incorrectSentence] {
            if !rawOptions.contains(where: { normalizeContextualAnswer($0) == normalizeContextualAnswer(cand) }) {
                rawOptions.append(cand)
            }
            if rawOptions.count == 4 { break }
        }
        let shuffledOptions = rawOptions.shuffled(using: &rng)
        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: .errorCorrectionChoice,
            promptTitle: "Chọn câu sửa đúng ngữ pháp & ý định diễn đạt (\(trap.contextNote))",
            questionDisplay: "Câu cần sửa: \(trap.incorrectSentence)",
            clozeSentence: trap.incorrectSentence,
            exampleTranslation: word.exampleTranslation,
            completedSentence: trap.correctedSentence,
            completedSentenceTranslation: trap.grammarRuleSummary,
            highlightedAnswerInSentence: word.word,
            explanationHint: trap.grammarRuleSummary,
            comparisonNote: "Tránh lỗi thường gặp: \(trap.incorrectSentence)",
            inSentenceExplanation: trap.grammarRuleSummary,
            expectedAnswer: trap.correctedSentence,
            acceptedAnswers: [trap.correctedSentence],
            multipleChoiceOptions: shuffledOptions,
            maskedHint: generateMaskedHint(for: word.word),
            attemptNumber: 1,
            showVisualHint: false,
            isDueReviewItem: isDueReviewItem
        )
    }

    /// Tạo bài tập hoàn thành đoạn văn ngữ cảnh thực tế (tích hợp từ Mục 11 Bài mẫu The Forum PDF).
    static func makePassageContextItem(
        for word: VocabularyWord,
        passageInfo: (passage: HuyForumModelPassage, blank: HuyForumPassageBlank, clozeText: String),
        poolEnglishTerms: [String],
        seed: UInt64,
        isDueReviewItem: Bool = false
    ) -> ContextualExerciseItem {
        let passage = passageInfo.passage
        let blank = passageInfo.blank
        let options = generateEnglishContextOptions(
            for: blank.correctPhrase,
            preferredDistractors: blank.distractors,
            poolTerms: poolEnglishTerms,
            seed: seed
        )
        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: .passageContextChoice,
            promptTitle: "\(passage.title) · Chọn cụm đúng ngữ cảnh",
            questionDisplay: passageInfo.clozeText,
            clozeSentence: passageInfo.clozeText,
            exampleTranslation: passage.fullVietnameseText,
            completedSentence: passage.fullEnglishText,
            completedSentenceTranslation: passage.fullVietnameseText,
            highlightedAnswerInSentence: blank.correctPhrase,
            explanationHint: blank.explanation,
            comparisonNote: "Phân tích mạch văn: \(passage.discourseAnalysis)",
            inSentenceExplanation: blank.explanation,
            expectedAnswer: blank.correctPhrase,
            acceptedAnswers: [blank.correctPhrase, word.word] + word.acceptedAnswers,
            multipleChoiceOptions: options,
            maskedHint: generateMaskedHint(for: blank.correctPhrase),
            attemptNumber: 1,
            showVisualHint: false,
            isDueReviewItem: isDueReviewItem
        )
    }

    static func makeRecognitionItem(
        for word: VocabularyWord,
        preferredEnglishDistractors: [String] = [],
        poolMeanings: [String],
        poolEnglishTerms: [String],
        seed: UInt64,
        preferReverseOrClozeVariant: Bool = false,
        contextHistory: SessionContextHistory? = nil
    ) -> ContextualExerciseItem {
        if preferReverseOrClozeVariant,
           let guide = HuyForumPDFWorkbookCatalog.contextualGuide(for: word) {
            if let passageInfo = HuyForumPDFWorkbookCatalog.primaryPassageBlank(for: word) {
                return makePassageContextItem(
                    for: word,
                    passageInfo: passageInfo,
                    poolEnglishTerms: poolEnglishTerms,
                    seed: seed
                )
            }
            if let trap = guide.mistakeTrap {
                return makeErrorCorrectionItem(
                    for: word,
                    trap: trap,
                    seed: seed
                )
            }
        }
        let contextPrompt = word.contextualPromptQuestion?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !contextPrompt.isEmpty {
            let clozeText = word.contextualClozeSentence?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if preferReverseOrClozeVariant && !clozeText.isEmpty {
                let targetFill = (word.contextualClozeAnswer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
                    $0.isEmpty ? nil : $0
                } ?? word.word
                let options = generateEnglishContextOptions(
                    for: targetFill,
                    preferredDistractors: preferredEnglishDistractors,
                    poolTerms: poolEnglishTerms,
                    seed: seed
                )
                let completed = completedClozeSentence(from: clozeText, filledWith: targetFill)
                let feedback = resolveFeedbackSentences(for: word, primarySentence: completed, answerHighlight: targetFill)
                let fp = ContextSelector.contextFingerprint(for: completed)
                let selectedEx = VocabularyExampleItem(
                    exampleID: "ctx:\(word.id.uuidString):\(fp)",
                    wordID: word.id,
                    senseID: word.effectiveSenseKey,
                    sentence: completed,
                    vietnameseTranslation: feedback.completedTranslation ?? word.exampleTranslation,
                    targetWord: word.word,
                    matchedSurfaceForm: targetFill
                )
                contextHistory?.record(wordID: word.id, example: selectedEx, isIntro: false)
                return ContextualExerciseItem(
                    wordID: word.id,
                    targetWord: word.word,
                    vietnameseMeaning: word.vietnameseMeaning,
                    ipa: word.ipa,
                    ipaUK: word.ipaUK,
                    ipaUS: word.ipaUS,
                    partOfSpeech: word.partOfSpeech,
                    mode: .recognitionClozeChoice,
                    promptTitle: "Chọn từ hoặc cụm phù hợp để điền vào câu",
                    questionDisplay: clozeText,
                    clozeSentence: clozeText,
                    exampleTranslation: word.exampleTranslation,
                    completedSentence: feedback.completed,
                    completedSentenceTranslation: feedback.completedTranslation,
                    highlightedAnswerInSentence: targetFill,
                    extraExampleSentence: feedback.extra,
                    extraExampleTranslation: feedback.extraTranslation,
                    explanationHint: word.effectiveInSentenceExplanation,
                    comparisonNote: word.effectiveUsageComparisonNote,
                    inSentenceExplanation: word.effectiveInSentenceExplanation,
                    expectedAnswer: targetFill,
                    acceptedAnswers: [targetFill] + word.acceptedAnswers,
                    multipleChoiceOptions: options,
                    maskedHint: generateMaskedHint(for: targetFill),
                    attemptNumber: 1,
                    showVisualHint: false,
                    exampleID: selectedEx.id,
                    contextFingerprint: fp,
                    isNovelContext: true
                )
            }

            let options = generateEnglishContextOptions(
                for: word.word,
                preferredDistractors: preferredEnglishDistractors,
                poolTerms: poolEnglishTerms,
                seed: seed
            )
            let primaryCompleted = (!clozeText.isEmpty)
                ? completedClozeSentence(from: clozeText, filledWith: (word.contextualClozeAnswer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? word.word)
                : nil
            let feedback = resolveFeedbackSentences(for: word, primarySentence: primaryCompleted, answerHighlight: word.word)
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .recognitionContext,
                promptTitle: "Chọn từ hoặc cụm phù hợp nhất với tình huống",
                questionDisplay: contextPrompt,
                clozeSentence: word.contextualClozeSentence,
                exampleTranslation: word.exampleTranslation,
                completedSentence: feedback.completed,
                completedSentenceTranslation: feedback.completedTranslation,
                highlightedAnswerInSentence: word.word,
                extraExampleSentence: feedback.extra,
                extraExampleTranslation: feedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: word.word,
                acceptedAnswers: [word.word] + word.acceptedAnswers,
                multipleChoiceOptions: options,
                maskedHint: generateMaskedHint(for: word.word),
                attemptNumber: 1,
                showVisualHint: false
            )
        }

        if preferReverseOrClozeVariant {
            // Nếu từ có câu ví dụ tạo được ô trống [ ______ ] khác câu Làm quen, luân phiên dạng "Chọn từ điền vào chỗ trống"
            if seed % 2 == 0,
               let selected = ContextSelector.selectExample(
                   for: word,
                   purpose: .recognitionCloze,
                   sessionHistory: contextHistory,
                   requireSingleCloze: true
               ),
               let matchedForm = selected.matchedSurfaceForm,
               let clozeText = ContextSelector.generateSingleClozeSentence(sentence: selected.sentence, surfaceForm: matchedForm) {
                contextHistory?.record(wordID: word.id, example: selected, isIntro: false)
                let options = generateEnglishContextOptions(
                    for: matchedForm,
                    preferredDistractors: preferredEnglishDistractors,
                    poolTerms: poolEnglishTerms,
                    seed: seed
                )
                let completed = completedClozeSentence(from: clozeText, filledWith: matchedForm)
                let feedback = resolveFeedbackSentences(for: word, primarySentence: completed, answerHighlight: matchedForm)
                let finalCompletedTrans = feedback.completedTranslation ?? (selected.vietnameseTranslation.isEmpty ? nil : selected.vietnameseTranslation)
                return ContextualExerciseItem(
                    wordID: word.id,
                    targetWord: word.word,
                    vietnameseMeaning: word.vietnameseMeaning,
                    ipa: word.ipa,
                    ipaUK: word.ipaUK,
                    ipaUS: word.ipaUS,
                    partOfSpeech: word.partOfSpeech,
                    mode: .recognitionClozeChoice,
                    promptTitle: "Chọn từ điền vào chỗ trống",
                    questionDisplay: clozeText,
                    clozeSentence: clozeText,
                    exampleTranslation: finalCompletedTrans ?? word.exampleTranslation,
                    completedSentence: feedback.completed,
                    completedSentenceTranslation: finalCompletedTrans,
                    highlightedAnswerInSentence: matchedForm,
                    extraExampleSentence: feedback.extra,
                    extraExampleTranslation: feedback.extraTranslation,
                    explanationHint: word.effectiveInSentenceExplanation,
                    comparisonNote: word.effectiveUsageComparisonNote,
                    inSentenceExplanation: word.effectiveInSentenceExplanation,
                    expectedAnswer: matchedForm,
                    acceptedAnswers: Array(Set([matchedForm, word.word] + word.acceptedAnswers)),
                    multipleChoiceOptions: options,
                    maskedHint: generateMaskedHint(for: matchedForm),
                    attemptNumber: 1,
                    showVisualHint: false,
                    exampleID: selected.id,
                    contextFingerprint: selected.contextFingerprint,
                    isNovelContext: true
                )
            }

            let options = generateEnglishContextOptions(
                for: word.word,
                preferredDistractors: preferredEnglishDistractors,
                poolTerms: poolEnglishTerms,
                seed: seed
            )
            let feedback = resolveFeedbackSentences(for: word, primarySentence: nil, answerHighlight: word.word)
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .recognitionReverseWord,
                promptTitle: "Từ nào có nghĩa là \"\(word.vietnameseMeaning)\"?",
                questionDisplay: word.vietnameseMeaning,
                clozeSentence: nil,
                exampleTranslation: word.exampleTranslation,
                completedSentence: feedback.completed,
                completedSentenceTranslation: feedback.completedTranslation,
                highlightedAnswerInSentence: word.word,
                extraExampleSentence: feedback.extra,
                extraExampleTranslation: feedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: word.word,
                acceptedAnswers: [word.word],
                multipleChoiceOptions: options,
                maskedHint: generateMaskedHint(for: word.word),
                attemptNumber: 1,
                showVisualHint: false
            )
        }

        let options = generateMultipleChoiceOptions(
            for: word.vietnameseMeaning,
            poolMeanings: poolMeanings,
            seed: seed
        )
        let feedback = resolveFeedbackSentences(for: word, primarySentence: nil, answerHighlight: word.word)
        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: .recognitionMeaning,
            promptTitle: "Từ hoặc cụm này có nghĩa là gì?",
            questionDisplay: word.word,
            clozeSentence: nil,
            exampleTranslation: word.exampleTranslation,
            completedSentence: feedback.completed,
            completedSentenceTranslation: feedback.completedTranslation,
            highlightedAnswerInSentence: word.word,
            extraExampleSentence: feedback.extra,
            extraExampleTranslation: feedback.extraTranslation,
            explanationHint: word.effectiveInSentenceExplanation,
            comparisonNote: word.effectiveUsageComparisonNote,
            inSentenceExplanation: word.effectiveInSentenceExplanation,
            expectedAnswer: word.vietnameseMeaning,
            acceptedAnswers: [],
            multipleChoiceOptions: options,
            maskedHint: generateMaskedHint(for: word.word),
            attemptNumber: 1,
            showVisualHint: word.hasActiveIllustration && word.repetitionLevel <= 2
        )
    }

    static func makeRecallItem(
        for word: VocabularyWord,
        quickCheck: Bool = false,
        contextHistory: SessionContextHistory? = nil,
        purpose: ContextSelectionPurpose = .activeRecall
    ) -> ContextualExerciseItem {
        let clozeExpected = (word.contextualClozeAnswer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        }
        let expected = clozeExpected ?? word.word

        // Ưu tiên câu ngữ cảnh mới từ ContextSelector để đảm bảo không trùng câu Làm quen & câu đã dùng trong phiên
        let candidateClozeInfo: (
            cloze: String,
            matchedWordForm: String,
            example: VocabularyExampleItem?
        )? = {
            if let explicit = word.contextualClozeSentence?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
                let completed = completedClozeSentence(from: explicit, filledWith: expected)
                let fp = ContextSelector.contextFingerprint(for: completed)
                let blockedIntro = contextHistory?.introExampleByWordID[word.id]?.fingerprint == fp
                let blockedUsed = contextHistory?.usedFingerprintsInSession.contains(fp) == true
                if !blockedIntro && !blockedUsed {
                    return (explicit, expected, nil)
                }
            }
            if let selected = ContextSelector.selectExample(
                for: word,
                purpose: purpose,
                sessionHistory: contextHistory,
                requireSingleCloze: true
            ),
               let matchedForm = selected.matchedSurfaceForm,
               let generated = ContextSelector.generateSingleClozeSentence(sentence: selected.sentence, surfaceForm: matchedForm) {
                return (generated, matchedForm, selected)
            }
            return nil
        }()

        if !quickCheck, let clozeInfo = candidateClozeInfo {
            let clozeExpectedFinal = clozeInfo.matchedWordForm
            let completed = completedClozeSentence(from: clozeInfo.cloze, filledWith: clozeExpectedFinal)
            let feedback = resolveFeedbackSentences(for: word, primarySentence: completed, answerHighlight: clozeExpectedFinal)
            let finalTranslation = feedback.completedTranslation
                ?? (clozeInfo.example?.vietnameseTranslation.isEmpty == false ? clozeInfo.example?.vietnameseTranslation : nil)
            let fp = clozeInfo.example?.contextFingerprint ?? ContextSelector.contextFingerprint(for: completed)
            let exID = clozeInfo.example?.id ?? "explicit:\(word.id.uuidString):\(fp)"
            if let chosenExample = clozeInfo.example {
                contextHistory?.record(wordID: word.id, example: chosenExample, isIntro: false)
            } else {
                let fallbackRecord = VocabularyExampleItem(
                    exampleID: exID,
                    wordID: word.id,
                    senseID: word.effectiveSenseKey,
                    sentence: completed,
                    vietnameseTranslation: finalTranslation ?? "",
                    targetWord: word.word,
                    matchedSurfaceForm: clozeExpectedFinal
                )
                contextHistory?.record(wordID: word.id, example: fallbackRecord, isIntro: false)
            }
            var clozeAccepted = word.acceptedAnswers
            if normalizeContextualAnswer(clozeExpectedFinal) != normalizeContextualAnswer(expected),
               !clozeAccepted.contains(where: { normalizeContextualAnswer($0) == normalizeContextualAnswer(clozeExpectedFinal) }) {
                clozeAccepted.append(clozeExpectedFinal)
            }
            let hasMultiSenses = MultiSenseCoordinator.hasKnownMultipleSenses(forWord: word.word)
            let recallMeaningDisplay = MultiSenseCoordinator.disambiguatedPromptMeaning(
                for: word,
                siblingSensesExist: hasMultiSenses
            )
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .recallCloze,
                promptTitle: "Điền từ hoặc cụm còn thiếu vào câu mới",
                questionDisplay: recallMeaningDisplay,
                clozeSentence: clozeInfo.cloze,
                exampleTranslation: finalTranslation,
                completedSentence: feedback.completed,
                completedSentenceTranslation: finalTranslation,
                highlightedAnswerInSentence: clozeExpectedFinal,
                extraExampleSentence: feedback.extra,
                extraExampleTranslation: feedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: clozeExpectedFinal,
                acceptedAnswers: clozeAccepted,
                multipleChoiceOptions: [],
                maskedHint: generateMaskedHint(for: clozeExpectedFinal),
                attemptNumber: 1,
                showVisualHint: false,
                exampleID: exID,
                contextFingerprint: fp,
                isNovelContext: true
            )
        }

        var recallAccepted = word.acceptedAnswers
        if let clozeExpected,
           normalizeContextualAnswer(clozeExpected) != normalizeContextualAnswer(word.word),
           !recallAccepted.contains(where: { normalizeContextualAnswer($0) == normalizeContextualAnswer(clozeExpected) }) {
            recallAccepted.append(clozeExpected)
        }

        let recallExample = ContextSelector.selectExample(
            for: word,
            purpose: .activeRecall,
            sessionHistory: contextHistory,
            requireSingleCloze: false
        )
        let recallFeedback = resolveFeedbackSentences(
            for: word,
            primarySentence: recallExample?.sentence,
            answerHighlight: word.word
        )
        let finalCompletedTranslation = recallFeedback.completedTranslation
            ?? (recallExample?.vietnameseTranslation.isEmpty == false ? recallExample?.vietnameseTranslation : nil)
        let hasMultiSenses = MultiSenseCoordinator.hasKnownMultipleSenses(forWord: word.word)
        let typingMeaningDisplay = MultiSenseCoordinator.disambiguatedPromptMeaning(
            for: word,
            siblingSensesExist: hasMultiSenses
        )
        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: quickCheck ? .quickRecall : .recallTyping,
            promptTitle: quickCheck ? "Tự nhớ nhanh: nhập từ hoặc cụm tiếng Anh" : "Tự nhập từ hoặc cụm tiếng Anh",
            questionDisplay: typingMeaningDisplay,
            clozeSentence: nil,
            exampleTranslation: finalCompletedTranslation ?? word.exampleTranslation,
            completedSentence: recallFeedback.completed,
            completedSentenceTranslation: finalCompletedTranslation,
            highlightedAnswerInSentence: word.word,
            extraExampleSentence: recallFeedback.extra,
            extraExampleTranslation: recallFeedback.extraTranslation,
            explanationHint: word.effectiveInSentenceExplanation,
            comparisonNote: word.effectiveUsageComparisonNote,
            inSentenceExplanation: word.effectiveInSentenceExplanation,
            expectedAnswer: word.word,
            acceptedAnswers: recallAccepted,
            multipleChoiceOptions: [],
            maskedHint: generateMaskedHint(for: word.word),
            attemptNumber: 1,
            showVisualHint: false,
            exampleID: recallExample?.id,
            contextFingerprint: recallExample?.contextFingerprint,
            isNovelContext: recallExample != nil
        )
    }

    /// Tạo bài Nghe (Nghe chọn từ / Nghe chọn nghĩa / Nghe cả câu chọn từ / Nghe và gõ từ).
    /// TUYỆT ĐỐI ẩn mặt chữ và phiên âm IPA trước khi người dùng nộp đáp án.
    static func makeListeningItem(
        for word: VocabularyWord,
        variant: ContextualExerciseMode,
        preferredEnglishDistractors: [String] = [],
        poolMeanings: [String],
        poolEnglishTerms: [String],
        seed: UInt64,
        contextHistory: SessionContextHistory? = nil
    ) -> ContextualExerciseItem {
        let selectedSentenceEx = ContextSelector.selectExample(
            for: word,
            purpose: .listeningSentence,
            sessionHistory: contextHistory,
            requireSingleCloze: false
        )
        let listenSentenceText = selectedSentenceEx?.sentence ?? word.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines)

        let effectiveVariant: ContextualExerciseMode
        switch variant {
        case .listeningSentenceChooseWord:
            effectiveVariant = listenSentenceText.isEmpty ? .listeningChooseWord : .listeningSentenceChooseWord
        case .listeningChooseMeaning, .listeningChooseWord, .listeningDictation:
            effectiveVariant = variant
        default:
            effectiveVariant = .listeningChooseMeaning
        }

        let listenFeedback = resolveFeedbackSentences(for: word, primarySentence: nil, answerHighlight: word.word)
        let sentenceListenFeedback = resolveFeedbackSentences(for: word, primarySentence: listenSentenceText, answerHighlight: word.word)
        let sentenceListenTranslation = sentenceListenFeedback.completedTranslation
            ?? (selectedSentenceEx?.vietnameseTranslation.isEmpty == false ? selectedSentenceEx?.vietnameseTranslation : nil)

        switch effectiveVariant {
        case .listeningChooseMeaning:
            let options = generateMultipleChoiceOptions(for: word.vietnameseMeaning, poolMeanings: poolMeanings, seed: seed)
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .listeningChooseMeaning,
                promptTitle: "Nghe phát âm và chọn nghĩa đúng",
                questionDisplay: "Nhấn loa để nghe",
                audioPromptText: word.word,
                exampleTranslation: word.exampleTranslation,
                completedSentence: listenFeedback.completed,
                completedSentenceTranslation: listenFeedback.completedTranslation,
                highlightedAnswerInSentence: word.word,
                extraExampleSentence: listenFeedback.extra,
                extraExampleTranslation: listenFeedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: word.vietnameseMeaning,
                acceptedAnswers: [],
                multipleChoiceOptions: options,
                maskedHint: generateMaskedHint(for: word.word),
                attemptNumber: 1,
                showVisualHint: false
            )

        case .listeningChooseWord:
            let options = generateEnglishContextOptions(
                for: word.word,
                preferredDistractors: preferredEnglishDistractors,
                poolTerms: poolEnglishTerms,
                seed: seed
            )
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .listeningChooseWord,
                promptTitle: "Nghe phát âm và chọn đúng từ hoặc cụm",
                questionDisplay: "Nhấn loa để nghe",
                audioPromptText: word.word,
                exampleTranslation: word.exampleTranslation,
                completedSentence: listenFeedback.completed,
                completedSentenceTranslation: listenFeedback.completedTranslation,
                highlightedAnswerInSentence: word.word,
                extraExampleSentence: listenFeedback.extra,
                extraExampleTranslation: listenFeedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: word.word,
                acceptedAnswers: [word.word],
                multipleChoiceOptions: options,
                maskedHint: generateMaskedHint(for: word.word),
                attemptNumber: 1,
                showVisualHint: false
            )

        case .listeningSentenceChooseWord:
            if let selectedSentenceEx {
                contextHistory?.record(wordID: word.id, example: selectedSentenceEx, isIntro: false)
            }
            let options = generateEnglishContextOptions(
                for: word.word,
                preferredDistractors: preferredEnglishDistractors,
                poolTerms: poolEnglishTerms,
                seed: seed
            )
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .listeningSentenceChooseWord,
                promptTitle: "Nghe cả câu và chọn từ/cụm xuất hiện trong câu",
                questionDisplay: "Nhấn loa để nghe cả câu",
                audioPromptText: listenSentenceText,
                exampleTranslation: sentenceListenTranslation ?? word.exampleTranslation,
                completedSentence: sentenceListenFeedback.completed,
                completedSentenceTranslation: sentenceListenTranslation,
                highlightedAnswerInSentence: word.word,
                extraExampleSentence: sentenceListenFeedback.extra,
                extraExampleTranslation: sentenceListenFeedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: word.word,
                acceptedAnswers: [word.word],
                multipleChoiceOptions: options,
                maskedHint: generateMaskedHint(for: word.word),
                attemptNumber: 1,
                showVisualHint: false,
                exampleID: selectedSentenceEx?.id,
                contextFingerprint: selectedSentenceEx?.contextFingerprint,
                isNovelContext: selectedSentenceEx != nil
            )

        default:
            return ContextualExerciseItem(
                wordID: word.id,
                targetWord: word.word,
                vietnameseMeaning: word.vietnameseMeaning,
                ipa: word.ipa,
                ipaUK: word.ipaUK,
                ipaUS: word.ipaUS,
                partOfSpeech: word.partOfSpeech,
                mode: .listeningDictation,
                promptTitle: "Nghe phát âm và tự gõ lại từ hoặc cụm",
                questionDisplay: "Nhấn loa để nghe",
                audioPromptText: word.word,
                exampleTranslation: word.exampleTranslation,
                completedSentence: listenFeedback.completed,
                completedSentenceTranslation: listenFeedback.completedTranslation,
                highlightedAnswerInSentence: word.word,
                extraExampleSentence: listenFeedback.extra,
                extraExampleTranslation: listenFeedback.extraTranslation,
                explanationHint: word.effectiveInSentenceExplanation,
                comparisonNote: word.effectiveUsageComparisonNote,
                inSentenceExplanation: word.effectiveInSentenceExplanation,
                expectedAnswer: word.word,
                acceptedAnswers: word.acceptedAnswers,
                multipleChoiceOptions: [],
                maskedHint: generateMaskedHint(for: word.word),
                attemptNumber: 1,
                showVisualHint: false
            )
        }
    }

    /// Khi thiếu audio hoặc lỗi phát âm trong bài nghe, cho phép đổi ngay sang dạng câu không cần loa tương ứng.
    static func fallbackNonAudioExercise(
        for listeningItem: ContextualExerciseItem,
        word: VocabularyWord?,
        preferredEnglishDistractors: [String] = [],
        poolMeanings: [String],
        poolEnglishTerms: [String],
        seed: UInt64 = 17
    ) -> ContextualExerciseItem {
        let converted: ContextualExerciseItem
        if let word {
            switch listeningItem.mode {
            case .listeningDictation, .speakingPronunciation:
                converted = makeRecallItem(for: word, quickCheck: false)
            default:
                converted = makeRecognitionItem(
                    for: word,
                    preferredEnglishDistractors: preferredEnglishDistractors,
                    poolMeanings: poolMeanings,
                    poolEnglishTerms: poolEnglishTerms,
                    seed: seed,
                    preferReverseOrClozeVariant: listeningItem.mode == .listeningChooseWord || listeningItem.mode == .listeningSentenceChooseWord
                )
            }
        } else {
            let options = generateMultipleChoiceOptions(
                for: listeningItem.vietnameseMeaning,
                poolMeanings: poolMeanings,
                seed: seed
            )
            converted = ContextualExerciseItem(
                wordID: listeningItem.wordID,
                targetWord: listeningItem.targetWord,
                vietnameseMeaning: listeningItem.vietnameseMeaning,
                ipa: listeningItem.ipa,
                ipaUK: listeningItem.ipaUK,
                ipaUS: listeningItem.ipaUS,
                partOfSpeech: listeningItem.partOfSpeech,
                mode: .recognitionMeaning,
                promptTitle: "Từ hoặc cụm này có nghĩa là gì?",
                questionDisplay: listeningItem.targetWord,
                exampleTranslation: listeningItem.exampleTranslation,
                completedSentence: listeningItem.completedSentence,
                completedSentenceTranslation: listeningItem.completedSentenceTranslation,
                highlightedAnswerInSentence: listeningItem.highlightedAnswerInSentence,
                extraExampleSentence: listeningItem.extraExampleSentence,
                extraExampleTranslation: listeningItem.extraExampleTranslation,
                explanationHint: listeningItem.explanationHint,
                comparisonNote: listeningItem.comparisonNote,
                inSentenceExplanation: listeningItem.inSentenceExplanation,
                expectedAnswer: listeningItem.vietnameseMeaning,
                multipleChoiceOptions: options,
                maskedHint: listeningItem.maskedHint
            )
        }
        return ContextualExerciseItem(
            id: UUID(),
            wordID: converted.wordID,
            targetWord: converted.targetWord,
            vietnameseMeaning: converted.vietnameseMeaning,
            ipa: converted.ipa,
            ipaUK: converted.ipaUK,
            ipaUS: converted.ipaUS,
            partOfSpeech: converted.partOfSpeech,
            mode: converted.mode,
            promptTitle: converted.promptTitle,
            questionDisplay: converted.questionDisplay,
            clozeSentence: converted.clozeSentence,
            audioPromptText: converted.audioPromptText,
            exampleTranslation: converted.exampleTranslation,
            completedSentence: converted.completedSentence,
            completedSentenceTranslation: converted.completedSentenceTranslation,
            highlightedAnswerInSentence: converted.highlightedAnswerInSentence,
            extraExampleSentence: converted.extraExampleSentence,
            extraExampleTranslation: converted.extraExampleTranslation,
            modelExampleSentence: converted.modelExampleSentence,
            usagePatternHint: converted.usagePatternHint,
            explanationHint: converted.explanationHint,
            comparisonNote: converted.comparisonNote,
            inSentenceExplanation: converted.inSentenceExplanation,
            expectedAnswer: converted.expectedAnswer,
            acceptedAnswers: converted.acceptedAnswers,
            multipleChoiceOptions: converted.multipleChoiceOptions,
            maskedHint: converted.maskedHint,
            isRetryAfterReveal: listeningItem.isRetryAfterReveal,
            attemptNumber: listeningItem.attemptNumber,
            showVisualHint: converted.showVisualHint,
            isDueReviewItem: listeningItem.isDueReviewItem
        )
    }

    /// Hàng đợi chuyên Luyện nghe ngữ cảnh cho Tab Luyện tập:
    /// Xoay vòng Nghe câu chọn từ -> Nghe phát âm chọn nghĩa -> Nghe và gõ từ.
    static func buildListeningPracticeQueue(
        for words: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        seed: UInt64 = 93
    ) -> [ContextualExerciseItem] {
        guard !words.isEmpty else { return [] }
        let poolSource = allPoolWords.isEmpty ? words : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredPeers = words.map(\.word)

        var queue: [ContextualExerciseItem] = []
        for (idx, word) in words.enumerated() {
            let variant: ContextualExerciseMode
            switch idx % 3 {
            case 0: variant = .listeningSentenceChooseWord
            case 1: variant = .listeningChooseMeaning
            default: variant = .listeningChooseWord
            }
            var listenStep = makeListeningItem(
                for: word,
                variant: variant,
                preferredEnglishDistractors: preferredPeers,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: seed &+ UInt64(idx * 29 + 11)
            )
            listenStep.isDueReviewItem = (word.memoryLevel != .newWord)
            queue.append(listenStep)
        }
        for (idx, word) in words.prefix(3).enumerated() {
            var dictStep = makeListeningItem(
                for: word,
                variant: .listeningDictation,
                preferredEnglishDistractors: preferredPeers,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: seed &+ UInt64(idx * 41 + 17)
            )
            dictStep.isDueReviewItem = (word.memoryLevel != .newWord)
            queue.append(dictStep)
        }
        return queue
    }

    /// Hàng đợi Luyện sâu tùy chọn (Nghe và gõ từ + Tự đặt câu đối chiếu với câu mẫu).
    static func makeDeepPracticeQueue(
        for words: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        seed: UInt64 = 71
    ) -> [ContextualExerciseItem] {
        guard !words.isEmpty else { return [] }
        let poolSource = allPoolWords.isEmpty ? words : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredContextTerms = contextualPeerTerms(from: words + poolSource)

        var items: [ContextualExerciseItem] = []
        for (idx, word) in words.enumerated() {
            let listenMode: ContextualExerciseMode = (idx % 2 == 0) ? .listeningDictation : .listeningSentenceChooseWord
            items.append(
                makeListeningItem(
                    for: word,
                    variant: listenMode,
                    preferredEnglishDistractors: preferredContextTerms,
                    poolMeanings: poolMeanings,
                    poolEnglishTerms: poolEnglish,
                    seed: seed &+ UInt64(idx * 19)
                )
            )
            items.append(
                ContextualExerciseItem(
                    wordID: word.id,
                    targetWord: word.word,
                    vietnameseMeaning: word.vietnameseMeaning,
                    ipa: word.ipa,
                    ipaUK: word.ipaUK,
                    ipaUS: word.ipaUS,
                    partOfSpeech: word.partOfSpeech,
                    mode: .deepSentenceBuilder,
                    promptTitle: "Tự đặt câu với cụm vừa học để tự đối chiếu",
                    questionDisplay: word.word,
                    exampleTranslation: word.exampleTranslation,
                    modelExampleSentence: word.exampleSentence.isEmpty ? word.writingExampleSentence : word.exampleSentence,
                    usagePatternHint: word.effectiveUsagePattern,
                    explanationHint: word.effectiveInSentenceExplanation,
                    comparisonNote: word.effectiveUsageComparisonNote,
                    inSentenceExplanation: word.effectiveInSentenceExplanation,
                    expectedAnswer: word.word,
                    acceptedAnswers: word.acceptedAnswers,
                    multipleChoiceOptions: [],
                    maskedHint: generateMaskedHint(for: word.word),
                    attemptNumber: 1,
                    showVisualHint: false
                )
            )
        }
        return items
    }

    /// Kiểm tra xem câu người học tự đặt có chứa cụm/từ mục tiêu không (dùng cho tự đối chiếu ở bước Luyện sâu).
    static func sentenceContainsTargetPhrase(_ sentence: String, target: String) -> Bool {
        let normSentence = normalizeContextualAnswer(sentence)
        let normTarget = normalizeContextualAnswer(target)
        guard !normSentence.isEmpty, !normTarget.isEmpty else { return false }
        if normSentence.contains(normTarget) {
            return true
        }
        let targetTokens = normTarget.split(separator: " ").map(String.init)
        let meaningfulTokens = targetTokens.filter { $0.count > 2 }
        let checkTokens = meaningfulTokens.isEmpty ? targetTokens : meaningfulTokens
        return checkTokens.allSatisfy { normSentence.contains($0) }
    }

    /// Tạo câu Kiểm tra phát âm bằng giọng nói (chấm % chính xác & phân tích từng âm vị IPA).
    static func makeSpeakingItem(
        for word: VocabularyWord,
        isDueReviewItem: Bool = false
    ) -> ContextualExerciseItem {
        let feedback = resolveFeedbackSentences(for: word, primarySentence: nil, answerHighlight: word.word)
        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: .speakingPronunciation,
            promptTitle: "Đọc to từ hoặc cụm từ để chấm điểm phát âm",
            questionDisplay: word.word,
            clozeSentence: nil,
            audioPromptText: word.word,
            exampleTranslation: word.exampleTranslation,
            completedSentence: feedback.completed,
            completedSentenceTranslation: feedback.completedTranslation,
            highlightedAnswerInSentence: word.word,
            extraExampleSentence: feedback.extra,
            extraExampleTranslation: feedback.extraTranslation,
            explanationHint: word.effectiveInSentenceExplanation,
            comparisonNote: word.effectiveUsageComparisonNote,
            inSentenceExplanation: word.effectiveInSentenceExplanation,
            expectedAnswer: word.word,
            acceptedAnswers: word.acceptedAnswers,
            multipleChoiceOptions: [],
            maskedHint: generateMaskedHint(for: word.word),
            attemptNumber: 1,
            showVisualHint: word.hasActiveIllustration,
            isDueReviewItem: isDueReviewItem
        )
    }

    /// Xây hàng đợi Nhận diện -> Tự nhớ (-> Kiểm tra nói khi bật `includeSpeaking`) xen kẽ cho bài Học từ mới.
    static func buildContextualLearningQueue(
        for words: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        includeSpeaking: Bool = false,
        seed: UInt64? = nil
    ) -> [ContextualExerciseItem] {
        guard !words.isEmpty else { return [] }
        let poolSource = allPoolWords.isEmpty ? words : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredContextTerms = contextualPeerTerms(from: words + poolSource)
        let baseSeed = seed ?? 30

        let recognitions = words.enumerated().map { idx, word in
            makeRecognitionItem(
                for: word,
                preferredEnglishDistractors: preferredContextTerms,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: baseSeed &+ UInt64(idx * 37 + 11),
                preferReverseOrClozeVariant: (idx % 3 == 2)
            )
        }
        let recalls = words.map { makeRecallItem(for: $0, quickCheck: false) }
        // Chỉ kiểm tra nói từ với các từ đã vượt qua New Word (Familiar/Solid/Mastered)
        let speakings = includeSpeaking
            ? words.filter { $0.memoryLevel != .newWord }.map { makeSpeakingItem(for: $0) }
            : []

        if words.count == 1 {
            return recognitions + recalls + speakings
        }

        // Xen kẽ: bắt đầu bằng 2 câu nhận diện (nếu có >= 2 từ), sau đó xen giữa nhận diện và tự nhớ sao cho cùng 1 wordID không đứng liền kề
        var result: [ContextualExerciseItem] = []
        var recIdx = 0
        var recallIdx = 0

        let initialRecCount = min(2, recognitions.count)
        while recIdx < initialRecCount {
            result.append(recognitions[recIdx])
            recIdx += 1
        }

        while recIdx < recognitions.count || recallIdx < recalls.count {
            if recallIdx < recalls.count && recallIdx < recIdx {
                let candidate = recalls[recallIdx]
                if result.last?.wordID != candidate.wordID || recIdx >= recognitions.count {
                    result.append(candidate)
                    recallIdx += 1
                } else if recIdx < recognitions.count {
                    result.append(recognitions[recIdx])
                    recIdx += 1
                } else {
                    result.append(candidate)
                    recallIdx += 1
                }
            }
            if recIdx < recognitions.count {
                result.append(recognitions[recIdx])
                recIdx += 1
            } else if recallIdx < recalls.count {
                result.append(recalls[recallIdx])
                recallIdx += 1
            }
        }
        return result + speakings
    }

    /// Xây hàng đợi cho Ôn tập trong app & Shield Quiz sau giải trí:
    /// - Khi `includeSpeaking == true` (Ôn tập trong app), bổ sung bước kiểm tra nói phát âm sau lượt tự nhớ.
    /// - Khi `preferSilentShortMode == true` (Shield Quiz), giữ gọn im lặng để mở khóa nhanh.
    static func buildReviewOrShieldQuizQueue(
        for words: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        preferSilentShortMode: Bool = true,
        includeSpeaking: Bool = false,
        seed: UInt64? = nil
    ) -> [ContextualExerciseItem] {
        guard !words.isEmpty else { return [] }
        if words.allSatisfy({ $0.memoryLevel != .newWord }) {
            return SessionPlanner.buildSmartScreenTimeQuizQueue(
                for: words,
                allPoolWords: allPoolWords,
                preferSilentShortMode: preferSilentShortMode,
                includeSpeaking: includeSpeaking,
                seed: seed
            )
        }
        let poolSource = allPoolWords.isEmpty ? words : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredContextTerms = contextualPeerTerms(from: words + poolSource)
        let baseSeed = seed ?? 42
        let history = SessionContextHistory()

        let coreItems = words.enumerated().map { idx, word in
            if words.count >= 3 && idx == 1 {
                return makeRecognitionItem(
                    for: word,
                    preferredEnglishDistractors: preferredContextTerms,
                    poolMeanings: poolMeanings,
                    poolEnglishTerms: poolEnglish,
                    seed: baseSeed &+ UInt64(idx * 29),
                    preferReverseOrClozeVariant: !preferSilentShortMode,
                    contextHistory: history
                )
            }
            return makeRecallItem(for: word, quickCheck: false, contextHistory: history, purpose: .shieldUnlock)
        }
        guard includeSpeaking else { return coreItems }
        let speakingItems = words.prefix(2).map { makeSpeakingItem(for: $0, isDueReviewItem: true) }
        return coreItems + speakingItems
    }

    static func contextualPeerTerms(from words: [VocabularyWord]) -> [String] {
        var seen = Set<String>()
        var terms: [String] = []
        for word in words {
            let prompt = word.contextualPromptQuestion?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !prompt.isEmpty else { continue }
            let clean = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = normalizeContextualAnswer(clean)
            if !clean.isEmpty && seen.insert(norm).inserted {
                terms.append(clean)
            }
        }
        return terms
    }

    /// Chèn câu luyện lại sau khi trả lời sai/bỏ qua, trả về chỉ số vị trí vừa chèn (hoặc `nil` nếu đã đạt trần thử lại).
    @discardableResult
    static func reinsertContextualRetryItem(
        _ failedItem: ContextualExerciseItem,
        into queue: inout [ContextualExerciseItem],
        currentIndex: Int,
        poolMeanings: [String],
        poolEnglishTerms: [String],
        maxAttempts: Int = 2,
        contextHistory: SessionContextHistory? = nil,
        targetWordObject: VocabularyWord? = nil
    ) -> Int? {
        guard failedItem.attemptNumber < maxAttempts else { return nil }
        let refreshedOptions: [String]
        switch failedItem.mode {
        case .recognitionMeaning, .listeningChooseMeaning:
            refreshedOptions = generateMultipleChoiceOptions(for: failedItem.vietnameseMeaning, poolMeanings: poolMeanings)
        case .recognitionContext, .recognitionClozeChoice, .recognitionReverseWord, .collocationChoice, .listeningChooseWord, .listeningSentenceChooseWord:
            refreshedOptions = generateEnglishContextOptions(for: failedItem.expectedAnswer, poolTerms: poolEnglishTerms)
        case .errorCorrectionChoice, .passageContextChoice:
            refreshedOptions = failedItem.multipleChoiceOptions.shuffled()
        default:
            refreshedOptions = failedItem.multipleChoiceOptions
        }

        // Quy tắc 3 (§7): Khi người dùng sai một câu Cloze, lần retry PHẢI chuyển sang câu ngữ cảnh mới (hoặc chuyển recallTyping nếu hết câu)
        var nextMode = failedItem.mode
        var nextPromptTitle = failedItem.promptTitle
        var nextQuestionDisplay = failedItem.questionDisplay
        var nextClozeSentence = failedItem.clozeSentence
        var nextExampleTrans = failedItem.exampleTranslation
        var nextCompletedSentence = failedItem.completedSentence
        var nextCompletedTrans = failedItem.completedSentenceTranslation
        var nextHighlight = failedItem.highlightedAnswerInSentence
        var nextExpected = failedItem.expectedAnswer
        var nextAccepted = failedItem.acceptedAnswers
        var nextMaskedHint = failedItem.maskedHint
        var nextExampleID = failedItem.exampleID
        var nextFingerprint = failedItem.contextFingerprint
        var nextIsNovel = failedItem.isNovelContext

        if failedItem.mode == .recallCloze || failedItem.mode == .recognitionClozeChoice,
           let wordObj = targetWordObject {
            var excluded: Set<String> = []
            if let fp = failedItem.contextFingerprint {
                excluded.insert(fp)
            }
            if let completed = failedItem.completedSentence {
                excluded.insert(ContextSelector.contextFingerprint(for: completed))
            }
            if let fresh = ContextSelector.selectExample(
                for: wordObj,
                purpose: .retryRecall,
                sessionHistory: contextHistory,
                excludingFingerprints: excluded,
                requireSingleCloze: true
            ),
               let matchedForm = fresh.matchedSurfaceForm,
               let newCloze = ContextSelector.generateSingleClozeSentence(sentence: fresh.sentence, surfaceForm: matchedForm) {
                contextHistory?.record(wordID: wordObj.id, example: fresh, isIntro: false)
                let newCompleted = completedClozeSentence(from: newCloze, filledWith: matchedForm)
                let fb = resolveFeedbackSentences(for: wordObj, primarySentence: newCompleted, answerHighlight: matchedForm)
                let newTrans = fb.completedTranslation ?? (fresh.vietnameseTranslation.isEmpty ? nil : fresh.vietnameseTranslation)
                nextClozeSentence = newCloze
                nextQuestionDisplay = failedItem.mode == .recognitionClozeChoice ? newCloze : failedItem.questionDisplay
                nextExampleTrans = newTrans
                nextCompletedSentence = fb.completed
                nextCompletedTrans = newTrans
                nextHighlight = matchedForm
                nextExpected = matchedForm
                nextAccepted = Array(Set([matchedForm, wordObj.word] + wordObj.acceptedAnswers))
                nextMaskedHint = generateMaskedHint(for: matchedForm)
                nextExampleID = fresh.id
                nextFingerprint = fresh.contextFingerprint
                nextIsNovel = true
            } else if failedItem.mode == .recallCloze {
                nextMode = .recallTyping
                nextPromptTitle = "Tự nhớ lại từ hoặc cụm tiếng Anh (không dùng câu cũ)"
                nextQuestionDisplay = wordObj.vietnameseMeaning
                nextClozeSentence = nil
                nextExpected = wordObj.word
                nextAccepted = wordObj.acceptedAnswers
                nextHighlight = wordObj.word
                nextMaskedHint = generateMaskedHint(for: wordObj.word)
                nextExampleID = nil
                nextFingerprint = nil
                nextIsNovel = true
            }
        }

        let retryItem = ContextualExerciseItem(
            id: UUID(),
            wordID: failedItem.wordID,
            targetWord: failedItem.targetWord,
            vietnameseMeaning: failedItem.vietnameseMeaning,
            ipa: failedItem.ipa,
            ipaUK: failedItem.ipaUK,
            ipaUS: failedItem.ipaUS,
            partOfSpeech: failedItem.partOfSpeech,
            mode: nextMode,
            promptTitle: nextPromptTitle,
            questionDisplay: nextQuestionDisplay,
            clozeSentence: nextClozeSentence,
            audioPromptText: failedItem.audioPromptText,
            exampleTranslation: nextExampleTrans,
            completedSentence: nextCompletedSentence,
            completedSentenceTranslation: nextCompletedTrans,
            highlightedAnswerInSentence: nextHighlight,
            extraExampleSentence: failedItem.extraExampleSentence,
            extraExampleTranslation: failedItem.extraExampleTranslation,
            modelExampleSentence: failedItem.modelExampleSentence,
            usagePatternHint: failedItem.usagePatternHint,
            explanationHint: failedItem.explanationHint,
            comparisonNote: failedItem.comparisonNote,
            inSentenceExplanation: failedItem.inSentenceExplanation,
            expectedAnswer: nextExpected,
            acceptedAnswers: nextAccepted,
            multipleChoiceOptions: refreshedOptions,
            maskedHint: nextMaskedHint,
            isRetryAfterReveal: true,
            attemptNumber: failedItem.attemptNumber + 1,
            showVisualHint: failedItem.showVisualHint,
            isDueReviewItem: failedItem.isDueReviewItem,
            exampleID: nextExampleID,
            contextFingerprint: nextFingerprint,
            isNovelContext: nextIsNovel
        )

        let remainingCount = queue.count - (currentIndex + 1)
        if remainingCount <= 0 {
            queue.append(retryItem)
            return queue.count - 1
        } else {
            let insertAt = min(queue.count, currentIndex + 3)
            queue.insert(retryItem, at: insertAt)
            return insertAt
        }
    }

    /// Chính sách hoàn thành/luyện lại cho Shield Unlock Quiz:
    /// Khi đang mở khóa ứng dụng (`isShieldUnlockMode`), nếu trả lời sai hoặc bỏ qua ở lượt `< maxUnlockAttempts`
    /// thì câu đó chưa được tính hoàn thành mà được chèn lại vào hàng đợi để buộc trả lời lại.
    static func applyShieldUnlockRetryPolicy(
        for item: ContextualExerciseItem,
        result: ReviewResultType,
        isShieldUnlockMode: Bool,
        into queue: inout [ContextualExerciseItem],
        currentIndex: Int,
        poolMeanings: [String],
        poolEnglishTerms: [String],
        maxUnlockAttempts: Int = 3,
        contextHistory: SessionContextHistory? = nil,
        targetWordObject: VocabularyWord? = nil
    ) -> (completedItem: Bool, reinsertedAt: Int?) {
        guard isShieldUnlockMode, !result.isSuccess else {
            return (completedItem: true, reinsertedAt: nil)
        }
        guard item.attemptNumber < maxUnlockAttempts else {
            return (completedItem: true, reinsertedAt: nil)
        }
        let insertedAt = reinsertContextualRetryItem(
            item,
            into: &queue,
            currentIndex: currentIndex,
            poolMeanings: poolMeanings,
            poolEnglishTerms: poolEnglishTerms,
            maxAttempts: maxUnlockAttempts,
            contextHistory: contextHistory,
            targetWordObject: targetWordObject
        )
        return (completedItem: insertedAt == nil, reinsertedAt: insertedAt)
    }

    // MARK: - Combined New + Due Old Words Session Selection & Interleaved Queue

    static let defaultCombinedNewWordsCount = 3
    static let defaultCombinedDueReviewCount = 2

    struct CombinedSessionSelection {
        public let newWords: [VocabularyWord]
        public let dueReviewWords: [VocabularyWord]
        public let combinedWords: [VocabularyWord]
        public let preferredCEFRLevel: CEFRLevel?

        public init(
            newWords: [VocabularyWord],
            dueReviewWords: [VocabularyWord],
            preferredCEFRLevel: CEFRLevel?
        ) {
            self.newWords = newWords
            self.dueReviewWords = dueReviewWords
            var seen = Set<UUID>()
            var merged: [VocabularyWord] = []
            for word in newWords + dueReviewWords where seen.insert(word.id).inserted {
                merged.append(word)
            }
            self.combinedWords = merged
            self.preferredCEFRLevel = preferredCEFRLevel
        }
    }

    /// Chọn từ kết hợp cho buổi học:
    /// - Mức mặc định: 3 từ mới + 2 từ cũ đã học từ các Collection đang bật.
    /// - Nếu `includeSupplementaryLearnedIfNeeded == true`, khi chưa đủ từ quá hạn (`nextReviewAt <= now`), tự động lấy bù từ các từ đã học (`Familiar` / `Solid` / `Mastered`) để buổi học từ mới luôn có từ cũ trộn kèm.
    static func selectWordsForCombinedSession(
        from collections: [VocabularyTopic],
        standaloneWords: [VocabularyWord] = [],
        preferredCEFRLevel: CEFRLevel? = nil,
        maxNewCount: Int = defaultCombinedNewWordsCount,
        maxDueReviewCount: Int = defaultCombinedDueReviewCount,
        includeSupplementaryLearnedIfNeeded: Bool = false,
        now: Date = Date()
    ) -> CombinedSessionSelection {
        let enabledCollections = VocabularyRecommendationEngine.canonicalCollections(
            collections.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
        )
        let activeIDSet = Set(enabledCollections.map(\.id))

        var seenByID = Set<UUID>()
        var allCandidates: [VocabularyWord] = []
        for col in enabledCollections {
            for word in col.words where seenByID.insert(word.id).inserted {
                allCandidates.append(word)
            }
        }
        for word in standaloneWords where word.topics.isEmpty && seenByID.insert(word.id).inserted {
            allCandidates.append(word)
        }

        return selectWordsForCombinedSessionFromPool(
            candidates: allCandidates,
            activeCollections: enabledCollections,
            activeCollectionIDSet: activeIDSet,
            preferredCEFRLevel: preferredCEFRLevel,
            maxNewCount: maxNewCount,
            maxDueReviewCount: maxDueReviewCount,
            includeSupplementaryLearnedIfNeeded: includeSupplementaryLearnedIfNeeded,
            now: now
        )
    }

    @MainActor
    static func fetchWordsForCombinedSession(
        context: ModelContext,
        scopeCollection: VocabularyTopic? = nil,
        preferredCEFRLevel: CEFRLevel? = nil,
        maxNewCount: Int = defaultCombinedNewWordsCount,
        maxDueReviewCount: Int = defaultCombinedDueReviewCount,
        includeSupplementaryLearnedIfNeeded: Bool = false,
        now: Date = Date()
    ) -> CombinedSessionSelection {
        if let scopeCollection {
            let unique = deduplicateWordsByID(scopeCollection.words)
            var scopedResult = selectWordsForCombinedSessionFromPool(
                candidates: unique,
                activeCollections: [scopeCollection],
                activeCollectionIDSet: [scopeCollection.id],
                preferredCEFRLevel: preferredCEFRLevel,
                maxNewCount: maxNewCount,
                maxDueReviewCount: maxDueReviewCount,
                includeSupplementaryLearnedIfNeeded: includeSupplementaryLearnedIfNeeded,
                now: now
            )
            if includeSupplementaryLearnedIfNeeded && scopedResult.dueReviewWords.count < maxDueReviewCount {
                let exclude = Set(scopedResult.newWords.map(\.id) + scopedResult.dueReviewWords.map(\.id))
                let extraOld = fetchLearnedWordsForReviewMix(
                    context: context,
                    preferredCollection: scopeCollection,
                    excludingIDs: exclude,
                    count: maxDueReviewCount - scopedResult.dueReviewWords.count,
                    now: now
                )
                if !extraOld.isEmpty {
                    scopedResult = CombinedSessionSelection(
                        newWords: scopedResult.newWords,
                        dueReviewWords: scopedResult.dueReviewWords + extraOld,
                        preferredCEFRLevel: preferredCEFRLevel
                    )
                }
            }
            return scopedResult
        }

        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let activeTopics = VocabularyRecommendationEngine.canonicalCollections(
            allTopics.filter { $0.isAddedToLibrary && $0.isEnabledForStudy }
        )
        var selection = selectWordsForCombinedSession(
            from: activeTopics,
            standaloneWords: fetchStandaloneWords(context: context),
            preferredCEFRLevel: preferredCEFRLevel,
            maxNewCount: maxNewCount,
            maxDueReviewCount: maxDueReviewCount,
            includeSupplementaryLearnedIfNeeded: includeSupplementaryLearnedIfNeeded,
            now: now
        )
        if includeSupplementaryLearnedIfNeeded && selection.dueReviewWords.count < maxDueReviewCount {
            let exclude = Set(selection.newWords.map(\.id) + selection.dueReviewWords.map(\.id))
            let extraOld = fetchLearnedWordsForReviewMix(
                context: context,
                preferredCollection: nil,
                excludingIDs: exclude,
                count: maxDueReviewCount - selection.dueReviewWords.count,
                now: now
            )
            if !extraOld.isEmpty {
                selection = CombinedSessionSelection(
                    newWords: selection.newWords,
                    dueReviewWords: selection.dueReviewWords + extraOld,
                    preferredCEFRLevel: preferredCEFRLevel
                )
            }
        }
        return selection
    }

    /// Lấy nhanh các từ đã học (`Familiar` / `Solid` / `Mastered`) để trộn vào buổi học từ mới kể cả khi chưa tới ngày quá hạn `nextReviewAt`.
    @MainActor
    static func fetchLearnedWordsForReviewMix(
        context: ModelContext,
        preferredCollection: VocabularyTopic? = nil,
        excludingIDs: Set<UUID> = [],
        count: Int = 2,
        now: Date = Date()
    ) -> [VocabularyWord] {
        guard count > 0 else { return [] }
        let newRaw = WordMemoryLevel.newWord.rawValue
        let descriptor = FetchDescriptor<VocabularyWord>(
            predicate: #Predicate<VocabularyWord> { $0.memoryLevelRaw != nil && $0.memoryLevelRaw != newRaw }
        )
        var learnedPool = ((try? context.fetch(descriptor)) ?? []).filter {
            $0.memoryLevel != .newWord && !excludingIDs.contains($0.id) && $0.isEligibleForActiveStudy
        }
        if learnedPool.count < count {
            // Quét dự phòng các từ đã học theo repetitionLevel / learningStatusRaw (nếu memoryLevelRaw nil)
            let fallbackDesc = FetchDescriptor<VocabularyWord>(
                predicate: #Predicate<VocabularyWord> { $0.repetitionLevel > 0 }
            )
            let fallbackRows = ((try? context.fetch(fallbackDesc)) ?? []).filter {
                $0.memoryLevel != .newWord && !excludingIDs.contains($0.id) && $0.isEligibleForActiveStudy
            }
            var seen = Set(learnedPool.map(\.id))
            for w in fallbackRows where seen.insert(w.id).inserted {
                learnedPool.append(w)
            }
        }
        guard !learnedPool.isEmpty else { return [] }

        let prefID = preferredCollection?.id
        let sorted = learnedPool.sorted { lhs, rhs in
            // 1. Ưu tiên từ đang đến hạn trước
            let lDue = lhs.nextReviewAt <= now ? 0 : 1
            let rDue = rhs.nextReviewAt <= now ? 0 : 1
            if lDue != rDue { return lDue < rDue }

            // 2. Nếu đang mở một Collection cụ thể, ưu tiên từ cũ của Collection đó trước
            if let prefID {
                let lInCol = lhs.topics.contains(where: { $0.id == prefID }) ? 0 : 1
                let rInCol = rhs.topics.contains(where: { $0.id == prefID }) ? 0 : 1
                if lInCol != rInCol { return lInCol < rInCol }
            }

            // 3. Ưu tiên từ gắn Cần ôn thêm
            if lhs.isFlaggedForExtraReview != rhs.isFlaggedForExtraReview {
                return lhs.isFlaggedForExtraReview && !rhs.isFlaggedForExtraReview
            }

            // 4. Ưu tiên bậc Quen (Familiar) -> Vững (Solid) -> Thạo (Mastered) để củng cố từ mới vừa học xong ở các buổi trước
            func memOrder(_ level: WordMemoryLevel) -> Int {
                switch level {
                case .newWord: return 0
                case .familiar: return 1
                case .solid: return 2
                case .mastered: return 3
                }
            }
            let lMem = memOrder(lhs.memoryLevel)
            let rMem = memOrder(rhs.memoryLevel)
            if lMem != rMem { return lMem < rMem }

            // 5. Ưu tiên từ lâu chưa ôn hơn
            let lSeen = lhs.lastReviewedAt ?? lhs.learnedAt ?? lhs.createdAt
            let rSeen = rhs.lastReviewedAt ?? rhs.learnedAt ?? rhs.createdAt
            if lSeen != rSeen { return lSeen < rSeen }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        return Array(sorted.prefix(count))
    }

    @MainActor
    private static func fetchStandaloneWords(context: ModelContext) -> [VocabularyWord] {
        let rows = (try? context.fetch(FetchDescriptor<VocabularyWord>(sortBy: [SortDescriptor(\.createdAt, order: .forward)]))) ?? []
        return rows.filter { $0.topics.isEmpty }
    }

    private static func deduplicateWordsByID(_ words: [VocabularyWord]) -> [VocabularyWord] {
        var seen = Set<UUID>()
        return words.filter { seen.insert($0.id).inserted }
    }

    /// Nhận diện từ nối, liên từ, giới từ nối câu hoặc cụm dẫn diễn ngôn (VD: `because of`, `unlike`, `compared with`, `want to`, `tend to`...)
    /// để tránh việc một buổi học mới chỉ toàn các từ nối mà thiếu danh từ/động từ/tính từ chủ đề.
    static func isConnectorOrDiscourseWord(_ word: VocabularyWord) -> Bool {
        let cleanTerm = word.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let posLower = word.partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if posLower.contains("liên từ") || posLower.contains("conjunction")
            || posLower.contains("giới từ") || posLower.contains("preposition")
            || posLower.contains("từ nối") || posLower.contains("linking") {
            return true
        }

        let singleContentTermsInPDF: Set<String> = ["prioritise", "prioritize", "outweigh"]
        if word.sourceFile == "Huy_Forum_Vocabulary.pdf" && !singleContentTermsInPDF.contains(cleanTerm) {
            return true
        }

        let connectorTerms: Set<String> = [
            "although", "even though", "though", "despite", "in spite of",
            "however", "nevertheless", "nonetheless", "therefore", "thus", "hence",
            "moreover", "furthermore", "besides", "in addition", "additionally",
            "whereas", "while", "meanwhile", "otherwise", "instead", "instead of", "rather than",
            "because", "because of", "due to", "owing to", "thanks to", "as a result", "consequently",
            "lead to", "result from", "result in", "contribute to", "give way to",
            "unlike", "compared with", "compared to", "in contrast", "on the other hand",
            "the same as", "different from", "similar to", "so that", "in order to",
            "unless", "whether", "provided that", "as long as"
        ]
        if connectorTerms.contains(cleanTerm) {
            return true
        }
        return false
    }

    private static func lexicalPOSGroup(for word: VocabularyWord) -> String {
        if isConnectorOrDiscourseWord(word) { return "connector" }
        let pos = word.partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if pos.contains("danh từ") || pos.contains("noun") { return "noun" }
        if pos.contains("động từ") || pos.contains("verb") { return "verb" }
        if pos.contains("tính từ") || pos.contains("adj") { return "adjective" }
        if pos.contains("trạng từ") || pos.contains("adv") { return "adverb" }
        return word.word.contains(" ") ? "phrase" : "other"
    }

    private static func selectWordsForCombinedSessionFromPool(
        candidates: [VocabularyWord],
        activeCollections: [VocabularyTopic],
        activeCollectionIDSet: Set<UUID>,
        preferredCEFRLevel: CEFRLevel?,
        maxNewCount: Int,
        maxDueReviewCount: Int,
        includeSupplementaryLearnedIfNeeded: Bool = false,
        now: Date
    ) -> CombinedSessionSelection {
        let orderedCollections = VocabularyRecommendationEngine.canonicalCollections(activeCollections)
        let collectionRankByID: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: orderedCollections.enumerated().map { ($0.element.id, $0.offset) }
        )
        let standaloneSlot = orderedCollections.count

        func matchesCEFR(_ word: VocabularyWord) -> Bool {
            guard let preferredCEFRLevel else { return true }
            return CEFRLevelClassifier.effectiveCEFRLevel(for: word) == preferredCEFRLevel
        }

        func levelRank(_ word: VocabularyWord) -> Int {
            CEFRLevelClassifier.effectiveCEFRLevel(for: word).rawValue
        }

        func primarySlot(_ word: VocabularyWord) -> Int {
            let slots = word.topics.filter { activeCollectionIDSet.contains($0.id) }.compactMap { collectionRankByID[$0.id] }
            return slots.min() ?? standaloneSlot
        }

        func troubleScore(_ word: VocabularyWord) -> Int {
            let extra = word.isFlaggedForExtraReview ? 1_000_000 : 0
            return extra + word.incorrectCount + word.hintUsageCount + (word.lapseCount ?? 0)
        }

        // 1. Hàng từ mới: trộn đa dạng chủ đề + từ loại + tránh trùng nghĩa gần nhau
        var pickedNew: [VocabularyWord] = []
        if maxNewCount > 0 {
            var seenMeaningsInSession = Set<String>()
            let newCandidates = candidates.filter { $0.memoryLevel == .newWord && matchesCEFR($0) }
            let levelsToScan: [CEFRLevel] = preferredCEFRLevel.map { [$0] } ?? CEFRLevel.allCases
            let learnedAnchorCount = candidates.filter { $0.memoryLevel != .newWord }.count
            let maxAllowedConnectors = maxNewCount >= 3 ? max(1, maxNewCount / 4) : 0
            var pickedConnectorCount = 0
            var pickedNewIDs = Set<UUID>()

            func sortTopicBucket(_ list: [VocabularyWord]) -> [VocabularyWord] {
                list.sorted { lhs, rhs in
                    let lConn = isConnectorOrDiscourseWord(lhs) ? 1 : 0
                    let rConn = isConnectorOrDiscourseWord(rhs) ? 1 : 0
                    if lConn != rConn { return lConn < rConn }
                    let lRow = lhs.sourceRowID ?? Int.max
                    let rRow = rhs.sourceRowID ?? Int.max
                    if lRow != rRow { return lRow < rRow }
                    if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                    return lhs.id.uuidString < rhs.id.uuidString
                }
            }

            for level in levelsToScan {
                guard pickedNew.count < maxNewCount else { break }
                let tierWords = newCandidates.filter {
                    !pickedNewIDs.contains($0.id) && CEFRLevelClassifier.effectiveCEFRLevel(for: $0) == level
                }
                guard !tierWords.isEmpty else { continue }

                var rawBuckets: [[VocabularyWord]] = orderedCollections.compactMap { col in
                    let list = tierWords.filter { $0.topics.contains(where: { $0.id == col.id }) }
                    guard !list.isEmpty else { return nil }
                    return sortTopicBucket(list)
                }
                let standaloneBucket = tierWords.filter { $0.topics.isEmpty }
                if !standaloneBucket.isEmpty {
                    rawBuckets.append(sortTopicBucket(standaloneBucket))
                }
                guard !rawBuckets.isEmpty else { continue }

                // Xoay vòng vị trí bắt đầu theo tiến độ học để trải đều tất cả các chủ đề thay vì kẹt ở vài bộ đầu
                let bucketCount = rawBuckets.count
                let startOffset = (learnedAnchorCount * 5) % bucketCount
                let strideStep: Int = {
                    guard bucketCount > 2 else { return 1 }
                    for candidateStep in [5, 3, 7, 2, 1] {
                        var a = bucketCount
                        var b = candidateStep
                        while b != 0 {
                            let r = a % b
                            a = b
                            b = r
                        }
                        if a == 1 { return candidateStep }
                    }
                    return 1
                }()
                let buckets: [[VocabularyWord]] = (0..<bucketCount).map { i in
                    rawBuckets[(startOffset + i * strideStep) % bucketCount]
                }

                // Lượt 1: ưu tiên từ vựng nội dung thực chất & luân phiên khác từ loại (danh từ / động từ / tính từ)
                // Lượt 2 (dự phòng): cho phép lấy thêm từ nối nếu toàn bộ từ nội dung trong tầng này đã hết
                for allowOverflowConnectors in [false, true] {
                    guard pickedNew.count < maxNewCount else { break }
                    var cursors = [Int](repeating: 0, count: buckets.count)

                    while pickedNew.count < maxNewCount {
                        var progressed = false
                        let lastPOS = pickedNew.last.map { lexicalPOSGroup(for: $0) }

                        for idx in buckets.indices {
                            var scan = cursors[idx]
                            var chosenIndex: Int? = nil
                            var fallbackSamePOSIndex: Int? = nil

                            while scan < buckets[idx].count {
                                let candidate = buckets[idx][scan]
                                if pickedNewIDs.contains(candidate.id) {
                                    scan += 1
                                    continue
                                }
                                let isConn = isConnectorOrDiscourseWord(candidate)
                                if isConn && !allowOverflowConnectors && pickedConnectorCount >= maxAllowedConnectors {
                                    scan += 1
                                    continue
                                }
                                // Tránh xếp từ nối ở ngay từ đầu tiên khi còn từ nội dung khác
                                if isConn && !allowOverflowConnectors && pickedNew.isEmpty {
                                    scan += 1
                                    continue
                                }
                                let posGroup = lexicalPOSGroup(for: candidate)
                                let meaningKey = candidate.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                                let dupMeaning = meaningKey.count >= 5 && seenMeaningsInSession.contains(meaningKey)
                                if !allowOverflowConnectors && ((lastPOS != nil && posGroup == lastPOS) || dupMeaning) {
                                    if fallbackSamePOSIndex == nil {
                                        fallbackSamePOSIndex = scan
                                    }
                                    scan += 1
                                    continue
                                }
                                chosenIndex = scan
                                break
                            }

                            if let pickIdx = chosenIndex ?? fallbackSamePOSIndex {
                                let item = buckets[idx][pickIdx]
                                if pickIdx == cursors[idx] {
                                    cursors[idx] += 1
                                }
                                if pickedNewIDs.insert(item.id).inserted {
                                    pickedNew.append(item)
                                    let mk = item.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                                    if mk.count >= 5 {
                                        seenMeaningsInSession.insert(mk)
                                    }
                                    if isConnectorOrDiscourseWord(item) {
                                        pickedConnectorCount += 1
                                    }
                                    progressed = true
                                    if pickedNew.count == maxNewCount { break }
                                }
                            } else {
                                cursors[idx] = buckets[idx].count
                            }
                        }

                        if !progressed { break }
                    }
                }
            }
        }

        // 2. Hàng từ cũ đã học: ưu tiên từ đến hạn (`nextReviewAt <= now`) trước; nếu `includeSupplementaryLearnedIfNeeded == true` và chưa đủ `maxDueReviewCount`, lấy bù các từ đã học (`Familiar/Solid/Mastered`) để trộn cùng từ mới
        let newIDs = Set(pickedNew.map(\.id))
        var pickedDue: [VocabularyWord] = []
        if maxDueReviewCount > 0 {
            let dueCandidates = candidates
                .filter { $0.memoryLevel != .newWord && $0.nextReviewAt <= now && !newIDs.contains($0.id) && matchesCEFR($0) }
                .sorted { lhs, rhs in
                    let lLevel = levelRank(lhs)
                    let rLevel = levelRank(rhs)
                    if lLevel != rLevel { return lLevel < rLevel }
                    if lhs.nextReviewAt != rhs.nextReviewAt { return lhs.nextReviewAt < rhs.nextReviewAt }
                    let lTrouble = troubleScore(lhs)
                    let rTrouble = troubleScore(rhs)
                    if lTrouble != rTrouble { return lTrouble > rTrouble }
                    let lSlot = primarySlot(lhs)
                    let rSlot = primarySlot(rhs)
                    if lSlot != rSlot { return lSlot < rSlot }
                    return lhs.id.uuidString < rhs.id.uuidString
                }
            pickedDue = Array(dueCandidates.prefix(maxDueReviewCount))

            if includeSupplementaryLearnedIfNeeded && pickedDue.count < maxDueReviewCount {
                let alreadyPicked = newIDs.union(pickedDue.map(\.id))
                // Ưu tiên cùng CEFR trước, sau đó mở rộng sang mọi từ đã học trong pool nếu cấp CEFR hiện tại chưa có từ đã học
                let sameCEFRSupp = candidates.filter {
                    $0.memoryLevel != .newWord && !alreadyPicked.contains($0.id) && matchesCEFR($0)
                }
                let crossCEFRSupp = candidates.filter {
                    $0.memoryLevel != .newWord && !alreadyPicked.contains($0.id) && !matchesCEFR($0)
                }
                func sortSupplementary(_ list: [VocabularyWord]) -> [VocabularyWord] {
                    list.sorted { lhs, rhs in
                        let lTrouble = troubleScore(lhs)
                        let rTrouble = troubleScore(rhs)
                        if lTrouble != rTrouble { return lTrouble > rTrouble }
                        let lSeen = lhs.lastReviewedAt ?? lhs.learnedAt ?? lhs.createdAt
                        let rSeen = rhs.lastReviewedAt ?? rhs.learnedAt ?? rhs.createdAt
                        if lSeen != rSeen { return lSeen < rSeen }
                        return lhs.id.uuidString < rhs.id.uuidString
                    }
                }
                let combinedSupp = sortSupplementary(sameCEFRSupp) + sortSupplementary(crossCEFRSupp)
                for item in combinedSupp where pickedDue.count < maxDueReviewCount {
                    if !pickedDue.contains(where: { $0.id == item.id }) {
                        pickedDue.append(item)
                    }
                }
            }
        }

        return CombinedSessionSelection(
            newWords: pickedNew,
            dueReviewWords: pickedDue,
            preferredCEFRLevel: preferredCEFRLevel
        )
    }

    static func makeFamiliarizationItem(
        for word: VocabularyWord,
        contextHistory: SessionContextHistory? = nil
    ) -> ContextualExerciseItem {
        let introExample = ContextSelector.selectExample(
            for: word,
            purpose: .familiarization,
            sessionHistory: contextHistory,
            requireSingleCloze: false
        )
        if let introExample {
            contextHistory?.record(wordID: word.id, example: introExample, isIntro: true)
        }
        let feedback = resolveFeedbackSentences(
            for: word,
            primarySentence: introExample?.sentence,
            answerHighlight: word.word
        )
        let resolvedCompletedTrans = feedback.completedTranslation
            ?? (introExample?.vietnameseTranslation.isEmpty == false ? introExample?.vietnameseTranslation : nil)
        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: .familiarization,
            promptTitle: "Làm quen từ mới",
            questionDisplay: word.word,
            clozeSentence: nil,
            exampleTranslation: resolvedCompletedTrans ?? word.exampleTranslation,
            completedSentence: feedback.completed,
            completedSentenceTranslation: resolvedCompletedTrans,
            highlightedAnswerInSentence: word.word,
            extraExampleSentence: feedback.extra,
            extraExampleTranslation: feedback.extraTranslation,
            explanationHint: word.effectiveInSentenceExplanation,
            comparisonNote: word.effectiveUsageComparisonNote,
            inSentenceExplanation: word.effectiveInSentenceExplanation,
            expectedAnswer: word.word,
            acceptedAnswers: word.acceptedAnswers,
            multipleChoiceOptions: [],
            maskedHint: generateMaskedHint(for: word.word),
            attemptNumber: 1,
            showVisualHint: word.hasActiveIllustration,
            isDueReviewItem: false,
            exampleID: introExample?.id,
            contextFingerprint: introExample?.contextFingerprint,
            isNovelContext: true
        )
    }

    /// Tạo câu ôn cho từ cũ đã học đến hạn, luân phiên các dạng phù hợp và ưu tiên bài tự nhớ.
    static func makeDueReviewItem(
        for word: VocabularyWord,
        slotIndex: Int,
        hasAudio: Bool = true,
        preferredEnglishDistractors: [String] = [],
        poolMeanings: [String],
        poolEnglishTerms: [String],
        seed: UInt64
    ) -> ContextualExerciseItem {
        ExerciseSelector.makeAdaptiveReviewItem(
            for: word,
            slotIndex: slotIndex,
            hasAudio: hasAudio,
            preferredEnglishDistractors: preferredEnglishDistractors,
            poolMeanings: poolMeanings,
            poolEnglishTerms: poolEnglishTerms,
            seed: seed,
            isDueReviewItem: true
        )
    }

    /// Trộn xen kẽ làm quen từ mới, ôn từ cũ và quay lại kiểm tra nhận diện / tự nhớ từ vừa học trong cùng buổi.
    /// Ví dụ: làm quen A -> ôn X -> nhận diện A -> làm quen B -> tự nhớ A -> ôn Y -> ...
    static func buildCombinedInterleavedQueue(
        newWords: [VocabularyWord],
        dueReviewWords: [VocabularyWord],
        allPoolWords: [VocabularyWord],
        hasAudio: Bool = true,
        includeSpeaking: Bool = false,
        seed: UInt64? = nil
    ) -> [ContextualExerciseItem] {
        let poolSource = allPoolWords.isEmpty ? (newWords + dueReviewWords) : allPoolWords
        let poolMeanings = poolSource.map(\.vietnameseMeaning)
        let poolEnglish = poolSource.map(\.word)
        let preferredContextTerms = contextualPeerTerms(from: newWords + dueReviewWords + poolSource)
        let baseSeed = seed ?? 51

        let newTracks: [[ContextualExerciseItem]] = newWords.enumerated().map { idx, word in
            var steps: [ContextualExerciseItem] = []
            if word.needsFamiliarization {
                steps.append(makeFamiliarizationItem(for: word))
            }
            steps.append(
                makeRecognitionItem(
                    for: word,
                    preferredEnglishDistractors: preferredContextTerms,
                    poolMeanings: poolMeanings,
                    poolEnglishTerms: poolEnglish,
                    seed: baseSeed &+ UInt64(idx * 37 + 11),
                    preferReverseOrClozeVariant: (idx % 2 == 0)
                )
            )
            steps.append(makeRecallItem(for: word, quickCheck: false))
            // Chỉ gắn kiểm tra nói vào track nếu từ đã vượt qua New Word
            if includeSpeaking && word.memoryLevel != .newWord {
                steps.append(makeSpeakingItem(for: word))
            }
            return steps
        }

        var dueQueue: [ContextualExerciseItem] = dueReviewWords.enumerated().map { idx, word in
            makeDueReviewItem(
                for: word,
                slotIndex: idx,
                hasAudio: hasAudio,
                preferredEnglishDistractors: preferredContextTerms,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: baseSeed &+ UInt64(idx * 43 + 19)
            )
        }
        if includeSpeaking {
            let speakingForDue = dueReviewWords
                .filter { $0.memoryLevel != .newWord }
                .map { makeSpeakingItem(for: $0, isDueReviewItem: true) }
            dueQueue.append(contentsOf: speakingForDue)
        }

        if newTracks.isEmpty {
            return dueQueue
        }

        var result: [ContextualExerciseItem] = []
        var dueCursor = 0
        var activeTrackIndices: [Int] = []
        var nextTrackToIntroduce = 0
        var trackCursors = [Int](repeating: 0, count: newTracks.count)

        func popNextFromTrack(_ trackIdx: Int) -> Bool {
            guard trackCursors[trackIdx] < newTracks[trackIdx].count else { return false }
            let item = newTracks[trackIdx][trackCursors[trackIdx]]
            trackCursors[trackIdx] += 1
            result.append(item)
            return true
        }

        func appendDueIfAvailable(avoidWordID: UUID?) -> Bool {
            guard dueCursor < dueQueue.count else { return false }
            if let avoidWordID, dueQueue[dueCursor].wordID == avoidWordID,
               let swap = ((dueCursor + 1)..<dueQueue.count).first(where: { dueQueue[$0].wordID != avoidWordID }) {
                dueQueue.swapAt(dueCursor, swap)
            }
            result.append(dueQueue[dueCursor])
            dueCursor += 1
            return true
        }

        while nextTrackToIntroduce < newTracks.count
            || activeTrackIndices.contains(where: { trackCursors[$0] < newTracks[$0].count })
            || dueCursor < dueQueue.count {

            // 1. Đưa 1 từ mới kế tiếp vào (nếu còn)
            if nextTrackToIntroduce < newTracks.count {
                let tIdx = nextTrackToIntroduce
                nextTrackToIntroduce += 1
                if popNextFromTrack(tIdx) {
                    activeTrackIndices.append(tIdx)
                }
            }

            // 2. Xen ngay 1 từ cũ đến hạn (nếu còn)
            _ = appendDueIfAvailable(avoidWordID: result.last?.wordID)

            // 3. Cho bước tiếp theo của một từ mới đang học trước đó (khác wordID liền trước nếu có)
            let lastWordID = result.last?.wordID
            if let readyIdx = activeTrackIndices.first(where: { tIdx in
                trackCursors[tIdx] < newTracks[tIdx].count && newTracks[tIdx][trackCursors[tIdx]].wordID != lastWordID
            }) ?? activeTrackIndices.first(where: { trackCursors[$0] < newTracks[$0].count }) {
                _ = popNextFromTrack(readyIdx)
            }

            // 4. Nếu tất cả từ mới đã giới thiệu hết mà vẫn còn bước nhận diện/tự nhớ, đẩy nốt xen kẽ với due còn lại
            if nextTrackToIntroduce >= newTracks.count {
                if let anotherReady = activeTrackIndices.first(where: { tIdx in
                    trackCursors[tIdx] < newTracks[tIdx].count && newTracks[tIdx][trackCursors[tIdx]].wordID != result.last?.wordID
                }) {
                    _ = popNextFromTrack(anotherReady)
                }
            }
        }

        return result
    }
}

/// Snapshot phiên học đang dở để tiếp tục từ vị trí đã lưu khi đóng/mở lại app hoặc tránh đổi câu giữa chừng.
public struct ActiveLearningSessionSnapshot: Codable, Equatable, Sendable {
    public var sessionID: UUID
    public var title: String
    public var modeRaw: String
    public var scopeCollectionID: UUID?
    public var orderedWordIDs: [UUID]
    public var newWordIDs: [UUID]
    public var dueReviewWordIDs: [UUID]
    public var familiarizationWordIDs: [UUID]
    public var familiarizationIndex: Int
    public var isInFamiliarizationPhase: Bool
    public var queue: [ContextualExerciseItem]
    public var initialQueueCount: Int
    public var currentIndex: Int
    public var wordSessionFailCounts: [String: Int]
    public var familiarizedWordIDs: [UUID]
    public var independentRecalledWordIDs: [UUID]
    public var learnedNewWordIDs: [UUID]
    public var reviewedDueWordIDs: [UUID]
    public var extraReviewWordIDs: [UUID]
    public var submittedItemIDs: [UUID]
    public var preferredCEFRRaw: String?
    public var initialMemoryLevelsRaw: [String: String]
    public var resumeFamiliarizationAfterQuickCheck: Bool
    public var checkpointStartQueueIndex: Int?
    public var hasShownCheckpointGateInWave: Bool
    public var savedAt: Date

    public init(
        sessionID: UUID,
        title: String,
        modeRaw: String,
        scopeCollectionID: UUID? = nil,
        orderedWordIDs: [UUID],
        newWordIDs: [UUID] = [],
        dueReviewWordIDs: [UUID] = [],
        familiarizationWordIDs: [UUID],
        familiarizationIndex: Int,
        isInFamiliarizationPhase: Bool,
        queue: [ContextualExerciseItem],
        initialQueueCount: Int,
        currentIndex: Int,
        wordSessionFailCounts: [String: Int] = [:],
        familiarizedWordIDs: [UUID] = [],
        independentRecalledWordIDs: [UUID] = [],
        learnedNewWordIDs: [UUID] = [],
        reviewedDueWordIDs: [UUID] = [],
        extraReviewWordIDs: [UUID] = [],
        submittedItemIDs: [UUID] = [],
        preferredCEFRRaw: String? = nil,
        initialMemoryLevelsRaw: [String: String] = [:],
        resumeFamiliarizationAfterQuickCheck: Bool = false,
        checkpointStartQueueIndex: Int? = nil,
        hasShownCheckpointGateInWave: Bool = false,
        savedAt: Date = Date()
    ) {
        self.sessionID = sessionID
        self.title = title
        self.modeRaw = modeRaw
        self.scopeCollectionID = scopeCollectionID
        self.orderedWordIDs = orderedWordIDs
        self.newWordIDs = newWordIDs
        self.dueReviewWordIDs = dueReviewWordIDs
        self.familiarizationWordIDs = familiarizationWordIDs
        self.familiarizationIndex = familiarizationIndex
        self.isInFamiliarizationPhase = isInFamiliarizationPhase
        self.queue = queue
        self.initialQueueCount = initialQueueCount
        self.currentIndex = currentIndex
        self.wordSessionFailCounts = wordSessionFailCounts
        self.familiarizedWordIDs = familiarizedWordIDs
        self.independentRecalledWordIDs = independentRecalledWordIDs
        self.learnedNewWordIDs = learnedNewWordIDs
        self.reviewedDueWordIDs = reviewedDueWordIDs
        self.extraReviewWordIDs = extraReviewWordIDs
        self.submittedItemIDs = submittedItemIDs
        self.preferredCEFRRaw = preferredCEFRRaw
        self.initialMemoryLevelsRaw = initialMemoryLevelsRaw
        self.resumeFamiliarizationAfterQuickCheck = resumeFamiliarizationAfterQuickCheck
        self.checkpointStartQueueIndex = checkpointStartQueueIndex
        self.hasShownCheckpointGateInWave = hasShownCheckpointGateInWave
        self.savedAt = savedAt
    }

    private enum CodingKeys: String, CodingKey {
        case sessionID, title, modeRaw, scopeCollectionID, orderedWordIDs
        case newWordIDs, dueReviewWordIDs
        case familiarizationWordIDs, familiarizationIndex, isInFamiliarizationPhase
        case queue, initialQueueCount, currentIndex, wordSessionFailCounts
        case familiarizedWordIDs, independentRecalledWordIDs
        case learnedNewWordIDs, reviewedDueWordIDs
        case extraReviewWordIDs, submittedItemIDs, preferredCEFRRaw
        case initialMemoryLevelsRaw, resumeFamiliarizationAfterQuickCheck
        case checkpointStartQueueIndex, hasShownCheckpointGateInWave, savedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessionID = try c.decode(UUID.self, forKey: .sessionID)
        title = try c.decode(String.self, forKey: .title)
        modeRaw = try c.decode(String.self, forKey: .modeRaw)
        scopeCollectionID = try c.decodeIfPresent(UUID.self, forKey: .scopeCollectionID)
        orderedWordIDs = try c.decode([UUID].self, forKey: .orderedWordIDs)
        newWordIDs = try c.decodeIfPresent([UUID].self, forKey: .newWordIDs) ?? []
        dueReviewWordIDs = try c.decodeIfPresent([UUID].self, forKey: .dueReviewWordIDs) ?? []
        familiarizationWordIDs = try c.decodeIfPresent([UUID].self, forKey: .familiarizationWordIDs) ?? []
        familiarizationIndex = try c.decodeIfPresent(Int.self, forKey: .familiarizationIndex) ?? 0
        isInFamiliarizationPhase = try c.decodeIfPresent(Bool.self, forKey: .isInFamiliarizationPhase) ?? false
        queue = try c.decode([ContextualExerciseItem].self, forKey: .queue)
        initialQueueCount = try c.decode(Int.self, forKey: .initialQueueCount)
        currentIndex = try c.decode(Int.self, forKey: .currentIndex)
        wordSessionFailCounts = try c.decodeIfPresent([String: Int].self, forKey: .wordSessionFailCounts) ?? [:]
        familiarizedWordIDs = try c.decodeIfPresent([UUID].self, forKey: .familiarizedWordIDs) ?? []
        independentRecalledWordIDs = try c.decodeIfPresent([UUID].self, forKey: .independentRecalledWordIDs) ?? []
        learnedNewWordIDs = try c.decodeIfPresent([UUID].self, forKey: .learnedNewWordIDs) ?? []
        reviewedDueWordIDs = try c.decodeIfPresent([UUID].self, forKey: .reviewedDueWordIDs) ?? []
        extraReviewWordIDs = try c.decodeIfPresent([UUID].self, forKey: .extraReviewWordIDs) ?? []
        submittedItemIDs = try c.decodeIfPresent([UUID].self, forKey: .submittedItemIDs) ?? []
        preferredCEFRRaw = try c.decodeIfPresent(String.self, forKey: .preferredCEFRRaw)
        initialMemoryLevelsRaw = try c.decodeIfPresent([String: String].self, forKey: .initialMemoryLevelsRaw) ?? [:]
        resumeFamiliarizationAfterQuickCheck = try c.decodeIfPresent(Bool.self, forKey: .resumeFamiliarizationAfterQuickCheck) ?? false
        checkpointStartQueueIndex = try c.decodeIfPresent(Int.self, forKey: .checkpointStartQueueIndex)
        hasShownCheckpointGateInWave = try c.decodeIfPresent(Bool.self, forKey: .hasShownCheckpointGateInWave) ?? false
        savedAt = try c.decodeIfPresent(Date.self, forKey: .savedAt) ?? Date()
    }
}

public enum ActiveLearningSessionStore {
    public static let storageKey = "scrollingo_active_learning_session_v1"

    public static func save(_ snapshot: ActiveLearningSessionSnapshot, defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: storageKey)
        }
    }

    public static func load(defaults: UserDefaults = .standard) -> ActiveLearningSessionSnapshot? {
        guard let data = defaults.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(ActiveLearningSessionSnapshot.self, from: data) else {
            return nil
        }
        let hasRemainingWork = snapshot.isInFamiliarizationPhase
            ? snapshot.familiarizationIndex < snapshot.familiarizationWordIDs.count
            : snapshot.currentIndex < snapshot.queue.count
        return hasRemainingWork ? snapshot : nil
    }

    public static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}
