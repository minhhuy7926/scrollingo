import Foundation
import SwiftData

@Model
public final class ReviewRecord {
    @Attribute(.unique) public var id: UUID
    public var reviewedAt: Date
    public var resultTypeRaw: String // "correctFirstTry", "correctWithHint", "incorrect", "revealed"
    public var hintLevelUsed: Int
    public var timeTakenSeconds: Double
    public var userResponse: String

    // V15.0 Learning Attempt Tracking Fields (Optional for lightweight SwiftData migration)
    public var stageRaw: String? // "multipleChoice", "writing", "speaking", "shieldQuiz"
    public var attemptNumber: Int?
    public var sessionTypeRaw: String? // "dailyLearning", "shieldUnlock", "practice"

    // V53.0 Learning Engine V2 & FSRS-Ready Audit Fields (Optional for lightweight SwiftData migration)
    public var eventKey: String?
    public var sessionID: UUID?
    public var senseID: String?
    public var exampleID: String?
    public var exerciseTypeRaw: String?
    public var errorTypeRaw: String?
    public var previousMemoryLevelRaw: String?
    public var newMemoryLevelRaw: String?
    public var previousIntervalDays: Int?
    public var newIntervalDays: Int?
    public var isScheduledReview: Bool?

    public var word: VocabularyWord?

    public init(
        id: UUID = UUID(),
        reviewedAt: Date = Date(),
        resultTypeRaw: String,
        hintLevelUsed: Int = 0,
        timeTakenSeconds: Double = 0.0,
        userResponse: String = "",
        stageRaw: String? = nil,
        attemptNumber: Int? = 1,
        sessionTypeRaw: String? = nil,
        eventKey: String? = nil,
        sessionID: UUID? = nil,
        senseID: String? = nil,
        exampleID: String? = nil,
        exerciseTypeRaw: String? = nil,
        errorTypeRaw: String? = nil,
        previousMemoryLevelRaw: String? = nil,
        newMemoryLevelRaw: String? = nil,
        previousIntervalDays: Int? = nil,
        newIntervalDays: Int? = nil,
        isScheduledReview: Bool? = nil,
        word: VocabularyWord? = nil
    ) {
        self.id = id
        self.reviewedAt = reviewedAt
        self.resultTypeRaw = resultTypeRaw
        self.hintLevelUsed = hintLevelUsed
        self.timeTakenSeconds = timeTakenSeconds
        self.userResponse = userResponse
        self.stageRaw = stageRaw
        self.attemptNumber = attemptNumber
        self.sessionTypeRaw = sessionTypeRaw
        self.eventKey = eventKey
        self.sessionID = sessionID
        self.senseID = senseID
        self.exampleID = exampleID
        self.exerciseTypeRaw = exerciseTypeRaw
        self.errorTypeRaw = errorTypeRaw
        self.previousMemoryLevelRaw = previousMemoryLevelRaw
        self.newMemoryLevelRaw = newMemoryLevelRaw
        self.previousIntervalDays = previousIntervalDays
        self.newIntervalDays = newIntervalDays
        self.isScheduledReview = isScheduledReview
        self.word = word
    }
}

/// Typealias chuẩn cho LearningAttempt (V15.0 §8)
public typealias LearningAttempt = ReviewRecord

public extension ReviewRecord {
    var isCorrect: Bool {
        resultTypeRaw == "correctFirstTry" || resultTypeRaw == "correctWithHint" || resultTypeRaw == "correctAfterReveal"
    }

    var isIndependentCorrect: Bool {
        resultTypeRaw == "correctFirstTry"
    }

    var isCorrectWithHint: Bool {
        resultTypeRaw == "correctWithHint"
    }

    var isIncorrectAttempt: Bool {
        resultTypeRaw == "incorrect" || resultTypeRaw == "revealed"
    }

    var isCorrectAfterReveal: Bool {
        resultTypeRaw == "correctAfterReveal"
    }

    var isSelfReportedKnown: Bool {
        resultTypeRaw == "selfReportedKnown"
    }

    var learningStage: LearningStageType? {
        guard let stageRaw else { return nil }
        return LearningStageType(rawValue: stageRaw)
    }
}
