import Foundation
import SwiftData

/// 6 cấp độ CEFR chuẩn cho xếp thứ tự ưu tiên A1 → C2.
/// Chỉ parse từ giá trị có sẵn (`parseStrict`), tuyệt đối không tự gán khi thiếu hoặc lạ.
public enum CEFRLevel: Int, CaseIterable, Comparable, Codable, Sendable, Identifiable {
    case a1 = 0
    case a2 = 1
    case b1 = 2
    case b2 = 3
    case c1 = 4
    case c2 = 5

    public var id: Int { rawValue }

    public var code: String {
        switch self {
        case .a1: return "A1"
        case .a2: return "A2"
        case .b1: return "B1"
        case .b2: return "B2"
        case .c1: return "C1"
        case .c2: return "C2"
        }
    }

    public var vietnameseTitle: String {
        switch self {
        case .a1: return "Khởi đầu"
        case .a2: return "Sơ cấp"
        case .b1: return "Trung cấp"
        case .b2: return "Trên trung cấp"
        case .c1: return "Cao cấp"
        case .c2: return "Thành thạo"
        }
    }

    public var shortVietnameseTitle: String {
        switch self {
        case .a1: return "Khởi đầu"
        case .a2: return "Sơ cấp"
        case .b1: return "Trung cấp"
        case .b2: return "Trên TC"
        case .c1: return "Cao cấp"
        case .c2: return "Thành thạo"
        }
    }

    public var accentHex: UInt32 {
        switch self {
        case .a1: return 0x22C55E
        case .a2: return 0x0EA5E9
        case .b1: return 0x2563EB
        case .b2: return 0x6366F1
        case .c1: return 0xF97316
        case .c2: return 0x9333EA
        }
    }

    public static func < (lhs: CEFRLevel, rhs: CEFRLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Parse nghiêm ngặt chỉ nhận đúng A1..C2; chuỗi rỗng hoặc giá trị lạ trả về `nil`.
    public static func parseStrict(_ raw: String?) -> CEFRLevel? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
              !trimmed.isEmpty else {
            return nil
        }
        switch trimmed {
        case "A1": return .a1
        case "A2": return .a2
        case "B1": return .b1
        case "B2": return .b2
        case "C1": return .c1
        case "C2": return .c2
        default: return nil
        }
    }
}

/// Trạng thái làm quen từ mới trước khi vào Active Recall Quiz (V19.0 §3 & §4)
public enum FamiliarizationState: String, Codable, CaseIterable, Sendable {
    case unseen = "unseen"
    case introduced = "introduced"
    case readyForPractice = "readyForPractice"
}

/// 4 cấp độ ghi nhớ chuẩn cho Collection Detail (V17.0 §4.1 & §8):
/// 1. New Word -> 2. Familiar -> 3. Solid -> 4. Mastered
public enum WordMemoryLevel: String, Codable, CaseIterable, Sendable, Identifiable {
    case newWord  = "New Word"
    case familiar = "Familiar"
    case solid    = "Solid"
    case mastered = "Mastered"

    public var id: String { rawValue }

    public var displayTitle: String { rawValue }

    public var vietnameseTitle: String {
        switch self {
        case .newWord: return "Từ mới"
        case .familiar: return "Quen"
        case .solid: return "Vững"
        case .mastered: return "Thạo"
        }
    }

    public var fullVietnameseTitle: String {
        switch self {
        case .newWord: return "Từ mới"
        case .familiar: return "Làm quen"
        case .solid: return "Nhớ vững"
        case .mastered: return "Thành thạo"
        }
    }
}

/// Cấp độ làm chủ từ vựng theo lộ trình 3 bước & SRS (V15.0 §7)
public enum VocabularyMasteryLevel: String, Codable, CaseIterable, Sendable {
    case new = "new"
    case learning = "learning"
    case learned = "learned"
    case mastered = "mastered"

    public var vietnameseTitle: String {
        switch self {
        case .new: return "Chưa học"
        case .learning: return "Đang làm quen & luyện"
        case .learned: return "Đã nhớ"
        case .mastered: return "Thành thạo lâu dài"
        }
    }
}

/// Các hình thức học trong Three-Stage Mastery Engine (V15.0 §5)
public enum LearningStageType: String, Codable, CaseIterable, Sendable, Identifiable {
    case multipleChoice = "multipleChoice"
    case writing = "writing"
    case speaking = "speaking"

    public var id: String { rawValue }

    public var vietnameseTitle: String {
        switch self {
        case .multipleChoice: return "Trắc nghiệm nghĩa"
        case .writing: return "Gõ từ tiếng Anh"
        case .speaking: return "Luyện phát âm"
        }
    }

    public var shortBadgeTitle: String {
        switch self {
        case .multipleChoice: return "Bước 1: Trắc nghiệm"
        case .writing: return "Bước 2: Viết từ"
        case .speaking: return "Bước 3: Phát âm"
        }
    }

    public var iconName: String {
        switch self {
        case .multipleChoice: return "list.bullet.rectangle.portrait.fill"
        case .writing: return "keyboard.fill"
        case .speaking: return "mic.fill"
        }
    }
}

@Model
public final class VocabularyWord {
    @Attribute(.unique) public var id: UUID
    public var word: String
    public var partOfSpeech: String // noun, verb, adjective, adverb, idiom
    public var ipa: String
    public var vietnameseMeaning: String
    public var englishDefinition: String?
    public var exampleSentence: String
    public var exampleTranslation: String
    public var isFavorite: Bool

    // Spaced Repetition Metrics
    public var learningStatusRaw: String // "new", "learning", "reviewing", "mastered"
    public var repetitionLevel: Int // 0 to 5
    public var intervalDays: Int
    public var correctCount: Int
    public var incorrectCount: Int
    public var hintUsageCount: Int

    // Three-Stage Mastery Engine Fields (V15.0/V17.0 — Optional for lightweight SwiftData migration)
    public var multipleChoicePassed: Bool?
    public var writingPassed: Bool?
    public var speakingPassed: Bool?
    public var learnedAt: Date?
    public var lapseCount: Int?
    public var cefrLevel: String?
    public var topicTagsRaw: String? // V17.0 §6: Các nhãn Topic tự tạo phân cách bằng dấu phẩy (tách bạch với Collection)

    // V19.0 Familiarization & 6-Layer Science-Informed Fields (Optional for lightweight SwiftData migration)
    public var familiarizationStateRaw: String?
    public var introducedAt: Date?
    public var collocationsRaw: String?
    public var commonMistakeTip: String?
    public var grammarPattern: String?
    public var registerTag: String?
    public var writingExampleSentence: String?
    public var writingExampleTranslation: String?
    public var correctStreak: Int?
    public var senseIdentifier: String?
    public var mcFailCount: Int?
    public var writingFailCount: Int?
    public var speakingFailCount: Int?
    public var isMarkedNotRememberedInSession: Bool?
    public var lastEscalatedSessionID: String?

    // V21.0 Scrollingo Visual Vocabulary Metadata (Optional for lightweight SwiftData migration)
    public var illustrationSenseKey: String?
    public var customIllustrationFilename: String?
    public var isIllustrationDisabled: Bool?
    public var illustrationNeedsReview: Bool?

    // V23.0 ForumFlash Provenance & Rich Usage Fields (Optional for lightweight SwiftData migration)
    public var usagePattern: String?
    public var additionalExamplesRaw: String?
    public var sourceID: String?
    public var sourceName: String?
    public var sourceFile: String?
    public var sourceRowID: Int?
    public var sourceVersion: String?
    public var importedAt: Date?
    public var isUserCustomized: Bool?

    // V30.0 Contextual Learning, Priority Queue & Unified SRS Fields (Optional for lightweight SwiftData migration)
    public var memoryLevelRaw: String?
    public var needsExtraReview: Bool?
    public var spacedRecallSuccessCount: Int?
    public var lastSpacedPromotionAt: Date?
    public var recognitionCorrectCount: Int?
    public var selfReportedKnownAt: Date?
    public var inSentenceExplanation: String?
    public var usageComparisonNote: String?
    public var acceptedAnswersRaw: String?
    public var contextualPromptQuestion: String?
    public var contextualClozeSentence: String?
    public var contextualClozeAnswer: String?

    // V31.0 UK/US IPA & Provenance Fields (Optional for lightweight SwiftData migration)
    public var ipaUK: String?
    public var ipaUS: String?
    public var ipaSource: String?

    // V53.0 Learning Engine V2 & Dynamic Context Fields (Optional for lightweight SwiftData migration)
    public var distinctRecallContextHashesRaw: String?
    public var lastDemotedSessionID: String?
    public var recentExampleHistoryRaw: String?
    public var skillProfileJSON: String?

    // Timestamps
    public var createdAt: Date
    public var lastReviewedAt: Date?
    public var nextReviewAt: Date

    // Relationships
    public var topics: [VocabularyTopic]

    @Relationship(deleteRule: .cascade, inverse: \ReviewRecord.word)
    public var reviewRecords: [ReviewRecord]

    public init(
        id: UUID = UUID(),
        word: String,
        partOfSpeech: String,
        ipa: String,
        vietnameseMeaning: String,
        englishDefinition: String? = nil,
        exampleSentence: String = "",
        exampleTranslation: String = "",
        isFavorite: Bool = false,
        learningStatusRaw: String = "new",
        repetitionLevel: Int = 0,
        intervalDays: Int = 0,
        correctCount: Int = 0,
        incorrectCount: Int = 0,
        hintUsageCount: Int = 0,
        multipleChoicePassed: Bool? = nil,
        writingPassed: Bool? = nil,
        speakingPassed: Bool? = nil,
        learnedAt: Date? = nil,
        lapseCount: Int? = 0,
        cefrLevel: String? = nil,
        topicTagsRaw: String? = nil,
        familiarizationStateRaw: String? = nil,
        introducedAt: Date? = nil,
        collocationsRaw: String? = nil,
        commonMistakeTip: String? = nil,
        grammarPattern: String? = nil,
        registerTag: String? = nil,
        writingExampleSentence: String? = nil,
        writingExampleTranslation: String? = nil,
        correctStreak: Int? = nil,
        senseIdentifier: String? = nil,
        mcFailCount: Int? = nil,
        writingFailCount: Int? = nil,
        speakingFailCount: Int? = nil,
        isMarkedNotRememberedInSession: Bool? = nil,
        lastEscalatedSessionID: String? = nil,
        illustrationSenseKey: String? = nil,
        customIllustrationFilename: String? = nil,
        isIllustrationDisabled: Bool? = nil,
        illustrationNeedsReview: Bool? = nil,
        usagePattern: String? = nil,
        additionalExamplesRaw: String? = nil,
        sourceID: String? = nil,
        sourceName: String? = nil,
        sourceFile: String? = nil,
        sourceRowID: Int? = nil,
        sourceVersion: String? = nil,
        importedAt: Date? = nil,
        isUserCustomized: Bool? = nil,
        memoryLevelRaw: String? = nil,
        needsExtraReview: Bool? = nil,
        spacedRecallSuccessCount: Int? = nil,
        lastSpacedPromotionAt: Date? = nil,
        recognitionCorrectCount: Int? = nil,
        selfReportedKnownAt: Date? = nil,
        inSentenceExplanation: String? = nil,
        usageComparisonNote: String? = nil,
        acceptedAnswersRaw: String? = nil,
        contextualPromptQuestion: String? = nil,
        contextualClozeSentence: String? = nil,
        contextualClozeAnswer: String? = nil,
        ipaUK: String? = nil,
        ipaUS: String? = nil,
        ipaSource: String? = nil,
        distinctRecallContextHashesRaw: String? = nil,
        lastDemotedSessionID: String? = nil,
        recentExampleHistoryRaw: String? = nil,
        skillProfileJSON: String? = nil,
        createdAt: Date = Date(),
        lastReviewedAt: Date? = nil,
        nextReviewAt: Date = Date(),
        topics: [VocabularyTopic] = [],
        reviewRecords: [ReviewRecord] = []
    ) {
        self.id = id
        self.word = word
        self.partOfSpeech = partOfSpeech
        self.ipa = ipa
        self.vietnameseMeaning = vietnameseMeaning
        self.englishDefinition = englishDefinition
        self.exampleSentence = exampleSentence
        self.exampleTranslation = exampleTranslation
        self.isFavorite = isFavorite
        self.learningStatusRaw = learningStatusRaw
        self.repetitionLevel = repetitionLevel
        self.intervalDays = intervalDays
        self.correctCount = correctCount
        self.incorrectCount = incorrectCount
        self.hintUsageCount = hintUsageCount

        // Nếu khởi tạo từ mẫu ở trạng thái reviewing / mastered và chưa truyền cờ 3 bước, đồng bộ hợp lý
        let defaultPassed = (learningStatusRaw == "reviewing" || learningStatusRaw == "mastered")
        self.multipleChoicePassed = multipleChoicePassed ?? (defaultPassed ? true : false)
        self.writingPassed = writingPassed ?? (defaultPassed ? true : false)
        self.speakingPassed = speakingPassed ?? (defaultPassed ? true : false)
        self.learnedAt = learnedAt ?? (defaultPassed ? createdAt : nil)
        self.lapseCount = lapseCount ?? 0
        self.cefrLevel = cefrLevel
        self.topicTagsRaw = topicTagsRaw
        self.familiarizationStateRaw = familiarizationStateRaw
        self.introducedAt = introducedAt
        self.collocationsRaw = collocationsRaw
        self.commonMistakeTip = commonMistakeTip
        self.grammarPattern = grammarPattern
        self.registerTag = registerTag
        self.writingExampleSentence = writingExampleSentence
        self.writingExampleTranslation = writingExampleTranslation
        self.correctStreak = correctStreak
        self.senseIdentifier = senseIdentifier
        self.mcFailCount = mcFailCount
        self.writingFailCount = writingFailCount
        self.speakingFailCount = speakingFailCount
        self.isMarkedNotRememberedInSession = isMarkedNotRememberedInSession
        self.lastEscalatedSessionID = lastEscalatedSessionID
        self.illustrationSenseKey = illustrationSenseKey
        self.customIllustrationFilename = customIllustrationFilename
        self.isIllustrationDisabled = isIllustrationDisabled
        self.illustrationNeedsReview = illustrationNeedsReview
        self.usagePattern = usagePattern
        self.additionalExamplesRaw = additionalExamplesRaw
        self.sourceID = sourceID
        self.sourceName = sourceName
        self.sourceFile = sourceFile
        self.sourceRowID = sourceRowID
        self.sourceVersion = sourceVersion
        self.importedAt = importedAt
        self.isUserCustomized = isUserCustomized
        self.memoryLevelRaw = memoryLevelRaw
        self.needsExtraReview = needsExtraReview
        self.spacedRecallSuccessCount = spacedRecallSuccessCount
        self.lastSpacedPromotionAt = lastSpacedPromotionAt
        self.recognitionCorrectCount = recognitionCorrectCount
        self.selfReportedKnownAt = selfReportedKnownAt
        self.inSentenceExplanation = inSentenceExplanation
        self.usageComparisonNote = usageComparisonNote
        self.acceptedAnswersRaw = acceptedAnswersRaw
        self.contextualPromptQuestion = contextualPromptQuestion
        self.contextualClozeSentence = contextualClozeSentence
        self.contextualClozeAnswer = contextualClozeAnswer
        self.ipaUK = ipaUK
        self.ipaUS = ipaUS
        self.ipaSource = ipaSource
        self.distinctRecallContextHashesRaw = distinctRecallContextHashesRaw
        self.lastDemotedSessionID = lastDemotedSessionID
        self.recentExampleHistoryRaw = recentExampleHistoryRaw
        self.skillProfileJSON = skillProfileJSON

        self.createdAt = createdAt
        self.lastReviewedAt = lastReviewedAt
        self.nextReviewAt = nextReviewAt
        self.topics = topics
        self.reviewRecords = reviewRecords
    }
}

// MARK: - Three-Stage Mastery & Collection Eligibility Helpers (V15.0 §4.1, §6, §7)
public extension VocabularyWord {
    /// Trạng thái thực tế của Stage 1: Multiple Choice
    var isMultipleChoicePassed: Bool {
        get {
            if let val = multipleChoicePassed { return val }
            return learningStatusRaw == "reviewing" || learningStatusRaw == "mastered"
        }
        set { multipleChoicePassed = newValue }
    }

    /// Trạng thái thực tế của Stage 2: Writing
    var isWritingPassed: Bool {
        get {
            if let val = writingPassed { return val }
            return learningStatusRaw == "reviewing" || learningStatusRaw == "mastered"
        }
        set { writingPassed = newValue }
    }

    /// Trạng thái thực tế của Stage 3: Speaking
    var isSpeakingPassed: Bool {
        get {
            if let val = speakingPassed { return val }
            return learningStatusRaw == "reviewing" || learningStatusRaw == "mastered"
        }
        set { speakingPassed = newValue }
    }

    /// Số bước đã hoàn thành trong 3 bước (0...3)
    var completedStageCount: Int {
        (isMultipleChoicePassed ? 1 : 0) + (isWritingPassed ? 1 : 0) + (isSpeakingPassed ? 1 : 0)
    }

    /// Quy tắc cốt lõi (§5 & §6): Chỉ được tính là "Đã học" khi hoàn thành đủ cả 3 stage
    /// `multipleChoicePassed && writingPassed && speakingPassed`
    var hasCompletedAllThreeStages: Bool {
        isMultipleChoicePassed && isWritingPassed && isSpeakingPassed
    }

    /// Cấp độ CEFR chuẩn A1–C2 được parse nghiêm ngặt từ `cefrLevel` (nil nếu thiếu hoặc lạ).
    var parsedCEFRLevel: CEFRLevel? {
        CEFRLevel.parseStrict(cefrLevel)
    }

    /// True nếu `cefrLevel` có chữ nhưng không thuộc A1..C2 (được ghi nhận kiểm tra dữ liệu, không tự sửa).
    var hasUnrecognizedCEFRLevel: Bool {
        guard let trimmed = cefrLevel?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return false
        }
        return CEFRLevel.parseStrict(trimmed) == nil
    }

    /// Dấu nhắc ưu tiên "Cần ôn thêm", có thể đi cùng bất kỳ trạng thái nào (New Word / Familiar / Solid / Mastered).
    var isFlaggedForExtraReview: Bool {
        (needsExtraReview ?? false) || (isMarkedNotRememberedInSession ?? false)
    }

    /// Danh sách đáp án tương đương đã kiểm tra cho bài điền/tự nhớ.
    var acceptedAnswers: [String] {
        guard let raw = acceptedAnswersRaw, !raw.isEmpty else { return [] }
        return raw
            .components(separatedBy: "|")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Giải thích ngắn "Trong câu này" vì sao dùng từ/cụm trong câu ví dụ.
    var effectiveInSentenceExplanation: String? {
        if let specific = inSentenceExplanation?.trimmingCharacters(in: .whitespacesAndNewlines), !specific.isEmpty {
            return specific
        }
        let fallback = explanationText
        return fallback.isEmpty ? nil : fallback
    }

    /// Ghi chú "So sánh cách dùng" khi có cụm gần nghĩa hoặc lỗi dễ nhầm.
    var effectiveUsageComparisonNote: String? {
        if let note = usageComparisonNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            return note
        }
        if let tip = commonMistakeTip?.trimmingCharacters(in: .whitespacesAndNewlines), !tip.isEmpty {
            return tip
        }
        return HuyForumPDFWorkbookCatalog.contextualGuide(for: self)?.sectionOverview.keyDistinctionDetail
    }

    /// Trạng thái Đã học từ Familiar trở lên (Familiar, Solid hoặc Mastered).
    var isLearned: Bool {
        memoryLevel != .newWord
    }

    /// Cấp độ làm chủ chuẩn: New / Learning / Learned / Mastered
    var masteryLevel: VocabularyMasteryLevel {
        if memoryLevel == .mastered {
            return .mastered
        }
        if isLearned {
            return .learned
        }
        if completedStageCount > 0
            || correctCount > 0
            || incorrectCount > 0
            || repetitionLevel > 0
            || (recognitionCorrectCount ?? 0) > 0
            || learningStatusRaw == "learning"
            || familiarizationState != .unseen {
            return .learning
        }
        return .new
    }

    /// 4 cấp độ nhớ chuẩn:
    /// 1. New Word: chưa có lần tự nhớ đúng độc lập đạt yêu cầu.
    /// 2. Familiar: đã có ít nhất 1 lần tự nhớ đúng độc lập (nhập/điền/kiểm tra nhanh) trước khi xem đáp án và không gợi ý.
    /// 3. Solid: có kết quả tự nhớ đúng độc lập qua các lượt ôn cách nhau.
    /// 4. Mastered: duy trì kết quả tự nhớ tốt qua các khoảng ôn dài hơn (vẫn có thể đến hạn ôn).
    /// Bản ghi cũ có `memoryLevelRaw == nil` giữ nguyên trạng thái đã lưu.
    var memoryLevel: WordMemoryLevel {
        if let raw = memoryLevelRaw, let stored = WordMemoryLevel(rawValue: raw) {
            return stored
        }
        let isLegacyLearned = hasCompletedAllThreeStages
            || learningStatusRaw == "reviewing"
            || learningStatusRaw == "mastered"
        guard isLegacyLearned else {
            return .newWord
        }
        if repetitionLevel >= 5 || learningStatusRaw == "mastered" {
            return .mastered
        }
        if repetitionLevel == 4 {
            return .solid
        }
        return .familiar
    }

    /// Hồ sơ 5 kỹ năng hiện tại (Recognition, Active Recall, Listening, Context Usage, Pronunciation).
    var skillProfile: WordSkillProfile {
        SkillTracker.resolvedProfile(for: self)
    }

    /// Giải thích ngắn gọn cho từ vựng (§4.2 & §4.3 — sử dụng `englishDefinition` để lưu giải thích tiếng Việt hoặc Anh)
    var explanationText: String {
        get {
            if let def = englishDefinition?.trimmingCharacters(in: .whitespacesAndNewlines), !def.isEmpty {
                return def
            }
            return ""
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            englishDefinition = trimmed.isEmpty ? nil : trimmed
        }
    }

    /// Danh sách nhãn Topic phân loại của từ (§6 V17.0 — độc lập với Collection)
    var topicTags: [String] {
        get {
            guard let raw = topicTagsRaw, !raw.isEmpty else { return [] }
            return raw
                .components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            var unique: [String] = []
            for tag in newValue {
                let t = tag.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                if !unique.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
                    unique.append(t)
                }
            }
            topicTagsRaw = unique.isEmpty ? nil : unique.joined(separator: ", ")
        }
    }

    /// Hiển thị từ loại tiếng Việt đầy đủ, rõ ràng (không viết tắt n./v./adj./adv. và không gộp lẫn); rỗng nếu thiếu dữ liệu hoặc bị gộp sai.
    var displayPartOfSpeech: String {
        LexicalMetadataResolver.resolvePartOfSpeech(for: self).verifiedVietnameseName
    }

    /// Hiển thị từ loại tiếng Việt đầy đủ hoặc thông báo trung thực khi chưa có từ loại đã xác minh (§6).
    var displayPartOfSpeechOrPlaceholder: String {
        LexicalMetadataResolver.resolvePartOfSpeech(for: self).displayLabel
    }

    /// Mô tả đầy đủ từ loại tiếng Việt cùng các đặc điểm ngữ pháp đã xác minh từ dữ liệu nguồn (§2).
    var lexicalPartOfSpeechDescriptor: PartOfSpeechDescriptor {
        LexicalMetadataResolver.resolvePartOfSpeech(for: self)
    }

    /// Phân giải phiên âm Anh–Mỹ (US) và Anh–Anh (UK) giữ nguyên ký hiệu IPA nguồn đã xác minh (§3 & §6).
    func lexicalPronunciationDescriptor(exampleSentence overrideSentence: String? = nil) -> PronunciationDescriptor {
        LexicalMetadataResolver.resolvePronunciation(for: self, overrideSentence: overrideSentence)
    }

    /// Dòng tóm tắt ngắn gọn chuẩn §4.2: `Part of Speech · CEFR · Vietnamese Meaning` (bỏ CEFR nếu trống)
    var compactMetadataLine: String {
        var parts: [String] = []
        let pos = displayPartOfSpeech
        if !pos.isEmpty { parts.append(pos) }
        if let cefr = cefrLevel?.trimmingCharacters(in: .whitespacesAndNewlines), !cefr.isEmpty {
            parts.append(cefr.uppercased())
        }
        let meaning = vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        if !meaning.isEmpty { parts.append(meaning) }
        return parts.joined(separator: " · ")
    }

    /// Khi người dùng chỉnh sửa spelling (`word`) hoặc nghĩa tiếng Việt (`vietnameseMeaning`) (§7 V17.0):
    /// Đánh giá lại tiến độ các stage liên quan để không âm thầm giữ Passed sai.
    func invalidateStagesForCoreContentEdit(oldWord: String, oldMeaning: String) {
        let wordChanged = oldWord.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() !=
            word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let meaningChanged = oldMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() !=
            vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if wordChanged {
            isWritingPassed = false
            isSpeakingPassed = false
        }
        if meaningChanged {
            isMultipleChoicePassed = false
            isWritingPassed = false
        }
        if wordChanged || meaningChanged {
            learnedAt = nil
            familiarizationStateRaw = FamiliarizationState.unseen.rawValue
            introducedAt = nil
            illustrationNeedsReview = true
            illustrationSenseKey = nil
            memoryLevelRaw = WordMemoryLevel.newWord.rawValue
            spacedRecallSuccessCount = 0
            lastSpacedPromotionAt = nil
            needsExtraReview = false
            isMarkedNotRememberedInSession = false
            distinctRecallContextHashesRaw = nil
            lastDemotedSessionID = nil
            recentExampleHistoryRaw = nil
            if meaningChanged {
                senseIdentifier = nil
            }
            if wordChanged && meaningChanged {
                repetitionLevel = 0
                learningStatusRaw = "new"
            } else {
                if repetitionLevel > 1 {
                    repetitionLevel = 1
                }
                learningStatusRaw = "learning"
            }
        }
    }

    // MARK: - V21.0 Visual Vocabulary & Sense Key Helpers

    /// Hash FNV-1a 64-bit ổn định qua mọi lần chạy app (thay cho Swift `hashValue` vốn đổi mỗi lần khởi chạy)
    private static func stableFNV1aHex(_ string: String) -> String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(format: "%08llx", hash & 0xFFFF_FFFF)
    }

    /// Khóa định danh riêng cho từng nghĩa (`WordSense`) nhằm cô lập hình minh họa giữa các nghĩa khác nhau (ví dụ `bank` ngân hàng vs bờ sông — TC08)
    var effectiveSenseKey: String {
        if let customKey = illustrationSenseKey?.trimmingCharacters(in: .whitespacesAndNewlines), !customKey.isEmpty {
            return customKey
        }
        if let senseID = senseIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines), !senseID.isEmpty {
            return senseID
        }
        let cleanWord = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanPOS = partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanMeaning = vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "\(cleanWord).\(cleanPOS).\(Self.stableFNV1aHex(cleanMeaning))"
    }

    var hasActiveIllustration: Bool {
        !(isIllustrationDisabled ?? false) && !(illustrationNeedsReview ?? false)
    }

    // MARK: - V23.0 ForumFlash Examples & Usage Pattern Helpers

    /// Tách chuỗi ví dụ dạng `"English sentence :: Bản dịch tiếng Việt"` nếu có, giữ tương thích với chuỗi chỉ có tiếng Anh.
    static func parsePairedExample(_ raw: String) -> (sentence: String, translation: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("", nil) }
        if let range = trimmed.range(of: "::") {
            let eng = String(trimmed[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let vi = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            return (eng.isEmpty ? trimmed : eng, vi.isEmpty ? nil : vi)
        }
        return (trimmed, nil)
    }

    /// Toàn bộ câu ví dụ tiếng Anh của từ (câu chính `exampleSentence` + các câu phụ tách bằng `|` trong `additionalExamplesRaw`)
    var englishExamples: [String] {
        var result: [String] = []
        let primary = exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines)
        if !primary.isEmpty {
            result.append(primary)
        }
        if let extraRaw = additionalExamplesRaw, !extraRaw.isEmpty {
            let extras = extraRaw
                .components(separatedBy: "|")
                .map { Self.parsePairedExample($0).sentence }
                .filter { !$0.isEmpty }
            for sentence in extras where !result.contains(sentence) {
                result.append(sentence)
            }
        }
        return result
    }

    /// Tìm bản dịch tiếng Việt khớp đúng câu ví dụ tiếng Anh từ dữ liệu của từ hoặc kho bản dịch đã kiểm chứng.
    func resolvedTranslation(forExampleSentence rawSentence: String) -> String? {
        let targetKey = VerifiedExampleTranslationCatalog.normalizeSentenceKey(rawSentence)
        guard !targetKey.isEmpty else { return nil }

        let primarySentence = exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines)
        let primaryTranslation = exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        if !primarySentence.isEmpty,
           !primaryTranslation.isEmpty,
           VerifiedExampleTranslationCatalog.normalizeSentenceKey(primarySentence) == targetKey {
            return primaryTranslation
        }

        if let writingSentence = writingExampleSentence?.trimmingCharacters(in: .whitespacesAndNewlines),
           let writingTrans = writingExampleTranslation?.trimmingCharacters(in: .whitespacesAndNewlines),
           !writingSentence.isEmpty,
           !writingTrans.isEmpty,
           VerifiedExampleTranslationCatalog.normalizeSentenceKey(writingSentence) == targetKey {
            return writingTrans
        }

        if let extraRaw = additionalExamplesRaw, !extraRaw.isEmpty {
            for entry in extraRaw.components(separatedBy: "|") {
                let parsed = Self.parsePairedExample(entry)
                if !parsed.sentence.isEmpty,
                   let pairedTrans = parsed.translation,
                   VerifiedExampleTranslationCatalog.normalizeSentenceKey(parsed.sentence) == targetKey {
                    return pairedTrans
                }
            }
        }

        return VerifiedExampleTranslationCatalog.translation(for: rawSentence)
    }

    /// Chuỗi Pattern gốc từ ForumFlash hoặc mẫu ngữ pháp đã cấu hình (`usagePattern` ưu tiên hàng đầu, không tách dấu `/`)
    var effectiveUsagePattern: String? {
        if let p = usagePattern?.trimmingCharacters(in: .whitespacesAndNewlines), !p.isEmpty {
            return p
        }
        if let g = grammarPattern?.trimmingCharacters(in: .whitespacesAndNewlines), !g.isEmpty {
            return g
        }
        return nil
    }

    // MARK: - V19.0 Familiarization & 6-Layer Knowledge Helpers

    /// Trạng thái làm quen của từ (tách biệt với `WordMemoryLevel`).
    /// Một từ đã đạt `Familiar` trở lên luôn là `.readyForPractice`.
    var familiarizationState: FamiliarizationState {
        if isLearned {
            return .readyForPractice
        }
        if let raw = familiarizationStateRaw, let state = FamiliarizationState(rawValue: raw) {
            return state
        }
        if completedStageCount > 0 || repetitionLevel > 0 || introducedAt != nil || (recognitionCorrectCount ?? 0) > 0 {
            return .readyForPractice
        }
        return .unseen
    }

    /// Chỉ các từ `New Word` chưa từng làm quen (`unseen`) mới phải qua màn Làm quen trước khi luyện.
    var needsFamiliarization: Bool {
        memoryLevel == .newWord
            && familiarizationState == .unseen
            && !isLearned
    }

    /// Đánh dấu từ đã qua giai đoạn làm quen (`Tiếp tục`).
    /// Tuyệt đối KHÔNG tăng `repetitionLevel`, `correctCount` hay đổi `memoryLevel` khỏi `New Word` (§3.1, TC05).
    func markFamiliarized(at date: Date = Date()) {
        introducedAt = introducedAt ?? date
        familiarizationStateRaw = FamiliarizationState.readyForPractice.rawValue
    }

    /// Danh sách cụm từ đi kèm tự nhiên (1–3 collocations) lưu dưới dạng phân cách `|`.
    var collocations: [String] {
        get {
            guard let raw = collocationsRaw, !raw.isEmpty else { return [] }
            let separator = raw.contains("|") ? "|" : ";"
            return raw
                .components(separatedBy: separator)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .prefix(3)
                .map { $0 }
        }
        set {
            let cleaned = newValue
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var unique: [String] = []
            for item in cleaned where !unique.contains(where: { $0.caseInsensitiveCompare(item) == .orderedSame }) {
                unique.append(item)
            }
            collocationsRaw = unique.isEmpty ? nil : unique.prefix(3).joined(separator: "|")
        }
    }

    /// Đã từng được luyện tập ít nhất 1 lần (phân biệt rõ với "Đã học đủ 3 bước" và "Thành thạo lâu dài" §3.1)
    var hasPracticed: Bool {
        completedStageCount > 0 || correctCount > 0 || incorrectCount > 0 || repetitionLevel > 0 || !reviewRecords.isEmpty
    }

    /// Các stage còn thiếu cần hoàn thành để đạt "Đã học" (§6)
    var remainingStages: [LearningStageType] {
        var stages: [LearningStageType] = []
        if !isMultipleChoicePassed { stages.append(.multipleChoice) }
        if !isWritingPassed { stages.append(.writing) }
        if !isSpeakingPassed { stages.append(.speaking) }
        return stages
    }

    /// Kiểm tra xem một stage cụ thể đã đạt hay chưa
    func isStagePassed(_ stage: LearningStageType) -> Bool {
        switch stage {
        case .multipleChoice: return isMultipleChoicePassed
        case .writing: return isWritingPassed
        case .speaking: return isSpeakingPassed
        }
    }

    /// Một từ đủ điều kiện đưa vào buổi học nếu thuộc ít nhất một Collection đang bật trong thư viện (§4.1),
    /// hoặc nếu từ chưa gắn vào bất kỳ Collection nào (từ tự do).
    var isEligibleForActiveStudy: Bool {
        if topics.isEmpty { return true }
        return topics.contains(where: { $0.isAddedToLibrary && $0.isEnabledForStudy })
    }

    /// Xác định cụm nhiều từ để phân biệt audio cụm từ với từ đơn lẻ
    var isMultiWordPhrase: Bool {
        word.trimmingCharacters(in: .whitespacesAndNewlines).contains(where: { $0.isWhitespace })
    }

    /// True khi mục từ có cả IPA Anh - Anh (UK) và Anh - Mỹ (US) rõ ràng để cho phép đổi giọng
    var hasBothUKUSIPA: Bool {
        let uk = ipaUK?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let us = ipaUS?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !uk.isEmpty && !us.isEmpty && uk != us
    }

    /// Trả về phiên âm IPA phù hợp với giọng yêu cầu (`UK`/`US`) hoặc fallback hợp lệ; không tự suy ra từ mặt chữ.
    func resolvedIPA(for accent: PronunciationAccent) -> (text: String?, accentLabel: String?, isFallback: Bool) {
        let cleanUK = ipaUK?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUS = ipaUS?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanLegacy = ipa.trimmingCharacters(in: .whitespacesAndNewlines)

        let ukVal = (cleanUK?.isEmpty == false) ? cleanUK : nil
        let usVal = (cleanUS?.isEmpty == false) ? cleanUS : nil
        let legacyVal = cleanLegacy.isEmpty ? nil : cleanLegacy

        switch accent {
        case .uk:
            if let ukVal {
                return (ukVal, usVal != nil ? "UK" : nil, false)
            }
            if let legacyVal, ukVal == nil && usVal == nil {
                return (legacyVal, nil, false)
            }
            if let usVal {
                return (usVal, "US", true)
            }
            return (legacyVal, nil, false)
        case .us:
            if let usVal {
                return (usVal, ukVal != nil ? "US" : nil, false)
            }
            if let legacyVal, ukVal == nil && usVal == nil {
                return (legacyVal, nil, false)
            }
            if let ukVal {
                return (ukVal, "UK", true)
            }
            return (legacyVal, nil, false)
        }
    }

    /// Trả về chuỗi IPA hợp lệ hoặc thông báo `"Chưa có phiên âm"` khi dữ liệu thiếu.
    func displayIPAOrPlaceholder(for accent: PronunciationAccent) -> String {
        resolvedIPA(for: accent).text ?? "Chưa có phiên âm"
    }

    /// Trả về phiên âm IPA đã chuẩn hóa sạch đẹp để hiển thị trên UI (sửa lỗi gạch chéo kép `//...//`, ký tự Wiktionary/espeak khó đọc và vị trí dấu trọng âm).
    func displayFormattedIPA(for accent: PronunciationAccent, includeSlashes: Bool = true) -> (text: String?, accentLabel: String?, isFallback: Bool) {
        let raw = resolvedIPA(for: accent)
        guard let rawText = raw.text else {
            return (nil, raw.accentLabel, raw.isFallback)
        }
        let formatted = IPAFormatter.format(rawText, includeSlashes: includeSlashes)
        return (formatted.isEmpty ? nil : formatted, raw.accentLabel, raw.isFallback)
    }

    /// Chuỗi IPA mặc định đã format sạch sẽ để hiển thị nhanh trên dòng từ vựng / widget / tìm kiếm.
    var formattedPrimaryIPA: String? {
        let formatted = IPAFormatter.format(ipa, includeSlashes: true)
        return formatted.isEmpty ? nil : formatted
    }

    /// Toàn bộ các thẻ ví dụ hiển thị được cho từ (kèm bản dịch tiếng Việt khi có), đã khử trùng theo câu không phân biệt hoa thường.
    func displayExampleItems(contextualSentence: String? = nil, contextualTranslation: String? = nil) -> [WordExampleCardItem] {
        var items: [WordExampleCardItem] = []
        var seen = Set<String>()

        func appendIfValid(sentence rawSentence: String?, translation rawTranslation: String?, label: String? = nil) {
            guard let s = rawSentence?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return }
            let key = s.lowercased()
            guard !seen.contains(key) else { return }
            seen.insert(key)
            let explicitTrans = rawTranslation?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let trans = explicitTrans.isEmpty ? (resolvedTranslation(forExampleSentence: s) ?? "") : explicitTrans
            items.append(
                WordExampleCardItem(
                    id: "\(items.count)_\(key.prefix(32))",
                    sentence: s,
                    translation: trans,
                    label: label
                )
            )
        }

        appendIfValid(sentence: contextualSentence, translation: contextualTranslation)
        appendIfValid(sentence: exampleSentence, translation: exampleTranslation)

        if let extraRaw = additionalExamplesRaw, !extraRaw.isEmpty {
            let extras = extraRaw
                .components(separatedBy: "|")
                .map { Self.parsePairedExample($0) }
            for extra in extras where !extra.sentence.isEmpty {
                appendIfValid(sentence: extra.sentence, translation: extra.translation)
            }
        }

        appendIfValid(
            sentence: writingExampleSentence,
            translation: writingExampleTranslation,
            label: "Học thuật"
        )

        return items
    }

    /// Giải thích tiếng Việt rõ ràng, đầy đủ ngữ cảnh để hiển thị trong thẻ ĐỊNH NGHĨA -> GIẢI THÍCH.
    var detailedVietnameseExplanation: String {
        let meaningTrimmed = vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        if let specific = inSentenceExplanation?.trimmingCharacters(in: .whitespacesAndNewlines),
           !specific.isEmpty,
           specific.caseInsensitiveCompare(meaningTrimmed) != .orderedSame {
            return specific
        }
        if let engDef = englishDefinition?.trimmingCharacters(in: .whitespacesAndNewlines),
           !engDef.isEmpty,
           engDef.caseInsensitiveCompare(meaningTrimmed) != .orderedSame {
            return engDef
        }

        let pos = displayPartOfSpeech.isEmpty ? "từ vựng" : displayPartOfSpeech.lowercased()
        let topicTitle = topics.first?.displayTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if let pattern = effectiveUsagePattern?.trimmingCharacters(in: .whitespacesAndNewlines), !pattern.isEmpty {
            if let topicTitle, !topicTitle.isEmpty {
                return "Dùng như \(pos) trong chủ đề \(topicTitle). Cấu trúc thường gặp: \(pattern)."
            }
            return "Dùng như \(pos). Cấu trúc thường gặp: \(pattern)."
        }
        if let topicTitle, !topicTitle.isEmpty {
            return "Từ vựng \(pos) thuộc chủ đề \(topicTitle), thường dùng để diễn đạt \"\(meaningTrimmed)\" trong giao tiếp và bài đọc."
        }
        if !meaningTrimmed.isEmpty {
            return "Từ vựng \(pos) mang nghĩa \"\(meaningTrimmed)\", thường gặp trong giao tiếp hàng ngày và ngữ cảnh học thuật."
        }
        return "Từ vựng tiếng Anh thông dụng trong bài học Scrollingo."
    }

    // MARK: - V53.0 Dynamic Context History & Multi-Context Recall Helpers

    /// Tập các fingerprint ngữ cảnh mà người dùng đã trả lời Active Recall đúng độc lập ngay lần đầu.
    var distinctRecallContextHashes: Set<String> {
        guard let raw = distinctRecallContextHashesRaw, !raw.isEmpty else { return [] }
        return Set(
            raw.components(separatedBy: "|")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
    }

    func recordDistinctRecallContext(_ hash: String) {
        let clean = hash.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var current = distinctRecallContextHashes
        if current.insert(clean).inserted {
            distinctRecallContextHashesRaw = current.sorted().joined(separator: "|")
        }
    }

    /// Lịch sử tối đa 16 câu ví dụ đã xuất hiện gần nhất dạng `"exampleId@epochSeconds"`.
    var recentExampleUsages: [(exampleID: String, usedAt: Date)] {
        guard let raw = recentExampleHistoryRaw, !raw.isEmpty else { return [] }
        var result: [(exampleID: String, usedAt: Date)] = []
        for entry in raw.components(separatedBy: "|") {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let atIndex = trimmed.lastIndex(of: "@") {
                let idPart = String(trimmed[..<atIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
                let epochPart = String(trimmed[trimmed.index(after: atIndex)...])
                if !idPart.isEmpty, let secs = Double(epochPart) {
                    result.append((idPart, Date(timeIntervalSince1970: secs)))
                }
            } else {
                result.append((trimmed, .distantPast))
            }
        }
        return result
    }

    func recordExampleUsage(exampleID: String, at date: Date = Date()) {
        let cleanID = exampleID.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "|", with: "_")
            .replacingOccurrences(of: "@", with: "_")
        guard !cleanID.isEmpty else { return }
        var merged: [String: Date] = [:]
        for item in recentExampleUsages {
            merged[item.exampleID] = max(merged[item.exampleID] ?? .distantPast, item.usedAt)
        }
        merged[cleanID] = max(merged[cleanID] ?? .distantPast, date)
        let sorted = merged
            .sorted { $0.value > $1.value }
            .prefix(16)
        recentExampleHistoryRaw = sorted
            .map { "\($0.key)@\(Int($0.value.timeIntervalSince1970.rounded()))" }
            .joined(separator: "|")
    }

    static func mergeDistinctContextHashesRaw(_ lhs: String?, _ rhs: String?) -> String? {
        var combined = Set<String>()
        for raw in [lhs, rhs] {
            guard let raw, !raw.isEmpty else { continue }
            for token in raw.components(separatedBy: "|") {
                let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty {
                    combined.insert(clean)
                }
            }
        }
        return combined.isEmpty ? nil : combined.sorted().joined(separator: "|")
    }

    static func mergeRecentExampleHistoryRaw(_ lhs: String?, _ rhs: String?) -> String? {
        var merged: [String: Date] = [:]
        for raw in [lhs, rhs] {
            guard let raw, !raw.isEmpty else { continue }
            for entry in raw.components(separatedBy: "|") {
                let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                if let atIndex = trimmed.lastIndex(of: "@") {
                    let idPart = String(trimmed[..<atIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let epochPart = String(trimmed[trimmed.index(after: atIndex)...])
                    if !idPart.isEmpty, let secs = Double(epochPart) {
                        let d = Date(timeIntervalSince1970: secs)
                        merged[idPart] = max(merged[idPart] ?? .distantPast, d)
                    }
                }
            }
        }
        guard !merged.isEmpty else { return nil }
        let sorted = merged.sorted { $0.value > $1.value }.prefix(16)
        return sorted
            .map { "\($0.key)@\(Int($0.value.timeIntervalSince1970.rounded()))" }
            .joined(separator: "|")
    }
}

// MARK: - V39.0 Clean IPA Formatter, Word Forms Engine & Rich Example Item

/// Chuẩn hóa chuỗi phiên âm IPA từ mọi nguồn (Wiktionary/espeak, Oxford/Cambridge, nhập tay) sang dạng dễ đọc chuẩn Oxford / SGK Việt Nam,
/// đồng thời cung cấp gợi ý đọc phiên âm theo âm tiết quen mắt cho người Việt.
public enum IPAFormatter {
    private static let ipaConsonants: Set<Character> = [
        "p", "b", "t", "d", "k", "g", "ɡ", "f", "v", "θ", "ð",
        "s", "z", "ʃ", "ʒ", "h", "m", "n", "ŋ", "l", "r", "ɹ", "j", "w"
    ]

    /// Bảo toàn nguyên vẹn ký hiệu IPA, trọng âm, dấu độ dài và dấu phân cách âm tiết của nguồn (§3).
    /// Chỉ cắt khoảng trắng thừa và chuẩn hóa dấu `/` bao ngoài; tuyệt đối không đổi hoa/thường hay thay thế ký hiệu âm vị.
    public static func preserveSourceIPA(_ raw: String, includeSlashes: Bool = true) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasPrefix("/") { cleaned.removeFirst() }
        while cleaned.hasSuffix("/") { cleaned.removeLast() }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "" }
        return includeSlashes ? "/\(cleaned)/" : cleaned
    }

    public static func vietnameseFamiliarIPA(_ raw: String, includeSlashes: Bool = true) -> String {
        format(raw, includeSlashes: includeSlashes)
    }

    public static func format(_ raw: String, includeSlashes: Bool = true) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasPrefix("/") { cleaned.removeFirst() }
        while cleaned.hasSuffix("/") { cleaned.removeLast() }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "" }

        // 1. Thay thế ký tự hẹp (Wiktionary/espeak) sang chuẩn Oxford / SGK Tiếng Anh phổ thông Việt Nam
        cleaned = cleaned
            .replacingOccurrences(of: "n\u{0329}", with: "ən")
            .replacingOccurrences(of: "l\u{0329}", with: "əl")
            .replacingOccurrences(of: "m\u{0329}", with: "əm")
            .replacingOccurrences(of: "t̬", with: "t")
            .replacingOccurrences(of: "d̬", with: "d")
            .replacingOccurrences(of: "\u{032C}", with: "")
            .replacingOccurrences(of: "\u{032A}", with: "")
            .replacingOccurrences(of: "\u{032F}", with: "")
            .replacingOccurrences(of: "\u{0329}", with: "")
            .replacingOccurrences(of: "ɾ", with: "t")
            .replacingOccurrences(of: "ʔ", with: "t")
            .replacingOccurrences(of: "ɫ", with: "l")
            .replacingOccurrences(of: "ɹ", with: "r")
            .replacingOccurrences(of: "ɐ", with: "ə")
            .replacingOccurrences(of: "ɝ", with: "ɜːr")
            .replacingOccurrences(of: "ɚ", with: "ər")
            .replacingOccurrences(of: "ɛ", with: "e")
            .replacingOccurrences(of: "g", with: "ɡ")

        // 2. Sửa dấu trọng âm bị đặt sau phụ âm đầu trên TẤT CẢ âm tiết (vd: `fɹˈɛʃ` -> `ˈfreʃ`, `kəm.pjˈuː.tər` -> `kəm·ˈpjuː·tər`)
        let tokens = cleaned
            .split(whereSeparator: { $0.isWhitespace })
            .map { normalizeWordTokenSyllables(String($0)) }
        cleaned = tokens.joined(separator: " ")

        return includeSlashes ? "/\(cleaned)/" : cleaned
    }

    private static func normalizeWordTokenSyllables(_ token: String) -> String {
        let dotUnified = token.replacingOccurrences(of: ".", with: "·")
        if dotUnified.contains("·") {
            return dotUnified
                .split(separator: "·", omittingEmptySubsequences: false)
                .map { fixMidWordOnsetStress(fixLeadingOnsetStress(String($0))) }
                .joined(separator: "·")
        }
        return fixMidWordOnsetStress(fixLeadingOnsetStress(dotUnified))
    }

    /// Nếu dấu trọng âm `ˈ`/`ˌ` nằm ngay giữa một khối (vd: `kəmpjˈuːtə`) trước nguyên âm và sau phụ âm,
    /// kéo cụm phụ âm đầu âm tiết hợp lệ ra trước dấu trọng âm để tách đúng âm tiết (`kəmˈpjuːtə`).
    private static func fixMidWordOnsetStress(_ token: String) -> String {
        let ipaVowels: Set<Character> = ["i", "ɪ", "e", "æ", "ʌ", "ɑ", "ɒ", "ɔ", "ʊ", "u", "ə", "ɜ", "a", "o"]
        let twoCharOnsets: Set<String> = [
            "pj", "pr", "pl", "bj", "br", "bl", "tr", "dr", "tw", "dw",
            "kj", "kr", "kl", "kw", "ɡr", "ɡl", "ɡw", "fj", "fr", "fl",
            "vj", "θr", "θw", "ʃr", "sj", "sp", "st", "sk", "sm", "sn",
            "sl", "sw", "mj", "nj", "hj", "tʃ", "dʒ"
        ]
        var chars = Array(token)
        var searchFrom = 1
        while searchFrom < chars.count - 1 {
            guard let stressIdx = (searchFrom..<(chars.count - 1)).first(where: { chars[$0] == "ˈ" || chars[$0] == "ˌ" }) else {
                break
            }
            let prev = chars[stressIdx - 1]
            let next = chars[stressIdx + 1]
            // Chỉ dịch khi dấu trọng âm đứng giữa [phụ âm] + ˈ + [nguyên âm] và đã có nguyên âm phía trước.
            let hasEarlierVowel = chars[0..<stressIdx].contains { ipaVowels.contains($0) }
            if hasEarlierVowel, ipaConsonants.contains(prev), prev != "ŋ", ipaVowels.contains(next) {
                var onsetCount = 1
                if stressIdx >= 2 {
                    let pair = String([chars[stressIdx - 2], prev])
                    let earlierHasVowelBeforePair = chars[0..<(stressIdx - 2)].contains { ipaVowels.contains($0) }
                    if earlierHasVowelBeforePair && twoCharOnsets.contains(pair) {
                        onsetCount = 2
                    }
                }
                let insertIdx = stressIdx - onsetCount
                let mark = chars.remove(at: stressIdx)
                chars.insert(mark, at: insertIdx)
                searchFrom = stressIdx + 1
            } else {
                searchFrom = stressIdx + 1
            }
        }
        return String(chars)
    }

    private static func fixLeadingOnsetStress(_ token: String) -> String {
        let chars = Array(token)
        guard !chars.isEmpty else { return token }
        if chars[0] == "ˈ" || chars[0] == "ˌ" {
            return token
        }

        // Chỉ xét cụm 1..3 phụ âm đứng ngay trước dấu trọng âm ở đầu âm tiết
        let limit = min(chars.count - 1, 3)
        guard limit >= 1 else { return token }

        for idx in 1...limit {
            let candidate = chars[idx]
            if candidate == "ˈ" || candidate == "ˌ" {
                let prefix = chars[0..<idx]
                if prefix.allSatisfy({ ipaConsonants.contains($0) }) {
                    var reordered: [Character] = [candidate]
                    reordered.append(contentsOf: prefix)
                    reordered.append(contentsOf: chars[(idx + 1)...])
                    return String(reordered)
                }
                break
            }
            if !ipaConsonants.contains(chars[idx]) && chars[idx] != "ː" {
                break
            }
        }
        return token
    }

    /// Tạo gợi ý đọc theo âm tiết quen mắt với người Việt (VIẾT HOA âm tiết trọng âm chính + nhãn nhấn âm).
    /// Ví dụ: `/rɪˈkɔːrd/` -> `ri · KÓRD (nhấn âm 2)`, `/ˈmɑː.dɚ.ət/` -> `MA · đơ · rơt (nhấn âm 1)`.
    public static func vietnameseReadingGuide(for rawIPA: String) -> String? {
        let formatted = format(rawIPA, includeSlashes: false)
        guard !formatted.isEmpty, !formatted.contains("…"), !formatted.contains("...") else {
            return nil
        }

        let wordParts = formatted.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !wordParts.isEmpty else { return nil }

        var renderedWords: [String] = []
        var totalSyllables = 0
        var primaryStressIndex: Int? = nil

        for part in wordParts {
            let syllables = splitIPASyllablesForGuide(part)
            var renderedSyllables: [String] = []
            for syl in syllables {
                totalSyllables += 1
                let isPrimary = syl.contains("ˈ")
                let isSecondary = syl.contains("ˌ")
                if isPrimary && primaryStressIndex == nil {
                    primaryStressIndex = totalSyllables
                }
                let bare = syl.replacingOccurrences(of: "ˈ", with: "").replacingOccurrences(of: "ˌ", with: "")
                let vn = transliterateIPASyllableToVietnamese(bare)
                guard !vn.isEmpty else { continue }
                if isPrimary {
                    renderedSyllables.append(vn.uppercased(with: Locale(identifier: "vi_VN")))
                } else if isSecondary && totalSyllables > 1 {
                    renderedSyllables.append(vn.lowercased(with: Locale(identifier: "vi_VN")))
                } else {
                    renderedSyllables.append(vn.lowercased(with: Locale(identifier: "vi_VN")))
                }
            }
            if !renderedSyllables.isEmpty {
                renderedWords.append(renderedSyllables.joined(separator: " · "))
            }
        }

        let guideBody = renderedWords.joined(separator: "  ")
        guard !guideBody.isEmpty else { return nil }
        if wordParts.count == 1, totalSyllables >= 2, let idx = primaryStressIndex {
            return "\(guideBody) (nhấn âm \(idx))"
        }
        return guideBody
    }

    /// Trích tối đa 2 mẹo khẩu hình ngắn bằng tiếng Việt cho các âm người Việt dễ phát âm sai trong chuỗi IPA.
    public static func vietnameseKeySoundTips(for rawIPA: String) -> [String] {
        let formatted = format(rawIPA, includeSlashes: false)
        guard !formatted.isEmpty, !formatted.contains("…") else { return [] }

        var tips: [String] = []
        if formatted.contains("θ") {
            tips.append("/θ/: đặt đầu lưỡi chạm nhẹ răng cửa trên, thổi hơi êm (không đọc thành /t/)")
        }
        if formatted.contains("ð") {
            tips.append("/ð/: đặt đầu lưỡi giữa hai răng và rung cổ họng (khác /d/ tiếng Việt)")
        }
        if formatted.contains("tʃ") && tips.count < 2 {
            tips.append("/tʃ/: tròn môi bật hơi mạnh gần như \"ch\" nhưng dứt khoát")
        } else if formatted.contains("ʃ") && tips.count < 2 {
            tips.append("/ʃ/: chu nhẹ môi đẩy gió \"s\" nặng (khác /s/ nhẹ)")
        }
        if formatted.contains("dʒ") && tips.count < 2 {
            tips.append("/dʒ/: bật âm hữu thanh có rung họng (gần như \"gi/tr\" rung)")
        } else if formatted.contains("ʒ") && tips.count < 2 {
            tips.append("/ʒ/: chu môi đẩy hơi có rung dây thanh")
        }
        if formatted.contains("æ") && tips.count < 2 {
            tips.append("/æ/: mở rộng miệng kiểu âm giữa \"a\" và \"e\"")
        }
        if (formatted.contains("ɜːr") || formatted.contains("ɜː")) && tips.count < 2 {
            tips.append("/ɜː/: kéo dài âm \"ơ\" chắc, miệng giữ nguyên vị trí")
        }
        return Array(tips.prefix(2))
    }

    private static func splitIPASyllablesForGuide(_ wordIPA: String) -> [String] {
        // Luôn tách tại cả dấu chấm âm tiết (`·`/`.`) LẪN dấu trọng âm (`ˈ`/`ˌ`) ở giữa khối (vd: `kəmˈpjuː·tər` -> `["kəm", "ˈpjuː", "tər"]`).
        var chunks: [String] = []
        var current = ""
        for ch in wordIPA {
            if ch == "·" || ch == "." {
                if !current.isEmpty {
                    chunks.append(current)
                    current = ""
                }
            } else if (ch == "ˈ" || ch == "ˌ"), !current.isEmpty {
                chunks.append(current)
                current = String(ch)
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks.isEmpty ? [wordIPA] : chunks
    }

    private static func transliterateIPASyllableToVietnamese(_ rawSyllable: String) -> String {
        let s = rawSyllable
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }

        let multiMappings: [(String, String)] = [
            ("ɜːr", "ơr"), ("ɑːr", "ar"), ("ɔːr", "or"),
            ("ɪər", "iơr"), ("eər", "eơr"), ("ʊər", "uơr"),
            ("ɪə", "iơ"), ("eə", "eơ"), ("ʊə", "uơ"),
            ("eɪ", "ây"), ("aɪ", "ai"), ("ɔɪ", "oi"),
            ("aʊ", "ao"), ("oʊ", "âu"), ("əʊ", "âu"),
            ("iː", "i"), ("uː", "u"), ("ɑː", "a"), ("ɔː", "o"), ("ɜː", "ơ"),
            ("ər", "ơr"), ("tʃ", "ch"), ("dʒ", "gi"), ("juː", "iu"), ("ju", "iu")
        ]
        let singleMappings: [Character: String] = [
            "ɪ": "i", "i": "i", "e": "e", "æ": "e", "ʌ": "ă", "ə": "ơ",
            "ɑ": "a", "ɒ": "o", "ɔ": "o", "ʊ": "u", "u": "u",
            "p": "p", "b": "b", "t": "t", "d": "đ", "k": "k", "ɡ": "g",
            "f": "ph", "v": "v", "θ": "th", "ð": "đ", "s": "x", "z": "d",
            "ʃ": "s", "ʒ": "gi", "h": "h", "m": "m", "n": "n", "ŋ": "ng",
            "l": "l", "r": "r", "w": "u", "j": "d", "ː": ""
        ]

        let chars = Array(s)
        var i = 0
        var out = ""
        while i < chars.count {
            var matched = false
            for (ipa, vn) in multiMappings {
                let mChars = Array(ipa)
                if i + mChars.count <= chars.count,
                   Array(chars[i..<(i + mChars.count)]) == mChars {
                    out += vn
                    i += mChars.count
                    matched = true
                    break
                }
            }
            if matched { continue }
            let c = chars[i]
            if let mapped = singleMappings[c] {
                out += mapped
            }
            i += 1
        }
        return out
    }
}

public struct WordExampleCardItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let sentence: String
    public let translation: String
    public let label: String?
}

/// Kho bản dịch tiếng Việt đã kiểm chứng theo đúng từng câu ví dụ tiếng Anh (ForumFlash A1 & HuyForum contextual lessons).
public enum VerifiedExampleTranslationCatalog {
    public static func normalizeSentenceKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .map { $0.lowercased() }
            .joined(separator: " ")
    }

    public static func translation(for sentence: String) -> String? {
        let key = normalizeSentenceKey(sentence)
        guard !key.isEmpty else { return nil }
        return exactTranslations[key]
    }

    private static let exactTranslations: [String: String] = [
        // 27 từ A1 ForumFlash (54 câu ví dụ)
        "she needs a high grade to keep her scholarship.": "Cô ấy cần điểm xếp loại cao để giữ học bổng.",
        "the board awards grades from a to e.": "Hội đồng chấm điểm xếp loại từ A đến E.",
        "the flat is heated by two old convectors.": "Căn hộ được sưởi ấm bằng hai máy sưởi đối lưu cũ.",
        "they heat one room and close the rest.": "Họ sưởi ấm một phòng và đóng cửa các phòng còn lại.",
        "the pump is powered by a single panel.": "Máy bơm được cấp điện bởi một tấm pin duy nhất.",
        "nine hundred homes are powered from that ridge.": "Chín trăm ngôi nhà được cấp điện từ sườn núi đó.",
        "the boiler is fuelled by wood chip.": "Nồi hơi được đốt bằng dăm gỗ.",
        "cheap gas fuelled the whole expansion.": "Khí đốt giá rẻ đã thúc đẩy toàn bộ quá trình mở rộng.",
        "the whole crop was lost to one storm.": "Toàn bộ vụ mùa đã bị mất trắng sau một cơn bão.",
        "they rotate four crops over four years.": "Họ luân canh bốn loại cây trồng trong bốn năm.",
        "the bill was blocked in the upper house.": "Dự luật đã bị chặn lại tại thượng viện.",
        "a private member's bill rarely becomes law.": "Một dự luật do một nghị sĩ đệ trình hiếm khi được thông qua thành luật.",
        "the upper house amended the bill nine times.": "Thượng viện đã sửa đổi dự luật chín lần.",
        "members of the upper house are appointed, not elected.": "Các thành viên của thượng viện được bổ nhiệm chứ không qua bầu cử.",
        "one nurse covers twelve beds at night.": "Một điều dưỡng phụ trách mười hai giường bệnh vào ban đêm.",
        "the hospital trains forty nurses a year.": "Bệnh viện đào tạo bốn mươi điều dưỡng mỗi năm.",
        "the flat is on the fourth floor with no lift.": "Căn hộ nằm ở tầng bốn và không có thang máy.",
        "she rents a one-bedroom flat above the shop.": "Cô ấy thuê một căn hộ một phòng ngủ phía trên cửa hàng.",
        "they rent the upper floor from a neighbour.": "Họ thuê tầng trên từ một người hàng xóm.",
        "she has rented in the same street for nineteen years.": "Cô ấy đã thuê nhà trên cùng con phố suốt mười chín năm.",
        "they chatted for an hour about nothing of consequence.": "Họ tán gẫu suốt một tiếng đồng hồ về những chuyện không đâu.",
        "she chats to every customer and remembers all of it.": "Cô ấy trò chuyện với từng khách hàng và nhớ hết mọi điều.",
        "the interview was aired in full the next evening.": "Cuộc phỏng vấn được phát sóng trọn vẹn vào tối hôm sau.",
        "they aired the documentary twice in one week.": "Họ đã phát sóng bộ phim tài liệu đó hai lần trong một tuần.",
        "they fish for crab within sight of the harbour.": "Họ đánh bắt cua ngay trong tầm nhìn từ bến cảng.",
        "nine boats fish that ground in rotation.": "Chín chiếc thuyền luân phiên đánh bắt ở ngư trường đó.",
        "they saved for nine years for the deposit.": "Họ đã tiết kiệm suốt chín năm để đủ tiền đặt cọc.",
        "she saves a tenth of everything she earns.": "Cô ấy tiết kiệm một phần mười tổng số tiền mình kiếm được.",
        "they spend a third of their income on rent.": "Họ chi một phần ba thu nhập cho tiền thuê nhà.",
        "he spent nine hundred on a roof that failed anyway.": "Anh ấy đã chi chín trăm để sửa mái nhà nhưng cuối cùng vẫn hỏng.",
        "the takings are banked every tuesday.": "Tiền thu trong tuần được gửi vào ngân hàng vào mỗi thứ Ba.",
        "they banked the windfall and discussed it for a month.": "Họ gửi khoản tiền bất ngờ vào ngân hàng rồi bàn bạc suốt một tháng.",
        "they pay for everything in cash and keep the receipts.": "Họ trả mọi thứ bằng tiền mặt và giữ lại hóa đơn.",
        "she paid the whole bill rather than argue.": "Cô ấy trả toàn bộ hóa đơn thay vì tranh cãi.",
        "the population is ageing faster than the housing adapts.": "Dân số đang già đi nhanh hơn tốc độ đáp ứng của nhà ở.",
        "the workforce aged nine years in a decade.": "Độ tuổi trung bình của lực lượng lao động tăng chín tuổi chỉ trong một thập kỷ.",
        "he trains for the race at six in the morning.": "Anh ấy tập luyện cho cuộc đua lúc sáu giờ sáng.",
        "they train in the hall when the pitch is frozen.": "Họ tập luyện trong nhà thi đấu khi mặt sân bị đóng băng.",
        "she swims forty lengths before work.": "Cô ấy bơi bốn mươi lượt hồ trước giờ làm việc.",
        "they swam in the reservoir until it was fenced.": "Họ từng bơi ở hồ chứa nước cho đến khi nơi đó bị rào lại.",
        "the home crowd stayed to the end.": "Khán giả đội nhà đã ở lại cổ vũ đến tận phút cuối.",
        "nine home matches brought nine different results.": "Chín trận sân nhà mang lại chín kết quả khác nhau.",
        "the app shares location data with advertisers.": "Ứng dụng này chia sẻ dữ liệu vị trí với các nhà quảng cáo.",
        "she shared the file with the whole team.": "Cô ấy đã chia sẻ tệp tin với cả nhóm.",
        "they toured the whole coast in nine days.": "Họ đã đi tham quan dọc toàn bộ bờ biển trong chín ngày.",
        "the company tours four countries each spring.": "Đoàn lưu diễn đi qua bốn quốc gia vào mỗi mùa xuân.",
        "they booked nine months in advance.": "Họ đã đặt chỗ trước chín tháng.",
        "the room was booked and then overbooked.": "Phòng đã được đặt trước rồi sau đó lại bị nhận đặt quá số lượng.",
        "they visit the same village every spring.": "Họ đến thăm cùng một ngôi làng vào mỗi mùa xuân.",
        "nine thousand people visited the exhibition.": "Chín nghìn người đã đến tham quan triển lãm.",
        "the plane landed nine hours late.": "Máy bay hạ cánh trễ chín tiếng.",
        "they landed in fog and waited on the tarmac.": "Họ hạ cánh giữa màn sương mù và chờ trên đường băng.",
        "vans park on the pavement every morning.": "Xe tải nhỏ đỗ trên vỉa hè mỗi buổi sáng.",
        "she parked at the edge and walked in.": "Cô ấy đỗ xe ở mép đường rồi đi bộ vào trong.",

        // Câu hoàn chỉnh & ví dụ phụ của HuyForum Contextual Lessons
        "after saving for a year, we can afford to buy a new laptop.": "Sau một năm tiết kiệm, chúng tôi đã đủ tiền mua một chiếc laptop mới.",
        "we can't afford to waste another week.": "Chúng ta không thể lãng phí thêm một tuần nào nữa.",
        "i can't afford to buy a new phone.": "Tôi chưa đủ tiền mua điện thoại mới.",
        "i wanted to join the morning class, but i couldn't afford to lose a day's pay.": "Tôi muốn tham gia lớp buổi sáng, nhưng không thể mất một ngày lương.",
        "my meeting starts at ten, so i have time for a quick cup of tea.": "Cuộc họp của tôi bắt đầu lúc mười giờ, nên tôi còn thời gian uống nhanh một tách trà.",
        "even during a busy week, i always make time for a short workout.": "Ngay cả trong tuần bận rộn, tôi luôn thu xếp thời gian tập thể dục ngắn.",
        "all members have access to free online workshops every weekend.": "Tất cả thành viên đều có quyền tham gia các buổi hội thảo trực tuyến miễn phí vào mỗi cuối tuần.",
        "i don't have access to a quiet room at home.": "Ở nhà tôi không có phòng yên tĩnh để sử dụng.",
        "students have access to free language classes.": "Sinh viên được tiếp cận các lớp ngoại ngữ miễn phí.",
        "only the support team has access to these records.": "Chỉ nhóm hỗ trợ mới có quyền truy cập các hồ sơ này.",
        "thanks to the scholarship, the degree is now within reach for her.": "Nhờ học bổng, tấm bằng đại học giờ đây nằm trong tầm tay cô ấy.",
        "because rents rose sharply, a city-centre flat remains out of reach for many graduates.": "Vì tiền thuê nhà tăng mạnh, căn hộ trung tâm vẫn ngoài tầm với của nhiều sinh viên mới tốt nghiệp.",
        "however, higher rents may put this option out of reach for some employees.": "Tuy nhiên, giá thuê cao hơn có thể khiến lựa chọn này vượt quá khả năng chi trả của một số nhân viên.",
        "next month, we want to join an evening cooking class.": "Tháng tới, chúng tôi muốn tham gia một lớp học nấu ăn buổi tối.",
        "in the morning, i prefer tea to coffee because it feels calmer.": "Vào buổi sáng, tôi thích trà hơn cà phê vì cảm giác dịu nhẹ hơn.",
        "during rainy evenings, people tend to stay indoors and read.": "Vào những buổi tối mưa, mọi người có xu hướng ở trong nhà và đọc sách.",
        "to reduce monthly fees, many families opt for the annual plan.": "Để giảm phí hằng tháng, nhiều gia đình chọn gói đăng ký theo năm.",
        "i opted for a flat near the office.": "Tôi đã chọn một căn hộ gần văn phòng.",
        "actually, the late finish would make it difficult to get home, so i opted for the weekend class instead.": "Thực ra việc tan học muộn sẽ khiến tôi khó về nhà, nên tôi đã chọn lớp cuối tuần.",
        "busy learners should prioritise reviewing difficult words before starting new ones.": "Người học bận rộn nên ưu tiên ôn các từ khó trước khi bắt đầu học từ mới.",
        "after checking the test results, we are inclined to keep the simpler schedule.": "Sau khi xem kết quả kiểm tra, chúng tôi nghiêng về việc giữ lịch học đơn giản hơn.",
        "many readers find it difficult to stay focused when notifications keep ringing.": "Nhiều người đọc cảm thấy khó tập trung khi thông báo cứ reo liên tục.",
        "whenever a grammar rule feels unclear, it helps to ask for help early.": "Bất cứ khi nào thấy một quy tắc ngữ pháp chưa rõ, việc hỏi trợ giúp sớm sẽ rất hữu ích.",
        "even intermediate students sometimes struggle with english prepositions in context.": "Ngay cả học viên trình độ trung cấp đôi khi cũng gặp khó khăn với giới từ tiếng Anh trong ngữ cảnh.",
        "the support desk knows how to deal with urgent delivery issues.": "Bộ phận hỗ trợ biết cách xử lý các sự cố giao hàng khẩn cấp.",
        "extra bus lanes were opened to address the problem of morning congestion.": "Các làn xe buýt bổ sung đã được mở để giải quyết vấn đề ùn tắc buổi sáng.",
        "with daily audio practice, learners can overcome an obstacle in listening.": "Với việc luyện nghe hằng ngày, người học có thể vượt qua trở ngại ở kỹ năng nghe.",
        "the outdoor workshop moved indoors because of sudden heavy rain.": "Buổi hội thảo ngoài trời đã chuyển vào trong nhà vì cơn mưa lớn bất chợt.",
        "clear usage notes make it easier to recall confusing phrases quickly.": "Ghi chú cách dùng rõ ràng giúp nhớ lại nhanh các cụm từ dễ nhầm lẫn dễ dàng hơn.",
        "living closer to work can make it easier to cook at home and rest after work.": "Sống gần nơi làm việc giúp việc nấu ăn tại nhà và nghỉ ngơi sau giờ làm dễ dàng hơn.",
        "poor sleep habits often lead to lower concentration during morning classes.": "Thói quen ngủ kém thường dẫn đến giảm sự tập trung trong các giờ học buổi sáng.",
        "most misunderstandings in quick chats result from leaving out key prepositions.": "Phần lớn hiểu lầm khi nhắn tin nhanh bắt nguồn từ việc bỏ sót giới từ quan trọng.",
        "a technical fault resulted in a delay.": "Một sự cố kỹ thuật đã dẫn đến việc chậm trễ.",
        "listening to short stories daily can contribute to stronger vocabulary recall.": "Nghe truyện ngắn mỗi ngày có thể góp phần giúp ghi nhớ từ vựng chắc hơn.",
        "the change contributed to reducing costs.": "Sự thay đổi này đã góp phần giảm chi phí.",
        "in the report, regular review sessions are associated with steadier memory scores.": "Trong báo cáo, các buổi ôn tập đều đặn gắn liền với điểm ghi nhớ ổn định hơn.",
        "the results show an association between x and y.": "Kết quả cho thấy mối liên hệ giữa X và Y.",
        "if you review aloud each day, your fluency will soon get better.": "Nếu bạn ôn tập thành tiếng mỗi ngày, độ trôi chảy của bạn sẽ sớm tốt lên.",
        "without regular review, small memory gaps tend to get worse after two weeks.": "Nếu không ôn đều đặn, những lỗ hổng trí nhớ nhỏ có xu hướng tệ đi sau hai tuần.",
        "last year, the club membership fee increased from £20 to £25.": "Năm ngoái, phí thành viên câu lạc bộ đã tăng từ 20 bảng lên 25 bảng.",
        "the price increased to £25.": "Mức giá đã tăng lên 25 bảng.",
        "after the update, weekly bug reports fell from 60 to 35.": "Sau bản cập nhật, số báo cáo lỗi hằng tuần đã giảm từ 60 xuống còn 35.",
        "following a sharp rise in march, daily downloads began to level off in april.": "Sau đợt tăng mạnh vào tháng Ba, lượt tải hằng ngày bắt đầu chững lại vào tháng Tư.",
        "paper bus tickets have slowly given way to mobile passes across the city.": "Vé xe buýt giấy đang dần nhường chỗ cho thẻ vé trên điện thoại khắp thành phố.",
        "the passing rule for this quiz is the same as yesterday's challenge.": "Quy tắc vượt qua bài kiểm tra này giống hệt thử thách hôm qua.",
        "natural workplace phrases are often different from formal essay templates.": "Các cụm từ giao tiếp tự nhiên nơi công sở thường khác với mẫu văn nghị luận trang trọng.",
        "compared with last season's model, the new camera loads twice as fast.": "So với mẫu mùa trước, chiếc máy ảnh mới tải nhanh gấp đôi.",
        "unlike passive memorisation, cloze tests force active retrieval.": "Khác với việc học thuộc thụ động, bài điền khuyết buộc người học chủ động gợi nhớ.",
        "for most learners, steady retention can outweigh five minutes of daily effort.": "Với phần lớn người học, khả năng ghi nhớ bền vững đáng giá hơn năm phút nỗ lực mỗi ngày.",
        "for me, that extra time outweighs the extra cost.": "Với tôi, thời gian tiết kiệm thêm đáng giá hơn phần chi phí tăng thêm.",
        "whether the time saved outweighs the extra cost depends partly on their income and working hours.": "Liệu thời gian tiết kiệm được có đáng hơn chi phí thêm hay không còn tùy vào thu nhập và giờ làm của họ.",
        "the clarity of this budget headset is now on a par with studio models twice its price.": "Độ trong của chiếc tai nghe bình dân này giờ đây ngang tầm với các mẫu phòng thu đắt gấp đôi.",
        "in the first term, trainees learn to check reports independently.": "Trong học kỳ đầu, học viên học cách tự kiểm tra báo cáo độc lập.",
        "after moving teams, it took two weeks to get used to the new morning stand-up.": "Sau khi chuyển nhóm, tôi mất hai tuần để làm quen với buổi họp đứng đầu ngày mới.",
        "i used to work at night.": "Trước đây tôi từng làm việc vào ban đêm.",
        "i'm used to working at night.": "Tôi đã quen với việc làm việc vào ban đêm.",
        "i'm getting used to working here.": "Tôi đang dần quen với việc làm việc ở đây.",
        "daily ten-minute reviews make it easy to keep up with your vocabulary goal.": "Việc ôn tập mười phút mỗi ngày giúp bạn dễ dàng theo kịp mục tiêu từ vựng.",
        "writing short messages helps learners put into practice new expressions right away.": "Viết tin nhắn ngắn giúp người học đưa ngay các cách diễn đạt mới vào thực hành.",
        "comparing real sentences helps learners develop an understanding of subtle meaning differences.": "So sánh các câu thực tế giúp người học hình thành sự hiểu biết về những khác biệt nghĩa tinh tế.",
        "advanced quizzes build on core phrases you already recall accurately.": "Các bài kiểm tra nâng cao phát triển dựa trên những cụm từ cốt lõi bạn đã nhớ chính xác.",
        "good coaches truly care about how students build confidence day by day.": "Những người hướng dẫn giỏi thực sự quan tâm đến cách học viên xây dựng sự tự tin từng ngày.",
        "despite different backgrounds, the new flatmates get on with each other smoothly.": "Dù xuất thân khác nhau, những người bạn cùng căn hộ mới hòa hợp với nhau rất suôn sẻ.",
        "many busy commuters rely on brief evening reminders to keep their study streak alive.": "Nhiều người đi làm bận rộn dựa vào lời nhắc ngắn buổi tối để giữ chuỗi ngày học liên tục.",
        "each editor will be responsible for verifying the final table before print.": "Mỗi biên tập viên sẽ chịu trách nhiệm kiểm tra bảng cuối cùng trước khi in.",
        "i'm responsible for checking the figures.": "Tôi chịu trách nhiệm kiểm tra các số liệu.",
        "we often take for granted quiet weekends until our schedule becomes crowded.": "Chúng ta thường xem nhẹ những ngày cuối tuần yên tĩnh cho đến khi lịch trình trở nên dày đặc.",
        "a realistic study goal must take into account how busy your weekday evenings are.": "Một mục tiêu học thực tế cần tính đến mức độ bận rộn vào các buổi tối trong tuần của bạn.",
        "side-by-side notes can be useful for avoiding common preposition errors.": "Các ghi chú đối chiếu song song rất hữu ích để tránh những lỗi giới từ phổ biến.",
        "even a five-minute morning check can be worth the effort.": "Ngay cả năm phút ôn nhanh buổi sáng cũng rất đáng công sức.",
        "it's worth spending ten minutes checking your work.": "Rất đáng dành mười phút kiểm tra lại bài làm của bạn.",
        "this book is worth reading.": "Cuốn sách này rất đáng đọc.",
        "first-time learners clearly benefit from seeing real comparison notes right on each card.": "Người học lần đầu rõ ràng hưởng lợi từ việc xem ghi chú đối chiếu thực tế ngay trên mỗi thẻ.",
        "a calm five-minute quiz can still meet my needs without feeling overwhelming.": "Một bài kiểm tra nhẹ nhàng năm phút vẫn đáp ứng nhu cầu của tôi mà không gây choáng ngợp.",
        "at first, i thought the evening class would meet my needs.": "Ban đầu tôi nghĩ lớp buổi tối sẽ đáp ứng đúng nhu cầu của mình.",
        "short spaced-repetition intervals proved effective in reducing forgotten prepositions.": "Các khoảng lặp lại ngắt quãng ngắn tỏ ra hiệu quả trong việc giảm lỗi quên giới từ.",
        "testing yourself before opening social apps is an efficient way to reinforce active vocabulary.": "Tự kiểm tra trước khi mở ứng dụng mạng xã hội là cách hiệu quả để củng cố vốn từ chủ động.",
        "i think learning collocations in real sentences beats memorising single translations.": "Tôi nghĩ việc học cụm từ trong câu thực tế hiệu quả hơn học thuộc từng nghĩa đơn lẻ.",
        "we are not sure whether the community library opens after eight on fridays.": "Chúng tôi không chắc liệu thư viện cộng đồng có mở cửa sau tám giờ tối thứ Sáu không.",
        "shorter five-word lessons seem to reduce fatigue for tired commuters.": "Những bài học ngắn năm từ dường như giảm mệt mỏi cho người đi làm sau giờ tan tầm.",
        "higher recall scores after spacing suggest that short daily sessions work well.": "Điểm tự nhớ cao hơn sau các khoảng giãn cách cho thấy những buổi học ngắn mỗi ngày phát huy hiệu quả tốt.",
        "classroom trials provide evidence for the claim that active recall beats passive re-reading.": "Các thử nghiệm tại lớp cung cấp bằng chứng cho nhận định rằng tự nhớ chủ động vượt trội hơn đọc lại thụ động.",
        "until we check the logs, we cannot rule out a background sync delay.": "Cho đến khi kiểm tra nhật ký hệ thống, chúng ta chưa thể loại trừ khả năng đồng bộ nền bị chậm."
    ]
}

public struct WordFormEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let index: Int
    public let roleTitle: String
    public let formText: String
    public let regularityTag: String
}

/// Tạo danh sách Dạng và Biến thể chuẩn ngữ pháp tiếng Anh cho Danh từ / Động từ / Tính từ / Trạng từ / Cụm từ.
public enum EnglishWordFormEngine {
    public static func forms(for word: VocabularyWord) -> [WordFormEntry] {
        forms(
            term: word.word,
            partOfSpeech: word.partOfSpeech,
            usagePattern: word.effectiveUsagePattern
        )
    }

    public static func forms(
        term rawTerm: String,
        partOfSpeech rawPOS: String,
        usagePattern: String? = nil
    ) -> [WordFormEntry] {
        let term = rawTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return [] }

        let posLow = rawPOS.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let patternLow = (usagePattern ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if posLow.contains("idiom") || posLow.contains("thành ngữ") || posLow.contains("interjection") || posLow.contains("thán từ") {
            return [
                WordFormEntry(id: "expr_1", index: 1, roleTitle: "Base expression", formText: term, regularityTag: "[ expression ]")
            ]
        }

        if posLow.contains("noun") || posLow.contains("danh từ") {
            return buildNounForms(term: term, patternLow: patternLow)
        }

        if posLow.contains("verb") || posLow.contains("động từ") {
            return buildVerbForms(term: term)
        }

        if posLow.contains("adj") || posLow.contains("tính từ") {
            return buildAdjectiveForms(term: term)
        }

        if posLow.contains("adv") || posLow.contains("trạng từ") {
            return buildAdverbForms(term: term)
        }

        return [
            WordFormEntry(id: "base_1", index: 1, roleTitle: "Base form", formText: term, regularityTag: "[ invariant ]")
        ]
    }

    // MARK: - Nouns

    private static let uncountableNouns: Set<String> = [
        "water", "furniture", "advice", "money", "information", "news", "research",
        "pollution", "traffic", "equipment", "knowledge", "nutrition", "stress",
        "revenue", "workforce", "urbanisation", "urbanization", "legislation",
        "homework", "luggage", "baggage", "weather", "music", "art", "sugar",
        "salt", "rice", "bread", "coffee", "tea", "milk", "electricity", "inflation",
        "poverty", "unemployment", "healthcare", "software", "hardware"
    ]

    private static let pluralOnlyNouns: Set<String> = [
        "outskirts", "premises", "goods", "scissors", "trousers", "jeans", "shorts",
        "sunglasses", "headquarters", "earnings", "savings", "belongings", "clothes"
    ]

    private static let irregularNouns: [String: (plural: String, tag: String)] = [
        "child": ("children", "[ irregular ]"),
        "person": ("people", "[ irregular ]"),
        "man": ("men", "[ irregular ]"),
        "woman": ("women", "[ irregular ]"),
        "foot": ("feet", "[ irregular ]"),
        "tooth": ("teeth", "[ irregular ]"),
        "mouse": ("mice", "[ irregular ]"),
        "goose": ("geese", "[ irregular ]"),
        "ox": ("oxen", "[ irregular ]"),
        "criterion": ("criteria", "[ irregular ]"),
        "phenomenon": ("phenomena", "[ irregular ]"),
        "analysis": ("analyses", "[ irregular ]"),
        "hypothesis": ("hypotheses", "[ irregular ]"),
        "crisis": ("crises", "[ irregular ]"),
        "basis": ("bases", "[ irregular ]"),
        "thesis": ("theses", "[ irregular ]"),
        "index": ("indices", "[ irregular ]"),
        "datum": ("data", "[ irregular ]"),
        "medium": ("media", "[ irregular ]"),
        "curriculum": ("curricula", "[ irregular ]"),
        "life": ("lives", "[ irregular ]"),
        "leaf": ("leaves", "[ irregular ]"),
        "knife": ("knives", "[ irregular ]"),
        "wife": ("wives", "[ irregular ]"),
        "half": ("halves", "[ irregular ]"),
        "shelf": ("shelves", "[ irregular ]"),
        "thief": ("thieves", "[ irregular ]"),
        "wolf": ("wolves", "[ irregular ]"),
        "sheep": ("sheep", "[ invariant ]"),
        "fish": ("fish", "[ invariant ]"),
        "deer": ("deer", "[ invariant ]"),
        "species": ("species", "[ invariant ]"),
        "series": ("series", "[ invariant ]"),
        "aircraft": ("aircraft", "[ invariant ]")
    ]

    private static func buildNounForms(term: String, patternLow: String) -> [WordFormEntry] {
        let lower = term.lowercased()
        if patternLow.contains("không đếm được") || patternLow.contains("uncountable") || uncountableNouns.contains(lower) {
            return [
                WordFormEntry(id: "n_uncount", index: 1, roleTitle: "Uncountable", formText: term, regularityTag: "[ uncountable ]")
            ]
        }
        if patternLow.contains("số nhiều") || patternLow.contains("plural only") || pluralOnlyNouns.contains(lower) {
            return [
                WordFormEntry(id: "n_plonly", index: 1, roleTitle: "Plural only", formText: term, regularityTag: "[ invariant ]")
            ]
        }
        if let irr = irregularNouns[lower] {
            let plural = matchCase(of: term, to: irr.plural)
            return [
                WordFormEntry(id: "n_sg", index: 1, roleTitle: "Singular", formText: term, regularityTag: irr.tag),
                WordFormEntry(id: "n_pl", index: 2, roleTitle: "Plural", formText: plural, regularityTag: irr.tag)
            ]
        }

        let tokens = term.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        if tokens.count > 1, let last = tokens.last {
            // Nếu là cụm `N + giới từ + N` (ví dụ "mother-in-law" hoặc "work of art") thì chia ở từ đầu nếu không tách dễ nhầm
            let preps: Set<String> = ["of", "in", "on", "for", "with", "at", "by", "to"]
            let pluralPhrase: String
            if let prepIdx = tokens.firstIndex(where: { preps.contains($0.lowercased()) }), prepIdx > 0 {
                var copy = tokens
                copy[prepIdx - 1] = regularPluralWord(copy[prepIdx - 1])
                pluralPhrase = copy.joined(separator: " ")
            } else {
                var copy = tokens
                copy[copy.count - 1] = regularPluralWord(last)
                pluralPhrase = copy.joined(separator: " ")
            }
            return [
                WordFormEntry(id: "n_sg", index: 1, roleTitle: "Singular", formText: term, regularityTag: "[ regular ]"),
                WordFormEntry(id: "n_pl", index: 2, roleTitle: "Plural", formText: pluralPhrase, regularityTag: "[ regular ]")
            ]
        }

        return [
            WordFormEntry(id: "n_sg", index: 1, roleTitle: "Singular", formText: term, regularityTag: "[ regular ]"),
            WordFormEntry(id: "n_pl", index: 2, roleTitle: "Plural", formText: regularPluralWord(term), regularityTag: "[ regular ]")
        ]
    }

    private static func regularPluralWord(_ word: String) -> String {
        let lower = word.lowercased()
        if let irr = irregularNouns[lower] {
            return matchCase(of: word, to: irr.plural)
        }
        if lower.hasSuffix("s") || lower.hasSuffix("x") || lower.hasSuffix("z") || lower.hasSuffix("ch") || lower.hasSuffix("sh") {
            return word + "es"
        }
        if lower.hasSuffix("y"), lower.count >= 2 {
            let prev = lower[lower.index(lower.endIndex, offsetBy: -2)]
            if !"aeiou".contains(prev) {
                return String(word.dropLast()) + "ies"
            }
        }
        return word + "s"
    }

    // MARK: - Verbs

    private static let irregularVerbs: [String: (past: String, pp: String)] = [
        "be": ("was / were", "been"),
        "have": ("had", "had"),
        "do": ("did", "done"),
        "go": ("went", "gone"),
        "make": ("made", "made"),
        "take": ("took", "taken"),
        "come": ("came", "come"),
        "see": ("saw", "seen"),
        "know": ("knew", "known"),
        "get": ("got", "gotten"),
        "give": ("gave", "given"),
        "find": ("found", "found"),
        "think": ("thought", "thought"),
        "tell": ("told", "told"),
        "become": ("became", "become"),
        "show": ("showed", "shown"),
        "leave": ("left", "left"),
        "feel": ("felt", "felt"),
        "put": ("put", "put"),
        "bring": ("brought", "brought"),
        "begin": ("began", "begun"),
        "keep": ("kept", "kept"),
        "hold": ("held", "held"),
        "write": ("wrote", "written"),
        "stand": ("stood", "stood"),
        "hear": ("heard", "heard"),
        "let": ("let", "let"),
        "mean": ("meant", "meant"),
        "set": ("set", "set"),
        "meet": ("met", "met"),
        "run": ("ran", "run"),
        "pay": ("paid", "paid"),
        "sit": ("sat", "sat"),
        "speak": ("spoke", "spoken"),
        "lie": ("lay", "lain"),
        "lead": ("led", "led"),
        "read": ("read", "read"),
        "grow": ("grew", "grown"),
        "lose": ("lost", "lost"),
        "fall": ("fell", "fallen"),
        "send": ("sent", "sent"),
        "build": ("built", "built"),
        "understand": ("understood", "understood"),
        "draw": ("drew", "drawn"),
        "break": ("broke", "broken"),
        "spend": ("spent", "spent"),
        "cut": ("cut", "cut"),
        "rise": ("rose", "risen"),
        "drive": ("drove", "driven"),
        "buy": ("bought", "bought"),
        "wear": ("wore", "worn"),
        "choose": ("chose", "chosen"),
        "sell": ("sold", "sold"),
        "eat": ("ate", "eaten"),
        "drink": ("drank", "drunk"),
        "fly": ("flew", "flown"),
        "forget": ("forgot", "forgotten"),
        "forgive": ("forgave", "forgiven"),
        "freeze": ("froze", "frozen"),
        "hide": ("hid", "hidden"),
        "hit": ("hit", "hit"),
        "hurt": ("hurt", "hurt"),
        "lend": ("lent", "lent"),
        "ride": ("rode", "ridden"),
        "ring": ("rang", "rung"),
        "seek": ("sought", "sought"),
        "shake": ("shook", "shaken"),
        "shine": ("shone", "shone"),
        "shoot": ("shot", "shot"),
        "shut": ("shut", "shut"),
        "sing": ("sang", "sung"),
        "sink": ("sank", "sunk"),
        "sleep": ("slept", "slept"),
        "slide": ("slid", "slid"),
        "steal": ("stole", "stolen"),
        "stick": ("stuck", "stuck"),
        "strike": ("struck", "struck"),
        "swear": ("swore", "sworn"),
        "sweep": ("swept", "swept"),
        "swim": ("swam", "swum"),
        "swing": ("swung", "swung"),
        "teach": ("taught", "taught"),
        "tear": ("tore", "torn"),
        "throw": ("threw", "thrown"),
        "wake": ("woke", "woken"),
        "win": ("won", "won"),
        "withdraw": ("withdrew", "withdrawn"),
        "undergo": ("underwent", "undergone"),
        "overcome": ("overcame", "overcome"),
        "undertake": ("undertook", "undertaken"),
        "uphold": ("upheld", "upheld"),
        "withstand": ("withstood", "withstood"),
        "spread": ("spread", "spread"),
        "broadcast": ("broadcast", "broadcast"),
        "cast": ("cast", "cast"),
        "cost": ("cost", "cost"),
        "split": ("split", "split"),
        "quit": ("quit", "quit"),
        "burst": ("burst", "burst"),
        "beat": ("beat", "beaten"),
        "bend": ("bent", "bent"),
        "bet": ("bet", "bet"),
        "bite": ("bit", "bitten"),
        "bleed": ("bled", "bled"),
        "blow": ("blew", "blown"),
        "burn": ("burnt / burned", "burnt / burned"),
        "catch": ("caught", "caught"),
        "deal": ("dealt", "dealt"),
        "dig": ("dug", "dug"),
        "dream": ("dreamt / dreamed", "dreamt / dreamed"),
        "feed": ("fed", "fed"),
        "fight": ("fought", "fought"),
        "flee": ("fled", "fled"),
        "forbid": ("forbade", "forbidden"),
        "hang": ("hung", "hung"),
        "kneel": ("knelt", "knelt"),
        "lay": ("laid", "laid"),
        "lean": ("leant / leaned", "leant / leaned"),
        "leap": ("leapt / leaped", "leapt / leaped"),
        "learn": ("learnt / learned", "learnt / learned"),
        "light": ("lit", "lit"),
        "prove": ("proved", "proven / proved"),
        "shrink": ("shrank", "shrunk"),
        "smell": ("smelt / smelled", "smelt / smelled"),
        "spell": ("spelt / spelled", "spelt / spelled"),
        "spill": ("spilt / spilled", "spilt / spilled"),
        "spin": ("spun", "spun"),
        "spit": ("spat", "spat"),
        "sting": ("stung", "stung"),
        "stink": ("stank", "stunk"),
        "swell": ("swelled", "swollen"),
        "weave": ("wove", "woven"),
        "weep": ("wept", "wept"),
        "wind": ("wound", "wound"),
        "wring": ("wrung", "wrung")
    ]

    private static let cvcDoublingVerbs: Set<String> = [
        "stop", "plan", "drop", "shop", "ban", "fit", "grab", "nod", "rub",
        "slip", "step", "tap", "tip", "trap", "trip", "wrap", "chat", "clap",
        "drag", "hug", "jog", "map", "nap", "pat", "pin", "pop", "rob",
        "scan", "skip", "snap", "spot", "stir", "swap", "trim", "whip",
        "admit", "commit", "equip", "occur", "omit", "permit", "prefer",
        "refer", "regret", "submit", "transfer", "control", "compel", "cancel", "travel"
    ]

    private static func buildVerbForms(term: String) -> [WordFormEntry] {
        let tokens = term.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard let head = tokens.first else { return [] }
        let tail = tokens.dropFirst().joined(separator: " ")
        let suffixTail = tail.isEmpty ? "" : " \(tail)"

        let headLow = head.lowercased()
        let ingHead = regularPresentParticiple(head)
        if let irr = irregularVerbs[headLow] {
            return [
                WordFormEntry(id: "v_base", index: 1, roleTitle: "Base form", formText: term, regularityTag: "[ irregular ]"),
                WordFormEntry(id: "v_past", index: 2, roleTitle: "Past simple", formText: matchCase(of: head, to: irr.past) + suffixTail, regularityTag: "[ irregular ]"),
                WordFormEntry(id: "v_pp", index: 3, roleTitle: "Past participle", formText: matchCase(of: head, to: irr.pp) + suffixTail, regularityTag: "[ irregular ]"),
                WordFormEntry(id: "v_ing", index: 4, roleTitle: "Present participle", formText: ingHead + suffixTail, regularityTag: "[ irregular ]")
            ]
        }

        let pastHead = regularPastParticiple(head)
        return [
            WordFormEntry(id: "v_base", index: 1, roleTitle: "Base form", formText: term, regularityTag: "[ regular ]"),
            WordFormEntry(id: "v_past", index: 2, roleTitle: "Past simple", formText: pastHead + suffixTail, regularityTag: "[ regular ]"),
            WordFormEntry(id: "v_pp", index: 3, roleTitle: "Past participle", formText: pastHead + suffixTail, regularityTag: "[ regular ]"),
            WordFormEntry(id: "v_ing", index: 4, roleTitle: "Present participle", formText: ingHead + suffixTail, regularityTag: "[ regular ]")
        ]
    }

    private static func regularPastParticiple(_ verb: String) -> String {
        let lower = verb.lowercased()
        if lower.hasSuffix("e") {
            return verb + "d"
        }
        if lower.hasSuffix("y"), lower.count >= 2 {
            let prev = lower[lower.index(lower.endIndex, offsetBy: -2)]
            if !"aeiou".contains(prev) {
                return String(verb.dropLast()) + "ied"
            }
        }
        if cvcDoublingVerbs.contains(lower), let last = verb.last {
            return verb + String(last) + "ed"
        }
        return verb + "ed"
    }

    private static func regularPresentParticiple(_ verb: String) -> String {
        let lower = verb.lowercased()
        if lower == "be" { return matchCase(of: verb, to: "being") }
        if lower.hasSuffix("ie") && lower.count >= 3 {
            return String(verb.dropLast(2)) + "ying"
        }
        if lower.hasSuffix("e") && !lower.hasSuffix("ee") && !lower.hasSuffix("ye") && !lower.hasSuffix("oe") {
            return String(verb.dropLast()) + "ing"
        }
        if cvcDoublingVerbs.contains(lower), let last = verb.last {
            return verb + String(last) + "ing"
        }
        return verb + "ing"
    }

    // MARK: - Adjectives & Adverbs

    private static let irregularAdjectives: [String: (comp: String, sup: String)] = [
        "good": ("better", "best"),
        "bad": ("worse", "worst"),
        "far": ("farther / further", "farthest / furthest"),
        "little": ("less", "least"),
        "much": ("more", "most"),
        "many": ("more", "most")
    ]

    private static func buildAdjectiveForms(term: String) -> [WordFormEntry] {
        let lower = term.lowercased()
        if let irr = irregularAdjectives[lower] {
            return [
                WordFormEntry(id: "adj_pos", index: 1, roleTitle: "Positive", formText: term, regularityTag: "[ irregular ]"),
                WordFormEntry(id: "adj_comp", index: 2, roleTitle: "Comparative", formText: matchCase(of: term, to: irr.comp), regularityTag: "[ irregular ]"),
                WordFormEntry(id: "adj_sup", index: 3, roleTitle: "Superlative", formText: matchCase(of: term, to: irr.sup), regularityTag: "[ irregular ]")
            ]
        }
        let syllables = estimateEnglishSyllables(lower)
        let isShort = (!lower.contains(" ") && (syllables == 1 || (syllables == 2 && lower.hasSuffix("y"))))
        if isShort {
            let stemComp: String
            let stemSup: String
            if lower.hasSuffix("y"), lower.count >= 2 {
                let prev = lower[lower.index(lower.endIndex, offsetBy: -2)]
                if !"aeiou".contains(prev) {
                    stemComp = String(term.dropLast()) + "ier"
                    stemSup = String(term.dropLast()) + "iest"
                } else {
                    stemComp = term + "er"
                    stemSup = term + "est"
                }
            } else if lower.hasSuffix("e") {
                stemComp = term + "r"
                stemSup = term + "st"
            } else if Set(["big", "hot", "thin", "fat", "wet", "sad", "fit"]).contains(lower), let last = term.last {
                stemComp = term + String(last) + "er"
                stemSup = term + String(last) + "est"
            } else {
                stemComp = term + "er"
                stemSup = term + "est"
            }
            return [
                WordFormEntry(id: "adj_pos", index: 1, roleTitle: "Positive", formText: term, regularityTag: "[ regular ]"),
                WordFormEntry(id: "adj_comp", index: 2, roleTitle: "Comparative", formText: stemComp, regularityTag: "[ regular ]"),
                WordFormEntry(id: "adj_sup", index: 3, roleTitle: "Superlative", formText: stemSup, regularityTag: "[ regular ]")
            ]
        }

        return [
            WordFormEntry(id: "adj_pos", index: 1, roleTitle: "Positive", formText: term, regularityTag: "[ regular ]"),
            WordFormEntry(id: "adj_comp", index: 2, roleTitle: "Comparative", formText: "more \(lower)", regularityTag: "[ regular ]"),
            WordFormEntry(id: "adj_sup", index: 3, roleTitle: "Superlative", formText: "most \(lower)", regularityTag: "[ regular ]")
        ]
    }

    private static let irregularAdverbs: [String: (comp: String, sup: String)] = [
        "well": ("better", "best"),
        "badly": ("worse", "worst"),
        "fast": ("faster", "fastest"),
        "hard": ("harder", "hardest"),
        "early": ("earlier", "earliest"),
        "late": ("later", "latest"),
        "soon": ("sooner", "soonest"),
        "far": ("farther / further", "farthest / furthest")
    ]

    private static func buildAdverbForms(term: String) -> [WordFormEntry] {
        let lower = term.lowercased()
        if let irr = irregularAdverbs[lower] {
            let tag = (lower == "well" || lower == "badly" || lower == "far") ? "[ irregular ]" : "[ regular ]"
            return [
                WordFormEntry(id: "adv_pos", index: 1, roleTitle: "Positive", formText: term, regularityTag: tag),
                WordFormEntry(id: "adv_comp", index: 2, roleTitle: "Comparative", formText: matchCase(of: term, to: irr.comp), regularityTag: tag),
                WordFormEntry(id: "adv_sup", index: 3, roleTitle: "Superlative", formText: matchCase(of: term, to: irr.sup), regularityTag: tag)
            ]
        }
        if lower.hasSuffix("ly") {
            return [
                WordFormEntry(id: "adv_pos", index: 1, roleTitle: "Positive", formText: term, regularityTag: "[ regular ]"),
                WordFormEntry(id: "adv_comp", index: 2, roleTitle: "Comparative", formText: "more \(lower)", regularityTag: "[ regular ]"),
                WordFormEntry(id: "adv_sup", index: 3, roleTitle: "Superlative", formText: "most \(lower)", regularityTag: "[ regular ]")
            ]
        }
        return [
            WordFormEntry(id: "adv_pos", index: 1, roleTitle: "Base adverb", formText: term, regularityTag: "[ invariant ]")
        ]
    }

    private static func estimateEnglishSyllables(_ lower: String) -> Int {
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
        var count = 0
        var inVowel = false
        for ch in lower {
            if vowels.contains(ch) {
                if !inVowel {
                    count += 1
                    inVowel = true
                }
            } else {
                inVowel = false
            }
        }
        if lower.hasSuffix("e") && !lower.hasSuffix("le") && count > 1 {
            count -= 1
        }
        return max(1, count)
    }

    private static func matchCase(of original: String, to replacement: String) -> String {
        guard let first = original.first, first.isUppercase else { return replacement }
        return replacement.prefix(1).uppercased() + replacement.dropFirst()
    }
}
