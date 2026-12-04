import Foundation
import SwiftData

/// Kết quả của một lần ôn tập hoặc kiểm tra từ vựng (phân biệt độc lập, gợi ý, sai, sau xem đáp án)
public enum ReviewResultType: String, CaseIterable, Codable, Sendable {
    case correctFirstTry   = "correctFirstTry"
    case correctWithHint   = "correctWithHint"
    case incorrect         = "incorrect"
    case revealed          = "revealed"
    case correctAfterReveal = "correctAfterReveal"
    case selfReportedKnown = "selfReportedKnown"

    public var isSuccess: Bool {
        self == .correctFirstTry || self == .correctWithHint || self == .correctAfterReveal
    }

    /// Chỉ đúng độc lập (trước khi xem đáp án và không gợi ý) mới đủ điều kiện nâng mức ghi nhớ bền
    public var qualifiesForMemoryPromotion: Bool {
        self == .correctFirstTry
    }
}

/// Dạng bài luyện tập dùng trong hệ thống tiến độ chung Học từ mới / Ôn trong app / Quiz mở khóa
public enum LearningExerciseKind: String, CaseIterable, Codable, Sendable {
    case familiarization       = "familiarization"
    case recognitionMeaning    = "recognitionMeaning"
    case recognitionContext    = "recognitionContext"
    case collocationChoice     = "collocationChoice"
    case listeningRecognition  = "listeningRecognition"
    case listeningDictation    = "listeningDictation"
    case recallTyping          = "recallTyping"
    case recallCloze           = "recallCloze"
    case quickRecall           = "quickRecall"
    case deepSentenceBuilder   = "deepSentenceBuilder"
    case speaking              = "speaking"

    /// Các bài đòi hỏi tự nhớ chủ động (có thể nâng New Word -> Familiar và nâng bậc khi ôn cách quãng)
    public var isRecallExercise: Bool {
        self == .recallTyping || self == .recallCloze || self == .quickRecall || self == .listeningDictation || self == .deepSentenceBuilder
    }

    /// Các bài Active Recall đủ điều kiện kiểm chứng ghi nhớ & nâng bậc SRS (loại trừ tự đặt câu tự đối chiếu).
    public var isEligibleActiveRecall: Bool {
        self == .recallTyping || self == .recallCloze || self == .quickRecall || self == .listeningDictation
    }

    /// Các bài nhận diện / chọn cụm (trắc nghiệm nghĩa / cụm ngữ cảnh / collocation / nghe chọn — cập nhật kỹ năng, KHÔNG tự nâng bậc bền)
    public var isRecognitionExercise: Bool {
        self == .recognitionMeaning || self == .recognitionContext || self == .collocationChoice || self == .listeningRecognition
    }

    public var stageRawValue: String {
        switch self {
        case .familiarization:
            return "familiarization"
        case .recognitionMeaning, .recognitionContext, .collocationChoice, .listeningRecognition:
            return LearningStageType.multipleChoice.rawValue
        case .recallTyping, .recallCloze, .quickRecall, .listeningDictation, .deepSentenceBuilder:
            return LearningStageType.writing.rawValue
        case .speaking:
            return LearningStageType.speaking.rawValue
        }
    }
}

/// Cấu hình tập trung cho lịch ôn & điều kiện nâng cấp ghi nhớ bền.
/// Các giá trị thử nghiệm được ghi rõ lý do để dễ hiệu chỉnh qua telemetry/test.
public struct SRSSchedulingConfig: Sendable, Equatable {
    /// Tái sử dụng chuỗi mốc ôn tập hiện có của dự án: Day 1 -> Day 3 -> Day 7 -> Day 14 -> Day 30.
    public let intervalLadderDays: [Int]
    /// Giá trị thử nghiệm: 12 giờ tối thiểu giữa 2 lần xét nâng bậc cách quãng (trừ khi từ đã tới hạn `nextReviewAt`),
    /// nhằm ngăn cộng dồn nhiều lần đúng trong cùng một lượt như các lần ôn cách quãng.
    public let minSpacedIntervalHours: Double
    /// Số lượt tự nhớ đúng độc lập cách quãng sau khi đạt Familiar để nâng lên Solid (mặc định 1 -> mốc 3 ngày).
    public let spacedRecallsForSolid: Int
    /// Tổng số lượt tự nhớ đúng độc lập cách quãng sau khi đạt Familiar để nâng lên Mastered (mặc định 3 -> mốc 1 -> 3 -> 7 -> 14 ngày).
    public let spacedRecallsForMastered: Int
    /// Số ngữ cảnh phân biệt tối thiểu cần nhớ đúng độc lập để xét nâng lên Mastered (chống thuộc vẹt 1 câu).
    public let minDistinctContextsForMastered: Int
    /// Số lần sai trong cùng lượt trước khi gắn nhãn Cần ôn thêm và cho phép kết thúc lượt mà không lặp vô hạn.
    public let maxSessionFailuresBeforeStop: Int
    /// Số từ mới mặc định mỗi lượt (3–5 từ).
    public let defaultNewWordsPerSession: Int
    public let allowedNewWordsRange: ClosedRange<Int>

    public init(
        intervalLadderDays: [Int] = [1, 3, 7, 14, 30],
        minSpacedIntervalHours: Double = 12.0,
        spacedRecallsForSolid: Int = 1,
        spacedRecallsForMastered: Int = 3,
        minDistinctContextsForMastered: Int = 2,
        maxSessionFailuresBeforeStop: Int = 3,
        defaultNewWordsPerSession: Int = 5,
        allowedNewWordsRange: ClosedRange<Int> = 3...5
    ) {
        self.intervalLadderDays = intervalLadderDays
        self.minSpacedIntervalHours = minSpacedIntervalHours
        self.spacedRecallsForSolid = spacedRecallsForSolid
        self.spacedRecallsForMastered = spacedRecallsForMastered
        self.minDistinctContextsForMastered = minDistinctContextsForMastered
        self.maxSessionFailuresBeforeStop = maxSessionFailuresBeforeStop
        self.defaultNewWordsPerSession = defaultNewWordsPerSession
        self.allowedNewWordsRange = allowedNewWordsRange
    }

    public static let `default` = SRSSchedulingConfig()
}

/// Kết quả trả về sau khi áp dụng 1 lần trả lời vào tiến độ chung
public struct LearningAttemptResult {
    public let record: ReviewRecord
    public let previousLevel: WordMemoryLevel
    public let newLevel: WordMemoryLevel
    public let didPromoteMemoryLevel: Bool
    public let isFlaggedForExtraReview: Bool
    public let isMarkedNotRememberedInSession: Bool
}

/// Thuật toán Spaced Repetition (SRS) Leitner 5 hộp (0, 1, 3, 7, 14, 30 ngày)
public struct SRSEngine: Sendable {

    /// Bảng khoảng thời gian ôn tập (tính theo ngày) cho từng cấp độ (0 đến 5)
    public static let intervals: [Int] = [0, 1, 3, 7, 14, 30]

    /// Bộ lập lịch đang dùng (mặc định `IntervalLadderScheduler` an toàn §15; có thể tiêm `FSRSScheduler()` để thử nghiệm Phase 3).
    public let scheduler: any SpacedRepetitionScheduling

    public init(scheduler: any SpacedRepetitionScheduling = IntervalLadderScheduler()) {
        self.scheduler = scheduler
    }

    /// Tính toán cấp độ tiếp theo, ngày ôn tập tiếp theo và trạng thái học tập
    public func calculateNextReview(
        currentLevel: Int,
        result: ReviewResultType,
        from baseDate: Date = Date(),
        calendar: Calendar = .current
    ) -> (nextLevel: Int, nextReviewDate: Date, intervalDays: Int, newStatus: String) {
        let maxIndex = Self.intervals.count - 1
        let nextLevel: Int
        let intervalDays: Int

        switch result {
        case .correctFirstTry:
            // Trả lời đúng ngay lần đầu: thăng cấp độ (tối đa 5)
            nextLevel = min(maxIndex, max(1, currentLevel + 1))
            intervalDays = Self.intervals[nextLevel]

        case .correctWithHint, .correctAfterReveal:
            // Trả lời đúng nhưng có dùng gợi ý / sau xem đáp án: duy trì cấp độ hiện tại
            nextLevel = min(maxIndex, max(1, currentLevel))
            intervalDays = max(1, Self.intervals[nextLevel] / 2)

        case .incorrect, .revealed:
            // Trả lời sai hoặc xem đáp án: hạ cấp độ về 1 để ôn tập lại vào ngày hôm sau
            nextLevel = 1
            intervalDays = 1

        case .selfReportedKnown:
            // Ghi nhận thao tác tự báo đã biết, giữ nguyên cấp độ hiện tại
            nextLevel = min(maxIndex, max(0, currentLevel))
            intervalDays = Self.intervals[nextLevel]
        }

        // Tính ngày ôn tiếp theo
        let nextDate = calendar.date(byAdding: .day, value: intervalDays, to: baseDate) ?? baseDate

        // Xác định nhãn trạng thái học tập
        let status: String
        switch nextLevel {
        case 0:
            status = "new"
        case 1...2:
            status = "learning"
        case 3...4:
            status = "reviewing"
        case 5:
            status = "mastered"
        default:
            status = "learning"
        }

        return (nextLevel, nextDate, intervalDays, status)
    }

    /// Cập nhật kết quả làm bài vào đối tượng VocabularyWord và sinh ReviewRecord
    @discardableResult
    public func applyReview(
        to word: VocabularyWord,
        result: ReviewResultType,
        hintLevel: Int = 0,
        timeTakenSeconds: Double = 0.0,
        userResponse: String = "",
        at reviewDate: Date = Date()
    ) -> ReviewRecord {
        let (nextLevel, nextDate, intervalDays, newStatus) = calculateNextReview(
            currentLevel: word.repetitionLevel,
            result: result,
            from: reviewDate
        )

        // Cập nhật word metrics
        word.repetitionLevel = nextLevel
        word.intervalDays = intervalDays
        word.learningStatusRaw = newStatus
        word.lastReviewedAt = reviewDate
        word.nextReviewAt = nextDate
        if word.learnedAt == nil && (newStatus == "reviewing" || newStatus == "mastered") {
            word.learnedAt = reviewDate
        }

        if result.isSuccess {
            word.correctCount += 1
        } else {
            word.incorrectCount += 1
        }

        if hintLevel > 0 {
            word.hintUsageCount += 1
        }

        // Tạo bản ghi lịch sử ôn tập
        let record = ReviewRecord(
            reviewedAt: reviewDate,
            resultTypeRaw: result.rawValue,
            hintLevelUsed: hintLevel,
            timeTakenSeconds: timeTakenSeconds,
            userResponse: userResponse,
            word: word
        )

        word.reviewRecords.append(record)
        for topic in word.topics {
            topic.recalculateCachedSummary(now: reviewDate)
        }
        return record
    }

    /// Khoảng thời gian ôn tập theo chuẩn `studyVocab(1).pdf` (§9 V19.0): Day 1 → Day 3 → Day 7 → Day 14 → Day 30
    public static func nextCircularIntervalDays(after currentIntervalDays: Int) -> Int {
        switch currentIntervalDays {
        case ..<1: return 1
        case 1..<3: return 3
        case 3..<7: return 7
        case 7..<14: return 14
        default: return 30
        }
    }

    /// Hàm lõi thống nhất cập nhật tiến độ & lịch ôn cho Học từ mới, Ôn tập trong app và Quiz sau giải trí.
    /// Ủy quyền cho `IntervalLadderScheduler` (thuộc `UnifiedLearningEngine`) để bảo đảm Scheduled Review vs Extra Practice,
    /// idempotency qua `eventKey`, đa ngữ cảnh cho Mastered và chặn hạ nhiều bậc trong cùng phiên.
    @discardableResult
    public func applyLearningAttempt(
        to word: VocabularyWord,
        exerciseKind: LearningExerciseKind,
        result: ReviewResultType,
        hintLevel: Int = 0,
        timeTakenSeconds: Double = 0.0,
        userResponse: String = "",
        attemptNumber: Int = 1,
        sessionType: String = "dailyLearning",
        sessionFailCountForWord: Int = 0,
        at reviewDate: Date = Date(),
        calendar: Calendar = .current,
        sessionID: UUID? = nil,
        eventKey: String? = nil,
        senseID: String? = nil,
        exampleID: String? = nil,
        contextFingerprint: String? = nil,
        errorType: AnswerErrorType = .none,
        pronunciationAccuracy: Int? = nil,
        config: SRSSchedulingConfig = .default
    ) -> LearningAttemptResult {
        scheduler.applyAttempt(
            to: word,
            exerciseKind: exerciseKind,
            result: result,
            hintLevel: hintLevel,
            timeTakenSeconds: timeTakenSeconds,
            userResponse: userResponse,
            attemptNumber: attemptNumber,
            sessionType: sessionType,
            sessionFailCountForWord: sessionFailCountForWord,
            reviewDate: reviewDate,
            calendar: calendar,
            sessionID: sessionID,
            eventKey: eventKey,
            senseID: senseID,
            exampleID: exampleID,
            contextFingerprint: contextFingerprint,
            errorType: errorType,
            pronunciationAccuracy: pronunciationAccuracy,
            config: config
        )
    }

    static func levelRank(_ level: WordMemoryLevel) -> Int {
        switch level {
        case .newWord: return 0
        case .familiar: return 1
        case .solid: return 2
        case .mastered: return 3
        }
    }

    static func steppedDownMemoryLevel(from current: WordMemoryLevel) -> WordMemoryLevel {
        switch current {
        case .mastered: return .solid
        case .solid, .familiar: return .familiar
        case .newWord: return .newWord
        }
    }

    static func applySteppedDownState(
        _ target: WordMemoryLevel,
        to word: VocabularyWord,
        reviewDate: Date,
        calendar: Calendar
    ) {
        word.memoryLevelRaw = target.rawValue
        word.intervalDays = 1
        word.nextReviewAt = calendar.date(byAdding: .day, value: 1, to: reviewDate) ?? reviewDate
        switch target {
        case .solid:
            word.repetitionLevel = 4
            word.spacedRecallSuccessCount = max(1, (word.spacedRecallSuccessCount ?? 1) - 1)
            word.learningStatusRaw = "reviewing"
        case .familiar:
            word.repetitionLevel = 3
            word.spacedRecallSuccessCount = 0
            word.learningStatusRaw = "reviewing"
        case .newWord:
            word.repetitionLevel = 1
            word.spacedRecallSuccessCount = 0
            word.learningStatusRaw = "learning"
        case .mastered:
            word.repetitionLevel = 5
            word.learningStatusRaw = "mastered"
        }
    }

    /// Wrapper tương thích ngược: nối các caller cũ của `applyStageAttempt` vào logic tiến độ chung `applyLearningAttempt`.
    @discardableResult
    public func applyStageAttempt(
        to word: VocabularyWord,
        stage: LearningStageType,
        isCorrect: Bool,
        userResponse: String = "",
        attemptNumber: Int = 1,
        sessionType: String = "dailyLearning",
        sessionFailCountForWord: Int = 0,
        at reviewDate: Date = Date(),
        calendar: Calendar = .current,
        sessionID: UUID? = nil
    ) -> (record: ReviewRecord, didJustReachLearned: Bool, isMarkedNotRememberedInSession: Bool) {
        let kind: LearningExerciseKind
        switch stage {
        case .multipleChoice: kind = .recognitionMeaning
        case .writing: kind = .recallTyping
        case .speaking: kind = .speaking
        }
        let outcome = applyLearningAttempt(
            to: word,
            exerciseKind: kind,
            result: isCorrect ? .correctFirstTry : .incorrect,
            userResponse: userResponse,
            attemptNumber: attemptNumber,
            sessionType: sessionType,
            sessionFailCountForWord: sessionFailCountForWord,
            at: reviewDate,
            calendar: calendar,
            sessionID: sessionID
        )
        let didJustReachLearned = (outcome.previousLevel == .newWord && outcome.newLevel != .newWord)
        return (outcome.record, didJustReachLearned, outcome.isMarkedNotRememberedInSession)
    }
}
