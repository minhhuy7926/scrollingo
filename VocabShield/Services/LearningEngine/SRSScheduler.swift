import Foundation
import SwiftData

/// Giao thức trừu tượng hóa bộ lập lịch lặp lại ngắt quãng để có thể thay thế bằng FSRS ở Phase 3 (§15).
public protocol SpacedRepetitionScheduling: Sendable {
    func applyAttempt(
        to word: VocabularyWord,
        exerciseKind: LearningExerciseKind,
        result: ReviewResultType,
        hintLevel: Int,
        timeTakenSeconds: Double,
        userResponse: String,
        attemptNumber: Int,
        sessionType: String,
        sessionFailCountForWord: Int,
        reviewDate: Date,
        calendar: Calendar,
        sessionID: UUID?,
        eventKey: String?,
        senseID: String?,
        exampleID: String?,
        contextFingerprint: String?,
        errorType: AnswerErrorType,
        pronunciationAccuracy: Int?,
        config: SRSSchedulingConfig
    ) -> LearningAttemptResult
}

public extension SpacedRepetitionScheduling {
    func applyAttempt(
        to word: VocabularyWord,
        exerciseKind: LearningExerciseKind,
        result: ReviewResultType,
        hintLevel: Int = 0,
        timeTakenSeconds: Double = 0.0,
        userResponse: String = "",
        attemptNumber: Int = 1,
        sessionType: String = "dailyLearning",
        sessionFailCountForWord: Int = 0,
        reviewDate: Date = Date(),
        calendar: Calendar = .current,
        sessionID: UUID? = nil,
        eventKey: String? = nil,
        senseID: String? = nil,
        exampleID: String? = nil,
        contextFingerprint: String? = nil,
        errorType: AnswerErrorType = .none,
        config: SRSSchedulingConfig = .default
    ) -> LearningAttemptResult {
        applyAttempt(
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
            pronunciationAccuracy: nil,
            config: config
        )
    }
}

/// Bộ lập lịch SRS V2 theo thang 1 → 3 → 7 → 14 → 30 ngày (§4 & §5 Learning Engine V2):
/// - Phân biệt rõ Scheduled Review (`reviewDate >= nextReviewAt`) và Extra Practice (`reviewDate < nextReviewAt`).
/// - Chỉ Active Recall đúng độc lập ngay lần đầu ở lượt ôn đến hạn mới tăng interval / nâng bậc Solid -> Mastered.
/// - Mastered yêu cầu nhiều lần Active Recall cách quãng trên >= 2 ngữ cảnh khác nhau; tách hoàn toàn điều kiện cứng 80% phát âm.
/// - Chặn hạ nhiều bậc trong cùng một phiên và chống ghi trùng theo `eventKey`.
public struct IntervalLadderScheduler: SpacedRepetitionScheduling {
    public init() {}

    public func applyAttempt(
        to word: VocabularyWord,
        exerciseKind: LearningExerciseKind,
        result: ReviewResultType,
        hintLevel: Int = 0,
        timeTakenSeconds: Double = 0.0,
        userResponse: String = "",
        attemptNumber: Int = 1,
        sessionType: String = "dailyLearning",
        sessionFailCountForWord: Int = 0,
        reviewDate: Date = Date(),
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
        let previousLevel = word.memoryLevel
        let cleanEventKey = eventKey?.trimmingCharacters(in: .whitespacesAndNewlines)

        // Idempotency Guard: cùng eventKey (retry, restore session hoặc sync) tuyệt đối không cập nhật SRS 2 lần
        if let cleanEventKey, !cleanEventKey.isEmpty,
           let existingRecord = word.reviewRecords.first(where: { $0.eventKey == cleanEventKey }) {
            return LearningAttemptResult(
                record: existingRecord,
                previousLevel: previousLevel,
                newLevel: previousLevel,
                didPromoteMemoryLevel: false,
                isFlaggedForExtraReview: word.isFlaggedForExtraReview,
                isMarkedNotRememberedInSession: false
            )
        }

        let previousNextReviewAt = word.nextReviewAt
        let previousInterval = word.intervalDays
        let resolvedSenseID = (senseID?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        } ?? word.effectiveSenseKey

        let effectiveResult: ReviewResultType
        if errorType == .validAlternativeNotTarget {
            effectiveResult = (result == .correctAfterReveal) ? .correctAfterReveal : .correctWithHint
        } else if result == .correctFirstTry && hintLevel > 0 {
            effectiveResult = .correctWithHint
        } else {
            effectiveResult = result
        }

        let wasNewWord = (previousLevel == .newWord)
        let isScheduledReview = wasNewWord || (reviewDate >= previousNextReviewAt)
        var exceededSessionLimit = false

        if let exampleID, !exampleID.isEmpty {
            word.recordExampleUsage(exampleID: exampleID, at: reviewDate)
        }

        if effectiveResult == .selfReportedKnown || exerciseKind == .familiarization {
            word.introducedAt = word.introducedAt ?? reviewDate
            word.familiarizationStateRaw = FamiliarizationState.readyForPractice.rawValue
            if effectiveResult == .selfReportedKnown {
                word.selfReportedKnownAt = reviewDate
            }
        } else if exerciseKind.isRecognitionExercise {
            word.lastReviewedAt = reviewDate
            switch effectiveResult {
            case .correctFirstTry:
                word.correctCount += 1
                if exerciseKind == .recognitionMeaning || exerciseKind == .recognitionContext {
                    word.recognitionCorrectCount = (word.recognitionCorrectCount ?? 0) + 1
                    word.isMultipleChoicePassed = true
                }
                if previousLevel == .newWord {
                    word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                    if word.learningStatusRaw == "new" {
                        word.learningStatusRaw = "learning"
                    }
                }
                // Bài nhận diện (Multiple Choice / Nghe chọn) KHÔNG bao giờ nâng bậc bền hay đẩy lịch nextReviewAt ra xa.

            case .correctWithHint:
                word.correctCount += 1
                word.hintUsageCount += 1
                word.needsExtraReview = true

            case .correctAfterReveal:
                word.needsExtraReview = true

            case .incorrect, .revealed:
                word.incorrectCount += 1
                word.mcFailCount = (word.mcFailCount ?? 0) + 1
                word.correctStreak = 0
                word.needsExtraReview = true
                exceededSessionLimit = (sessionFailCountForWord + 1) > config.maxSessionFailuresBeforeStop
                if exceededSessionLimit {
                    word.isMarkedNotRememberedInSession = true
                }
                if previousLevel == .newWord {
                    word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                    word.learningStatusRaw = "learning"
                    word.nextReviewAt = reviewDate
                }
                // Sai bài nhận diện gắn cần ôn thêm nhưng không hạ nhiều bậc khi chưa quên ở Active Recall.

            case .selfReportedKnown:
                break
            }
        } else if exerciseKind == .speaking || errorType == .audioOrSpeechIssue {
            // Kỹ năng phát âm tách hoàn toàn khỏi điều kiện cứng Mastered và không làm rớt bậc khi lỗi micro/STT (§5 & §6)
            word.lastReviewedAt = reviewDate
            if exerciseKind == .speaking && effectiveResult.qualifiesForMemoryPromotion {
                word.correctCount += 1
                word.isSpeakingPassed = true
            } else if effectiveResult.isSuccess {
                word.correctCount += 1
            } else {
                word.incorrectCount += 1
                if exerciseKind == .speaking {
                    word.speakingFailCount = (word.speakingFailCount ?? 0) + 1
                }
            }
        } else if exerciseKind.isEligibleActiveRecall {
            word.lastReviewedAt = reviewDate
            word.familiarizationStateRaw = FamiliarizationState.readyForPractice.rawValue
            word.introducedAt = word.introducedAt ?? reviewDate

            let resolvedContextHash: String = {
                if let contextFingerprint, !contextFingerprint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return contextFingerprint.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if let exampleID, !exampleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return "\(exerciseKind.rawValue):\(exampleID)"
                }
                return "\(exerciseKind.rawValue):\(resolvedSenseID)"
            }()

            switch effectiveResult {
            case .correctFirstTry:
                word.correctCount += 1
                word.correctStreak = (word.correctStreak ?? 0) + 1
                word.isWritingPassed = true
                word.needsExtraReview = false
                word.isMarkedNotRememberedInSession = false
                if previousLevel == .newWord || isScheduledReview {
                    word.recordDistinctRecallContext(resolvedContextHash)
                }

                if previousLevel == .newWord {
                    // Ngày 0: New Word -> Familiar (hẹn ôn lần đầu sau 1 ngày)
                    let initialInterval = config.intervalLadderDays.first ?? 1
                    word.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
                    word.learnedAt = word.learnedAt ?? reviewDate
                    word.repetitionLevel = 3
                    word.intervalDays = initialInterval
                    word.spacedRecallSuccessCount = 0
                    word.lastSpacedPromotionAt = reviewDate
                    word.learningStatusRaw = "reviewing"
                    word.nextReviewAt = calendar.date(byAdding: .day, value: initialInterval, to: reviewDate) ?? reviewDate
                    if let sessionID {
                        word.lastEscalatedSessionID = sessionID.uuidString
                    }
                } else {
                    // Chỉ tăng interval / nâng bậc khi ôn ở lượt ĐÃ ĐẾN HẠN và không lặp lại trong cùng sessionID (§4 & §5)
                    let sameSession = (sessionID != nil && word.lastEscalatedSessionID == sessionID?.uuidString)
                    if isScheduledReview && !sameSession {
                        let baseSpaced = word.spacedRecallSuccessCount ?? (
                            previousLevel == .mastered ? config.spacedRecallsForMastered :
                                (previousLevel == .solid ? config.spacedRecallsForSolid : 0)
                        )
                        let nextSpaced = baseSpaced + 1
                        let nextInterval = SRSEngine.nextCircularIntervalDays(after: word.intervalDays)
                        word.spacedRecallSuccessCount = nextSpaced
                        word.lastSpacedPromotionAt = reviewDate
                        word.intervalDays = nextInterval
                        word.nextReviewAt = calendar.date(byAdding: .day, value: nextInterval, to: reviewDate) ?? reviewDate
                        if let sessionID {
                            word.lastEscalatedSessionID = sessionID.uuidString
                        }

                        let distinctCount = word.distinctRecallContextHashes.count
                        let canPromoteToMastered = (previousLevel == .mastered)
                            || (nextSpaced >= config.spacedRecallsForMastered
                                && distinctCount >= config.minDistinctContextsForMastered)

                        if canPromoteToMastered {
                            word.memoryLevelRaw = WordMemoryLevel.mastered.rawValue
                            word.repetitionLevel = 5
                            word.learningStatusRaw = "mastered"
                        } else if previousLevel == .solid || nextSpaced >= config.spacedRecallsForSolid {
                            word.memoryLevelRaw = WordMemoryLevel.solid.rawValue
                            word.repetitionLevel = 4
                            word.learningStatusRaw = "reviewing"
                        } else {
                            word.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
                            word.repetitionLevel = 3
                            word.learningStatusRaw = "reviewing"
                        }
                    } else if word.memoryLevelRaw == nil {
                word.memoryLevelRaw = previousLevel.rawValue
                    }
                    // Extra Practice trước hạn: giữ nguyên word.intervalDays, word.memoryLevel và word.nextReviewAt
                }

            case .correctWithHint:
                word.correctCount += 1
                if errorType != .validAlternativeNotTarget {
                    word.hintUsageCount += 1
                }
                word.needsExtraReview = true
                if previousLevel == .newWord {
                    word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                    word.learningStatusRaw = "learning"
                    word.nextReviewAt = reviewDate
                } else if isScheduledReview {
                    let shorterInterval = max(1, word.intervalDays / 2)
                    word.intervalDays = shorterInterval
                    word.nextReviewAt = calendar.date(byAdding: .day, value: shorterInterval, to: reviewDate) ?? reviewDate
                } else {
                    // Extra Practice có gợi ý: không đẩy lịch ôn hiện tại ra xa hơn
                    let cappedCandidate = calendar.date(byAdding: .day, value: max(1, word.intervalDays), to: reviewDate) ?? previousNextReviewAt
                    word.nextReviewAt = min(previousNextReviewAt, cappedCandidate)
                }

            case .correctAfterReveal:
                word.needsExtraReview = true
                if previousLevel == .newWord {
                    word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                    word.learningStatusRaw = "learning"
                    word.nextReviewAt = reviewDate
                } else {
                    let oneDay = calendar.date(byAdding: .day, value: 1, to: reviewDate) ?? reviewDate
                    word.intervalDays = 1
                    word.nextReviewAt = previousNextReviewAt > reviewDate
                        ? min(previousNextReviewAt, oneDay)
                        : oneDay
                }

            case .incorrect, .revealed:
                word.incorrectCount += 1
                word.writingFailCount = (word.writingFailCount ?? 0) + 1
                word.correctStreak = 0
                word.needsExtraReview = true
                exceededSessionLimit = (sessionFailCountForWord + 1) > config.maxSessionFailuresBeforeStop
                if exceededSessionLimit {
                    word.isMarkedNotRememberedInSession = true
                }

                if errorType == .minorTypo {
                    // Lỗi đánh máy nhẹ 1 ký tự không bị phạt tụt hạng trí nhớ
                    if previousLevel == .newWord {
                        word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                        word.learningStatusRaw = "learning"
                    }
                } else if previousLevel != .newWord {
                    let alreadyDemotedInSession = (sessionID != nil && word.lastDemotedSessionID == sessionID?.uuidString)
                    if !alreadyDemotedInSession {
                        word.lapseCount = (word.lapseCount ?? 0) + 1
                        let steppedDown = SRSEngine.steppedDownMemoryLevel(from: previousLevel)
                        SRSEngine.applySteppedDownState(steppedDown, to: word, reviewDate: reviewDate, calendar: calendar)
                        if let sessionID {
                            word.lastDemotedSessionID = sessionID.uuidString
                        }
                    }
                } else {
                    word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                    word.learningStatusRaw = "learning"
                    word.nextReviewAt = reviewDate
                }

            case .selfReportedKnown:
                break
            }
        } else {
            // Bài luyện mở rộng tự đối chiếu (deepSentenceBuilder): ghi nhận lịch sử, không tự nâng Familiar/Mastered
            word.lastReviewedAt = reviewDate
            if effectiveResult.isSuccess {
                word.correctCount += 1
            } else {
                word.incorrectCount += 1
            }
        }

        if hintLevel > 0 && effectiveResult != .correctWithHint && effectiveResult != .selfReportedKnown {
            word.hintUsageCount += 1
        }

        // Cập nhật hồ sơ năng lực 5 kỹ năng theo đúng dạng bài tập (§6 Multi-Skill Memory Profile)
        _ = SkillTracker.recordAttempt(
            on: word,
            exerciseKind: exerciseKind,
            result: effectiveResult,
            errorType: errorType,
            pronunciationAccuracy: pronunciationAccuracy,
            at: reviewDate
        )

        let finalLevel = word.memoryLevel
        let record = ReviewRecord(
            reviewedAt: reviewDate,
            resultTypeRaw: effectiveResult.rawValue,
            hintLevelUsed: hintLevel,
            timeTakenSeconds: max(0.0, timeTakenSeconds),
            userResponse: userResponse,
            stageRaw: exerciseKind.stageRawValue,
            attemptNumber: attemptNumber,
            sessionTypeRaw: sessionType,
            eventKey: (cleanEventKey?.isEmpty == false) ? cleanEventKey : nil,
            sessionID: sessionID,
            senseID: resolvedSenseID,
            exampleID: exampleID,
            exerciseTypeRaw: exerciseKind.rawValue,
            errorTypeRaw: errorType.rawValue,
            previousMemoryLevelRaw: previousLevel.rawValue,
            newMemoryLevelRaw: finalLevel.rawValue,
            previousIntervalDays: previousInterval,
            newIntervalDays: word.intervalDays,
            isScheduledReview: isScheduledReview,
            word: word
        )
        word.reviewRecords.append(record)

        let peerTopics = MultiSenseCoordinator.propagateProgressToSameSensePeers(from: word)
        var updatedTopicIDs = Set<UUID>()
        for topic in word.topics + peerTopics where updatedTopicIDs.insert(topic.id).inserted {
            topic.recalculateCachedSummary(now: reviewDate)
        }

        return LearningAttemptResult(
            record: record,
            previousLevel: previousLevel,
            newLevel: finalLevel,
            didPromoteMemoryLevel: finalLevel != previousLevel && SRSEngine.levelRank(finalLevel) > SRSEngine.levelRank(previousLevel),
            isFlaggedForExtraReview: word.isFlaggedForExtraReview,
            isMarkedNotRememberedInSession: exceededSessionLimit
        )
    }
}
